# Design Discussion

## Current State
- **Settings** are only `/tb` slash toggles (`Core.lua:458-486`): show/hide, lock, reset, flash, lure (alert), detect, pins map|minimap, bind/unbind. No settings window, no Settings-API registration (research Q2).
- **Saved state**: flat account SV `TackleBoxDB` filled by `TB.MergeDefaults` on `ADDON_LOADED` (`Core.lua:19-28`, `Logic.lua:3-10`); per-char `TackleBoxCharDB` holds `catches`, `weapons`. Keys outside DEFAULTS: `castKey`, `cvarBackup`, `lastProbe`, `frames.dock` (research Q1). `version = 2`, no migration code (`Core.lua:17`).
- **Profiles**: none anywhere in repo. No Ace3 in repo. TackleBox already commits LibStub + CallbackHandler-1.0 + HereBeDragons under `TackleBox/Libs/` (`TackleBox.toc:9-12`); release zip is the folder as-is (`.github/workflows/package-tb.yml`, no `.pkgmeta`).
- **Lures**: 6 Classic lures in `TB.DATA.lures` (`Data.lua:30-38`). `TB.PickLure` returns nil when any MH temp enchant is active (`Logic.lua:198`); button built only when pole equipped, applied via macro `/use item:<id>` + `/use 16` (`Actions.lua:105-107,185-197`). Button therefore hides while lured.
- **Got-away**: every fishing `CHANNEL_STOP` without loot in `[stopT-0.5, stopT+1]` is a miss (`Core.lua:266-277`, `Logic.lua:146-149`). Recasts are counted; `TB.lastChannel.t` (start) is recorded but unused (`Core.lua:129`).

## Desired End State
1. `/tb config` (and minimap right-click) opens an AceConfig dialog exposing every option. Also registered in Blizzard options via `AddToBlizOptions` when that works on Forever.
2. AceDB profiles: named profiles, per-character active profile (default "Default"), new/copy/delete/reset via AceDBOptions. Existing users' settings migrate into the "Default" profile with no loss.
3. Lure table includes the WoW Forever lures with verified IDs: **Camper's Lure** (291005) and **Wide-Brimmed Fishing Hat** (259846).
4. Lure button mode setting: "only when no lure" (current behavior, default) or "always" (stays clickable while lured; click reapplies/overwrites).
5. Got-away ignores quick recasts: a stopped cast is not a miss if a new fishing cast starts within N seconds (default 2, adjustable 0-5 in settings).
6. `lua TackleBox/tests/run.lua` passes with new cases for migration, recast window, lure pick modes, and new lure data.

**Verify in game** (Forever client): migrate an existing SV and confirm toggles/position/keybind survive; switch profiles on two characters; toggle each option and see effect without `/reload` (except where noted); apply Camper's Lure and the hat via the button; recast quickly into a pool and confirm "got away" does not increment; let a cast expire and confirm it does.

## Patterns to Follow
- **Keep the existing dispatcher and slash handler**: `TB.On` (`Core.lua:8-15`), `/tb` (`Core.lua:458`). Do not adopt AceAddon/AceEvent/AceConsole. Ace3 is used only for DB + options UI.
- **Pure logic in Logic.lua, all inputs as args, tested in run.lua** with labelled `eq` boundary pairs (`Logic.lua:146`, `:303`; `run.lua:185-192`). New: `TB.MigrateDB`, extended `TB.IsMiss`, extended `TB.PickLure`.
- **Debounced `TB.Refresh()` re-runs refreshers** (`Core.lua:45-53`); settings setters call it rather than poking frames.
- **Combat lockdown**: secure/binding changes deferred (`Actions.lua:96`, `Core.lua:61`); keybind setter refuses in combat like `/tb bind` (`Core.lua:474-482`).
- **Secret-value guards** (`TB.Secret`) on any new API read (`Core.lua:129,177,262`).
- **Vendored libs committed under `TackleBox/Libs/`, loaded from the TOC** (`TackleBox.toc:9-12`) — same as HereBeDragons. Do not follow the skill's `.pkgmeta` externals approach; this repo's release workflow zips the folder and has no packager.
- **Data traceability**: `Data.lua:2` requires each ID to trace to `probe-results.md`; new lure rows get a probe-results entry citing the web source and marked "web-sourced, verify in game".
- **Do NOT follow**: RUK/WUK route settings through the slash handler (`RogueUtilityKit/Settings.lua:5`). AceConfig get/set write the profile directly; slash commands stay as thin aliases that write the same keys.

