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
