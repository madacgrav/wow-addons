# Design Discussion — RUK phase 2 (`ruk-v0.2.0`)

## Current State
- **RUK 0.1.0**
  - The ring has a fixed orbit of six buttons, Coat_mh, Coat_oh, Lockbox, Tea, Poisons and Flash, laid out at a fixed radius (`RogueUtilityKit/UI.lua:255-265`).
  - The core is a plain Button with no click handler (`UI.lua:202-211`).
  - Two text lines sit under the ring (`UI.lua:212-213`). line1 shows coats. line2 is `LockText`, `"Lockpicking L/M · next box needs N"` (`Logic.lua:145-150`, `Coats.lua:173-182`).
- **Lockpicking today**
  - Skill comes from skill line 633 via `RUK.ReadSkill` (`Coats.lua:131-150`).
  - Bag boxes come from `DATA.lockboxes`, which holds Classic, unverified values (`Data.lua:51-56`), filtered by the tooltip "Locked" line (`Coats.lua:153-171`).
  - `PickBox` picks the box to open and `PickMacro` builds the `/cast Pick Lock\n/use b s` macro (`Logic.lua:132-157`).
- **What's missing**
  - No map pins, world-object table, route, Lock window or embedded libraries exist in RUK.
  - RUK sees no world-object interaction. `UNIT_SPELLCAST_SUCCEEDED` only triggers a re-scan (`Coats.lua:185-188`).
  - Probe R8 (footlocker soft-interact) has never been run (`probe-results.md:65`).
- **Saved data**
  - `RUK.db` is account-wide and `RUK.char` is per character. Both are merged additively in ADDON_LOADED (`Core.lua:17-29`, `Logic.lua:4-11`).
  - `version=1` is stored but never read.
- **Precedent elsewhere in the repo**
  - TackleBox has pins: HereBeDragons, a full rebuild on refresh, and a waypoint helper (`TackleBox/Map.lua:8-50`, `TackleBox/Core.lua:233-237,266-270`).
  - BusinessCard has real `PanelTemplates` tabs (`BusinessCard/Panel.lua:115-124`).
  - WUK has a fixed-row-pool window (`WarlockUtilityKit/Board.lua:96-172`).

## Desired End State
Opening `/ruk lock`, or clicking line2 under the ring, shows a **Lock window** with three tabs:
- **Route**: one row per skill bracket. Each row shows the first spot plus its alternatives and a busy marker. Clicking sets a waypoint; Alt-click toggles busy.
- **Boxes**: each lockbox item with its required skill and source, either "Classic" or "tooltip ✓". Locked boxes in your bags are shown with their count.
- **Chests**: each locked world-object type with its required skill, zone, pin count, and how many you have confirmed.

**Pins.** Chest pins appear on the world map, and on the minimap for the current zone.
- Every seeded pin starts as **reported**.
- A pin becomes **confirmed by you** after a successful Pick Lock or Opening cast within about 10 yd of it. A soft-interact or tooltip match can also confirm it, if probe R8 shows that works.
- Pin icons show both state (reported or confirmed) and difficulty (too hard, normal, or grey).

**line2 under the ring** becomes something like `Lockpicking 212/250 · Slag Pit lower`. When the spot is flagged busy it reads `Lockpicking 212/250 · Slag Pit lower (busy: try Azshara)`. A busy flag clears after 30 minutes or when you leave that spot's zone.

**Lockbox values.** When a known lockbox in your bags shows "Requires Lockpicking (N)" in its tooltip, that N replaces the Classic value. The Boxes tab marks the row as checked.

**Verify** by:
- `lua tests/run.lua` passing, with new sections for route, busy, distance, pin state and tooltip parsing;
- `/ruk probe lock` output recorded in `probe-results.md` (R8, R10 is still out of scope, R11);
- in game: pins land on the Ratchet ship boxes, opening one turns its pin confirmed, and flagging Zoram busy moves line2 to an alternative.

