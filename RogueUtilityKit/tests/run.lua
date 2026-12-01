local dir = ((arg and arg[0]) or ""):match("^(.*)[/\\]tests[/\\][^/\\]*$") or "."
local RUK = {}
assert(loadfile(dir .. "/Data.lua"))("RogueUtilityKit", RUK)
assert(loadfile(dir .. "/Logic.lua"))("RogueUtilityKit", RUK)

local function eq(got, want, label)
  if got ~= want then error(label .. ": expected " .. tostring(want) .. ", got " .. tostring(got), 2) end
end

-- Phase 1
local t = RUK.MergeDefaults(nil, { a = 1, f = { b = 2 } }); eq(t.a, 1, "defaults scalar"); eq(t.f.b, 2, "defaults nested")
t = RUK.MergeDefaults({ a = 5 }, { a = 1 }); eq(t.a, 5, "defaults keep saved")
eq(RUK.CONST.lockSkillLine, 633, "skill line const")

-- Phase 2
local o = { warnMin = 5, warnCharges = 10 }
eq(RUK.CoatStatus(nil, o), "skip", "no coat")
eq(RUK.CoatStatus({ weapon = false, has = true }, o), "skip", "shield")
eq(RUK.CoatStatus({ weapon = true, has = true }, { warnMin = 5, warnCharges = 10, ignore = true }), "skip", "ignored")
eq(RUK.CoatStatus({ weapon = true }, o), "unknown", "unread")
eq(RUK.CoatStatus({ weapon = true, has = false }, o), "none", "uncoated")
eq(RUK.CoatStatus({ weapon = true, has = true, msLeft = 200000, charges = 50 }, o), "low", "time low")
eq(RUK.CoatStatus({ weapon = true, has = true, msLeft = 1e6, charges = 4 }, o), "low", "charges low")
eq(RUK.CoatStatus({ weapon = true, has = true, msLeft = 1775894, charges = 0 }, o), "ok", "crippling: 0 charges = time only")
eq(RUK.CoatStatus({ weapon = true, has = true, msLeft = 1e6 }, o), "ok", "nil charges = time only")
eq(RUK.CoatStatus({ weapon = true, has = true, msLeft = 60000, charges = 0, stone = true }, o), "stone", "stone never warns")
eq(RUK.InGrace(10, 8, 5), true, "in grace"); eq(RUK.InGrace(20, 8, 5), false, "after grace"); eq(RUK.InGrace(1, nil, 5), false, "no PEW")
local seed = RUK.DATA.enchantSeed
eq(RUK.EnchantItem(323, {}, seed), 6947, "seed instant")
eq(RUK.EnchantItem(323, { [323] = 8928 }, seed), 8928, "learned overrides seed")
eq(RUK.EnchantItem(nil, {}, seed), nil, "no id")
eq(RUK.DATA.stoneItem[RUK.EnchantItem(40, {}, seed)], true, "enchant 40 is a stone")
eq(RUK.CoatName({ enchantID = 323 }, {}, seed, RUK.DATA.itemName), "Instant I", "seed name")
eq(RUK.CoatName({ enchantID = 9 }, {}, seed, RUK.DATA.itemName), "Coated", "unknown name")
eq(RUK.CoatPart("MH", { charges = 43, msLeft = 232967 }, "low", "Instant I"), "MH Instant I 43", "part charges")
eq(RUK.CoatPart("OH", { charges = 0, msLeft = 1775894 }, "ok", "Crippling I"), "OH Crippling I 29m", "part time")
eq(RUK.CoatPart("MH", { charges = 0, msLeft = 1789829 }, "stone", "Rough Sharpening"), "MH Rough Sharpening 29m", "part stone")
eq(RUK.CoatPart("OH", nil, "skip", "x"), nil, "part skip")
eq(RUK.CoatPart("MH", {}, "unknown", "x"), "MH ...", "part unknown")
eq(RUK.CoatText({ "MH Instant I 43", nil }), "MH Instant I 43", "text skip nil")
eq(RUK.CoatText({ "MH a", "OH b" }), "MH a · OH b", "text join")
eq(RUK.CoatAlert("ok", "none"), "OH no poison", "alert oh none")
eq(RUK.CoatAlert("low", "none"), "MH poison low", "alert mh first")
eq(RUK.CoatAlert("stone", "skip"), nil, "alert quiet")

eq(RUK.Coatable(2, 15), true, "dagger coatable")
eq(RUK.Coatable(2, 20), false, "fishing pole not coatable")
eq(RUK.Coatable(4, 6), false, "shield not coatable")

