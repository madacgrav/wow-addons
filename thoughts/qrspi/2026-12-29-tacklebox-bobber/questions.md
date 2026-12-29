# Research Questions

## Context
Focus on the `TackleBox` addon: `Core.lua`, `Actions.lua`, `CastBar.lua`, `Logic.lua`, `Options.lua`, and `tests/run.lua`. Prior probe notes and research live in `thoughts/qrspi/GH-22-forever-fishing-addon/`, `thoughts/qrspi/2026-10-21-forever-fishing-addon-gaps/`, and the `*-tacklebox-*` folders beside them. The target client is WoW Forever (Interface 16001, Midnight-era API with "secret" values). For client behavior, separate what was confirmed in game, what is documented, and what is only claimed on the web.

## Questions
1. Trace a fishing cast from `UNIT_SPELLCAST_CHANNEL_START` to `UNIT_SPELLCAST_CHANNEL_STOP` and `LOOT_READY`. Which handlers run, in what order, what state does each set, and what differs between a catch, a miss, a timeout, a moved player and a cast that starts or ends in combat?
2. How does the client represent the fishing bobber to addons? Cover the `softinteract` unit token, `PLAYER_SOFT_INTERACT_CHANGED`, GUIDs, mouseover and tooltips, and nameplates. What do the existing probe traces show for the bobber specifically, as distinct from fishing pools?
3. Which client settings and APIs affect how interactable world objects are drawn or marked on screen (`SoftTarget*` icon, nameplate and range CVars, outline or highlight CVars, `C_NamePlate` anchoring for game objects)? For each, what are its values and defaults, does it exist on this client, and can addon code change it in and out of combat?
4. What does the client expose to addons while a fishing channel is running: events, unit or object state changes, sounds, animations, cursor or tooltip changes, channel timing? For each, when does it fire relative to the bobber's landing, its movement and the end of the channel, and what evidence supports that? Include how other fishing addons that support this client describe or use these.
5. How does `TB.ReelMode` change, back up and restore CVars, and what conditions gate it (cast key, binding API, combat, logout, crash)? Which other code in TackleBox or its sibling addons reads or writes CVars?
6. What visual-effect patterns exist across the repo's addons (animation groups, looping pulses, `TB.Flash`, tinted or additive textures, `OnUpdate` drawing)? Where is each defined, how is it started and stopped, and how does it behave in combat?
7. How does a TackleBox option travel from profile defaults through migration, the settings window and slash commands to the code that uses it? How do `/tb probe` and the trace record in-game facts, and which parts of this does `tests/run.lua` cover?