## Patterns to Follow
- **Pure logic in `Logic.lua`**, tested by plain-Lua `tests/run.lua` (`Logic.lua:2`, `tests/run.lua:3-6`). Every new decision goes there:
  - route spot choice
  - busy expiry
  - nearest pin within N yards
  - pin colour
  - tooltip skill parse
- **Static data in `Data.lua`**, appended to existing tables the way `DATA.lockboxes` feeds `extraTracked` (`Data.lua:51-57`).
- **Events through `RUK.On`** and redraws through `RUK.refreshers`, coalesced by the 0.1 s pending flag (`Core.lua:8-15,31-39`). New refreshers: `UpdateRoute` (line2) and `RUK.Pins.Refresh`.
- **Secure attributes only out of combat.** Layout and visibility return early under `InCombatLockdown()` (`Coats.lua:98-101`, `UI.lua:257,280`). Pins and the Lock window are not secure, so they may update in combat. Waypoint clicks are fine.
- **Settings route through the slash handler.** `Run(cmd)` calls `SlashCmdList` (`Settings.lua:5`). Each new toggle gets a `/ruk` verb first and then a checkbox.
- **Windows**
  - Skin with `RUK.Skin(win, title, {close=true})`, move with `MakeMovable(win, "lock", x, y, true)`, and close on Escape via `UISpecialFrames` (`Settings.lua:33-38`, `UI.lua:136-150`).
  - Build lazily on first open and run `win:Sync` on OnShow (`Settings.lua:97-101`).
- **Tabs**: `PanelTabButtonTemplate` with `PanelTemplates_SetNumTabs` / `SetTab`, the active tab saved in `RUK.db.lockTab` (`BusinessCard/Panel.lua:42,115-124,156`).
- **Rows**: fixed pools made once and rebound by `Sync` with `SetShown` (`WarlockUtilityKit/Board.lua:108-164`). The tables are small: 8 brackets, about 19 lockbox items, about 15 object types.
- **Pins**: copy TackleBox's model.
  - Use `Acquire`/`Fill` frame pooling.
  - Rebuild fully on refresh: `RemoveAll*`, then re-add.
  - Add world-map pins with `AddWorldMapIconMap(..., HBD_PINS_WORLDMAP_SHOW_PARENT)`.
  - Add minimap pins only for the current map.
  - Refresh on HBD `PlayerZoneChanged` (`TackleBox/Map.lua:8-50`).
- **Player position** via `HBD:GetPlayerZonePosition()` with a secret/nil guard, and distance via `HBD:GetZoneSize` (`TackleBox/Core.lua:233-237,256`). **Waypoints** via `C_Map.CanSetUserWaypointOnMap`, then `SetUserWaypoint` and `C_SuperTrack` (`TackleBox/Core.lua:266-270`).
- **Secret-value guard** before comparing any string or number read from the game (`Coats.lua:133-137,157-159`).

Do **not** copy:
- TackleBox's AceDB/profile stack. RUK stays on plain `MergeDefaults`, and phase 2 has no named presets.
- TackleBox's hover-tooltip hook on every `GameTooltip:OnShow` (`TackleBox/Core.lua:175-180`). Unless R8 shows tooltip text is the only way to identify a footlocker, it runs on every tooltip in the game for little gain.
- The never-read `version` key. Phase 2 keys are additive, so no migration is needed. Leave `version` alone rather than bump it to a number nobody reads.

## Design Decisions
1. **Probe gate first.** Plan phase 1 extends `Probe.lua` with `/ruk probe lock`. It records:
   - **Soft-interact name and GUID** while targeting a footlocker (R8). The GUID yields the object ID.
   - **The visible tooltip lines** on hover.
   - **`UNIT_SPELLCAST_SUCCEEDED` spell IDs** for Pick Lock and Opening on a world chest.
   - **`C_Map.GetBestMapForUnit`, `C_Map.GetMapInfo().name` and the HBD position** at two seeded spots (R11).
   - **Whether a bag box tooltip shows "Requires Lockpicking (N)"**.

   The user runs it in game and the results go into `probe-results.md` before any feature phase. It decides two things: the confirm signals beyond the cast fallback, and the tooltip-parse pattern.
