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

-- state = { status = {mh=, oh=}, counts, pref = {mh={family}, oh={family}}, teaSeen, skill = {level,max}|nil }
-- opts = { spare, flash, blinding, kit, poisons, known = { flash, blinding, tools } }
-- returns list of { key, ok, text } and the failure count
function RUK.KitCheck(s, o)
  local out, fails = {}, 0
  local function add(key, ok, text)
    out[#out + 1] = { key = key, ok = ok, text = text }
    if not ok then fails = fails + 1 end
  end
  local function count(ranks)
    local n = 0
    for _, r in ipairs(ranks or {}) do n = n + (s.counts[r[1]] or 0) end
    return n
  end
  local c, k, known = s.counts, o.kit, o.known or {}
  for _, h in ipairs({ "mh", "oh" }) do
    local st = s.status[h]
    if st ~= "skip" and st ~= "unknown" then
      -- a reported stone hides the poison read: never a failure (same rule as the coat alert)
      add(h .. "coat", st == "ok" or st == "stone", (h == "mh" and "Main" or "Off") .. " hand coat: " .. st)
      local n = count(o.poisons[s.pref[h].family])
      add(h .. "spare", n >= o.spare, "Spare " .. s.pref[h].family .. ": " .. n .. "/" .. o.spare)
    end
  end
  if known.flash then add("flash", (c[k.flash] or 0) >= o.flash, "Flash Powder: " .. (c[k.flash] or 0)) end
  if known.blinding then
    local bp = c[k.blinding] or 0
    local hint = (bp < o.blinding and (c[k.fadeleaf] or 0) > 0) and " (craft from Fadeleaf)" or ""
    add("blinding", bp >= o.blinding, "Blinding Powder: " .. bp .. hint)
  end
  if known.tools then add("tools", (c[k.tools] or 0) > 0, "Thieves' Tools") end
  if s.teaSeen then add("tea", (c[k.tea] or 0) > 0, "Thistle Tea: " .. (c[k.tea] or 0)) end
  if s.skill then add("skill", true, "Lockpicking " .. s.skill.level .. "/" .. s.skill.max) end -- info only
  return out, fails
end

-- in combat the ring keeps its current shown state (secure children can't be shown or hidden)
function RUK.RingVisible(fails, peek, always, inCombat, wasShown)
  if inCombat then return wasShown end
  return always or peek or fails > 0
end

-- items = { {id, bag, slot}, ... } (locked boxes only); returns the lowest-requirement box the skill opens,
-- and the lowest requirement above the skill
function RUK.PickBox(items, boxes, skill)
  local pick, nextReq
  for _, it in ipairs(items) do
    local req = boxes[it.id]
    if req then
      if req <= skill then
        if not pick or req < boxes[pick.id] then pick = it end
      elseif not nextReq or req < nextReq then nextReq = req end
    end
  end
  return pick, nextReq
end

-- busy = { [spotKey] = expiry }
function RUK.BusyActive(busy, key, now) return busy[key] ~= nil and busy[key] > now end

-- drop expired flags and flags for spots on another map (leaving the zone clears them)
function RUK.BusyPrune(busy, now, mapID, route)
  local spotMap = {}
  for _, b in ipairs(route) do for _, s in ipairs(b.spots) do spotMap[s.key] = s.map end end
  for k, t in pairs(busy) do
    if t <= now or (mapID and spotMap[k] and spotMap[k] ~= mapID) then busy[k] = nil end
  end
  return busy
end

-- highest bracket with req <= skill; first spot not busy. Returns spot, skipped (first busy one), allBusy
function RUK.RouteSpot(route, skill, busy, now)
  if not skill then return nil end
  local bracket
  for _, b in ipairs(route) do if b.req <= skill then bracket = b end end
  if not bracket then return nil end
  local skipped
  for _, s in ipairs(bracket.spots) do
    if RUK.BusyActive(busy, s.key, now) then skipped = skipped or s else return s, skipped, false end
  end
  return nil, skipped, true
end

-- stable pin identity: seeded = obj:map:index; learned = obj:map:x:y (3 dp)
function RUK.PinKey(obj, map, i) return obj .. ":" .. map .. ":" .. i end
function RUK.LearnedKey(obj, map, x, y) return string.format("%d:%d:%.3f:%.3f", obj, map, x, y) end

-- obj -> { name, req } from the seed (learned pins and the Chests tab)
function RUK.ChestNames(chests)
  local t = {}
  for _, c in ipairs(chests) do t[c.obj] = t[c.obj] or { name = c.name, req = c.req } end
  return t
end

-- seeded list + learned table -> flat pin list { key, obj, name, req, map, x, y, learned }
function RUK.AllPins(chests, learned, names)
  local out = {}
  for _, c in ipairs(chests) do
    for i, p in ipairs(c.pts) do
      out[#out + 1] = { key = RUK.PinKey(c.obj, c.map, i), obj = c.obj, name = c.name, req = c.req, map = c.map, x = p[1], y = p[2] }
    end
  end
  for key, l in pairs(learned or {}) do
    local n = names[l.obj] or {}
    out[#out + 1] = { key = key, obj = l.obj, name = n.name or "Locked chest", req = n.req or 1, map = l.map, x = l.x, y = l.y, learned = true }
  end
  return out
end

-- red: can't open yet; grey: no skill-ups (offset is a setting: +65..+100 unsettled); confirmed = gold icon
function RUK.PinStyle(req, skill, greyOffset, confirmed)
  local s = { icon = confirmed and "Interface\\Icons\\INV_Misc_Lockbox_1" or "Interface\\Icons\\INV_Box_02",
    desat = not confirmed, r = 1, g = 1, b = 1 }
  if skill and req > skill then s.r, s.g, s.b = 1, 0.25, 0.25
  elseif skill and skill >= req + greyOffset then s.r, s.g, s.b = 0.55, 0.55, 0.55 end
  return s
end

-- yards between two zone-fraction points on a w x h yard map; nil when the size is unknown
function RUK.Yards(x1, y1, x2, y2, w, h)
  if not (w and h) or w == 0 then return nil end
  local dx, dy = (x2 - x1) * w, (y2 - y1) * h
  return math.sqrt(dx * dx + dy * dy)
end

-- nearest unconfirmed pin on map within maxYd; obj narrows to that chest type when known
function RUK.NearestPin(pins, confirmed, map, x, y, w, h, maxYd, obj)
  local best, bestD
  for _, p in ipairs(pins) do
    if p.map == map and not confirmed[p.key] and (not obj or p.obj == obj) then
      local d = RUK.Yards(x, y, p.x, p.y, w, h)
      if d and d <= maxYd and (not bestD or d < bestD) then best, bestD = p, d end
    end
  end
  return best and best.key, bestD
end

-- object ID from a GameObject GUID: "GameObject-0-<server>-<instance>-<zone>-<objID>-<spawn>"
function RUK.ObjFromGUID(guid)
  if type(guid) ~= "string" then return nil end
  local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
  return kind == "GameObject" and tonumber(id) or nil
end

-- "Requires Lockpicking (175)" -> 175; locale-proof fallback: any "(N)" on a line naming the skill
function RUK.ParseLockReq(text, skillName)
  if type(text) ~= "string" then return nil end
  local n = text:match("Lockpicking %((%d+)%)")
  if not n and skillName and text:find(skillName, 1, true) then n = text:match("%((%d+)%)") end
  return tonumber(n)
end
function RUK.BoxReq(id, lockReq, boxes) return lockReq[id] or boxes[id] end

-- Route tab: one row per bracket; current = the bracket the skill is in
function RUK.RouteRows(route, skill, busy, now)
  local rows, cur = {}, nil
  for i, b in ipairs(route) do if skill and b.req <= skill then cur = i end end
  for i, b in ipairs(route) do
    local spots = {}
    for _, s in ipairs(b.spots) do spots[#spots + 1] = { spot = s, busy = RUK.BusyActive(busy, s.key, now) } end
    rows[#rows + 1] = { req = b.req, spots = spots, current = i == cur }
  end
  return rows
end

-- Boxes tab: sorted by req then id; src "tooltip" when read from a bag tooltip
function RUK.BoxRows(boxes, lockReq, counts)
  local rows = {}
  for id, req in pairs(boxes) do
    rows[#rows + 1] = { id = id, req = lockReq[id] or req, src = lockReq[id] and "tooltip" or "Classic", count = counts[id] or 0 }
  end
  table.sort(rows, function(a, b) if a.req ~= b.req then return a.req < b.req end return a.id < b.id end)
  return rows
end

-- Chests tab: one row per object per map, with pin and confirmed tallies
function RUK.ChestRows(pins, confirmed)
  local rows, idx = {}, {}
  for _, p in ipairs(pins) do
    local k = p.obj .. ":" .. p.map
    local r = idx[k]
    if not r then
      r = { obj = p.obj, name = p.name, req = p.req, map = p.map, pins = 0, confirmed = 0 }
      idx[k] = r; rows[#rows + 1] = r
    end
    r.pins = r.pins + 1
    if confirmed[p.key] then r.confirmed = r.confirmed + 1 end
  end
  table.sort(rows, function(a, b) if a.req ~= b.req then return a.req < b.req end return a.map < b.map end)
  return rows
end

-- a route spot takes line2's place; "next box needs" moves to the Lockbox tooltip
function RUK.LockText(skill, nextReq, spot, skipped, allBusy)
  if not skill then return "" end
  local s = "Lockpicking " .. skill.level .. "/" .. skill.max
  if allBusy then return s .. " · " .. skipped.name .. " (all busy)" end
  if spot and skipped then return s .. " · " .. skipped.name .. " (busy: try " .. spot.name .. ")" end
  if spot then return s .. " · " .. spot.name end
  if nextReq then s = s .. " · next box needs " .. nextReq end
  return s
end

-- probe R6: the macro form picks a bag box; "cast" leaves the click on the box to the player
function RUK.PickMacro(form, item)
  if not item then return nil end
  if form == "macro" then return "/cast Pick Lock\n/use " .. item.bag .. " " .. item.slot end
  return "/cast Pick Lock"
end
