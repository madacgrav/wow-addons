# Structure Outline — RUK phase 2 (`ruk-v0.2.0`)

## Approach
Run an in-game probe first. Then add five slices, each usable on its own in game:
1. The route suggestion on line2 under the ring, with a busy flag.
2. Reported chest pins on the map.
3. Confirming a pin when you open its chest.
4. The Lock window, with tooltip-checked lockboxes.
5. Settings, docs and release.

Each slice puts its decisions in `Logic.lua` (with tests) and its data in `Data.lua`, registers a refresher, and is deployed to `_forever_` for testing.

## Phase 1: Probe gate — `/ruk probe lock`
Records what the client reports when you hover, target and open a locked chest, and where seeded spots really are (R8, R11, plus the tooltip skill line). No feature code yet.

**Files**: `RogueUtilityKit/Probe.lua`, `thoughts/qrspi/2026-11-30-ruk-lock-window-pins/probe-results.md` (new)
**Key changes**:
- `/ruk probe lock` prints:
  - the soft-interact name, `UnitIsGameObject` and `UnitGUID` (object ID from the GUID);
  - GameTooltip lines 1–4;
  - `C_Map.GetBestMapForUnit("player")` and `C_Map.GetMapInfo(id).name`;
  - the HBD-free `C_Map.GetPlayerMapPosition` x and y.
- A 60 s trace armed by the probe logs:
  - `UNIT_SPELLCAST_SENT/SUCCEEDED` (player): the spell ID and the spell name;
  - `LOOT_OPENED` / `LOOT_READY`: time since the last cast;
  - `PLAYER_SOFT_INTERACT_CHANGED`.

  Everything is saved to `RUK.db.lastProbe`.
- The bag scan prints any tooltip line that contains "Lockpicking", with the raw text.

**Verify**: `lua tests/run.lua` still passes. In game, the user hovers, targets and opens a Ratchet ship chest and a footlocker, holds a lockbox, then pastes `/ruk probe lock` output. Results go into `probe-results.md` with these decisions recorded:
- `DATA.openSpells`;
- whether the object ID is available;
- the `ParseLockReq` pattern;
- whether the map IDs match.

---

## Phase 2: Route suggestion + busy flag on line2
line2 names the spot for your bracket. Alt-clicking it marks the spot busy and switches the text to the alternative. The busy mark expires after 30 minutes or when you leave the zone.

**Files**: `Data.lua`, `Logic.lua`, `UI.lua`, `Coats.lua` (UpdateLock), `Core.lua`, `tests/run.lua`
**Key changes**:
- `DATA.route = { {req=n, spots={ {key, name, map, x, y}, ... }}, ... }`, from the doc's route table.
- `CONST.busyMin = 30`.
- `RUK.RouteSpot(route, skill, busy, now) -> spot|nil, skipped|nil, allBusy:boolean` (pure).
- `RUK.BusyActive(busy, key, now) -> boolean`; `RUK.BusyPrune(busy, now, mapID, route) -> busy` (pure: removes expired entries and entries for other maps).
- `RUK.LockText(skill, nextReq, spot, skipped, allBusy) -> string`. The function is extended; old calls still return the same text.
- `RUK.busy = {}` is session-only. `RUK.ToggleBusy(key)`.
- `RUKLine2` is a plain Button over line2: Alt-click toggles busy for the current spot, and a plain click is a no-op until phase 5.
- `/ruk busy` toggles busy. On `ZONE_CHANGED_NEW_AREA`, run `BusyPrune` then `Refresh`.

**Verify**:
- Tests: bracket choice at 1/70/149/150/300; the skip to an alternative when busy; all busy; expiry; the prune on a map change; LockText with and without a spot.
- In game: line2 reads `Lockpicking N/M · <spot>`. Alt-click gives `(busy: try X)`.

---

## Phase 3: Reported chest pins on world map + minimap
Seeded chests appear as desaturated "reported" pins, tinted by difficulty. Clicking a pin sets a waypoint. Map and minimap pins can each be turned off.

**Files**: `Libs/` (LibStub, CallbackHandler-1.0, HereBeDragons-2.0, HereBeDragons-Pins-2.0, copied from TackleBox), `RogueUtilityKit.toc`, `Data.lua`, `Logic.lua`, `Map.lua` (new), `Core.lua`, `tests/run.lua`, `.luacheckrc`
**Key changes**:
- `DATA.chests[objID] = {name, req, map, pts={{x,y},...}}`, seeded from Lockbox Sparkles and the doc's coordinates, using uiMapIDs. There is an attribution header.
- `RUK.PinKey(objID, map, i) -> string`. `RUK.PinStyle(req, skill, greyOffset, confirmed) -> {icon, r, g, b, desat}` (pure).
- `RUK.Pins.Refresh()` does a full rebuild. Frames are pooled through `Acquire`/`Fill`. It adds world-map icons when `db.pins.map` is on, and minimap icons for the current map when `db.pins.minimap` is on.
- `RUK.Waypoint(map, x, y)`: the pin OnClick sets a waypoint. The tooltip shows the name, "Requires Lockpicking N", the state, and "Click: waypoint".
- `RUK.db` defaults gain `pins={map=true, minimap=true}`, `greyOffset=100`, `chests={}` and `learned={}`.
- `/ruk pins map|minimap`, `/ruk set grey <n>`. The Route row (and line2 in phase 5) gets its waypoint through the same `Waypoint` function.

