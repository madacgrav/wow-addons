# Research Questions

## Context
Focus on the `TackleBox/` addon (Core.lua, Logic.lua, Actions.lua, Panel.lua, CastBar.lua, Map.lua, Data.lua, tests/run.lua, TackleBox.toc), plus the settings code in sibling addons `RogueUtilityKit/Settings.lua` and `WarlockUtilityKit/UI.lua`. The WoW Forever addon skill's API index and scaffolds are relevant reference material.

## Questions
1. How is TackleBox's saved state structured and loaded? Trace `TackleBoxDB` and `TackleBoxCharDB` from the TOC through `TB.MergeDefaults` in Core.lua: what keys exist in DEFAULTS, which are account-wide vs per-character, and every place in the addon that reads or writes `TB.db` / `TB.char`.
2. What user-facing options does TackleBox currently have, and how is each toggled? List every `/tb` slash subcommand in Core.lua, every boolean/value in the DB that changes behavior, and where each is consumed (panel, cast bar, map pins, detection, lure alert, etc.).
3. How do the other addons in this repo (`RogueUtilityKit/Settings.lua`, `WarlockUtilityKit/UI.lua`, and any others) build options/settings UIs? Document the APIs used (Blizzard `Settings` / `InterfaceOptions` / custom frames), how widgets bind to saved variables, and whether any addon in the repo or its bundled Libs implements per-character or named profiles.
4. How does TackleBox's lure data and lure-button flow work end to end? Trace `TB.DATA.lures` in Data.lua (fields, ordering, how entries are sourced), `TB.PickLure` in Logic.lua, and the lure button construction/visibility in Actions.lua — including how "lure already active" is detected (`GetWeaponEnchantInfo`) and what happens to the button when it is.
5. How does catch/miss ("got away") tracking work? Trace the `UNIT_SPELLCAST_CHANNEL_START` / `CHANNEL_STOP` / `LOOT_READY` handlers in Core.lua, `TB.IsMiss` in Logic.lua, `TB.session.misses`, and the panel display — including what timing data is available about each cast (start time, stop time, cast duration, `castSeconds`) and how a cast that ends early without loot is classified.
6. What does the WoW Forever addon skill's Forever API index and Data.lua/probe history say about fishing lures available in WoW Forever (item IDs, skill bonuses, required skill levels, any Forever-specific additions), and how was existing lure data in Data.lua verified (probe-results, `TB.Probe` output)?
7. How is TackleBox tested? Describe tests/run.lua's mock harness, which Logic.lua functions are covered, and how new pure-logic functions are typically added to tests.
