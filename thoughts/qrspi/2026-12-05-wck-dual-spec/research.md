# Research Findings

Paths are relative to `WarlockCombatKit/` unless stated. Load order is `WarlockCombatKit.toc:9-16`: Data, Logic, Core, UI, Actions, Panel, Rotation, Settings. `SavedVariables: WarlockCombatKitDB` is at toc:6. `SavedVariablesPerCharacter: WarlockCombatKitCharDB` is at toc:7.

## Q1: What data lives in `WarlockCombatKitDB` versus `WarlockCombatKitCharDB`, how are defaults merged, and where is each field read and written?

### Findings
- **`MergeDefaults`** (`Logic.lua:3-10`) merges recursively.
  - A non-table `sv`, including nil, becomes `{}`.
  - A table default recurses. A scalar default fills in only when `sv[k] == nil`.
  - It never overwrites or removes keys. An empty-table default (`frames`, `slots`, `alts`) is created when missing.
- **Merge at `ADDON_LOADED`** (`Core.lua:27-33`).
  - Both globals pass through `MergeDefaults`, then `WCK.db, WCK.char = WarlockCombatKitDB, WarlockCombatKitCharDB` (:32).
  - The comment at :29 says the Forever beta loader can leave both globals nil every session.
- **`DEFAULTS`, account-wide** (`Core.lua:23-24`):

  | Field | Default | Written | Read |
  |---|---|---|---|
  | locked | false | Core:425, Settings:45 | Panel:12, Settings:44 |
  | shown | true | Core:428, Settings:39, Settings:283 | Panel:191, Rotation:83, Settings:38 |
  | frames | {} | Panel:17 (`bar`), UI:118 (`settings`); wiped at Core:426 and Settings:55 | Panel:23, UI:120 |
  | minimapAngle | 240 | Settings:276 | Settings:265 |
  | plateMarker | false | Settings:48 | Panel:69 |
  | procAlerts | true | Settings:51 | Core:145, Panel:195, Rotation:94, Settings:50 |
  | procSound | true | Settings:53 | Core:145, Settings:52 |
  | showBar | true | Settings:41 | Rotation:63, Settings:40 |
  | settingsTab | 1 | Settings:226 | Settings:246 |
  | lastProbe | (none) | Core:319-320 | never read |

- **`CHAR_DEFAULTS`, per character** (`Core.lua:25`): `{ slots = {}, alts = {} }`.
  - **`slots`**: a sparse array of up to `WCK.SLOTS` = 6 spell names (`Logic.lua:210`).
    - Written at `Settings.lua:140`, where nil means "(none)".
    - Read at `Settings.lua:144-145`, `Settings.lua:153` and `Actions.lua:19`.
  - **`alts`**: `{[spellName] = {right=?, shift=?}}`.
    - Written at `Settings.lua:167-170`. An empty entry is stored as nil.
    - Read at `Rotation.lua:50` (tooltip), `Rotation.lua:70` (AltAttrs) and `Settings.lua:178`.
    - It is keyed by spell name, not rule index.
  - **`rules`**: an ordered list of `{spell, cond, n}`. It is **not** in CHAR_DEFAULTS.
    - It is set lazily in a `WCK.inits` entry: `if WCK.char.rules == nil then WCK.char.rules = WCK.CopyRules(WCK.DATA.defaultRules) end` (`Core.lua:252-254`).
    - The comment says a merged list would mix the saved rules with the defaults.
    - `CopyRules` (`Logic.lua:148-152`) copies each rule, so the defaults are never shared.
    - Writers: `Settings.lua:73` (`.spell`), `:81` (`.cond`), `:87` (`.n`), `:91` (remove), `:92-93` (`MoveRule`, `Logic.lua:137`), `:102` (insert) and `:105` (restore defaults replaces the whole list).
    - Readers: `Core.lua:185` (RuleSpells), `:209` (EvalRules), `:233` (BarSpells); `Rotation.lua:63`, `:70`; `Settings.lua:72`, `:80`, `:109`.
    - Only `RuleSpells` guards against nil (`Logic.lua:172`).
