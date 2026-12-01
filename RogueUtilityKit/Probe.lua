local ADDON, RUK = ...
-- /ruk probe: records the in-game facts the MVP depends on; lines saved to RogueUtilityKitDB.lastProbe for probe-results.md

local function S(v) if RUK.Secret(v) then return "SECRET" end return tostring(v) end
local function P(k, v) local line = k .. ": " .. tostring(v); RUK.Print(line); table.insert(RUK.db.lastProbe, line) end
local function Try(k, fn) local ok, err = pcall(fn); if not ok then P(k, "ERROR " .. tostring(err)) end end
local function All(...)
  local t = {}
  for i = 1, select("#", ...) do t[i] = S((select(i, ...))) end
  return table.concat(t, " ")
end

-- R1/R2/R3: every return of every temp-enchant API, plus what is equipped
local function Enchants(tag)
  Try(tag .. " global", function() P(tag .. " global", All(GetWeaponEnchantInfo())) end)
  Try(tag .. " C_Item", function()
    if C_Item.GetWeaponEnchantInfo then P(tag .. " C_Item", All(C_Item.GetWeaponEnchantInfo())) end
  end)
  Try(tag .. " paperdoll", function()
    local f = C_PaperDollInfo and C_PaperDollInfo.GetTemporaryEnchantmentInfo
    if f then for _, slot in ipairs({ 16, 17 }) do P(tag .. " paperdoll " .. slot, All(f(slot))) end end
  end)
  P(tag .. " items", S(GetInventoryItemID("player", 16)) .. " " .. S(GetInventoryItemID("player", 17)))
end

local function EachBagSlot(fn)
  for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
    for slot = 1, C_Container.GetContainerNumSlots(bag) do
      if fn(bag, slot) then return end
    end
  end
end

local function BagName(bag, slot)
  local info = C_Container.GetContainerItemInfo(bag, slot)
  local name = info and (info.itemName or C_Item.GetItemInfo(info.itemID))
  if name and not RUK.Secret(name) then return name, info end
end

-- R5 skill, R7/R9 bag items + tooltips, R8 soft-interact, R12 poisons skill line
local function Base()
  local ver, build = GetBuildInfo()
  P("ctx", tostring(ver) .. " " .. tostring(build) .. " combat " .. tostring(InCombatLockdown())
    .. " last used " .. tostring(RUK.lastUsed))
  Enchants("ench")
  Try("skill byID", function()
    local i = C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID and C_SkillInfo.GetSkillLineInfoByID(RUK.CONST.lockSkillLine)
    if type(i) == "table" then for k, v in pairs(i) do P("skill." .. k, S(v)) end else P("skill byID", S(i)) end
  end)
  Try("skill scan", function() -- C_SkillInfo per the Forever API index; classic globals as fallback
    local CS = C_SkillInfo or {}
    local num, info = CS.GetNumSkillLines or _G.GetNumSkillLines, CS.GetSkillLineInfo or _G.GetSkillLineInfo
    if not (num and info) then P("skill scan", "no API"); return end
    for i = 1, num() or 0 do
      local r = { info(i) }
      local first = r[1]
      local name = type(first) == "table" and (first.skillLineName or first.name) or first
      if name and not RUK.Secret(name) and tostring(name):lower():find("lockpick") then
        if type(first) == "table" then for k, v in pairs(first) do P("skill scan." .. k, S(v)) end
        else P("skill scan", All(unpack(r))) end
      end
    end
  end)
  Try("poisons line", function()
    local f = C_TradeSkillUI.GetProfessionInfoBySkillLineID
    local i = f and f(RUK.CONST.poisonsSkillLine)
    P("poisons line", i and (S(i.professionName) .. " " .. S(i.skillLevel) .. "/" .. S(i.maxSkillLevel)) or "nil")
  end)
  Try("bags", function()
    EachBagSlot(function(bag, slot)
      local name, info = BagName(bag, slot)
      if not name then return end
      local low = name:lower()
      for _, frag in ipairs(RUK.DATA.probeNames) do
        if low:find(frag, 1, true) then
          P("item " .. info.itemID, name .. " x" .. tostring(info.stackCount) .. " @" .. bag .. "," .. slot)
          local tip = C_TooltipInfo and C_TooltipInfo.GetBagItem and C_TooltipInfo.GetBagItem(bag, slot)
          if tip and tip.lines then
            for i, l in ipairs(tip.lines) do if i > 1 then P("  tip", S(l.leftText)) end end
          end
          break
        end
      end
    end)
  end)
  Try("softinteract", function() -- R8: target a footlocker first
    if UnitExists("softinteract") then
      P("softinteract", S(UnitName("softinteract")) .. " obj " .. S(UnitIsGameObject("softinteract")))
      for i = 1, 4 do
        local fs = _G["GameTooltipTextLeft" .. i]
        if fs and fs:IsShown() then P("  tt" .. i, S(fs:GetText())) end
      end
    end
  end)
