# Structure Outline

## Approach
Move `rules`, `slots` and `alts` into `char.specs[1|2]`, behind a `WCK.spec` pointer. All switching goes through one `WCK.SetSpec(i)`, which reuses the existing Refresh and end-of-combat paths. The controls live above the settings tabs. Follow mode reads `C_SpecializationInfo.GetActiveSpecGroup()` and is off by default. Pure helpers go in `Logic.lua` with tests. Deploy to `_forever_` after each phase for the in-game check.

## Phase 1: Spec sets under the hood (Spec 1 only)
Migrate existing saves into `specs[1]` and re-point every consumer at `WCK.spec`. The player sees no change. Also add a spec-group line to `/wck probe`, to settle the open risk early.

**Files**: `Logic.lua`, `Core.lua`, `Actions.lua`, `Rotation.lua`, `Settings.lua`, `tests/run.lua`
**Key changes**:
- `WCK.MigrateSpecs(char) -> char`. New, pure. If `char.specs == nil`, it builds `specs = {[1] = {rules = char.rules, slots = char.slots or {}, alts = char.alts or {}}}` and nils the top-level fields. It does nothing if `specs` exists.
- `WCK.NewSpecSet(rulesDefault) -> {rules, slots, alts}`. New, pure. It fills a missing `rules` from `CopyRules(rulesDefault)` and missing `slots`/`alts` with `{}`. It replaces the lazy init at `Core.lua:254`.
- `CHAR_DEFAULTS = { activeSpec = 1, followSpec = false }`. Modified: `slots` and `alts` move into the sets.
- The ADDON_LOADED handler runs `MigrateSpecs` after the merge. The Core init (`Core.lua:252`) runs `NewSpecSet` on the active set and sets `WCK.spec = char.specs[char.activeSpec]`.
- About 30 call sites change from `WCK.char.(rules|slots|alts)` to `WCK.spec.*`: `Core.lua:185,209,233`, `Actions.lua:19`, `Rotation.lua:50,63,70`, and `Settings.lua:72-209`.
- `WCK.Probe` gains `P("specGroup", pcall result of C_SpecializationInfo.GetActiveSpecGroup())`.

**Verify**:
- `lua tests/run.lua` passes. New cases cover migration from the old shape, nil `char`, a second run that does nothing, and `NewSpecSet` filling the gaps.
- A grep for `WCK%.char%.%a` matches only `specs`, `activeSpec`, `followSpec`.
- In game, after `/reload`, the existing rules, slots and alt clicks are intact, and the bar and macros behave as before.
- `/wck probe` prints `specGroup`.

---

## Phase 2: Manual Spec 1 / Spec 2 toggle
The player can flip sets from the settings window. Spec 2 is seeded as a copy of Spec 1 on its first use.

**Files**: `Logic.lua`, `Core.lua` (or a new section in `Settings.lua`), `Settings.lua`, `tests/run.lua`
**Key changes**:
- `WCK.CopySpec(set) -> set`. New, pure deep copy: rules through `CopyRules`, plus slots and alts by value. Alt entries are copied too.
- `WCK.SetSpec(i)`. New. It seeds `specs[i]` with `CopySpec(specs[other])` if missing, sets `char.activeSpec = i`, re-points `WCK.spec`, calls `WCK.Refresh()`, and calls `win:Sync()` if the window is built. In combat it prints "spec change applies after combat".
- Settings window: a spec row is added between the title and the tabs. The tabs and pages shift down by about 26px (`Settings.lua:228-238`).
  - The row holds `Spec 1` and `Spec 2` buttons, built like the tab buttons with the accent underline on the active one.
  - It is registered in `win.syncs` so it shows the active spec.

