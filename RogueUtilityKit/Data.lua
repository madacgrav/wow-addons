local ADDON, RUK = ...
RUK.DATA = {}

-- probe-only: English name fragments for the R9 item-ID dump. Never used for detection.
RUK.DATA.probeNames = { "poison", "powder", "vial", "thieves", "thistle", "fadeleaf", "swiftthistle",
  "sharpening", "weightstone", "lockbox", "junkbox", "locked chest" }

-- set from probe-results.md at the Phase 1 checkpoint
RUK.CONST = {
  enchantAPI = "global",   -- probe R1: global GetWeaponEnchantInfo, readable in and out of combat
  graceSec = 5,            -- probe: first valid enchant read 3.2s after PLAYER_ENTERING_WORLD; ceil + 1
  pickForm = "macro",      -- "macro" = /cast Pick Lock + /use bag slot (R6 ok); "cast" = spell only, user clicks the box
  poisonsForm = "cast",    -- probe R12: /cast Poisons opens the window; "window" = OpenTradeSkill(poisonsSkillLine)
  poisonsSkillLine = 40,
  lockSkillLine = 633,
}

-- Classic item IDs, cross-checked against Roguetastiq's catalogue (not copied).
-- Confirmed in game by /ruk probe R9: 6947, 3775, 2862 (others: Classic ID, unconfirmed). Ranks low -> high.
RUK.DATA.poisons = {
  instant = { { 6947, "Instant I" }, { 6949, "Instant II" }, { 6950, "Instant III" }, { 8926, "Instant IV" }, { 8927, "Instant V" }, { 8928, "Instant VI" } },
  deadly = { { 2892, "Deadly I" }, { 2893, "Deadly II" }, { 8984, "Deadly III" }, { 8985, "Deadly IV" } },
  wound = { { 10918, "Wound I" }, { 10920, "Wound II" }, { 10921, "Wound III" }, { 10922, "Wound IV" } },
  crippling = { { 3775, "Crippling I" }, { 3776, "Crippling II" } },
  mindnumbing = { { 5237, "Mind-numbing I" }, { 6951, "Mind-numbing II" }, { 9186, "Mind-numbing III" } },
}
RUK.DATA.families = { "instant", "deadly", "wound", "crippling", "mindnumbing" }
RUK.DATA.stones = {
  sharpening = { { 2862, "Rough Sharpening" }, { 2863, "Coarse Sharpening" }, { 2871, "Heavy Sharpening" }, { 7964, "Solid Sharpening" }, { 12404, "Dense Sharpening" } },
  weight = { { 3239, "Rough Weight" }, { 3240, "Coarse Weight" }, { 3241, "Heavy Weight" }, { 7965, "Solid Weight" }, { 12643, "Dense Weight" } },
}
-- weapon enchant ID -> item, seen by /ruk probe (Instant I, Crippling I, Rough Sharpening Stone); learned IDs override
RUK.DATA.enchantSeed = { [323] = 6947, [22] = 3775, [40] = 2862 }

-- itemID -> display name; itemID -> true for stones
RUK.DATA.itemName, RUK.DATA.stoneItem = {}, {}
for _, ranks in pairs(RUK.DATA.poisons) do for _, r in ipairs(ranks) do RUK.DATA.itemName[r[1]] = r[2] end end
for _, ranks in pairs(RUK.DATA.stones) do
  for _, r in ipairs(ranks) do RUK.DATA.itemName[r[1]] = r[2]; RUK.DATA.stoneItem[r[1]] = true end
end

-- kit items. Probe R9 confirmed flash 5140, tools 5060, tea 7676; blinding 5530 and fadeleaf 3818 are Classic IDs, unconfirmed.
RUK.DATA.kit = { flash = 5140, blinding = 5530, fadeleaf = 3818, tools = 5060, tea = 7676 }
-- a kit line is only checked once its spell is known (any rank): Vanish needs Flash Powder,
-- Blind needs Blinding Powder, Pick Lock needs Thieves' Tools. Classic spell IDs.
RUK.DATA.kitSpells = { flash = { 1856, 1857 }, blinding = { 2094 }, tools = { 1804 } }
RUK.DATA.extraTracked = { 5140, 5530, 3818, 5060, 7676 }

