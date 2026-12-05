local dir = ((arg and arg[0]) or ""):match("^(.*)[/\\]tests[/\\][^/\\]*$") or "."
local WCK = {}
assert(loadfile(dir .. "/Data.lua"))("WarlockCombatKit", WCK)
assert(loadfile(dir .. "/Logic.lua"))("WarlockCombatKit", WCK)

local function eq(got, want, label)
  if got ~= want then error(label .. ": expected " .. tostring(want) .. ", got " .. tostring(got), 2) end
end
local function near(got, want, label)
  if math.abs(got - want) > 1e-9 then error(label .. ": expected " .. want .. ", got " .. got, 2) end
end

-- Phase 1
local m = WCK.MergeDefaults(nil, { a = 1, t = { b = 2 } })
eq(m.a, 1, "fills scalar"); eq(m.t.b, 2, "fills nested")
m = WCK.MergeDefaults({ a = 5, t = "bad" }, { a = 1, t = { b = 2 } })
eq(m.a, 5, "keeps saved"); eq(m.t.b, 2, "replaces non-table")

-- Phase 2
local k, l = WCK.EnemyKey("G1", "Boar"); eq(k, "guid:G1", "guid wins"); eq(l, "Boar", "label kept")
eq((WCK.EnemyKey(nil, "Boar")), "name:Boar", "name next"); eq((WCK.EnemyKey(nil, nil)), "target", "all secret")
eq(WCK.PickUnit("Boar", { target = "Wolf", mouseover = "Boar" }), "mouseover", "mouseover match")
eq(WCK.PickUnit("Wolf", { target = "Wolf" }), "target", "target match")
eq(WCK.PickUnit("Boar", { target = "Boar", mouseover = "Boar" }), "target", "same name prefers target")
eq(WCK.PickUnit(nil, { target = "Wolf" }), "target", "secret name")
local map = WCK.NewCastMap()
WCK.CastSent(map, "c1", "Corruption", "guid:G1", "Boar", "G1", 100)
WCK.CastSent(map, "c2", "Fear", "name:Wolf", "Wolf", nil, 100.5)
eq(map.rows["guid:G1"], nil, "not landed yet")
WCK.CastSucceeded(map, "c2", 101); WCK.CastSucceeded(map, "c1", 101.5)
eq(map.rows["guid:G1"].casts.Corruption, 101.5, "c1 landed"); eq(map.rows["name:Wolf"].casts.Fear, 101, "c2 landed")
WCK.CastSent(map, "c3", "Immolate", "guid:G1", "Boar", "G1", 102); WCK.CastFailed(map, "c3"); WCK.CastSucceeded(map, "c3", 103)
eq(map.rows["guid:G1"].casts.Immolate, nil, "failed dropped")
WCK.CastFailed(map, "never-sent"); eq(next(map.pending), nil, "unknown failed is a no-op")
WCK.CastSent(map, "old", "Fear", "x", nil, nil, 0); WCK.CastSent(map, "new", "Fear", "x", nil, nil, 20)
eq(map.pending.old, nil, "stale pending pruned")
near(WCK.IconAlpha(0, 10), 1, "fresh"); near(WCK.IconAlpha(5, 10), 0.65, "half"); near(WCK.IconAlpha(30, 10), 0.3, "floor")
local v = WCK.RowsView(map, 110, WCK.DATA.tracked)
eq(#v, 2, "two rows"); eq(v[1].key, "guid:G1", "newest row first"); eq(v[1].icons[1].spell, "Corruption", "icon")
WCK.CastLanded(map, "guid:G9", "Imp", "G9", "Fear", 111); eq(WCK.ClearGUID(map, "G9"), 1, "cleared one"); eq(map.rows["guid:G9"], nil, "clear by guid")
eq(WCK.ClearGUID(map, "nope"), 0, "no match clears none")
WCK.ClearAll(map); eq(next(map.rows), nil, "clear all")
-- dungeon: secret names ride along wrapped, never compared
local sec = { "opaque" }
WCK.CastSent(map, "s1", "Corruption", "target", nil, nil, 200, sec); WCK.CastSucceeded(map, "s1", 201)
eq(map.rows.target.secret, sec, "secret name lands")
WCK.CastLanded(map, "target", nil, nil, "Fear", 202); eq(map.rows.target.secret, sec, "nil recast keeps secret name")
eq(WCK.RowsView(map, 203, WCK.DATA.tracked)[1].secret, sec, "view carries secret name")
WCK.ClearAll(map)
-- target slots
eq((WCK.EnemyKey(nil, nil, 3)), "slot:3", "slot when all secret")
eq(select(2, WCK.EnemyKey(nil, nil, 3)), nil, "slot leaves label to the panel")
eq((WCK.EnemyKey(nil, nil, nil)), "target", "no slot keeps old fallback")
eq((WCK.EnemyKey(nil, "Boar", 3)), "name:Boar", "name beats slot")
eq((WCK.EnemyKey("G1", nil, 3)), "guid:G1", "guid beats slot")
eq(WCK.FallbackLabel("slot:3"), "Enemy 3", "slot label"); eq(WCK.FallbackLabel("slot:pet"), "Pet target", "pet label")
eq(WCK.FallbackLabel("target"), "Target", "target label"); eq(WCK.FallbackLabel("guid:G1"), "?", "unknown label")
WCK.CastLanded(map, "slot:3", nil, nil, "Corruption", 300)
WCK.CastLanded(map, "slot:3", nil, nil, "Curse of Agony", 301)
WCK.CastLanded(map, "slot:4", nil, nil, "Corruption", 302)
eq(#WCK.RowsView(map, 303, WCK.DATA.tracked), 2, "one row per slot")
WCK.ClearAll(map)
-- clear a dead target's row by key
WCK.CastLanded(map, "slot:5", nil, nil, "Corruption", 400); WCK.CastLanded(map, "slot:6", nil, nil, "Corruption", 401)
eq(WCK.ClearRow(map, "slot:5"), 1, "clear row by key"); eq(map.rows["slot:5"], nil, "row gone")
eq(map.rows["slot:6"] ~= nil, true, "other row kept"); eq(WCK.ClearRow(map, "slot:5"), 0, "nothing left to clear")
WCK.ClearAll(map)

-- Phase 3
eq(WCK.RowHasCC({ icons = { { kind = "cc", age = 5, stale = 20 } } }), true, "fresh fear")
eq(WCK.RowHasCC({ icons = { { kind = "cc", age = 25, stale = 20 } } }), false, "stale fear")
eq(WCK.RowHasCC({ icons = { { kind = "dot", age = 1, stale = 20 } } }), false, "dot only")

-- Phase 4
local PR = { { key = "nightfall", spell = "Shadow Bolt" } }
eq(WCK.ProcsUp(PR, { ["Shadow Bolt"] = 0 }).nightfall, true, "instant = proc")
eq(WCK.ProcsUp(PR, { ["Shadow Bolt"] = 3000 }).nightfall, nil, "normal cast")
eq(WCK.ProcsUp(PR, {}).nightfall, nil, "unknown spell")
eq(#WCK.NewProcs({}, { nightfall = true }), 1, "rising edge"); eq(#WCK.NewProcs({ nightfall = true }, { nightfall = true }), 0, "no repeat")

-- Phase 5
local st = { known = { ["Corruption"] = true, ["Shadow Bolt"] = true }, ready = {}, usable = {}, lastOnTarget = {}, proc = false, marked = false }
local rules = { { spell = "Corruption", cond = "notRecent", n = 15 }, { spell = "Shadow Bolt", cond = "proc" }, { spell = "Shadow Bolt", cond = "ready" } }
eq(WCK.EvalRules(rules, st), "Corruption", "first rule")
st.lastOnTarget.Corruption = 3; eq(WCK.EvalRules(rules, st), "Shadow Bolt", "recent skips")
st.lastOnTarget.Corruption = 15; eq(WCK.EvalRules(rules, st), "Corruption", "boundary passes")
st.lastOnTarget.Corruption = 1; st.ready["Shadow Bolt"] = false; eq(WCK.EvalRules(rules, st), nil, "cooldown blocks")
st.ready["Shadow Bolt"] = nil; st.known["Shadow Bolt"] = nil; eq(WCK.EvalRules(rules, st), nil, "unknown skipped")
eq(WCK.EvalRules({ { spell = "Corruption", cond = "marked" } }, { known = { Corruption = true }, ready = {}, usable = {}, lastOnTarget = {}, marked = true }), "Corruption", "marked")
eq(WCK.EvalRules({ { spell = "Corruption", cond = "usable" } }, { known = { Corruption = true }, ready = {}, usable = { Corruption = false }, lastOnTarget = {} }), nil, "unusable")
eq(WCK.EvalRules({}, st), nil, "empty list")
eq(WCK.EvalRules({ { spell = "Corruption", cond = "bogus" } }, st), nil, "unknown cond")
local rl = { { spell = "A" }, { spell = "B" } }
eq(WCK.MoveRule(rl, 2, -1), true, "move up"); eq(rl[1].spell, "B", "swapped")
eq(WCK.MoveRule(rl, 1, -1), false, "top edge"); eq(WCK.MoveRule(rl, 2, 1), false, "bottom edge")
local c = WCK.CopyRules(rl); c[1].spell = "Z"; eq(rl[1].spell, "B", "copy is deep")

-- Phase 6
eq(WCK.CastMacro("Corruption"), "/cast [@mouseover,harm,nodead][] Corruption", "macro")
eq(WCK.CastMacro(nil), "", "no spell"); eq(WCK.CastMacro(""), "", "empty spell")
eq(WCK.CastMacro("Curse of Agony"), "/cast [@mouseover,harm,nodead][] Curse of Agony", "spaces kept")

-- GH-28 Phase 1
local tabs, set = WCK.BuildSpellTabs({
  { tab = "General", name = "Auto Attack", itemType = 1 },
  { tab = "Affliction", name = "Wrack", itemType = 1 },
  { tab = "Affliction", name = "Corruption", itemType = 1 },
  { tab = "Affliction", name = "Nightfall", itemType = 1, isPassive = true },
  { tab = "Affliction", name = "Haunt", itemType = 2 },      -- future spell
  { tab = "Demonology", name = "Summon Imp", itemType = 4 },  -- flyout: tab ends up empty
  { tab = "Destruction", name = "Corruption", itemType = 1 }, -- duplicate: first tab wins
})
eq(#tabs, 2, "empty tab dropped"); eq(tabs[1].name, "General", "book order")
eq(tabs[2].spells[1], "Corruption", "sorted"); eq(tabs[2].spells[2], "Wrack", "sorted 2"); eq(#tabs[2].spells, 2, "passive+future dropped")
eq(set.Wrack, true, "set"); eq(set.Nightfall, nil, "passive not in set")
local rs = WCK.RuleSpells({ { spell = "Corruption" }, { spell = "Shadow Bolt" }, { spell = "Corruption" }, { spell = "" }, {} })
eq(#rs, 2, "distinct"); eq(rs[1], "Corruption", "order"); eq(rs[2], "Shadow Bolt", "order 2")
eq(#WCK.RuleSpells(nil), 0, "nil rules")

-- GH-28 Phase 2
local tl = { "Shadow Bolt", "Fear", "Banish" }
local all = { ["Shadow Bolt"] = true, Fear = true, Banish = true }
local bs = WCK.BarSpells({ { spell = "Corruption" }, { spell = "Shadow Bolt" }, { spell = "Immolate" }, { spell = "Corruption" } }, tl, all)
eq(#bs, 5, "rules + tail"); eq(bs[1].spell, "Corruption", "rule order"); eq(bs[2].spell, "Immolate", "bolt pulled out of rules")
eq(bs[2].tail, false, "rule flag"); eq(bs[3].spell, "Shadow Bolt", "bolt first in tail"); eq(bs[3].tail, true, "tail flag")
eq(bs[4].spell, "Fear", "fear second"); eq(bs[5].spell, "Banish", "banish last")
bs = WCK.BarSpells({ { spell = "Fear" } }, tl, { Fear = true })
eq(#bs, 1, "fear moves to tail, unknown tail spells skipped"); eq(bs[1].tail, true, "fear in tail")
eq(#WCK.BarSpells({}, tl, {}), 0, "nothing known")
bs = WCK.BarSpells({ { spell = "Life Tap" }, { spell = "Corruption" } }, tl, {}, "Life Tap")
eq(#bs, 1, "core spell kept off the bar"); eq(bs[1].spell, "Corruption", "rest stays")

-- bar look: grey = own cooldown only; suggestion is the glow (Rotation.lua), not colour
local pl = { { key = "nightfall", spell = "Shadow Bolt" } }
local lk = WCK.ButtonLook("Corruption", nil, {}, pl); eq(lk.dim, false, "unknown cd in colour"); eq(lk.fel, false, "no proc")
eq(WCK.ButtonLook("Fear", false, {}, pl).dim, false, "ready in colour")
eq(WCK.ButtonLook("Fear", true, {}, pl).dim, true, "on cooldown grey")
lk = WCK.ButtonLook("Shadow Bolt", false, { nightfall = true }, pl); eq(lk.fel, true, "nightfall glows bolt"); eq(lk.dim, false, "proc in colour")
eq(WCK.ButtonLook("Fear", false, { nightfall = true }, pl).fel, false, "nightfall not on fear")

-- cooldown state
eq(WCK.CooldownState(nil), nil, "no table unknown")
eq(WCK.CooldownState({}), nil, "secret isActive unknown")
eq(WCK.CooldownState({ isActive = false }), false, "idle ready")
eq(WCK.CooldownState({ isActive = true, isOnGCD = true, startTime = 1, duration = 1.5 }), false, "gcd only ready")
local on, ends = WCK.CooldownState({ isActive = true, isOnGCD = false, startTime = 100, duration = 30 })
eq(on, true, "real cd"); eq(ends, 130, "ends at start+duration")
on, ends = WCK.CooldownState({ isActive = true, isOnGCD = false })
eq(on, true, "real cd, secret timing"); eq(ends, nil, "no end when timing secret")
on = WCK.CooldownState({ isActive = true }); eq(on, true, "isOnGCD missing = real cd")

-- alt clicks
local aa = WCK.AltAttrs("Corruption", nil)
eq(aa.macrotext, WCK.CastMacro("Corruption"), "main macro"); eq(aa.macrotext2, nil, "no right alt")
eq(WCK.AltAttrs("Corruption", {}).macrotext2, nil, "empty alt table")
eq(WCK.AltAttrs("Corruption", { right = "Fear" }).macrotext2, WCK.CastMacro("Fear"), "right alt")
eq(WCK.AltAttrs("Corruption", { right = "" }).macrotext2, nil, "empty right ignored")
eq(WCK.AltAttrs(nil, { right = "Fear" }).macrotext, "", "no main spell")
eq(WCK.AltAttrs("Fear", { right = "Fear" }).macrotext2, WCK.CastMacro("Fear"), "alt may equal main")
local both = WCK.AltAttrs("Corruption", { right = "Fear", shift = "Banish" })
eq(both.macrotext2, WCK.CastMacro("Fear"), "both: right"); eq(both["shift-macrotext1"], WCK.CastMacro("Banish"), "both: shift")
local so = WCK.AltAttrs("Corruption", { shift = "Banish" })
eq(so.macrotext2, nil, "shift only: no right"); eq(so["shift-macrotext1"], WCK.CastMacro("Banish"), "shift only")

-- settings rule row buttons
local rb = WCK.RowButtons(1, 3); eq(rb.up, false, "first: no up"); eq(rb.down, true, "first: down")
rb = WCK.RowButtons(2, 3); eq(rb.up, true, "mid: up"); eq(rb.down, true, "mid: down")
rb = WCK.RowButtons(3, 3); eq(rb.up, true, "last: up"); eq(rb.down, false, "last: no down")
rb = WCK.RowButtons(1, 1); eq(rb.up, false, "single: no up"); eq(rb.down, false, "single: no down")

-- dual spec: migration and set filling
local old = { rules = { { spell = "Corruption", cond = "ready" } }, slots = { "Fear" },
  alts = { Corruption = { right = "Fear" } }, activeSpec = 1 }
local mig = WCK.MigrateSpecs(old)
eq(mig.specs[1].rules[1].spell, "Corruption", "migrate: rules into set 1")
eq(mig.specs[1].slots[1], "Fear", "migrate: slots into set 1")
eq(mig.specs[1].alts.Corruption.right, "Fear", "migrate: alts into set 1")
eq(mig.rules, nil, "migrate: top-level rules cleared"); eq(mig.slots, nil, "migrate: slots cleared")
eq(mig.alts, nil, "migrate: alts cleared")
eq(mig.specs[2], nil, "migrate: no set 2 yet")
local again = WCK.MigrateSpecs(mig)
eq(again.specs[1].rules[1].spell, "Corruption", "migrate: second run no-op")
local fresh = WCK.MigrateSpecs(nil)
eq(type(fresh.specs), "table", "migrate: nil char")
eq(fresh.specs[1].rules, nil, "migrate: nil char leaves rules for FillSpec")
local defs = { { spell = "Shadow Bolt", cond = "ready" } }
local f = WCK.FillSpec(nil, defs)
eq(f.rules[1].spell, "Shadow Bolt", "fill: rules from defaults")
eq(next(f.slots), nil, "fill: empty slots"); eq(next(f.alts), nil, "fill: empty alts")
f.rules[1].spell = "Fear"; eq(defs[1].spell, "Shadow Bolt", "fill: defaults not aliased")
local keep = WCK.FillSpec({ rules = {} }, defs)
eq(#keep.rules, 0, "fill: saved empty rule list kept")

-- dual spec: copy, pick, seed
local src = { rules = { { spell = "Corruption", cond = "ready" } }, slots = { [2] = "Fear" },
  alts = { Corruption = { right = "Fear" } } }
local cp = WCK.CopySpec(src)
eq(cp.rules[1].spell, "Corruption", "copy: rules"); eq(cp.slots[2], "Fear", "copy: sparse slot")
eq(cp.alts.Corruption.right, "Fear", "copy: alts")
cp.rules[1].spell = "X"; cp.slots[2] = "Y"; cp.alts.Corruption.right = "Z"
eq(src.rules[1].spell, "Corruption", "copy: rules deep"); eq(src.slots[2], "Fear", "copy: slots deep")
eq(src.alts.Corruption.right, "Fear", "copy: alts deep")
eq(WCK.PickSpec(2), 2, "pick 2"); eq(WCK.PickSpec(1), 1, "pick 1")
eq(WCK.PickSpec(nil), 1, "pick nil"); eq(WCK.PickSpec(3), 1, "pick 3")
local specs = { [1] = { rules = { { spell = "Corruption", cond = "ready" } }, slots = {}, alts = {} } }
local s2 = WCK.SeedSpec(specs, 2, defs)
eq(s2.rules[1].spell, "Corruption", "seed: set 2 copies set 1"); eq(specs[2], s2, "seed: stored")
s2.rules[1].spell = "Fear"; eq(specs[1].rules[1].spell, "Corruption", "seed: no aliasing")
eq(WCK.SeedSpec(specs, 2, defs).rules[1].spell, "Fear", "seed: existing set kept")
local lone = {}; eq(WCK.SeedSpec(lone, 1, defs).rules[1].spell, "Shadow Bolt", "seed: empty specs fill defaults")

print("all tests passed")