- **Load sequence**:
  1. ADDON_LOADED merges both tables (`Core.lua:27-33`).
  2. PLAYER_LOGIN (`Core.lua:45-51`) returns unless the class is WARLOCK. It then sets `WCK.active = true`, runs every `WCK.inits` in registration order, then calls `WCK.Refresh()`.
  3. The inits run in this order:
     - `Core.lua:252`: rules init, ScanSpellbook, events, 0.5s ticker.
     - `Actions.lua:7`: the secure slot buttons.
     - `Panel.lua:118`: the panel.
     - `Rotation.lua:10`: the bar, which reads `db.frames`.
     - `Settings.lua:255`: the minimap button.
  4. The settings window is built lazily on the first `ToggleSettings` (`Settings.lua:250-253`).
- `WCK.inits` and `WCK.refreshers` are created at `Core.lua:3`.
- The Logic.lua functions take `rules`, `slots` and `alts` as arguments. They never touch `WCK.db` or `WCK.char` directly (for example `EvalRules`, `BarSpells`, `AltAttrs` and `CastMacro`).

## Q2: How does `WCK.Refresh` propagate a settings change to the panel, bar and secure buttons, and what applies under combat lockdown?

### Findings
- **`WCK.Refresh`** (`Core.lua:36-43`) is a trailing debounce of 0.1s through `C_Timer.After`. It runs every `WCK.refreshers` entry in registration order.
  - It does nothing while `WCK.active` is falsy (:37).
  - It has no combat check of its own.
- **Refresher order**:
  1. `Core.lua:137`: procs.
  2. `Core.lua:207`: `WCK.ruleState` and `WCK.next = EvalRules(char.rules, …)`.
  3. `Core.lua:231`: cooldowns (`WCK.onCD`). It schedules a re-Refresh at the next cooldown end (:237-240).
  4. `Actions.lua:17`: slot macrotext.
  5. `Panel.lua:229`: `RenderPanel`.
  6. `Rotation.lua:61`: bar secure attributes.
  7. `Rotation.lua:87`: highlights, which touch textures only.
- **Refresh triggers**:
  - Events: UNIT_AURA (player), SPELL_UPDATE_USABLE and PLAYER_TALENT_UPDATE (`Core.lua:150-152`); SPELL_UPDATE_COOLDOWN, PLAYER_TARGET_CHANGED and RAID_TARGET_UPDATE (`Core.lua:242-244`); SPELLS_CHANGED, after ScanSpellbook (`Core.lua:256`); PLAYER_REGEN_ENABLED (`Core.lua:52`).
  - Also casts landing (`Core.lua:275`, `:283`), nameplate removal (`Core.lua:293`) and the 0.5s ticker (`Core.lua:308`).
- **Secure frames**: all are `SecureActionButtonTemplate` with `type=macro`.
  - `WCKCast1..6` sit under the holder `WCKActionHolder` (`Actions.lua:7-14`).
  - `WCKCoreCast` has its macrotext fixed to `/cast Life Tap` (`Rotation.lua:18-21`).
  - `WCKRotation1..13` (`WCK.BAR_MAX`, `Logic.lua:180`) are at `Rotation.lua:39-40`.
- **Slot change**:
  1. `Settings.lua:139-142` writes `char.slots[i]`, calls `win:Sync()` and `WCK.Refresh()`, and prints a notice if in combat.
  2. The refresher at `Actions.lua:17-20` returns if `InCombatLockdown()`. Otherwise it calls `SetAttribute("macrotext", CastMacro(slots[i]))` on each button.
  3. `CastMacro` (`Logic.lua:211-214`) returns `""` or `/cast [@mouseover,harm,nodead][] <spell>`.
- **Rule or alt change**:
  1. The `Rotation.lua:61-83` refresher returns if `InCombatLockdown()` or there is no bar.
  2. Otherwise it gets `BarSpells(char.rules, …)` (an empty list when `db.showBar` is off).
  3. For each button it sets `macrotext`, plus `AltAttrs(spell, char.alts[spell])`. `ALT_ATTRS` maps `right` to `macrotext2` and `shift` to `shift-macrotext1` (`Logic.lua:218-227`).
  4. It also sets the icon, position and shown state, then `bar:SetShown(db.shown)`.
