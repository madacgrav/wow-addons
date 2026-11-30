local ADDON, RUK = ...
-- pure functions only: no WoW API, loaded by tests/run.lua under plain Lua 5.1

function RUK.MergeDefaults(sv, defaults)
  if type(sv) ~= "table" then sv = {} end
  for k, v in pairs(defaults) do
    if type(v) == "table" then sv[k] = RUK.MergeDefaults(sv[k], v)
    elseif sv[k] == nil then sv[k] = v end
  end
  return sv
end

-- weapons a rogue can coat: item class 2, except fishing poles (subclass 20)
function RUK.Coatable(classID, subID) return classID == 2 and subID ~= 20 end

-- coat = { has, msLeft, charges, enchantID, weapon, stone }; opts = { warnMin, warnCharges, ignore }
-- returns "ok" | "low" | "none" | "skip" | "unknown" | "stone"
function RUK.CoatStatus(coat, opts)
  if not coat or not coat.weapon or opts.ignore then return "skip" end
  if coat.has == nil then return "unknown" end
  if not coat.has then return "none" end
  if coat.stone then return "stone" end -- the API reports one enchant per hand; a stone is not a poison
  if coat.msLeft and coat.msLeft < opts.warnMin * 60000 then return "low" end
  -- Crippling reports 0 charges (probe R1): anything without a charge count is judged on time only
  if coat.charges and coat.charges > 0 and coat.charges < opts.warnCharges then return "low" end
  return "ok"
end

function RUK.InGrace(now, enteredAt, graceSec) return enteredAt ~= nil and now - enteredAt < graceSec end

-- enchant ID -> item ID: learned first, then the probe seed
function RUK.EnchantItem(id, learned, seed) return id and (learned[id] or seed[id]) end

function RUK.CoatName(coat, learned, seed, itemName)
  local item = coat and RUK.EnchantItem(coat.enchantID, learned, seed)
  return item and itemName[item] or "Coated"
end

-- hand: "MH"/"OH"; status from CoatStatus; nil when the hand is skipped
function RUK.CoatPart(hand, coat, status, name)
  if status == "skip" then return nil end
  if status == "unknown" then return hand .. " ..." end
  if status == "none" then return hand .. " none" end
  local tail = ""
  if status ~= "stone" and coat.charges and coat.charges > 0 then tail = tostring(coat.charges)
  elseif coat.msLeft then tail = math.floor(coat.msLeft / 60000) .. "m" end
  return hand .. " " .. name .. (tail ~= "" and (" " .. tail) or "")
end

function RUK.CoatText(parts)
  local out = {}
  for i = 1, 2 do if parts[i] then out[#out + 1] = parts[i] end end
  return table.concat(out, " · ")
end

-- first failing hand -> alert text, or nil
function RUK.CoatAlert(mhStatus, ohStatus)
  for _, p in ipairs({ { "MH", mhStatus }, { "OH", ohStatus } }) do
    if p[2] == "low" then return p[1] .. " poison low" end
    if p[2] == "none" then return p[1] .. " no poison" end
  end
end

-- slot i of n on a circle, clockwise from 12 o'clock, rotated by offsetDeg; returns CENTER offsets
function RUK.RingPoint(i, n, radius, offsetDeg)
  local a = math.rad(offsetDeg + (i - 1) * 360 / n)
  return radius * math.sin(a), radius * math.cos(a)
end

-- highest owned rank; ranks = { {id, name}, ... } low -> high
function RUK.BestRank(ranks, counts)
  if not ranks then return nil end
  for i = #ranks, 1, -1 do
    local id = ranks[i][1]
    if (counts[id] or 0) > 0 then return id end
  end
end

-- item then slot: the probe-confirmed coat macro (R4)
function RUK.CoatMacro(itemID, slot) if itemID then return "/use item:" .. itemID .. "\n/use " .. slot end end

-- learn-on-apply: newID -> item when the hand's enchant changed within 3s of our click
function RUK.LearnEnchant(map, pending, newID, now)
  if pending and newID and newID ~= pending.prevID and now - pending.t <= 3 then map[newID] = pending.item end
  return map
end
