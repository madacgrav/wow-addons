-- Addon-specific luacheck settings, appended by <skill>/scripts/lint.sh after stds.forever and the base config.
globals = globals or {}
for _, g in ipairs({ "RogueUtilityKitDB", "RogueUtilityKitCharDB", "SLASH_ROGUEUTILITYKIT1", "BINDING_HEADER_RUK" }) do
  globals[#globals + 1] = g
end
-- FrameXML tooltip lines read by the R8 probe; missing from the std.
read_globals = read_globals or {}
for _, g in ipairs({ "GameTooltipTextLeft1", "GameTooltipTextLeft2", "GameTooltipTextLeft3", "GameTooltipTextLeft4" }) do
  read_globals[#read_globals + 1] = g
end
