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
end
table.insert(RUK.refreshers, RUK.UpdateCoats)

RUK.On("UNIT_INVENTORY_CHANGED", function(u) if u == "player" then RUK.Refresh() end end)
RUK.On("WEAPON_ENCHANT_CHANGED", RUK.Refresh)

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
