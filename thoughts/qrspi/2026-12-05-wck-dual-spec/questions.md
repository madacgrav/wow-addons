# Research Questions

## Context
Focus on the WarlockCombatKit addon (`WarlockCombatKit/`): its SavedVariables (`WarlockCombatKitDB`, `WarlockCombatKitCharDB`), `Core.lua` init/refresh/event code, `Settings.lua` config window, `Actions.lua`/`Rotation.lua` consumers, and `tests/run.lua`. Also the WoW Forever (Interface 16xxx) client API surface via the wow-forever-addon skill's API index.

## Questions
1. What data lives in `WarlockCombatKitDB` versus `WarlockCombatKitCharDB`, how are defaults merged at `ADDON_LOADED`, and where is each field read and written across the addon (including `WCK.char.rules`, `slots`, `alts`, and lazy initialization like the default-rules copy)?
2. How does `WCK.Refresh` and the rest of the refresh/apply pipeline propagate a settings change into the panel, rotation bar, and secure action buttons, and what restrictions apply when this happens during combat lockdown (e.g. `SetAttribute`, deferred updates)?
3. What talent / specialization / talent-group APIs and events exist in the WoW Forever client (e.g. `GetActiveTalentGroup`, `GetNumTalentGroups`, `ACTIVE_TALENT_GROUP_CHANGED`, `PLAYER_TALENT_UPDATE`), what do they return, and how does WCK currently use any of them?
4. How is the settings window in `Settings.lua` structured — tabs, pooled rows, checkbox `Add` helper, dropdown/menu helpers, and how does each tab re-sync its displayed values when the underlying data changes?
5. What slash commands, minimap button actions, and key bindings (`Bindings.xml`) exist, and how are they dispatched?
6. Do any other addons in this repo (RogueUtilityKit, WarlockUtilityKit, TackleBox, ProfessionPlanner, BusinessCard) keep multiple named or switchable configuration sets or profiles, and how is that structured and persisted?
7. How does `tests/run.lua` mock the WoW API and SavedVariables, and which WCK functions currently have test coverage?