**Verify**:
- Tests: PinKey stability; PinStyle red, normal and grey, confirmed and reported; every `DATA.chests` row has a req, a map and at least one point, with coordinates in 0–1.
- In game: pins on the Ratchet ship and at Zoram; the minimap shows only the current zone; clicking sets a waypoint; the toggles work.

---

## Phase 4: Confirm a pin on open
Opening a chest near a pin turns that pin gold, confirmed by you. If phase 1 showed the object ID is readable, opening a chest where no pin exists adds a learned, confirmed pin.

**Files**: `Data.lua`, `Logic.lua`, `Map.lua`, `Core.lua` (or a small handler block in `Map.lua`), `tests/run.lua`
**Key changes**:
- `DATA.openSpells = {[1804]=true, ...}` from the phase 1 results. `CONST.confirmYards = 10`.
- `RUK.Yards(x1, y1, x2, y2, w, h) -> number|nil` (pure; returns nil when the zone size is unknown).
- `RUK.NearestPin(pins, map, x, y, w, h, maxYd, objID?) -> key|nil` (pure; skips confirmed pins and filters by objID when one is given).
- `RUK.AllPins(chests, learned) -> list` (pure; merges the seeded and learned pins).
- Handler: on `UNIT_SPELLCAST_SUCCEEDED` (player) with a spell in `openSpells`:
  1. Read the HBD position.
  2. Find the nearest pin and set `db.chests[key] = {c=time()}`.
  3. If no pin is near and an objID is known, set `db.learned[key] = {obj, map, x, y}`.
  4. Refresh the pins.

  The fallback is `LOOT_OPENED` within 2 s of a cast, if phase 1 showed no SUCCEEDED event.
- A nil zone size is logged once per map to the probe trace. No crash.

**Verify**:
- Tests: Yards with a known zone size; NearestPin in range, out of range, skipping confirmed pins, filtering by objID, and with a nil size; AllPins merge.
- In game: open a Ratchet chest and its pin turns gold. After `/reload` it stays gold.

---

## Phase 5: Lock window + tooltip-checked lockboxes
`/ruk lock` or a plain click on line2 opens a skinned window with Route, Boxes and Chests tabs. Lockbox skill values read from bag tooltips replace the Classic ones.

**Files**: `Lock.lua` (new), `Logic.lua`, `Coats.lua` (IsLocked capture, PickBox input), `UI.lua` (line2 click), `Core.lua`, `.toc`, `tests/run.lua`
**Key changes**:
- `RUK.ParseLockReq(text) -> number|nil` (pure, pattern from phase 1). `IsLocked` also stores `db.lockReq[id]`. `RUK.BoxReq(id) = lockReq[id] or DATA.lockboxes[id]`, which PickBox uses.
- `RUK.ToggleLock()`. `RUKLock` is a BackdropTemplate frame with `RUK.Skin` and `MakeMovable(win, "lock", ..., true)`, and is listed in `UISpecialFrames`.
- Tabs use `PanelTabButtonTemplate`. The active tab is kept in `db.lockTab`. `win:Sync` runs on OnShow and from a refresher while the window is shown.
- Row pools, fixed and made once:
  - **Route rows**: bracket, spot, alternatives, busy dot. Click sets a waypoint; Alt-click toggles busy.
  - **Boxes rows**: icon, name, req, source "Classic" or "tooltip ✓", count in bags.
  - **Chests rows**: name, req, zone, pins, confirmed count.
- Pure row builders: `RUK.RouteRows(route, skill, busy, now)`, `RUK.BoxRows(lockboxes, lockReq, counts)` and `RUK.ChestRows(chests, learned, confirmed)`, each returning a list of plain tables.

**Verify**:
- Tests: ParseLockReq on the probe's real string and on garbage; BoxReq prefers the tooltip value; each row builder (counts, ordering, confirmed tallies).
- In game: each tab renders; Escape closes the window; the position persists; a lockbox in your bags shows "tooltip ✓".

---

## Phase 6: Settings, docs, release `ruk-v0.2.0`
**Files**: `Settings.lua`, `README.md`, `CHANGELOG.md`, `RogueUtilityKit.toc`, `docs/index.html` (if it lists features), `Libs/` licence notes
**Key changes**:
- A "Lockpicking" header in Settings with map pins, minimap pins, a grey-offset dropdown and an "Open Lock window" button, all wired through `Run(cmd)`.
- Version 0.2.0. README covers the features, the attribution (Lockbox Sparkles MIT, QuestieDB-origin coordinates, HereBeDragons) and the companion list. Then a CHANGELOG entry and the `ruk-v0.2.0` tag.

**Verify**: tests pass; luacheck is clean; Settings toggles take effect in game; the package installs on its own (no TackleBox needed).

## Testing Checkpoints
| After | True |
|---|---|
| P1 | `probe-results.md` names the open spell IDs, objID availability, the tooltip pattern and the map ID check |
| P2 | line2 shows the bracket's spot; the busy flag swaps it to the alternative and expires; route tests pass |
| P3 | Seeded pins draw on the map and minimap, tinted by skill; click sets a waypoint; toggles persist |
| P4 | Opening a chest confirms the nearest pin, and it survives `/reload`; NearestPin and Yards tests pass |
| P5 | The Lock window with three tabs works; tooltip lockbox values override the Classic ones |
| P6 | Settings, docs and changelog are done; tag `ruk-v0.2.0` is ready |

Phases 2 and 3 do not depend on each other. Phase 4 needs phases 1 and 3. Phase 5 needs phases 2–4 for its tab content, but the window itself could ship with partial tabs.