- **Combat handling**:
  - There is no queue. A change made in combat updates the saved data only.
  - `PLAYER_REGEN_ENABLED` triggers Refresh (`Core.lua:52`), which re-runs the refreshers that were skipped (comments at `Actions.lua:16` and `Rotation.lua:60`).
  - The `InCombatLockdown()` gates are at `Actions.lua:18`, `Rotation.lua:62` and `Panel.lua:12`. The notices that only print are at `Settings.lua:42`, `:141` and `:172`.
  - `WCK.next`, `WCK.onCD` and the panel render update in combat, because they are insecure (`Panel.lua:2-3`).
- **Insecure layout**: the panel is anchored *to* the secure core button, not the other way round (`Rotation.lua:35`). The core button's right-click opens options through OnMouseUp, and only LeftButton is registered (`Rotation.lua:20`, `:32`).

## Q3: What talent / spec / talent-group APIs and events exist in the Forever client, and how does WCK use them?

### Findings
- **Sources**:
  - The plugin index, `…/wow-forever-addon/1.0.0/skills/wow-forever-addon/references/forever-api-index.md`. It is generated from `Gethe/wow-ui-source@forever` 1.60.1 (70959) and lists names only (:3-5).
  - The signatures below come from `Interface/AddOns/Blizzard_APIDocumentationGenerated/SpecializationInfoDocumentation.lua` on the `forever` branch of the same repo, fetched through `gh api`.
- **`C_SpecializationInfo`** (index :900-901):

  | API | Arguments | Returns / payload | Doc line |
  |---|---|---|---|
  | `GetActiveSpecGroup` | `isInspect` (bool, nilable), `isPet` (bool, nilable) | `groupIndex` (luaIndex) | :41-55 |
  | `SetActiveSpecGroup` | `groupIndex` (luaIndex) | none | :394-402 |
  | `GetSpecialization` | `isInspect`, `isPet`, `specGroupIndex` (all nilable) | `specializationIndex` (luaIndex) | :237-252 |
  | `GetSpecializationInfo` | `specializationIndex`, `isInspect`, `isPet` | (not captured) | :254+ |
  | `GetCombatConfigIDForSpecGroup` | (not captured) | (not captured) | :90 |

  - The doc also lists `SetSpecialization`, `GetSpecIDs`, `GetTalentInfo`, `CanPlayerUseTalentUI`, `IsInitialized`, PvP-talent and pet-spec functions.
  - All of them carry `SecretArguments = "AllowedWhenUntainted"`.
- **Not found** in the index, the luacheck allowlist or the SpecializationInfo doc:
  - Legacy talent-group functions: `GetActiveTalentGroup`, `GetNumTalentGroups`, `SetActiveTalentGroup`, `GetNumSpecGroups`.
  - Legacy talent-tree functions: `GetTalentTabInfo`, `GetPrimaryTalentTree`, global `GetTalentInfo`, `GetUnspentTalentPoints`.
  - Event: `TALENT_GROUP_ROLE_CHANGED`.
  - No function gives the *number* of spec groups. The doc's only spec-group functions are `GetActiveSpecGroup`, `SetActiveSpecGroup` and `GetCombatConfigIDForSpecGroup` (:41, :90, :394).
- **Events**:
  - `ACTIVE_TALENT_GROUP_CHANGED` (doc :445-454) has the payload `curr` (number) and `prev` (number), and is a SynchronousEvent.
  - `PLAYER_TALENT_UPDATE` (doc :501-505) has no payload.
  - Also in the index: `PLAYER_SPECIALIZATION_CHANGED` (:2296), `ACTIVE_PLAYER_SPECIALIZATION_CHANGED` (:1093), `CHARACTER_POINTS_CHANGED` (:1336), `SPEC_INVOLUNTARILY_CHANGED` (:2515), `TALENTS_INVOLUNTARILY_RESET` (:2555), `ACTIVE_COMBAT_CONFIG_CHANGED` (:1090), and the `C_ClassTalents` loadout events (:1421-1422, :2443).
