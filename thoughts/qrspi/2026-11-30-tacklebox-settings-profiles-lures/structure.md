# Structure Outline

## Approach
Ship the two Ace-free behaviour changes first (recast window, lures + lure mode) so they stand even if Ace3 misbehaves on Forever. Then move `TackleBoxDB` onto AceDB with an in-place migration, then add the AceConfig settings window with profiles. Keep `TB.On`, `/tb`, and `TB.db.x` call sites. Pure logic goes in Logic.lua and is covered by `tests/run.lua`.

## Phase 1: Recast window for got-away
A fishing cast that stops is not a miss when a new fishing cast starts within `recastWindow` seconds (default 2; 0 = old behaviour). Interim toggle via slash.

**Files**: `TackleBox/Logic.lua`, `TackleBox/Core.lua`, `TackleBox/tests/run.lua`
**Key changes**:
- `TB.IsMiss(stopT, lastLootT, nextCastT, window) -> boolean`, modified. Returns false when `nextCastT` falls in `(stopT, stopT + window]`. Old 2-arg calls behave as before.
- `TB.lastCastT` is new. It is stamped in the fishing `CHANNEL_START` handler (`Core.lua:259`).
- The `CHANNEL_STOP` timer (`Core.lua:271`) delay becomes `math.max(1, TB.db.recastWindow)`. It passes `TB.lastCastT` and the window.
- `DEFAULTS.recastWindow = 2` is new.
- `/tb recast <seconds>` is new. It is clamped to 0-5.

**Verify**: `lua TackleBox/tests/run.lua` passes. It needs new `IsMiss` cases: recast inside the window, recast after the window, window 0, and a loot catch that still wins. In game:
- A quick recast into a pool leaves "got away" unchanged.
- A cast that expires still increments it.

---

## Phase 2: Forever lures + lure-button mode
Add Camper's Lure and the Wide-Brimmed Fishing Hat. Add the `lureMode` setting ("missing" by default, or "always").

**Files**: `TackleBox/Data.lua`, `TackleBox/Logic.lua`, `TackleBox/Actions.lua`, `TackleBox/Core.lua`, `TackleBox/tests/run.lua`, `thoughts/qrspi/GH-22-forever-fishing-addon/probe-results.md`
**Key changes**:
- New `TB.DATA.lures` rows:
  - `{ id = 259846, name = "Wide-Brimmed Fishing Hat", bonus = 25, req = 0, slot = 1 }` sits before Shiny Bauble.
  - `{ id = 291005, name = "Camper's Lure", bonus = 60, req = 50 }` sits between the 50 and 75 rows.
  - The optional `slot` field is new.
- The `TB.PickLure(lures, counts, lureActive, skill)` signature is unchanged. Callers supply `counts[259846]` from the equipped head slot and `lureActive = false` in "always" mode.
- New `TB.LureMacro(lure) -> string`:
  - Bag lure: `/use item:<id>\n/use 16`.
  - Slot lure: `/use <slot>\n/use 16`.
- Actions refresher (`Actions.lua:193-197`):
  - The hat count is `GetInventoryItemID("player",1) == id and 1 or 0`.
  - `lureActive = TB.db.lureMode ~= "always" and (GetWeaponEnchantInfo())`.
  - `Apply` uses `TB.LureMacro`.
- `DEFAULTS.lureMode = "missing"` is new.
- `/tb luremode` is new and toggles the mode.
- probe-results.md gets two web-sourced rows that cite the Wowhead pages, marked "verify in game".

**Verify**: tests pass. They need new `PickLure` cases: the hat wins the +25 tie, Camper's beats Nightcrawlers at skill 50, "always" passes through, and `LureMacro` covers both forms. The data-integrity loop must still hold with the `slot` field. In game:
- The button shows Camper's Lure and applies it.
- With the hat equipped and no other lure, the hat applies.
- In "always" mode the button stays visible while lured, and a click reapplies.

---

## Phase 3: AceDB backing + migration
Swap the flat SV for AceDB with a "Default" profile. Users keep all settings. Nothing changes visibly yet.

**Files**: `TackleBox/Libs/AceDB-3.0/`, `TackleBox/TackleBox.toc`, `TackleBox/Logic.lua`, `TackleBox/Core.lua`, `TackleBox/Actions.lua`, `TackleBox/Map.lua`, `TackleBox/Panel.lua`, `TackleBox/tests/run.lua`
**Key changes**:
- AceDB-3.0 is vendored. It goes in the TOC after CallbackHandler.
- New `TB.MigrateDB(sv) -> sv` (pure). It turns a flat v2 table into `{ profiles = { Default = {...} }, global = { pools, lastProbe, cvarBackup } }`. It returns nil or AceDB-shaped input unchanged.
- `DEFAULTS` becomes `{ profile = {...}, global = { pools = {}, cvarBackup = nil } }`.
- On ADDON_LOADED:
  - `TackleBoxDB = TB.MigrateDB(TackleBoxDB)`.
  - `TB.adb = LibStub("AceDB-3.0"):New("TackleBoxDB", DEFAULTS, true)`.
  - `TB.db = TB.adb.profile` and `TB.global = TB.adb.global`.
  - `TackleBoxCharDB` stays on `MergeDefaults`.