end

-- R4/R6/R12: one visible secure test button; the user clicks it, enchants are re-read 1.5s later
local btn
local function TestButton(macro, label)
  if InCombatLockdown() then RUK.Print("not in combat"); return end
  if not btn then
    btn = CreateFrame("Button", "RUKProbeButton", UIParent, "SecureActionButtonTemplate, UIPanelButtonTemplate")
    btn:SetSize(200, 28); btn:SetPoint("CENTER", 0, 120); btn:RegisterForClicks("AnyUp", "AnyDown")
    btn:SetAttribute("type", "macro")
    btn:HookScript("OnClick", function(_, _, down)
      if not down then
        C_Timer.After(1.5, function()
          Enchants("after click")
          if not InCombatLockdown() then btn:Hide() end
        end)
      end
    end)
  end
  btn:SetAttribute("macrotext", macro); btn:SetText(label); btn:Show()
  P("test macro", (macro:gsub("\n", " / ")))
end

-- first bag item whose name contains any fragment (probe only)
local function FirstNamed(frags)
  local hit
  EachBagSlot(function(bag, slot)
    local name, info = BagName(bag, slot)
    if not name then return end
    local low = name:lower()
    for _, frag in ipairs(frags) do
      if low:find(frag, 1, true) then hit = { id = info.itemID, bag = bag, slot = slot, name = name }; return true end
    end
  end)
  return hit
end

-- fallback: first bag item whose tooltip mentions Locked or Lockpicking; prints every such line (probe only)
local function FirstLockedTip()
  local hit
  EachBagSlot(function(bag, slot)
    local tip = C_TooltipInfo and C_TooltipInfo.GetBagItem and C_TooltipInfo.GetBagItem(bag, slot)
    if not (tip and tip.lines) then return end
    for _, l in ipairs(tip.lines) do
      local t = l.leftText
      if t and not RUK.Secret(t) and (t:lower():find("locked", 1, true) or t:lower():find("lockpick", 1, true)) then
        local name, info = BagName(bag, slot)
        P("locked tip " .. tostring(info and info.itemID), tostring(name) .. ": " .. t)
        hit = hit or { id = info and info.itemID, bag = bag, slot = slot, name = name }
      end
    end
  end)
  return hit
end

-- R8/R11 + open-spell trace: hover/target/open a locked chest within 60s of /ruk probe lock
local traceUntil, lastCast = 0, 0
local function Trace(k, v) if GetTime() < traceUntil then P(k, v) end end
local function SpellName(id) return C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id) end

local function LockBase()
  P("ctx", tostring((GetBuildInfo())) .. " combat " .. tostring(InCombatLockdown()))
  Try("map", function()
    local m = C_Map.GetBestMapForUnit("player")
    local info = m and C_Map.GetMapInfo(m)
    local pos = m and C_Map.GetPlayerMapPosition(m, "player")
    local x, y
    if pos then x, y = pos:GetXY() end
    P("map", S(m) .. " " .. S(info and info.name) .. string.format(" %.4f %.4f", tonumber(x) or -1, tonumber(y) or -1))
  end)
  Try("softinteract", function()
    if not UnitExists("softinteract") then P("softinteract", "none"); return end
    P("softinteract", S(UnitName("softinteract")) .. " obj " .. S(UnitIsGameObject("softinteract"))
      .. " guid " .. S(UnitGUID("softinteract")))
  end)
  Try("tooltip", function()
    for i = 1, 4 do
      local fs = _G["GameTooltipTextLeft" .. i]
      if fs and fs:IsShown() then P("  tt" .. i, S(fs:GetText())) end
    end
  end)
  Try("bag lockpick lines", function()
    EachBagSlot(function(bag, slot)
      local tip = C_TooltipInfo and C_TooltipInfo.GetBagItem and C_TooltipInfo.GetBagItem(bag, slot)
      if not (tip and tip.lines) then return end
      for _, l in ipairs(tip.lines) do
        local t = l.leftText
        if t and not RUK.Secret(t) and t:lower():find("lockpick", 1, true) then
          P("bag " .. tostring(C_Container.GetContainerItemID(bag, slot)), t)
        end
      end
    end)
  end)