- `C_ClassTalents` (index :387-388) and `C_Traits` (:978-979) are present. These are the retail loadout and trait API.
- The plugin's `forever-api-notes.md:37` says the client runs 1.x game rules on a Mainline client. Retail APIs exist, but the data behind them follows vanilla.
- The luacheck allowlist ships legacy talent-frame names (`TalentFrame_*`, `TalentButtonLegacyMixin`) at `templates/luacheck/forever-std.lua:17925-18015`.
- **WCK usage**:
  - The only use is `WCK.On("PLAYER_TALENT_UPDATE", WCK.Refresh)` (`Core.lua:152`). It reads no payload.
  - `WCK.On` (`Core.lua:11-17`) wraps `RegisterEvent` in pcall and returns false for an event the client doesn't know.
  - No `C_SpecializationInfo`, `C_ClassTalents` or `C_Traits` call exists anywhere in the repo's addon Lua.
- **Probes**: none of the repo's probe results test any talent or spec API (`thoughts/qrspi/GH-23-warlock-combat-kit/probe-results.md`, `GH-22-forever-fishing-addon/probe-results.md`).
- `thoughts/qrspi/2026-10-19-warlock-utility-kit/research.md:92` records that `C_ClassTalents` is unverified on Forever.

## Q4: How is the settings window structured, and how do tabs re-sync?

### Findings
- **Tab registry**: `WCK.settingsTabs = {}` (`Settings.lua:4`). Each entry is `{title, hint, build(page, win)}`.
  - Tabs are added with `table.insert`: General (:31), Rotation (:60), Cast slots (:127), Alt clicks (:162).
- **Build** (`Settings.lua:211-247`) is lazy.
  - The window is `WCKSettings`, a 460x520 `BackdropTemplate` at DIALOG strata.
  - It is skinned with `WCK.Skin` (`UI.lua:27`). `WCK.MakeDialogMovable(win,"settings")` (`UI.lua:112`) saves its position to `db.frames.settings`.
  - It is added to `UISpecialFrames`, so Escape closes it.
- **Tabs**:
  - Width is split evenly over the tab count (:219). Each tab is a `WCK.Button` with an accent underline, a page Frame, a hint FontString and a call to `t.build(p, win)` (:228-243).
  - `Select(i)` (:220-227) falls back to 1, shows one page, colours the active tab and writes `db.settingsTab`.
- **Sync**:
  - Each build pushes objects with `:Sync()` into `win.syncs`. `win:Sync()` calls all of them (:244).
  - `win:HookScript("OnShow", win.Sync)` (:245) re-syncs every tab whenever the window opens. There is no per-tab OnShow.
- **Check helper** `WCK.Check(parent,label,y,get,onClick,tip)` (:7-16): a UICheckButtonTemplate. OnClick runs `onClick(checked)` and then re-reads `get()`. `cb.Sync` calls `SetChecked(get())`.
- **General tab** (:31-57):
  - `Add(label,get,set,tip)` with ROW=26. `Group(name)` draws a `WCK.Header` (`UI.lua:83`).
  - Groups: DISPLAY (shown, showBar, locked), NAMEPLATES (plateMarker), ALERTS (procAlerts, procSound).
  - A "Reset positions" button sits at :54-57.
- **Rotation tab** (:60-124) uses a fixed pool of `MAX_RULES` = 10 rows (:20, :64-99).
  - Each row has an icon, a spell dropdown and a cond dropdown (`WowStyle1DropdownTemplate`), an `n` EditBox, and `WCK.IconButton` up, down and remove buttons (`UI.lua:155`).
  - `Changed()` = `win:Sync(); WCK.Refresh()` (:63).
  - `win:SyncRules()` (:108-122):
    - Rows past `#rules` are hidden, and `GenerateMenu()` regenerates the dropdowns.
    - `n` is shown only for `cond=="notRecent"`.
    - `WCK.RowButtons` enables the up and down buttons.
    - Add is disabled at 10 rules.
  - The cond menu hides `usable` unless `WCK.USABLE_OK` (:78-83).
- **`SpellMenu(root,isChecked,pick)`** (:22-29) creates one submenu per `WCK.spellTabs` entry, with `CreateRadio` for each spell. It uses the `SetupMenu(function(_,root) … end)` style.
  - Used at :72 (rules), :145 (slots) and :180 (alts).
- **Cast slots tab** (:127-159):
  - 6 rows, each with a key label from `GetBindingKey("CLICK WCKCast"..i..":LeftButton")`, an icon and a dropdown offering "(none)" plus SpellMenu.
  - `Set` calls `win:Sync()` and `Refresh`.