- Call sites move from `TB.db.{pools,lastProbe,cvarBackup}` to `TB.global.*`:
  - `Core.lua:243,304,351,409`
  - `Actions.lua:57-72`
  - `Map.lua:39`
  - `Panel.lua:383`
- New `TB.ApplyProfile()`. It reassigns `TB.db`, re-anchors the dock (`TB.PlaceDock()` split out of `Panel.lua:24-32`), and calls `TB.BindCast()` (deferred in combat), `TB.Pins.Refresh()` and `TB.Refresh()`. It is registered for `OnProfileChanged/Copied/Reset`.

**Verify**: tests pass. They need new `MigrateDB` cases: flat to profile/global, nil passthrough, AceDB-shaped passthrough, and a saved `false` toggle preserved. In game, with a copy of the current `TackleBoxDB.lua`:
- After login, panel position, toggles, keybind and learned pools are intact.
- `/reload` keeps them.
- The SV file now has a `profiles.Default` table.

---

## Phase 4: Settings window with profiles
`/tb config` and minimap right-click open the AceConfig dialog with every option and a profiles tab.

**Files**: `TackleBox/Libs/{AceGUI-3.0,AceConfig-3.0,AceDBOptions-3.0}/`, `TackleBox/TackleBox.toc`, new `TackleBox/Options.lua`, `TackleBox/Core.lua`, `TackleBox/Panel.lua`
**Key changes**:
- New `TB.OptionsTable() -> table`. Groups:
  - General: shown, locked, expanded, reset positions.
  - Alerts: flash, detect, lureAlert.
  - Map: pins.map, pins.minimap.
  - Lure button: lureMode select.
  - Got away: recastWindow range 0-5, step 0.5.
  - Keybind: `type="keybinding"`, hidden without `TB.HasBindAPI()`, disabled in combat, routed through `TB.NormalizeKey` and `TB.BindCast`.
  - Profiles: `AceDBOptions:GetOptionsTable(TB.adb)`.
- Setters write `TB.db.*` and then call `TB.Refresh()`, or `TB.Pins.Refresh()` for pins.
- An `inits` entry runs `AceConfig:RegisterOptionsTable("TackleBox", TB.OptionsTable)` and `pcall(AceConfigDialog.AddToBlizOptions, AceConfigDialog, "TackleBox", "TackleBox")`.
- New `TB.OpenConfig()` calls `AceConfigDialog:Open("TackleBox")`.
- `/tb config` is new. The minimap right-click at `Panel.lua:443` changes from printing skill to calling `TB.OpenConfig()`.
- Existing slash toggles stay as aliases writing the same keys.

**Verify**: tests pass, since Options.lua is not loaded in tests. In game:
- Every option takes effect without `/reload`, except "reset positions", which re-anchors immediately via `PlaceDock`.
- Create profile "Alt" on character B, change position and toggles, then switch back to "Default". Character A is unaffected.
- Copy, delete and reset work.
- The keybind widget refuses in combat.
- Check whether the dialog also appears under Esc > Options > AddOns, and note the result.

---

## Phase 5: Docs + release
**Files**: `TackleBox/TackleBox.toc` (`## Version: 1.5.0`), `TackleBox/CHANGELOG.md`, `TackleBox/README.md`
**Key changes**: changelog entries for options, profiles, the new lures, lure mode and the recast window. README covers `/tb config`, `/tb recast`, `/tb luremode`, the profile notes and the bundled Ace3 licence files. Fix the stale "got-away flash" line in CHANGELOG.md:70.
**Verify**: tests pass. The deploy (robocopy into `_forever_\Interface\AddOns`) loads cleanly with no Lua errors in BugSack.

## Testing Checkpoints
- **After P1**: `IsMiss` has a recast window. A quick recast does not count as got away. `/tb recast` works. Everything else is unchanged.
- **After P2**: the 8 lure rows include the hat (`slot = 1`) and Camper's Lure. `lureMode` defaults to "missing". `/tb luremode` toggles it. The button applies both new lures.
- **After P3**: `TackleBoxDB` is AceDB-shaped and migrated. `TB.db` is the profile and `TB.global` holds pools, lastProbe and cvarBackup. `TB.ApplyProfile` exists. There is no UI yet.
- **After P4**: `/tb config` dialog has all groups and profiles, and switching profiles re-applies live.
- **After P5**: version 1.5.0 and docs are updated, and the build is deployed for the in-game pass.
- Phases 1-2 do not depend on Ace3. If Phase 3 or 4 fails on Forever, they can ship alone as 1.4.x.