**Verify**:
- `lua tests/run.lua` passes. New cases check that `CopySpec` makes a deep copy (mutating the copy leaves the source alone).
- In game:
  1. Flip to Spec 2 and see the same config.
  2. Edit a rule, a slot and an alt.
  3. Flip back and see Spec 1 unchanged, with the bar, the core suggestion and the slot macros swapped.
  4. `/reload` keeps the active spec and both sets.
  5. A flip during combat updates the suggestion at once and the secure buttons after combat.

---

## Phase 3: Copy from other spec
The player can overwrite the active set with the other set.

**Files**: `Settings.lua` (`Core.lua` if `SetSpec` lives there)
**Key changes**:
- `WCK.CopyFromOtherSpec()`. New. It sets `specs[active] = CopySpec(specs[other])` (seeding the other set if missing), re-points `WCK.spec`, refreshes and syncs.
- A `StaticPopupDialogs["WCK_COPY_SPEC"]` confirm: "Overwrite Spec X with Spec Y?"
- A "Copy from other spec" `WCK.Button` in the spec row, with a `WCK.Tip`.

**Verify**:
- `lua tests/run.lua` passes. `CopySpec` is already covered.
- In game:
  1. Make the specs differ.
  2. Copy, then cancel: nothing changes.
  3. Copy and confirm: the active set matches the other set.
  4. Edit the active set: the other set is unaffected, so the copy holds no shared tables.

---

## Phase 4: Follow game spec
An opt-in checkbox ties the active set to the game's talent group.

**Files**: `Logic.lua`, `Core.lua`, `Settings.lua`, `tests/run.lua`
**Key changes**:
- `WCK.PickSpec(group) -> 1|2`. New, pure. It returns 2 when `group == 2` and 1 otherwise, so nil and out-of-range values become 1.
- `WCK.GameSpecGroup() -> number|nil`. New. It pcalls `C_SpecializationInfo.GetActiveSpecGroup`. It returns nil if the API is missing or the call errors.
- `WCK.On("ACTIVE_TALENT_GROUP_CHANGED", function(curr) if char.followSpec then SetSpec(PickSpec(curr)) end end)`, registered in the Core init.
- The PLAYER_LOGIN init applies `PickSpec(GameSpecGroup())` when `followSpec` is on.
- A "Follow game spec" `WCK.Check` in the spec row.
  - When it turns on, it applies the game spec immediately.
  - It disables the Spec 1/2 buttons while it is on.
  - It is itself disabled, with a tip, when `GameSpecGroup()` is nil.

**Verify**:
- `lua tests/run.lua` passes. New `PickSpec` cases cover nil, 1, 2 and 3.
- In game:
  1. Tick Follow: the active set matches the probed `specGroup` and the toggle greys out.
  2. Untick it: the toggle works again.
  3. `/reload` with Follow on keeps it on.
  4. If Forever allows a talent-group swap, the set follows it. Otherwise record that it is untestable.

---

## Phase 5: Docs and version
**Files**: `WarlockCombatKit/README.md`, `CHANGELOG.md`, `WarlockCombatKit.toc` (version 0.5.0), root `README.md` and `docs/index.html` only if they describe WCK features
**Verify**: the documentation describes the dual-spec controls, Follow mode, the copy button, and the caveat that Follow depends on Forever exposing spec groups. The TOC version is bumped.

## Testing Checkpoints
- **After phase 1:** saves migrated to `specs[1]`, the addon behaves the same, no `WCK.char.(rules|slots|alts)` reads remain, and the probe shows `specGroup`.
- **After phase 2:** manual flipping works. Spec 2 seeds from Spec 1. The active spec persists. Combat flips defer the secure updates.
- **After phase 3:** "Copy from other spec" works with a confirm, using deep copies.
- **After phase 4:** Follow mode is opt-in, guarded by API availability, and applied at login, on the event, and when ticked.
- **After phase 5:** docs and version updated, ready for PR.
- **Every phase:** `lua WarlockCombatKit/tests/run.lua` passes. Deploy to `_forever_\Interface\AddOns` before the in-game check.