## Design Decisions
1. **Ace3 for options + profiles** (user choice C): vendor AceDB-3.0, AceDBOptions-3.0, AceGUI-3.0, AceConfig-3.0 (Registry, Cmd, Dialog) into `TackleBox/Libs/`, listed in the TOC after CallbackHandler. CallbackHandler/LibStub reused.
2. **Minimal-diff DB wiring**: `TB.adb = AceDB:New("TackleBoxDB", DEFAULTS, true)`; `TB.db = TB.adb.profile`; `TB.global = TB.adb.global`. Existing `TB.db.x` call sites keep working. On `OnProfileChanged/Copied/Reset`, reassign `TB.db` and re-apply (Refresh, BindCast, Pins.Refresh, dock re-anchor).
3. **Data split** (user confirmed):
   - `profile`: shown, locked, expanded, tab, frames (dock), minimapAngle, flash, detect, lureAlert, pins, castKey, lureMode, recastWindow.
   - `global`: pools, lastProbe, cvarBackup (safety restore must not depend on profile).
   - `TackleBoxCharDB` unchanged (catches, weapons) — stays its own per-char SV, no move into AceDB `char`.
4. **Migration in place**: before `AceDB:New`, `TB.MigrateDB(TackleBoxDB)` converts a flat v2 table (has `version`, no `profiles`) into `{ profiles = { Default = <profile keys> }, global = { pools, lastProbe, cvarBackup } }`. Pure, tested. Nil/new SV passes through untouched.
5. **Options UI**: one AceConfig table, groups: General (show, lock, expanded, reset positions), Alerts (flash, detect, lure alert), Map (map pins, minimap pins), Lure button (mode select), Got away (recast window range 0-5, step 0.5), Keybind (`type="keybinding"`, combat-guarded, hidden when `not TB.HasBindAPI()`), Profiles (AceDBOptions). Opened by `/tb config` and minimap right-click (replaces the skill print — skill is already on the panel). `AddToBlizOptions` wrapped in `pcall`.
6. **New lures** (user choice B, web-sourced):
   - Camper's Lure 291005, +60, req 50, 5 min, conjured/unique, from Fishing Hut ([wowhead](https://www.wowhead.com/forever/item=291005/campers-lure)). Normal bag lure, same macro.
   - Wide-Brimmed Fishing Hat 259846, +25, 10 min, head slot ([wowhead spell 1265220 Fishing Hat Lure](https://www.wowhead.com/forever/spell=1265220/fishing-hat-lure)). Counted only when equipped (`GetInventoryItemID("player", 1)`); macro `/use 1` + `/use 16`. Listed before Shiny Bauble so it wins the +25 tie (free, no consumable).
   - `"Secret" Bait` (+25, 10 min per guides): **no item ID found** — not added.
   - Lure rows gain optional `slot` field (hat = 1); `PickLure`/Actions use it for count and macro.
7. **Lure mode**: `profile.lureMode = "missing" | "always"`, default `"missing"`. In `"always"`, Actions passes `lureActive = false` to `PickLure`; button remains a usable macro that reapplies. Owned-nothing still hides.
8. **Recast window**: CHANNEL_STOP timer delay becomes `max(1, recastWindow)`; CHANNEL_START of a fishing spell stamps `TB.lastCastT`. `TB.IsMiss(stopT, lastLootT, nextCastT, window)` returns false when `nextCastT` is within `(stopT, stopT + window]`. `window = 0` restores today's behavior.
9. **Version**: TOC `## Version` 1.5.0; CHANGELOG + README updated (options, profiles, new lures, `/tb config`).

## What We're NOT Doing
- No AceAddon/AceEvent/AceConsole/AceComm, LibDataBroker or LibDBIcon; minimap button stays hand-rolled.
- No `.pkgmeta`/BigWigs packager change.
- No moving catches/weapons into profiles or AceDB.
- No new tunables beyond lureMode and recastWindow (panel sizes, timers, alert colors stay hardcoded).
- No lure-ID detection of the active enchant, no lure timer display, no auto-apply.
- No "Secret" Bait until an ID is verified.
- No persisting the got-away count across sessions.
- No got-away flash (CHANGELOG.md:70 mismatch left as-is unless trivially fixed in docs).

## Open Risks
- **Ace3 on Forever untested**: AceGUI widgets, `AddToBlizOptions` against Forever's Settings panel (research Open Areas). Mitigation: `AceConfigDialog:Open` standalone is primary; Blizz registration pcall'd.
- **AceDB strips defaults on logout**; Forever beta loader sometimes leaves SVs nil (`Core.lua:25`) — AceDB tolerates nil but migration must too.
- **Hat mechanics**: whether `/use 1` then `/use 16` applies the hat lure on Forever, and any hat cooldown, are unverified. If it fails, drop hat to a follow-up.
- **Camper's Lure req**: guides say Fishing 50; Wowhead text didn't state it. Verify `RequiredSkillRank` in game (`/dump C_Item.GetItemInfo(291005)`).
- **Recast events**: no probe shows what a mid-channel recast fires; design relies only on CHANNEL_STOP followed by CHANNEL_START, which any recast must produce.
- **Keybinding widget** writes a key string; must pass through `TB.NormalizeKey` and `TB.BindCast` exactly like `/tb bind`.
- Profile switch while in combat: binding/secure re-apply must defer to `PLAYER_REGEN_ENABLED`.
