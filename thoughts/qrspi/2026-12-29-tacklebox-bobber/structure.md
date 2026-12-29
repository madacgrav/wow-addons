# Structure Outline

## Approach
Prove in game that TackleBox can see the bobber and pulse a texture on it. Then build one owner for temporary game settings and ship the splash boost on it, add the ring on top, then the hint. Pure rules live in `Logic.lua` with tests; docs and release 1.6.0 come last.

**Branch rule:** work on a branch until Phase 5. A push to `main` without a version bump replaces the published 1.5.0 zip (`.github/workflows/package-tb.yml`, "Publish release").

## Phase 1: Bobber probe (go / no-go)
`/tb bobber test` turns on the four targeting CVars and records what the client shows for the bobber, with a temporary pulsing texture on its plate. No change for normal play.

**Files**: `TackleBox/Core.lua`, `probe-results.md` (new, this folder)
**Key changes**:
- `TB.BobberTest()`: new, temporary (removed in Phase 3). Uses the existing `cvarBackup` and `TB.RestoreCVars()`; run again to stop.
- Trace gains `BOBBER` (GUID or SECRET, name, plate yes/no) and `PLATE+` / `PLATE-` entries.
- `/tb probe` also prints the four targeting and three sound CVars.

**Verify**: tests pass. In game, answer these and record them in `probe-results.md`:
1. Is the bobber `softinteract`? What are its entry ID and name, and is either secret?
2. Is there a plate near, far, off to the side, and with nameplates turned off?
3. Does the texture pulse without errors, and do clicks still reach the bobber?
4. How far above the bobber does it sit?
5. Run `/eventtrace` through two or three bites: does anything fire at the splash?

**Decide**: go on; use a still ring; use the game's own icon (design decision 13); or, if 5 finds a signal, return to `3-design`, because a bite color becomes possible.

---

## Phase 2: Settings lease and louder splash
Splash boost works end to end: option, slash command, quieter music while fishing, full restore. One-key cast moves onto the same lease, which fixes the settings left changed after `/tb unbind` mid-cast. Useful even if Phase 1 says no.

**Files**: `TackleBox/CVars.lua` (new, before `Actions.lua` in the `.toc`), `TackleBox/TackleBox.toc`, `Data.lua`, `Logic.lua`, `tests/run.lua`, `Actions.lua`, `Core.lua`, `Options.lua`
**Key changes**:
- `TB.DATA.cvars = { target = { [name] = value }, sound = { [name] = value } }`: new. `target` holds only today's two CVars in this phase.
- `TB.SameCVar(a, b): boolean`: new, pure. Compares as numbers, so `"1.0"` equals `"1"`.
- `TB.LeasePlan(backup, want, current): newBackup, toSet`: new, pure. Backs up once; if you changed a value since, your value becomes the new backup.
- `TB.ReleasePlan(backup, want, current): newBackup, toRestore`: new, pure. Restores only CVars that still hold our value.
- `TB.Lease(group)` / `TB.Release(group, delay?)`: new. In combat, `Lease` does nothing and `Release` waits for `PLAYER_REGEN_ENABLED`. `TB.Lease` cancels a pending delayed release.
- `TB.RestoreCVars()`: now releases both groups at once; still called at logout and login. Backup shape is unchanged.
- `TB.ReelMode(on)`: modified. Keeps only the key binding and `TB.reeling`.
- `profile.splashBoost = true`; Alerts toggle "Louder splash"; `/tb splash`. Turning it off, or switching profile, releases `sound` at once.
- Channel start leases `sound` unless all sound or sound effects are off; channel stop calls `Release("sound", 10)`.

**Verify**: `lua TackleBox/tests/run.lua` passes with new cases: first lease, second lease keeps the original, user change wins, missing CVar skipped, `"1.0"` vs `"1"`, one group released while the other stays. In game:
- the splash is loud, music returns 10 s after the last cast and doesn't flicker between casts;
- a volume slider moved mid-cast is kept;
- `/reload`, logout, combat and `/tb unbind` mid-cast all end with the original values;
- one-key cast and reel still works.

---

## Phase 3: The ring
A pulsing gold ring sits on your own bobber while the line is out, for everyone, with or without a cast key.

**Files**: `TackleBox/Bobber.lua` (new, after `CastBar.lua` in the `.toc`), `TackleBox/TackleBox.toc`, `Data.lua`, `Logic.lua`, `tests/run.lua`, `Core.lua`, `Options.lua`
**Key changes**:
- `TB.DATA.cvars.target` gains `SoftTargetInteractArc` and `SoftTargetNameplateInteract`; `TB.DATA.bobberID` from the probe.
- `BobberState { pre: string|nil, last: string|nil, mine: string|nil }`: new.
- `TB.IsBobber(guid, name, id): boolean`: new, pure.
- `TB.ClaimBobber(state, guid): state, isMine`: new, pure. Rejects the previous cast's bobber, claims the first new one, then keeps it.
- `TB.BobberStart()` / `TB.BobberStop()`: new, called on channel start and stop.
- `TB.BobberMarked(): boolean`: new, read by Phase 4.
- `Refresh` (local): on `PLAYER_SOFT_INTERACT_CHANGED`, `NAME_PLATE_UNIT_ADDED` / `REMOVED`, and a 0.2 s ticker that lives only during the cast.
- The ring frame is parented to `UIParent` and anchored to the plate; mouse off, never measured.
- `target` is leased when `bobberMarker` or `castKey` is set.
- `profile.bobberMarker = true`; Alerts toggle "Mark my bobber"; `/tb bobber`. `TB.BobberTest` is removed.

**Verify**: tests pass with new cases: right ID, wrong ID, name fallback, nil GUID, stale bobber, first claim, a second bobber after the claim. In game:
- the ring appears within about 1 s, the dip is visible inside it, and clicks reach the bobber;
- it disappears on catch, miss and moving;
- with a friend fishing beside you, it stays on yours;
- `/tb bobber` off means no ring, and with no cast key no targeting CVars change.

---

## Phase 4: "Face your bobber" hint
The cast bar says so when the bobber can't be marked.

**Files**: `TackleBox/CastBar.lua`, `Logic.lua`, `tests/run.lua`
**Key changes**:
- `TB.CastLabel(elapsed, marked, enabled, inCombat): string`: new, pure. Returns "Face your bobber" after 2 s unmarked, otherwise "Line in the water".
- `TB.StartCastBar(st, et)`: its existing `OnUpdate` also sets the label.

**Verify**: tests cover before and after 2 s, marked, marker off, and combat. In game: turning away shows the hint, turning back clears it, and it never shows with the marker off.

---

## Phase 5: Docs and release 1.6.0
**Files**: `TackleBox/README.md`, `CHANGELOG.md`, `TackleBox.toc` (`## Version: 1.6.0`), `Core.lua` (usage line)
**Key changes**: README covers the ring, the splash boost, the new commands and the wider reel key, and keeps "no bite alert". The changelog says music goes quiet while fishing and how to turn it off.

This slice is documentation only, so it isn't vertical.

**Verify**: tests and luacheck pass; upgrading from 1.5.0 keeps settings and profiles; after merging, the `tb-v1.6.0` release has the zip and 1.5.0 is untouched.

## Testing Checkpoints

| After | What is true |
|---|---|
| Phase 1 | `probe-results.md` answers all five questions; a go / no-go is recorded |
| Phase 2 | Louder splash works; all temporary settings go through one lease; one-key cast unchanged |
| Phase 3 | The ring marks your bobber for everyone; test command gone |
| Phase 4 | An unmarked bobber is explained on the cast bar |
| Phase 5 | 1.6.0 released |
