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
