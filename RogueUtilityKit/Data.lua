local ADDON, RUK = ...
RUK.DATA = {}

-- probe-only: English name fragments for the R9 item-ID dump. Never used for detection.
RUK.DATA.probeNames = { "poison", "powder", "vial", "thieves", "thistle", "fadeleaf", "swiftthistle",
  "sharpening", "weightstone", "lockbox", "junkbox", "locked chest" }

-- set from probe-results.md at the Phase 1 checkpoint
RUK.CONST = {
  enchantAPI = "global",   -- "global" | "citem": whichever returned non-secret values in R1
  graceSec = 5,            -- seconds from PLAYER_ENTERING_WORLD to the first valid enchant read, rounded up
  pickForm = "macro",      -- "macro" = /cast Pick Lock + /use bag slot (R6 ok); "cast" = spell only, user clicks the box
  poisonsForm = "cast",    -- "cast" = /cast Poisons (R12 ok); "window" = OpenTradeSkill(poisonsSkillLine)
  poisonsSkillLine = 40,
  lockSkillLine = 633,
}