end

RUK.On("UNIT_SPELLCAST_SENT", function(u, _, _, spellID)
  if u == "player" then Trace("SENT", S(spellID) .. " " .. S(SpellName(spellID))) end
end)
RUK.On("UNIT_SPELLCAST_SUCCEEDED", function(u, _, spellID)
  if u ~= "player" then return end
  lastCast = GetTime()
  Trace("OK", S(spellID) .. " " .. S(SpellName(spellID)))
end)
RUK.On("LOOT_READY", function() Trace("LOOT_READY", string.format("%.2fs after cast", GetTime() - lastCast)) end)
RUK.On("LOOT_OPENED", function() Trace("LOOT_OPENED", string.format("%.2fs after cast", GetTime() - lastCast)) end)
RUK.On("PLAYER_SOFT_INTERACT_CHANGED", function()
  if GetTime() < traceUntil and UnitExists("softinteract") then
    Trace("SOFT", S(UnitName("softinteract")) .. " " .. S(UnitGUID("softinteract")))
  end
end)

function RUK.Probe(mode)
  RUK.db.lastProbe = {}
  if not mode or mode == "" then Base()
  elseif mode == "combat" then
    RUK.probeCombat = true; RUK.Print("armed: enter combat")
  elseif mode == "coat mh" or mode == "coat oh" then
    local p = FirstNamed({ "poison" })
    if not p then RUK.Print("no poison in bags"); return end
    RUK.lastUsed = p.id
    TestButton("/use item:" .. p.id .. "\n/use " .. (mode == "coat mh" and 16 or 17),
      "Coat " .. (mode == "coat mh" and "MH" or "OH") .. ": click")
  elseif mode == "pick" then
    local b = FirstNamed({ "lockbox", "junkbox", "locked chest", "footlocker", "strongbox" }) or FirstLockedTip()
    if not b then RUK.Print("no lockbox in bags"); return end
    P("pick target", b.name .. " " .. b.id)
    TestButton("/cast Pick Lock\n/use " .. b.bag .. " " .. b.slot, "Pick lock: click")
  elseif mode == "poisons" then
    TestButton("/cast Poisons", "Open Poisons: click")
  elseif mode == "grace" then
    RUK.db.probeGrace = true; RUK.Print("now /reload")
  elseif mode == "lock" then
    LockBase(); traceUntil = GetTime() + 60; RUK.Print("trace armed 60s: target/open a chest")
  else
    RUK.Print("/ruk probe [combat||coat mh||coat oh||pick||poisons||grace||lock]")
  end
end

RUK.On("PLAYER_REGEN_DISABLED", function()
  if RUK.probeCombat then
    RUK.probeCombat = false
    C_Timer.After(1, function() Enchants("combat") end)
  end
end)

-- grace timing: seconds from PLAYER_ENTERING_WORLD to the first readable main-hand enchant
RUK.On("PLAYER_ENTERING_WORLD", function()
  if not (RUK.db and RUK.db.probeGrace) then return end
  RUK.db.probeGrace = nil
  RUK.db.lastProbe = {}
  local t0, n, ticker = GetTime(), 0, nil
  ticker = C_Timer.NewTicker(0.5, function()
    n = n + 1
    local has = GetWeaponEnchantInfo()
    if has ~= nil and not RUK.Secret(has) then
      P("grace first read", string.format("%.1fs has=%s", GetTime() - t0, tostring(has))); ticker:Cancel()
    elseif n >= 30 then
      P("grace", "no read in 15s"); ticker:Cancel()
    end
  end)
end)
