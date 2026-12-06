# Design Discussion

## Current State
- **Per-character config**, in `WarlockCombatKitCharDB` (`WCK.char`):
  - `slots` and `alts` come from `CHAR_DEFAULTS` (`WarlockCombatKit/Core.lua:25`), merged at ADDON_LOADED (`Core.lua:27-33`).
  - `rules` is lazily copied from `DATA.defaultRules` in the first init (`Core.lua:252-254`). It is deliberately kept out of MergeDefaults.
- **Account-wide UI state**, in `WarlockCombatKitDB` (`WCK.db`): display, alert and position settings (`Core.lua:23-24`).
- About 30 call sites read `WCK.char.rules`, `WCK.char.slots` or `WCK.char.alts` directly:
  - Core: `Core.lua:185`, `:209`, `:233`.
  - Actions: `Actions.lua:19`.
  - Rotation: `Rotation.lua:50`, `:63`, `:70`.
  - Settings: `Settings.lua:72-209`.
- **Applying changes:**
  - Every change calls `WCK.Refresh()`, a 0.1s debounce (`Core.lua:36-43`).
  - Secure attribute writes skip themselves while `InCombatLockdown()` is true (`Actions.lua:18`, `Rotation.lua:62`).
  - `PLAYER_REGEN_ENABLED` re-runs Refresh (`Core.lua:52`).
- **Settings window:** four tabs; each `Sync()` closure reads the live tables (`Settings.lua:4`, `:244-245`).
- **Spec API in the Forever client:**
  - It has `C_SpecializationInfo.GetActiveSpecGroup()`, which returns `groupIndex`.
  - It has the `ACTIVE_TALENT_GROUP_CHANGED(curr, prev)` event.
  - It has no legacy `GetActiveTalentGroup`.
  - WCK only listens to `PLAYER_TALENT_UPDATE`, to refresh (`Core.lua:152`).
  - No probe has confirmed that Forever's game rules ever use group 2.
- **Profiles elsewhere in the repo:** only TackleBox has switchable configs (AceDB profiles, `TackleBox/Core.lua:26-44`). No addon is spec-aware.

## Desired End State
- WCK keeps **two config sets per character**, Spec 1 and Spec 2. Each set holds its own rotation rules, cast slots and alt clicks. Display, alert and position settings stay shared.
- **Manual mode** (the default): the active set is flipped with a "Spec 1 / Spec 2" toggle at the top of the settings window.
- **Follow mode:** a "Follow game spec" checkbox ties the active set to `GetActiveSpecGroup()`.
  - The set is picked at login and switched again on `ACTIVE_TALENT_GROUP_CHANGED`.
  - The manual toggle is disabled while Follow mode is on.
- **First use of Spec 2:** it starts as a copy of Spec 1. A "Copy from other spec" button can overwrite the current set later.
- **Existing saves:** they migrate into Spec 1 with no visible change. Existing users see identical behaviour until they flip.
- **Verification:**
  1. `lua tests/run.lua` passes, with new tests for migration, seeding, copying and spec picking.
  2. In game, flipping specs swaps the rotation bar, the core-button suggestion, the cast-slot macros and the alt clicks.
  3. In game, a flip during combat updates the suggestion at once and the secure buttons after combat.
  4. In game, `/reload` keeps the active spec and both sets.
  5. In game, with Follow on, switching talent group (if Forever allows it) switches the set.

## Patterns to Follow
- **Pure logic goes in `Logic.lua`.** It takes tables as arguments and is tested in `tests/run.lua` (`Logic.lua:3-10`, `:148-152`; `tests/run.lua:2-4`).
  - Migration, seeding and spec picking must be pure functions there, for example `WCK.MigrateSpecs(char)`, `WCK.CopySpec(set)` and `WCK.PickSpec(char, group)`.
- **Use `CopyRules` for deep copies of rule lists** (`Logic.lua:148-152`). Slots and alts need similar plain copies, so the two sets never share tables.
- **Keep rules out of MergeDefaults** (`Core.lua:252-254`). The per-set rules init must stay lazy, so the saved list is never mixed with the defaults.
- **Use the nil-safe merge at ADDON_LOADED** (`Core.lua:29-31`). The Forever loader can hand back nil. Migration must accept a nil or partial `char`.
- **Defer secure changes to the end of combat.** A spec switch writes the data and calls `WCK.Refresh()`. The existing gates and the `PLAYER_REGEN_ENABLED` refresh apply the secure attributes later (`Actions.lua:16-18`, `Rotation.lua:60-62`, `Core.lua:52`). TackleBox does the same for profile switches (`TackleBox/Core.lua:79`). There is no new queue.
- **Register events defensively with `WCK.On`** (`Core.lua:11-17`). It returns false for an event the client doesn't know, which fits an API that may never fire. Follow mode should guard `C_SpecializationInfo` being nil.
- **Re-sync the settings window after a switch.** Call `win:Sync()` after a switch so every tab re-reads the live set (`Settings.lua:244`). The Alt clicks `Set` skips `win:Sync` (`Settings.lua:167-173`); that is fine because it doesn't change sets.
- **Reuse the existing helpers** for the toggle: `WCK.Check` (`Settings.lua:7-16`), `WCK.Button` (`UI.lua:92`) and `WCK.Tip` (`UI.lua:134`).
- **Don't follow:**
  - AceDB or LibDualSpec (`TackleBox/Libs`). They are heavyweight for two fixed sets, and LibDualSpec expects APIs Forever lacks.
  - The `db.lastProbe` style of dumping writes into SavedVariables with no reader (`Core.lua:319-320`). Not applicable here.