2. **Confirm detection.** The baseline is a successful player cast of a spell in `DATA.openSpells` (Pick Lock 1804, plus the IDs the probe finds), out of or in combat. The nearest unconfirmed pin on the current map within `CONST.confirmYards = 10` becomes confirmed.
   - If R8 shows soft-interact exposes an object GUID, the object ID narrows the match to that chest type. A cast with no pin in range then **adds** a learned, confirmed pin.
   - Without that ID, a cast near nothing does nothing.
3. **Seed data.**
   - Object IDs, names and required skill come from Lockbox Sparkles' `Data.lua` (MIT). The plan phase fetches the table and reconciles it with the doc's object table.
   - Coordinates come from the doc's coordinate block, converted to `uiMapID` and 0–1 floats when `Data.lua` is written.
   - Every seed row is `reported`. Attribution goes in `Data.lua`, the README and a `LICENSES` note. QuestieDB is credited as the cross-check source of the coordinates, a risk accepted for a friends addon.
   - Map IDs are the Classic uiMapIDs: Barrens 1413, Ashenvale 1440, Stonetalon 1442, Hillsbrad 1424, Badlands 1418, Desolace 1443, Swamp of Sorrows 1435, Searing Gorge 1427, Tanaris 1446, Azshara 1447, Eastern Plaguelands 1423. They are checked by R11.
4. **Data shapes** (`Data.lua`):
   - `DATA.chests[objID] = {name, req, map, pts={{x,y},...}}`.
   - `DATA.route = { {req=1, spots={ {key, name, map, x, y}, ... }}, ... }`, ordered by bracket. The first spot is the default and the rest are alternatives, from the doc's route table.
   - `DATA.openSpells = {[1804]=true, ...}`.
   - Pin identity is `objID:map:index`. Learned pins use `objID:map:x:y`, rounded to 3 places.
5. **Saved state** (account-wide, so alts and later phase 3 Comm share it). New `RUK.db` keys:
   - `chests[pinKey] = {c=time}`: confirmed by you. An absent key means reported.
   - `learned[pinKey] = {obj, map, x, y}`.
   - `lockReq[itemID] = N`: the tooltip value.
   - `pins = {map=true, minimap=true}`.
   - `greyOffset = 100`, editable. Verification says the real offset is unsettled.
   - `lockTab = "route"`.

   Busy flags live in memory only, as `RUK.busy[spotKey] = expiry`, which a 30 min timeout makes disposable.
6. **Route choice.** `Logic.RouteSpot(route, skill, busy, now)` finds the highest bracket with `req <= skill`. It returns the first spot that isn't busy and the busy spot it skipped, if any.
   - line2 = `LockText` plus `· <spot>`, or `· <busy> (busy: try <alt>)`.
   - If every spot in the bracket is busy, it shows `(all busy)`.
   - Below skill 1, or with no skill read, line2 stays as today.
7. **Busy flag.**
   - Set it by Alt-clicking a Route row, or by Alt-clicking the line2 hit area (a plain Button over line2; a plain click opens the Lock window). Alt-clicking again clears it.
   - It also clears on expiry, 30 min (`CONST.busyMin`), or on `ZONE_CHANGED_NEW_AREA` when the player's map differs from the spot's map.
   - `/ruk busy` toggles the current suggestion.
8. **Pin look.** `Logic.PinStyle(req, skill, greyOffset, confirmed)` returns `{icon, r, g, b, a}`:
   - Confirmed pins use a gold lockbox icon; reported pins use a desaturated one.
   - The tint is red when `req > skill` and grey when `skill >= req + greyOffset`.
   - The tooltip shows the name, "Requires Lockpicking N", the state, and "Click: waypoint".

   Pins *do* get a click handler that sets a waypoint. TackleBox's pins have none.
