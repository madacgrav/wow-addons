local ADDON, RUK = ...
-- weapon coat reads: GetWeaponEnchantInfo returns MH(has, ms, charges, id) OH(has, ms, charges, id) ranged(...)
-- probe R1: all readable in and out of combat; one enchant per hand (the most recent coat)

function RUK.IsWeapon(slot)
  local id = GetInventoryItemID("player", slot)
  if not id then return false end
  local _, _, _, _, _, classID, subID = C_Item.GetItemInfoInstant(id)
  return RUK.Coatable(classID, subID)
end

local last = {}
-- returns { mh = Coat, oh = Coat }; a secret field keeps that hand's last state
function RUK.ReadCoats()
  local ok, a1, a2, a3, a4, b1, b2, b3, b4 = pcall(GetWeaponEnchantInfo)
  if not ok then return last end
  local function hand(key, slot, has, ms, ch, id)
    for _, v in ipairs({ has, ms, ch, id }) do if RUK.Secret(v) then return last[key] end end
    local item = RUK.EnchantItem(id, RUK.char.enchants, RUK.DATA.enchantSeed)
    return { has = has and true or false, msLeft = ms, charges = ch, enchantID = id,
      weapon = RUK.IsWeapon(slot), stone = item and RUK.DATA.stoneItem[item] or false }
  end
  last.mh = hand("mh", 16, a1, a2, a3, a4)
  last.oh = hand("oh", 17, b1, b2, b3, b4)
  return last
end