## Design Decisions
1. **What is per spec: rules, slots and alts, the whole per-character payload.** That is what defines how a spec plays. The display and alert toggles are UI preference, and keeping them shared preserves the current account-wide versus per-character split.
2. **Data model: two sets under `char`.**
   ```
   WarlockCombatKitCharDB = {
     specs = { [1] = { rules=…, slots={}, alts={} }, [2] = {…} },
     activeSpec = 1,      -- 1|2
     followSpec = false,
   }
   ```
   - `WCK.spec` points at `char.specs[char.activeSpec]`. All ~30 `WCK.char.<field>` reads become `WCK.spec.<field>`.
   - It needs no libraries and fits the `WCK.char` init flow as it stands.
3. **Migration.** A pure `MigrateSpecs(char)` runs once:
   - If `char.specs` is nil, it moves the top-level `rules`, `slots` and `alts` into `specs[1]` and clears them from the top level.
   - `CHAR_DEFAULTS` drops `slots` and `alts` at the top level and gains `activeSpec=1` and `followSpec=false`.
   - It is safe to run every load, because it does nothing once `specs` exists.
4. **Seeding Spec 2: lazy deep copy of Spec 1** on first activation. "Copy from other spec" overwrites the current set with a deep copy of the other one. It is a single button, and it confirms through a StaticPopup because it is destructive.
5. **The switch is one function.** `WCK.SetSpec(i)` does four things:
   1. Seeds if needed.
   2. Sets `activeSpec` and re-points `WCK.spec`.
   3. Calls `WCK.Refresh()`.
   4. Re-syncs the settings window if it has been built.

   If it runs in combat, it prints the existing "applies after combat" style notice. The settings toggle and Follow mode both route through it.
6. **Follow mode:**
   - It is **off by default**, so behaviour is unchanged and nothing depends on an unprobed API.
   - When on, the PLAYER_LOGIN init and `ACTIVE_TALENT_GROUP_CHANGED(curr)` call `SetSpec(PickSpec(curr))`. Values outside 1 or 2 are clamped to 1.
   - If `C_SpecializationInfo` is missing, the checkbox is disabled, with a tooltip saying the client doesn't report a spec group.
7. **Manual flip UI: settings window only.**
   - A Spec 1 / Spec 2 segmented toggle sits above the tabs, plus "Follow game spec" and "Copy from other spec".
   - It sits above the tabs and not in General, because it scopes the Rotation, Cast slots and Alt clicks tabs.
   - There is no slash command, key binding or minimap gesture (user choice).
8. **The window shows which set is active**, for example "Editing: Spec 2" in the toggle. Edits always go to the active set; there is no editing of the inactive set.

## What We're NOT Doing
- More than two sets, named profiles, or a profile import/export.
- Per-spec display, alert, nameplate or position settings.
- `/wck spec`, a toggle key binding, or minimap/panel click flipping.
- Editing the inactive set without switching to it.
- Bundling AceDB, LibDualSpec or any library.
- Calling `SetActiveSpecGroup`. WCK never changes the game's talent group, it only reads it.
- Automatically mapping specs by talent tree or `GetSpecialization`. Follow mode keys only on the group index.
- A queue for changes made in combat. The existing refresh at the end of combat covers it.

## Open Risks
- **Forever may not have dual spec in game.**
  - `GetActiveSpecGroup()` may always return 1, and `ACTIVE_TALENT_GROUP_CHANGED` may never fire.
  - Follow mode would then be inert but harmless. Manual mode still delivers the feature.
  - A `/wck probe` line printing `GetActiveSpecGroup()` would settle it cheaply. It is worth adding to the existing probe (`Core.lua:317-330`).
- **Taint and secret values:** the API has `SecretArguments = "AllowedWhenUntainted"`. A call from insecure addon code at login should be fine, but that is unverified. Guard the call with pcall.
- **Many call sites change.** About 30 sites change from `WCK.char.*` to `WCK.spec.*`, and missing one would read a nil field after migration. A grep for `WCK.char.%a` must find only `specs`, `activeSpec` and `followSpec` afterwards.
- **Rules lazy init:** `Core.lua:254` must move to per-set init. Otherwise, after the first activation, Spec 2 seeded from an empty Spec 1 could have `rules == nil`, and EvalRules and BarSpells assume a non-nil list.
- **Switching while the settings window is open:** the pooled rule rows and dropdowns must re-sync completely. `SyncRules` already hides surplus rows (`Settings.lua:108-122`). Check that open dropdown menus close or regenerate.