-- Phase 3
local PI = RUK.DATA.poisons.instant
eq(RUK.BestRank(PI, { [6947] = 3, [8928] = 1 }), 8928, "best rank top")
eq(RUK.BestRank(PI, { [6947] = 3 }), 6947, "best rank low")
eq(RUK.BestRank(PI, {}), nil, "best rank none")
eq(RUK.BestRank(nil, {}), nil, "best rank no family")
eq(RUK.CoatMacro(8928, 17), "/use item:8928\n/use 17", "coat macro")
eq(RUK.CoatMacro(nil, 16), nil, "coat macro nil")
local m = RUK.LearnEnchant({}, { item = 8928, t = 10, prevID = 1 }, 2, 12); eq(m[2], 8928, "learn in window")
m = RUK.LearnEnchant({}, { item = 8928, t = 10, prevID = 1 }, 2, 14); eq(m[2], nil, "learn out of window")
m = RUK.LearnEnchant({}, { item = 8928, t = 10, prevID = 2 }, 2, 11); eq(m[2], nil, "learn unchanged id")
m = RUK.LearnEnchant({ [2] = 1 }, { item = 8928, t = 10, prevID = 1 }, 2, 11); eq(m[2], 8928, "learn overwrite")
m = RUK.LearnEnchant({}, nil, 2, 11); eq(m[2], nil, "learn no pending")
local rx, ry = RUK.RingPoint(1, 4, 10, 0); eq(math.floor(ry + 0.5), 10, "ring top"); eq(math.floor(rx + 0.5), 0, "ring top x")
rx = RUK.RingPoint(2, 4, 10, 0); eq(math.floor(rx + 0.5), 10, "ring right")

-- Phase 4
local K = RUK.DATA.kit
local function KS(counts, extra)
  local s = { status = { mh = "ok", oh = "ok" }, counts = counts, pref = { mh = { family = "instant" }, oh = { family = "crippling" } }, teaSeen = false }
  for k, v in pairs(extra or {}) do s[k] = v end
  return s
end
local ALL = { flash = true, blinding = true, tools = true }
local O = { spare = 2, flash = 2, blinding = 1, kit = K, poisons = RUK.DATA.poisons, known = ALL }
local full = { [6947] = 2, [3775] = 2, [K.flash] = 2, [K.blinding] = 1, [K.tools] = 1 }
local _, f = RUK.KitCheck(KS(full), O); eq(f, 0, "kit full")
_, f = RUK.KitCheck(KS({ [3775] = 2, [K.flash] = 2, [K.blinding] = 1, [K.tools] = 1 }), O); eq(f, 1, "kit missing mh spare")
local kl = RUK.KitCheck(KS({ [6947] = 2, [3775] = 2, [K.flash] = 2, [K.fadeleaf] = 3, [K.tools] = 1 }), O)
local hint; for _, e in ipairs(kl) do if e.key == "blinding" then hint = e.text end end
eq(hint:find("Fadeleaf") ~= nil, true, "fadeleaf hint")
_, f = RUK.KitCheck(KS(full, { teaSeen = true }), O); eq(f, 1, "tea nag after seen")
_, f = RUK.KitCheck(KS(full, { status = { mh = "low", oh = "skip" } }), O); eq(f, 1, "low coat + skip oh")
_, f = RUK.KitCheck(KS(full, { status = { mh = "stone", oh = "unknown" } }), O); eq(f, 0, "stone is not a kit failure")
_, f = RUK.KitCheck(KS(full, { skill = { level = 100, max = 300 } }), O); eq(f, 0, "skill is info only")
-- level 27: no Blind yet, so no Blinding Powder line
local lvl27 = { spare = 2, flash = 2, blinding = 1, kit = K, poisons = RUK.DATA.poisons, known = { flash = true, tools = true } }
_, f = RUK.KitCheck(KS({ [6947] = 2, [3775] = 2, [K.flash] = 10, [K.tools] = 1 }), lvl27); eq(f, 0, "unknown Blind not checked")
_, f = RUK.KitCheck(KS({ [6947] = 2, [3775] = 2 }), { spare = 2, flash = 2, blinding = 1, kit = K, poisons = RUK.DATA.poisons }); eq(f, 0, "no spells known: only coats")
eq(RUK.RingVisible(0, false, false, false, true), false, "hide when kitted")
eq(RUK.RingVisible(1, false, false, false, false), true, "show on fail")
eq(RUK.RingVisible(0, true, false, false, false), true, "peek")
eq(RUK.RingVisible(0, false, true, false, false), true, "always")
eq(RUK.RingVisible(3, false, false, true, false), false, "combat keeps hidden")
eq(RUK.RingVisible(0, false, false, true, true), true, "combat keeps shown")