9. **Tooltip-checked lockboxes.**
   - `IsLocked` already walks the tooltip lines (`Coats.lua:153-161`). It also captures `Logic.ParseLockReq(text)` (pattern confirmed by the probe, with a localised `LOCKPICKING`-based fallback) into `RUK.db.lockReq[id]`.
   - `PickBox` uses `lockReq[id] or DATA.lockboxes[id]`.
   - Only known IDs are scanned. There is no all-bag tooltip sweep.
10. **Libraries.**
    - Copy `LibStub`, `CallbackHandler-1.0`, `HereBeDragons-2.0` and `HereBeDragons-Pins-2.0` from `TackleBox/Libs/` into `RogueUtilityKit/Libs/`. These are the same versions, and LibStub picks the newest at runtime.
    - List them first in the toc, as `TackleBox.toc:9-16` does. No Ace libraries.
11. **Files.**
    - New: `Map.lua` (pins), `Lock.lua` (window, tabs, rows, busy, waypoint, confirm handler) and `Libs/`.
    - `Coats.lua` gets the tooltip capture. `UI.lua` gets the line2 hit button and route text. `Core.lua` gets the `/ruk lock | pins | busy | set grey` verbs and new defaults. `Settings.lua` gets a "Lockpicking" header with the map pin, minimap pin and grey offset controls. `Probe.lua` gets `lock`.
12. **Release.**
    - Bump the toc to 0.2.0 and add a CHANGELOG entry.
    - Update the README features, companion list and attribution.
    - Update the docs site entry if it lists features, then tag `ruk-v0.2.0`.
    - Deploy to `_forever_` after each phase for in-game testing.

## What We're NOT Doing
- Friend sync of any kind: friend confirmation, the shared busy signal, and the hello, pin and opened messages (phase 3).
- Named poison loadouts, and ring views (Kit/Poison/Lock) with core-click cycling. Both are deferred until someone asks.
- The Board, shopping list, Fadeleaf conversion, box request queue, trade-slot pick and chest-callout parsing (phase 4).
- Automatic busy detection from nearby players.
- Respawn timers, or learning respawns from sightings.
- Scanning unknown bag items for locked tooltips, and recognising fished-up chests that aren't in `DATA.lockboxes`.
- Pickpocket marks, the quest checklist, and Rogue Combat Kit.
- A doors/keys table beyond the locked world chests. The source's "Doors" tab becomes **Chests**. Shadowforge Lock appears only as a route note.

## Open Risks
- **R8 may show nothing.** If soft-interact and tooltip give no object identity on footlockers, confirmation is position-only. A cast near two overlapping pins confirms the nearest, which may be the wrong chest type. That is acceptable at a 10 yd radius.
- **Pick Lock vs Opening.** A world chest may be opened by a spell other than 1804, or report no `UNIT_SPELLCAST_SUCCEEDED` (for example, if it's a loot-only interaction). The probe must capture it. The fallback is `LOOT_OPENED` within 2 s of a cast.
- **Coordinate drift.** Forever may have moved boxes, or its map IDs may differ from Classic uiMapIDs. R11 checks two spots, and a wrong zone means re-keying that table.
- **HereBeDragons on Forever.** It works for TackleBox's zones. Untested zones like Azshara or Eastern Plaguelands may lack zone sizes, so distance returns nil and confirmation can't happen there. Guard against that and log it.
- **Lockbox Sparkles' table** may not line up with the doc's object IDs or skill values. Where they conflict, Sparkles wins and the conflict is noted in `Data.lua`.
- **Tooltip text** for "Requires Lockpicking (N)" may differ on Forever or in other languages. If parsing fails, the Classic value stays and the row isn't marked checked.
- **The grey offset is unsettled** (+65 to +100). It's a setting, and pin tint is only a hint.