- **Alt clicks tab** (:162-209):
  - 13 rows built from `BarSpells(char.rules, …)`, each with a `right` and a `shift` dropdown.
  - `Set` (:167-173) calls `WCK.Refresh()` only, not `win:Sync`.
- Other UI helpers: `WCK.Button` (`UI.lua:92`), `WCK.Divider` (:74), `WCK.Tip` / `WCK.AttachTooltip` (:126-134), `WCK.SpellIcon` (:148) and `WCK.THEME` (:5-10).

## Q5: What slash commands, minimap actions and key bindings exist, and how are they dispatched?

### Findings
- **`/wck`** (`Core.lua:420-430`): `SlashCmdList.WARLOCKCOMBATKIT`.
  - It replies "warlocks only" unless `WCK.active` (:422).
  - The first word comes from `msg:lower():match("^%s*(%S*)")` (:423). The rest of the message is not parsed.
  - Subcommands:
    - `probe`: `WCK.Probe()`.
    - `lock`: toggles `db.locked`.
    - `reset`: wipes `db.frames`.
    - `config`: `WCK.ToggleSettings()`.
    - `show` / `hide`: sets `db.shown`, then Refresh.
    - Anything else prints usage (:429).
- **Minimap button** `WCKMinimapButton` (`Settings.lua:255-292`, inside an init):
  - It is placed on a circle by `db.minimapAngle`. Dragging updates the angle through OnUpdate and `atan2` (:264-280).
  - Clicks are `LeftButtonUp` and `RightButtonUp` (:281). Right-click toggles `db.shown` and calls Refresh. Left-click calls `ToggleSettings` (:282-284).
- **Bindings**:
  - `Bindings.xml:2-7` defines 6 `CLICK WCKCast<i>:LeftButton` bindings, category ADDONS, under header `WCK`.
  - The strings are `BINDING_HEADER_WCK` (`Actions.lua:3`) and `BINDING_NAME_CLICK WCKCast<i>:LeftButton` (`Actions.lua:4`).
  - Keys are bound in Blizzard's key-binding UI.
  - There are no other bindings, for example none for options or toggles.

## Q6: Do other addons in the repo keep multiple named or switchable configuration sets?

### Findings
- **Only TackleBox does**, using AceDB-3.0 profiles.
  - Load order: Libs are listed in `TackleBox/TackleBox.toc:9-16`. These are LibStub, CallbackHandler, AceDB-3.0, AceDBOptions-3.0, AceGUI-3.0, AceConfig-3.0 and HereBeDragons.
  - Defaults are `{ profile = {...display/behaviour...}, global = { pools = {} } }`. The separate `CHAR_DEFAULTS = { catches = {} }` is not under AceDB (`TackleBox/Core.lua:17-24`).
  - Setup is `TackleBoxDB = TB.MigrateDB(TackleBoxDB)`, then `TB.adb = LibStub("AceDB-3.0"):New("TackleBoxDB", DEFAULTS, true)` (the shared "Default" profile), then `TB.db = TB.adb.profile` (`TackleBox/Core.lua:26-35`).
  - Switching: the `OnProfileChanged`, `OnProfileCopied` and `OnProfileReset` callbacks call `TB.ApplyProfile` (`TackleBox/Core.lua:34`, `:37-44`). It re-points `TB.db`, re-places frames, calls `BindCast()` (a no-op in combat) and refreshes.
  - `PLAYER_REGEN_ENABLED` re-runs `BindCast`, with the comment "a profile switched in combat" (`TackleBox/Core.lua:79`).
  - Migration: `TB.MigrateDB` turns the old flat DB into `{profiles={Default=…}, global=…}`. AceDB-shaped data or nil passes through unchanged (`TackleBox/Logic.lua:12-21`). It is tested at `TackleBox/tests/run.lua:14-19`.
  - UI: the Profiles tab comes from `AceDBOptions-3.0:GetOptionsTable(TB.adb)`, registered with AceConfig (`TackleBox/Options.lua:51`, `:107-113`). It is shown in a skinned `TBConfig` frame (`TackleBox/Options.lua:92-105`).
  - `/tb` has no profile subcommand (`TackleBox/Core.lua:474-506`).
  - `TackleBox/Libs/AceDB-3.0/AceDB-3.0.lua:25` has only a comment mentioning LibDualSpec. LibDualSpec is not bundled anywhere.