-- Phase 5
local B = RUK.DATA.lockboxes
local items = { { id = 4638, bag = 0, slot = 1 }, { id = 4634, bag = 1, slot = 2 }, { id = 16885, bag = 2, slot = 3 } }
local pk, nx = RUK.PickBox(items, B, 200); eq(pk.id, 4634, "pick lowest openable"); eq(nx, 225, "next req")
pk, nx = RUK.PickBox(items, B, 10); eq(pk, nil, "none openable"); eq(nx, 70, "next req low")
pk, nx = RUK.PickBox({}, B, 300); eq(pk, nil, "empty bags"); eq(nx, nil, "no next")
pk = RUK.PickBox({ { id = 6712, bag = 0, slot = 3 } }, B, 135); eq(pk.slot, 3, "practice lock")
eq(RUK.LockText({ level = 212, max = 250 }, 225), "Lockpicking 212/250 · next box needs 225", "lock text")
eq(RUK.LockText({ level = 135, max = 135 }, nil), "Lockpicking 135/135", "lock text no next")
eq(RUK.LockText(nil), "", "lock text no skill")
eq(RUK.PickMacro("macro", { bag = 1, slot = 2 }), "/cast Pick Lock\n/use 1 2", "pick macro")
eq(RUK.PickMacro("cast", { bag = 1, slot = 2 }), "/cast Pick Lock", "pick cast")
eq(RUK.PickMacro("macro", nil), nil, "pick none")
local lockTracked = false
for _, id in ipairs(RUK.DATA.extraTracked) do if id == 6712 then lockTracked = true end end
eq(lockTracked, true, "lockboxes are tracked for bag refresh")

-- P2 Phase 2: route + busy
local Rt = RUK.DATA.route
local sp = RUK.RouteSpot(Rt, 1, {}, 0); eq(sp.key, "ratchet", "route 1")
sp = RUK.RouteSpot(Rt, 149, {}, 0); eq(sp.key, "wsmine", "route 149")
sp = RUK.RouteSpot(Rt, 150, {}, 0); eq(sp.key, "angorup", "route 150 boundary")
sp = RUK.RouteSpot(Rt, 300, {}, 0); eq(sp.key, "shadowforge", "route 300")
eq(RUK.RouteSpot(Rt, 0, {}, 0), nil, "route below 1")
eq(RUK.RouteSpot(Rt, nil, {}, 0), nil, "route no skill")
local sk, allb
sp, sk = RUK.RouteSpot(Rt, 80, { zoram = 100 }, 50); eq(sp.key, "windshear", "busy -> alt"); eq(sk.key, "zoram", "skipped")
sp = RUK.RouteSpot(Rt, 80, { zoram = 100 }, 200); eq(sp.key, "zoram", "busy expired")
sp, _, allb = RUK.RouteSpot(Rt, 210, { slaglow = 100 }, 0); eq(sp, nil, "all busy"); eq(allb, true, "all busy flag")
local bz = RUK.BusyPrune({ zoram = 100, slagup = 100, old = 1 }, 50, 1440, Rt)
eq(bz.zoram, 100, "prune keeps same map"); eq(bz.slagup, nil, "prune other map"); eq(bz.old, nil, "prune expired")
local SK = { level = 80, max = 150 }
eq(RUK.LockText(SK, nil, { name = "B" }, { name = "A" }, false), "Lockpicking 80/150 · A (busy: try B)", "text busy")
eq(RUK.LockText(SK, nil, { name = "B" }), "Lockpicking 80/150 · B", "text spot")
eq(RUK.LockText(SK, nil, nil, { name = "A" }, true), "Lockpicking 80/150 · A (all busy)", "text all busy")
for _, b in ipairs(Rt) do for _, s in ipairs(b.spots) do
  if s.map then eq(s.x > 0 and s.x < 1 and s.y > 0 and s.y < 1, true, "spot coords " .. s.key) end
end end