-- tracked item IDs (poisons + stones; later phases append), built once
local tracked
function RUK.TrackedIDs()
  if tracked then return tracked end
  tracked = {}
  for _, group in ipairs({ RUK.DATA.poisons, RUK.DATA.stones }) do
    for _, ranks in pairs(group) do for _, r in ipairs(ranks) do tracked[#tracked + 1] = r[1] end end
  end
  for _, id in ipairs(RUK.DATA.extraTracked or {}) do tracked[#tracked + 1] = id end
  return tracked
end
function RUK.Counts(ids)
  local c = {}
  for _, id in ipairs(ids) do c[id] = C_Item.GetItemCount(id) end
  return c
end

local SLOT = { mh = 16, oh = 17 }
RUK.pending = {}

function RUK.CoatTooltip(hand)
  local b, h = RUK.ring.icons["Coat_" .. hand], RUK.coats and RUK.coats[hand]
  GameTooltip:AddLine(hand == "mh" and "Main hand" or "Off hand")
  if h and h[2] == "skip" then GameTooltip:AddLine("Not a weapon you can coat", 0.7, 0.7, 0.7); return end
  local part = h and RUK.CoatPart(hand == "mh" and "MH" or "OH", h[1], h[2],
    RUK.CoatName(h[1], RUK.char.enchants, RUK.DATA.enchantSeed, RUK.DATA.itemName))
  if part then GameTooltip:AddLine(part, 1, 1, 1) end
  local fam = RUK.char.pref[hand].family
  GameTooltip:AddLine("Left-click: " .. (b.item and RUK.DATA.itemName[b.item] or ("no " .. fam .. " poison")), 0.4, 1, 0.4)
  if RUK.char.stoneOn then
    GameTooltip:AddLine("Right-click: " .. (b.stone and RUK.DATA.itemName[b.stone] or ("no " .. RUK.char.pref[hand].stone .. " stone")), 0.4, 1, 0.4)
    GameTooltip:AddLine("Apply the stone first, then the poison: only the latest coat is reported", 0.7, 0.7, 0.7, true)
  end
end

table.insert(RUK.inits, function() -- after the ring init (UI.lua loads first)
  for hand, slot in pairs(SLOT) do
    local b = RUK.OrbitButton("Coat_" .. hand, true)
    b:SetAttribute("type1", "macro"); b:SetAttribute("type2", "macro")
    b:HookScript("PreClick", function(_, button, down)
      if down then return end
      local item = button == "LeftButton" and b.item or button == "RightButton" and RUK.char.stoneOn and b.stone
      local cur = RUK.coats and RUK.coats[hand] and RUK.coats[hand][1]
      if item then RUK.pending[hand] = { item = item, t = GetTime(), prevID = cur and cur.enchantID } end
    end)
    RUK.AttachTooltip(b, function() RUK.CoatTooltip(hand) end)
  end
  RUK.LayoutRing()
end)

-- coat buttons: best rank of the preferred family / stone, macro set out of combat; learns enchant IDs
local function UpdateCoatButtons()
  local counts = RUK.Counts(RUK.TrackedIDs())
  RUK.counts = counts
  if (counts[RUK.DATA.kit.tea] or 0) > 0 then RUK.char.teaSeen = true end
  for hand, slot in pairs(SLOT) do
    local b, pref, h = RUK.ring.icons["Coat_" .. hand], RUK.char.pref[hand], RUK.coats[hand]
    local coat, status = h[1], h[2]
    local p = RUK.pending[hand]
    if p and coat then
      RUK.LearnEnchant(RUK.char.enchants, p, coat.enchantID, GetTime())
      if GetTime() - p.t > 3 or (coat.enchantID and coat.enchantID ~= p.prevID) then RUK.pending[hand] = nil end
    end
    b.item = RUK.BestRank(RUK.DATA.poisons[pref.family], counts)
    b.stone = RUK.char.stoneOn and RUK.BestRank(RUK.DATA.stones[pref.stone], counts) or nil
    local skip = status == "skip"
    b.icon:SetTexture(b.item and C_Item.GetItemIconByID(b.item) or "Interface\\Icons\\Ability_Poisons")
    b.icon:SetDesaturated(skip or not b.item)
    b.count:SetText(b.item and counts[b.item] or "")
    RUK.SetAlert(b, status == "low" or status == "none")
    if not InCombatLockdown() then
      b:SetAttribute("macrotext1", not skip and RUK.CoatMacro(b.item, slot) or nil)
      b:SetAttribute("macrotext2", not skip and RUK.CoatMacro(b.stone, slot) or nil)
    end
  end
end

local graceTimer
function RUK.UpdateCoats()
  local c = RUK.ReadCoats()
  local grace = RUK.InGrace(GetTime(), RUK.enteredAt, RUK.CONST.graceSec)
  if grace and not graceTimer then -- one catch-up refresh when the grace window ends
    graceTimer = true
    C_Timer.After(RUK.CONST.graceSec, function() graceTimer = nil; RUK.Refresh() end)
  end
  RUK.coats = {}
  local parts = {}
  for i, h in ipairs({ "mh", "oh" }) do
    local coat = c[h]
    local opts = { warnMin = RUK.db.warnMin, warnCharges = RUK.db.warnCharges, ignore = RUK.char.ignore[h] }
    local status = RUK.CoatStatus(coat, opts)
    if grace and status ~= "skip" then status = "unknown" end
    RUK.coats[h] = { coat, status }
    parts[i] = RUK.CoatPart(h == "mh" and "MH" or "OH", coat, status,
      RUK.CoatName(coat, RUK.char.enchants, RUK.DATA.enchantSeed, RUK.DATA.itemName))
  end
  RUK.ring.line1:SetText(RUK.CoatText(parts))
  RUK.SetCoatAlert(RUK.CoatAlert(RUK.coats.mh[2], RUK.coats.oh[2]))
  UpdateCoatButtons()
end
table.insert(RUK.refreshers, RUK.UpdateCoats)

-- Lockpicking skill: probe R5 — C_SkillInfo tables with rank / maxRank (skill line 633)
function RUK.ReadSkill()
  local CS = C_SkillInfo or {}
  local function fromInfo(i)
    if type(i) ~= "table" then return nil end
    local lv, mx = i.rank, i.maxRank
    if lv and mx and not RUK.Secret(lv) and not RUK.Secret(mx) then return { level = lv, max = mx } end
  end
  if CS.GetSkillLineInfoByID then
    local ok, i = pcall(CS.GetSkillLineInfoByID, RUK.CONST.lockSkillLine)
    local s = ok and fromInfo(i)
    if s then return s end
  end
  local num, info = CS.GetNumSkillLines, CS.GetSkillLineInfo
  if num and info then
    for i = 1, num() or 0 do
      local ok, t = pcall(info, i)
      if ok and type(t) == "table" and t.skillID == RUK.CONST.lockSkillLine then return fromInfo(t) end
    end
  end
end

-- locked boxes in bags: a known lockbox ID whose tooltip still reads Locked (probe R7: the line goes once picked)
-- the same walk also reads "Requires Lockpicking (N)" into RUK.db.lockReq, overriding the Classic table
local LOCKED_TEXT = _G.LOCKED or "Locked"
local SKILL_NAME = _G.LOCKPICKING or "Lockpicking"
local function IsLocked(bag, slot, id)
  local tip = C_TooltipInfo and C_TooltipInfo.GetBagItem and C_TooltipInfo.GetBagItem(bag, slot)
  if not (tip and tip.lines) then return true end -- can't tell: assume locked
  local locked = false
  for _, l in ipairs(tip.lines) do
    local t = l.leftText
    if t and not RUK.Secret(t) then
      if t == LOCKED_TEXT then locked = true end
      local n = RUK.ParseLockReq(t, SKILL_NAME)
      if n and id then RUK.db.lockReq[id] = n end
    end
  end
  return locked
end
function RUK.BagBoxes()
  local out = {}
  for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
    for slot = 1, C_Container.GetContainerNumSlots(bag) do
      local id = C_Container.GetContainerItemID(bag, slot)
      if id and RUK.DATA.lockboxes[id] and IsLocked(bag, slot, id) then out[#out + 1] = { id = id, bag = bag, slot = slot } end
    end
  end
  return out
end

RUK.busy = RUK.busy or {}
function RUK.UpdateLock()
  RUK.skill = RUK.ReadSkill()
  local found = RUK.BagBoxes() -- fills lockReq first
  local boxes = {}
  for id in pairs(RUK.DATA.lockboxes) do boxes[id] = RUK.BoxReq(id, RUK.db.lockReq, RUK.DATA.lockboxes) end
  local pick, nextReq = RUK.PickBox(found, boxes, RUK.skill and RUK.skill.level or 0)
  RUK.pick, RUK.nextReq = pick, nextReq
  local spot, skipped, allBusy = RUK.RouteSpot(RUK.DATA.route, RUK.skill and RUK.skill.level, RUK.busy, GetTime())
  RUK.spot = spot or skipped
  RUK.ring.line2:SetText(RUK.LockText(RUK.skill, nextReq, spot, skipped, allBusy))
  local b = RUK.ring.icons.Lockbox
  b.icon:SetTexture(pick and C_Item.GetItemIconByID(pick.id) or "Interface\\Icons\\INV_Misc_Lockbox_1")
  b.icon:SetDesaturated(not pick)
  if not InCombatLockdown() then b:SetAttribute("macrotext", RUK.PickMacro(RUK.CONST.pickForm, pick)) end
end
table.insert(RUK.refreshers, RUK.UpdateLock)

-- key = spot key, or the current suggestion; session-only (expiry makes it disposable)
function RUK.ToggleBusy(key)
  key = key or (RUK.spot and RUK.spot.key)
  if not key then return end
  if RUK.BusyActive(RUK.busy, key, GetTime()) then RUK.busy[key] = nil
  else RUK.busy[key] = GetTime() + RUK.CONST.busyMin * 60 end
  RUK.Refresh()
end
RUK.On("ZONE_CHANGED_NEW_AREA", function()
  RUK.BusyPrune(RUK.busy, GetTime(), C_Map.GetBestMapForUnit("player"), RUK.DATA.route); RUK.Refresh()
end)
-- expiry needs a redraw even when nothing else changes
table.insert(RUK.inits, function()
  C_Timer.NewTicker(30, function()
    if next(RUK.busy) then RUK.BusyPrune(RUK.busy, GetTime(), nil, RUK.DATA.route); RUK.Refresh() end
  end)
end)
RUK.On("SKILL_LINES_CHANGED", RUK.Refresh)
-- a picked box keeps its item ID (bag counts don't change), so re-scan after our own casts, out of combat only
RUK.On("UNIT_SPELLCAST_SUCCEEDED", function(u)
  if u == "player" and not InCombatLockdown() then C_Timer.After(0.5, RUK.Refresh) end
end)

RUK.On("UNIT_INVENTORY_CHANGED", function(u) if u == "player" then RUK.Refresh() end end)
RUK.On("WEAPON_ENCHANT_CHANGED", RUK.Refresh)
-- bags: refresh only when a tracked count changed (not on every bag event, e.g. auction or loot spam)
local lastSig
RUK.On("BAG_UPDATE_DELAYED", function()
  if not RUK.active then return end
  local ids = RUK.TrackedIDs()
  local c, t = RUK.Counts(ids), {}
  for i, id in ipairs(ids) do t[i] = c[id] or 0 end
  local sig = table.concat(t, ",")
  if sig ~= lastSig then lastSig = sig; RUK.Refresh() end
end)

-- backup poll: one read every 5s; full refresh only when state changed (minutes resolution)
table.insert(RUK.inits, function()
  local sig
  C_Timer.NewTicker(5, function()
    local c = RUK.ReadCoats()
    local function k(x)
      return x and (tostring(x.has) .. ":" .. tostring(x.charges) .. ":" .. math.floor((x.msLeft or 0) / 60000)) or "-"
    end
    local s = k(c.mh) .. "|" .. k(c.oh)
    if s ~= sig then sig = s; RUK.Refresh() end
  end)
end)