- **The other five addons** (RogueUtilityKit, WarlockUtilityKit, ProfessionPlanner, BusinessCard, WarlockCombatKit) have no sets or profiles.
  - Each has one plain `<Name>DB` and one `<Name>CharDB`, merged through `X.MergeDefaults`: RUK `Core.lua:28-29`, WUK `Core.lua:26-27`, WCK `Core.lua:31-32`, PP `Core.lua:20-21`, BCard `Core.lua:26-28`.
- **Libraries**: only TackleBox has Ace3. RogueUtilityKit/Libs has only LibStub, CallbackHandler and HereBeDragons. WCK has no `Libs` folder.

## Q7: How does `tests/run.lua` mock the WoW API and SavedVariables, and what is covered?

### Findings
- **There is no WoW API mock.** `tests/run.lua` is plain Lua.
  - It resolves its directory from `arg[0]` (:1) and loads only `Data.lua` and `Logic.lua` with `loadfile(...)("WarlockCombatKit", WCK)`, passing a fresh `WCK = {}` (:2-4).
  - The helpers are `eq` and `near` (:6-11). It prints "all tests passed" at the end (:171).
  - Run it with `lua tests/run.lua`.
- **SavedVariables** behaviour is exercised only through `WCK.MergeDefaults` with plain tables (:14-17).
- **Covered** (Logic.lua): MergeDefaults, EnemyKey, FallbackLabel, PickUnit, the NewCastMap/Cast* functions, ClearRow, ClearGUID, ClearAll, IconAlpha, RowsView, RowHasCC, ProcsUp, NewProcs, EvalRules, MoveRule, CopyRules, RowButtons, CastMacro, BuildSpellTabs, RuleSpells, BarSpells, ButtonLook, CooldownState and AltAttrs.
  - Every Logic.lua function appears at least once.
- **Not covered**:
  - Core.lua, UI.lua, Actions.lua, Panel.lua, Rotation.lua and Settings.lua are never loaded. This leaves out, for example, `BuildRuleState`, `BuildCooldowns`, `ScanSpellbook`, `PLATE_OK` and `Round`.
  - Of the Data.lua tables, only `DATA.tracked` is used. `defaultRules`, `tail`, `core` and the cond tables are not referenced.

## Cross-Cutting Observations
- **Split between pure and WoW code.** Pure logic lives in `Logic.lua` and takes data as arguments, and that is the only tested layer. WoW-facing code reads `WCK.db` and `WCK.char` directly, in Core, Actions, Rotation, Panel and Settings.
- **Settings scope today.**
  - Account-wide (`WCK.db`): display, alerts, positions and UI state.
  - Per character (`WCK.char`): `rules`, `slots`, `alts`.
  - The `WCK.char.*` field paths are referenced directly at about 30 sites (Q1 lists them).
- **Change propagation is uniform.** Every change ends in `WCK.Refresh()`. Secure attribute writes defer to `PLAYER_REGEN_ENABLED` simply because the refreshers check `InCombatLockdown()` and return. TackleBox follows the same pattern for profile switches (`TackleBox/Core.lua:79`).
- **Settings UI is sync-driven.** Displayed values come from the `get()` and `:Sync()` closures that read the live tables. A wholesale change to the underlying tables shows up on the next `win:Sync()` or on window open.
- **Event registration is defensive.** `WCK.On` returns false for events the client doesn't know (`Core.lua:11-17`).

## Open Areas
- **Runtime behaviour of spec groups on Forever is unknown.**
  - It is unknown whether more than one spec group exists, and what `C_SpecializationInfo.GetActiveSpecGroup()` returns in-game.
  - It is unknown whether `ACTIVE_TALENT_GROUP_CHANGED` fires, and whether a dual-spec or talent-swap feature exists in Forever's game rules.
  - No probe covers these. The documentation only shows that the API and event *exist* in the client build.
- No API that returns the number of spec groups was found.
- `GetSpecializationInfo` returns and `GetCombatConfigIDForSpecGroup` signature were not captured. Neither is likely relevant under 1.x rules, but that is unverified.