-- P2 Phase 3: pins
eq(RUK.PinKey(179486, 1442, 3), "179486:1442:3", "pin key")
eq(RUK.LearnedKey(179486, 1442, 0.12345, 0.5), "179486:1442:0.123:0.500", "learned key")
local ps = RUK.PinStyle(225, 200, 100, false); eq(ps.r, 1, "red r"); eq(ps.g, 0.25, "red g"); eq(ps.desat, true, "reported desat")
ps = RUK.PinStyle(70, 200, 100, true); eq(ps.g, 0.55, "grey"); eq(ps.desat, false, "confirmed colour")
ps = RUK.PinStyle(150, 200, 100, false); eq(ps.g, 1, "normal")
local nPins, names = 0, RUK.ChestNames(RUK.DATA.chests)
for _, c in ipairs(RUK.DATA.chests) do
  eq(type(c.obj) == "number" and type(c.req) == "number" and type(c.map) == "number" and #c.pts > 0, true, "chest row " .. tostring(c.obj))
  for _, p in ipairs(c.pts) do eq(p[1] > 0 and p[1] < 1 and p[2] > 0 and p[2] < 1, true, "chest coords " .. c.obj) end
  nPins = nPins + #c.pts
end
eq(nPins, 138, "seeded pin count")
local allp = RUK.AllPins(RUK.DATA.chests, { ["179486:1442:0.500:0.500"] = { obj = 179486, map = 1442, x = 0.5, y = 0.5 } }, names)
eq(#allp, nPins + 1, "all pins incl learned"); eq(allp[#allp].learned, true, "learned flag"); eq(allp[#allp].req, 70, "learned req from seed")
local seen = {}
for _, p in ipairs(allp) do eq(seen[p.key], nil, "unique pin key " .. p.key); seen[p.key] = true end

-- P2 Phase 4: confirm on open
eq(RUK.Yards(0, 0, 0.1, 0, 1000, 1000), 100, "yards x")
eq(RUK.Yards(0, 0, 0, 0, nil, nil), nil, "yards no size")
local tp = { { key = "a", obj = 1, map = 9, x = 0.500, y = 0.500 }, { key = "b", obj = 2, map = 9, x = 0.505, y = 0.500 },
  { key = "c", obj = 1, map = 8, x = 0.5, y = 0.5 } }
eq((RUK.NearestPin(tp, {}, 9, 0.501, 0.5, 1000, 1000, 10)), "a", "nearest in range")
eq((RUK.NearestPin(tp, {}, 9, 0.6, 0.5, 1000, 1000, 10)), nil, "out of range")
eq((RUK.NearestPin(tp, { a = {} }, 9, 0.501, 0.5, 1000, 1000, 10)), "b", "skips confirmed")
eq((RUK.NearestPin(tp, {}, 9, 0.501, 0.5, 1000, 1000, 10, 2)), "b", "obj filter")
eq((RUK.NearestPin(tp, {}, 9, 0.5, 0.5, nil, nil, 10)), nil, "no zone size")
eq(RUK.ObjFromGUID("GameObject-0-1234-0-12-179486-0000ABCD"), 179486, "guid obj")
eq(RUK.ObjFromGUID("Creature-0-1234-0-12-3100-0000ABCD"), nil, "guid creature")
eq(RUK.ObjFromGUID(nil), nil, "guid nil")
eq(RUK.DATA.openSpells[1804], true, "pick lock opens chests")

-- P2 Phase 5: tooltip lockboxes + Lock window rows
eq(RUK.ParseLockReq("Requires Lockpicking (175)", "Lockpicking"), 175, "parse req")
eq(RUK.ParseLockReq("Schlossknacken benötigt (175)", "Schlossknacken"), 175, "parse req locale fallback")
eq(RUK.ParseLockReq("Locked", "Lockpicking"), nil, "parse no req")
eq(RUK.ParseLockReq(nil, "Lockpicking"), nil, "parse nil")
eq(RUK.BoxReq(5759, { [5759] = 200 }, RUK.DATA.lockboxes), 200, "tooltip wins")
eq(RUK.BoxReq(5759, {}, RUK.DATA.lockboxes), 225, "classic fallback")
local br = RUK.BoxRows({ [1] = 50, [2] = 10, [3] = 50 }, { [3] = 40 }, { [2] = 4 })
eq(br[1].id, 2, "boxes sorted"); eq(br[1].count, 4, "box count"); eq(br[2].id, 3, "tooltip req re-sorts"); eq(br[2].src, "tooltip", "src")
local rr = RUK.RouteRows(RUK.DATA.route, 160, { angorup = 999 }, 0)
eq(rr[4].current, true, "current bracket"); eq(rr[4].spots[1].busy, true, "busy shown"); eq(rr[1].current, false, "not current")
local cr = RUK.ChestRows({ { key = "x1", obj = 5, name = "A", req = 70, map = 9 }, { key = "x2", obj = 5, name = "A", req = 70, map = 9 },
  { key = "y1", obj = 6, name = "B", req = 1, map = 9 } }, { x2 = {} })
eq(cr[1].obj, 6, "chests sorted by req"); eq(cr[2].pins, 2, "pin tally"); eq(cr[2].confirmed, 1, "confirmed tally")
eq(#RUK.ChestRows(RUK.AllPins(RUK.DATA.chests, {}, {}), {}) <= 20, true, "chests fit the 20-row window")

print("all tests passed")