-- third-party: GogoLoot lockbox table (MIT), cross-checked against ConquestCapped's Forever lockpicking guide.
-- These are Classic values (the Forever database shows placeholders): check each against an in-game tooltip.
RUK.DATA.lockboxes = {
  [4632] = 1, [4633] = 25, [4634] = 70, [4636] = 125, [4637] = 175, [4638] = 225, [5758] = 225, [5759] = 225, [5760] = 225,
  [16882] = 1, [16883] = 70, [16884] = 175, [16885] = 250,
  [6354] = 1, [6355] = 70, [13875] = 175, [13918] = 250, [12033] = 275,
  [6712] = 1, -- Practice Lock: seen in game (probe R6)
}
for id in pairs(RUK.DATA.lockboxes) do RUK.DATA.extraTracked[#RUK.DATA.extraTracked + 1] = id end

-- Locked world chests. Object IDs, names and required skill: Lockbox Sparkles Data.lua
-- (MIT, Copyright (c) 2026 Josh McCann), reconciled with the source review; Sparkles wins on conflict.
-- Coordinates: source review block (QuestieDB origin, cross-check use; accepted for this addon). Map percentages,
-- Classic uiMapIDs (Barrens 1413 probe-confirmed; Ashenvale 1440, Stonetalon 1442, Hillsbrad 1424, Badlands 1418,
-- Desolace 1443, Swamp of Sorrows 1435, Searing Gorge 1427, Tanaris 1446, Azshara 1447, Eastern Plaguelands 1423).
-- An object in two zones has one row per zone. Every pin starts "reported"; RogueUtilityKitDB.chests marks opened ones.
RUK.CONST.confirmYards = 10
-- probe (probe-results.md): Pick Lock 1804 fires UNIT_SPELLCAST_SUCCEEDED on a world chest; no soft-interact identity
RUK.DATA.openSpells = { [1804] = true }
RUK.CONST.confirmEvent = "cast" -- "cast" | "loot"
RUK.CONST.objFromGUID = false   -- soft-interact GUID carries no object ID on Forever (R8)
local function Pts(s) -- "x,y x,y" in map percent -> { {x, y}, ... } in 0-1
  local t = {}
  for x, y in s:gmatch("([%d.]+),([%d.]+)") do t[#t + 1] = { tonumber(x) / 100, tonumber(y) / 100 } end
  return t
end
local function C(obj, name, req, map, s) return { obj = obj, name = name, req = req, map = map, pts = Pts(s) } end
RUK.DATA.chests = {
  C(123330, "Buccaneer's Strongbox", 1, 1413, "65.08,45.42 65.06,45.50 65.03,45.36 65.06,45.37 65.03,45.51 65.08,45.45"),
  C(123331, "Buccaneer's Strongbox", 1, 1413, "65.05,45.52 65.08,45.45"),
  C(123333, "Buccaneer's Strongbox", 1, 1413, "65.07,45.39"),
  C(123462, "Buccaneer's Strongbox", 1, 1413, "64.95,45.44"), -- not in Sparkles: name and skill assumed
  C(179487, "Waterlogged Footlocker", 70, 1440, "7.14,14.18 13.63,30.95 11.18,13.38 15.61,18.96 15.08,17.11 13.39,27.08 "
    .. "12.05,15.73 14.77,20.18 14.44,23.07 14.15,16.22 13.45,14.97"),
  C(179489, "Waterlogged Footlocker", 70, 1440, "10.69,17.25"), -- Sparkles 70; source review said 110 (guide)
  C(179486, "Battered Footlocker", 70, 1442, "63.30,51.21 71.37,52.63 62.91,53.18 70.18,48.74 71.50,56.79 61.90,51.51 "
    .. "61.36,55.56 71.86,49.53 67.84,56.58 59.73,53.51 66.09,50.89"),
  C(179486, "Battered Footlocker", 70, 1424, "81.90,41.71 80.70,44.11 82.60,41.04 82.87,42.56 77.49,44.32 78.98,45.95 "
    .. "78.97,44.53 79.40,46.14 79.57,46.45 75.80,39.87"),
  C(179488, "Battered Footlocker", 110, 1442, "72.15,61.04 74.15,59.15 74.24,59.54 72.51,63.13 73.67,60.02"),
  C(179488, "Battered Footlocker", 110, 1424, "77.87,39.10 78.30,43.55 77.48,39.04 83.07,39.96 80.54,40.53 82.92,44.01 "
    .. "79.35,41.15 75.09,37.73"),
  C(179490, "Battered Footlocker", 150, 1418, "43.79,29.74 40.50,28.00 41.45,29.97 41.30,29.29 41.38,26.16 42.15,31.01"),
  C(179491, "Waterlogged Footlocker", 150, 1443, "31.65,22.52 36.56,22.11 37.18,21.96 37.47,21.30 37.63,22.90 34.05,20.70 35.44,20.78"),
  C(179492, "Dented Footlocker", 175, 1418, "40.72,28.07 41.07,27.40 40.81,28.67 42.31,28.41"),
  C(179493, "Mossy Footlocker", 175, 1443, "34.71,12.61 34.36,16.95 35.54,13.95"),
  C(179493, "Mossy Footlocker", 175, 1435, "66.26,58.37 69.68,61.17 71.70,48.23 65.39,51.74 71.81,61.59 74.20,58.51"),
  C(179494, "Dented Footlocker", 200, 1427, "35.91,45.23 42.28,29.48 39.07,24.43 38.43,50.83 40.40,38.18 40.61,52.84 "
    .. "38.00,45.86 40.73,31.17 44.58,54.15 42.30,54.08 42.36,44.09 36.90,39.89"),
  C(179496, "Dented Footlocker", 225, 1427, "45.75,28.33 46.85,43.84 46.89,25.69 42.91,31.17 43.93,30.88"),
  C(179496, "Dented Footlocker", 225, 1446, "71.28,48.37 70.86,47.39 74.82,45.51 74.64,47.31 74.20,46.96 75.63,45.10 "
    .. "72.87,45.86 74.81,47.07"),
  C(179497, "Mossy Footlocker", 225, 1447, "57.90,56.65 71.29,74.35 77.96,44.90 61.25,71.14 59.17,43.09 60.64,50.75 "
    .. "49.87,63.53 58.25,42.93 55.13,48.29 73.11,40.90 56.38,58.24 49.55,41.67 78.52,85.69 46.44,42.43 78.64,39.09 "
    .. "82.53,30.71 52.62,59.51 50.51,64.82 77.50,45.59 66.04,32.67 47.44,46.21"),
  C(179498, "Scarlet Footlocker", 250, 1423, "68.48,64.91 69.43,69.14 72.93,71.43 68.07,68.37 77.38,74.41 76.72,69.44 "
    .. "74.14,69.23 72.14,68.21 70.86,72.25 74.55,67.97"),
}

-- route by required skill: first spot is the default, the rest are alternatives (source review route table;
-- crowding is the pain, so every spot that fits a bracket is listed). Classic uiMapIDs; Barrens 1413 confirmed by probe.
RUK.CONST.busyMin = 30
RUK.DATA.route = {
  { req = 1,   spots = { { key = "ratchet", name = "Ratchet pirate ship", map = 1413, x = 0.6506, y = 0.4545 } } },
  { req = 70,  spots = { { key = "zoram", name = "Zoram Strand", map = 1440, x = 0.1345, y = 0.1497 },
                         { key = "windshear", name = "Windshear Crag", map = 1442, x = 0.6784, y = 0.5658 },
                         { key = "durnlow", name = "Durnholde lower", map = 1424, x = 0.7940, y = 0.4614 } } },
  { req = 110, spots = { { key = "wsmine", name = "Windshear Mine", map = 1442, x = 0.7367, y = 0.6002 },
                         { key = "durnup", name = "Durnholde upper", map = 1424, x = 0.8054, y = 0.4053 } } },
  { req = 150, spots = { { key = "angorup", name = "Angor Fortress upstairs", map = 1418, x = 0.4138, y = 0.2616 },
                         { key = "sartheris", name = "Sar'theris Strand", map = 1443, x = 0.3544, y = 0.2078 } } },
  { req = 175, spots = { { key = "angordown", name = "Angor Fortress downstairs", map = 1418, x = 0.4072, y = 0.2807 },
                         { key = "swamp", name = "Swamp of Sorrows", map = 1435, x = 0.6968, y = 0.6117 },
                         { key = "desolace", name = "Desolace coast", map = 1443, x = 0.3471, y = 0.1261 } } },
  { req = 200, spots = { { key = "slaglow", name = "Slag Pit lower", map = 1427, x = 0.4040, y = 0.3818 } } },
  { req = 225, spots = { { key = "slagup", name = "Slag Pit upper", map = 1427, x = 0.4575, y = 0.2833 },
                         { key = "azshara", name = "Azshara", map = 1447, x = 0.5790, y = 0.5665 },
                         { key = "riggers", name = "Lost Rigger Cove", map = 1446, x = 0.7287, y = 0.4586 } } },
  -- Shadowforge Lock grey point is disputed (265 vs 280): listed first, Tyr's Hand is the alternative
  { req = 250, spots = { { key = "shadowforge", name = "Shadowforge Lock (BRD)" },
                         { key = "tyrshand", name = "Tyr's Hand", map = 1423, x = 0.7214, y = 0.6821 } } },
}
