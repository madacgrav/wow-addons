# Research Findings

Paths are relative to the repo root `D:\Source\wow-addons`.

## Q1: How does TackleBox store, refresh and draw world-map and minimap pins?

### Findings
- **Storage**
  - Format: `TB.global.pools[uiMapID] = { {x, y, t=poolKey, n, last} }`, where x and y are 0–1 zone coordinates (`TackleBox/Core.lua:18`). The default is `global = { pools = {} }` (`Core.lua:22`).
  - AceDB setup: `TB.adb = AceDB:New("TackleBoxDB", DEFAULTS, true)`, then `TB.db = adb.profile` and `TB.global = adb.global` (`Core.lua:30-31`). Pools are shared across profiles. The pin toggles `profile.pins = {map=true, minimap=true}` are per profile (`Core.lua:21`).
- **Libraries**
  - `TackleBox/TackleBox.toc:9-16` loads them in this order: LibStub, CallbackHandler-1.0, AceDB-3.0, AceDBOptions-3.0, AceGUI-3.0, AceConfig-3.0, `Libs\HereBeDragons\HereBeDragons-2.0.lua`, `HereBeDragons-Pins-2.0.lua`. Addon files follow, with `Map.lua` at toc line 22.
  - `TB.HBD = LibStub("HereBeDragons-2.0")` (`Core.lua:159`). Map.lua takes `HereBeDragons-Pins-2.0` as the local `Pins` (`Map.lua:3`).
- **Position**
  - `TB.PlayerPos()` calls `TB.HBD:GetPlayerZonePosition()` and returns x, y, uiMapID. It returns nil when x is nil or secret, or when there is no map (`Core.lua:233-237`).
  - `C_Map.GetBestMapForUnit` and `GetPlayerMapPosition` are used only in `/tb probe` (`Core.lua:358-362`).
- **Writing a pin**
  - `TB.LearnPool` (`Core.lua:251-264`) runs from LOOT_READY after `TB.IsFishingCatch` (`Core.lua:303`).
  - It offsets the cast position 15 yd along the player's facing (`TB.OffsetPos`, `Logic.lua:283-285`; constants at `Core.lua:160`). Zone size comes from `HBD:GetZoneSize(map)` (`Core.lua:256`).
  - It merges through `TB.MergePool` (`Logic.lua:288-298`). A pool of the same type within 15 yd gets an `n`-weighted average position, and its `n`/`last` are bumped. Anything else is appended.
  - It then prints "learned <name>" and calls `TB.Pins.Refresh()` (`Core.lua:262-263`).
- **Refresh** (`Map.lua:33-45`) rebuilds everything:
  1. Calls `RemoveAllWorldMapIcons` and `RemoveAllMinimapIcons` (L35).
  2. Hides the pooled frames and sets `used=0` (L36-37).
  3. Loops over every map and every pin.
  4. Adds world-map pins only if `TB.db.pins.map`: `AddWorldMapIconMap(..., HBD_PINS_WORLDMAP_SHOW_PARENT)` (L41).
  5. Adds minimap pins only if `TB.db.pins.minimap` and the pool is on the player's current map: `AddMinimapIconMap(..., false, false)` (L42).

  A pin shown on both maps uses two frames.
- **Callers of Refresh**
  - The PLAYER_LOGIN init, which also registers the HBD `PlayerZoneChanged` callback (`Map.lua:47-50`).
  - `LearnPool` (`Core.lua:263`).
  - `TB.ApplyProfile` on profile change, copy or reset (`Core.lua:34,43`).
  - `/tb pins map|minimap` (`Core.lua:489`).
  - The options toggle (`Options.lua:10`).

  The panel refresher `TB.Refresh` does not call it (`Core.lua:60-68`).
- **Frame pool**
  - `Acquire()` (`Map.lua:8-24`) reuses `frames[used]` or creates a 10×10 Frame on UIParent with mouse input and an icon texture.
  - `Fill(f,p)` (`Map.lua:26-31`) resolves the pool name and icon via `TB.PoolByKey` (`Logic.lua:253`). Its fallback icon is `INV_Misc_Fish_02`.
- **Pin tooltip**: OnEnter shows the name and "seen N x". OnLeave is `GameTooltip_Hide` (`Map.lua:14-19`). Pins have no click handler.
- **Waypoint**
  - `TB.Waypoint(map,x,y)` (`Core.lua:266-270`) checks `C_Map.CanSetUserWaypointOnMap` first. It then calls `C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(...))` and `C_SuperTrack.SetSuperTrackedUserWaypoint(true)`.
  - Its only caller is the onClick of a nearby-spots row in the panel (`Panel.lua:385-394`). That list uses `PlayerPos` plus `HBD:GetZoneSize`.
- **Other addons**: no other addon draws map pins. ProfessionPlanner uses only `C_Map.GetAreaInfo` (`ProfessionPlanner/Core.lua:144`).

## Q2: How do addons detect that the player interacted with or opened a world object?

### Findings
- **TackleBox soft-interact**
  - Every read is wrapped in pcall: `UnitExists("softinteract") and UnitIsGameObject("softinteract")`, then `UnitName`, then a `TB.Secret` check.
  - `SoftName()` (`Core.lua:116-123`) is used for trace output on PLAYER_SOFT_INTERACT_CHANGED (L124) and at channel start (L125).
  - A soft-interact match against known pool names raises an alert (`Core.lua:182-185`). The comment at L181 says this is kept in case a later build makes pools soft-targetable.
  - It is the first source in `TB.ReadPoolTarget` (`Core.lua:223-225`), and the probe prints it (`Core.lua:352-354`).
- **TackleBox hover capture**
  - `GameTooltip:HookScript("OnShow")` reads `GameTooltipTextLeft1`. If the text is non-secret and matches a pool, it sets `TB.lastHover = {name, t}` and calls `Alert` (`Core.lua:175-180`).
  - `Alert` is skipped when inactive, when `db.detect` is off, or in combat. It is throttled to once per name per 60 s (`Core.lua:168-174`).
  - `ReadPoolTarget` tries soft-interact, then the visible tooltip line 1, then `lastHover` if it is younger than `HOVER_SECONDS=60` (`Core.lua:160,223-231`).
- **TackleBox spells and loot**
  - The UNIT_SPELLCAST_SUCCEEDED handler only writes a trace line (`Core.lua:154`).
  - Real detection uses UNIT_SPELLCAST_CHANNEL_START/STOP against `DATA.fishingSpells` {7620, 7731, 7732, 18248} (`Data.lua:6`; `Core.lua:126,144,239,275,282`), then LOOT_READY → `IsFishingCatch` → `LearnPool` (`Core.lua:297-314`). A `looted` flag guards against double fires and is reset on LOOT_CLOSED (`Core.lua:295-296`).
  - Recent events go into a 20-entry trace buffer, `TB.trace` (`Core.lua:113-114`).
  - No addon in the repo handles `LOOT_OPENED`.
- **RogueUtilityKit**
  - On UNIT_SPELLCAST_SUCCEEDED (player only, out of combat) it calls `C_Timer.After(0.5, RUK.Refresh)` to re-scan the bags. It does not read the spell ID or any world object (`RogueUtilityKit/Coats.lua:185-188`).
  - `Probe.lua:86-94` prints the soft-interact name, `UnitIsGameObject`, and GameTooltip lines 1–4. Its comment says to target a footlocker first.
  - `Probe.lua:132-148` (`FirstLockedTip`) scans bag tooltips for "locked" or "lockpick".
  - `Probe.lua:161-165` builds the macro `/cast Pick Lock\n/use <bag> <slot>`.
- **What the notes record on the Forever client**
  - `thoughts/qrspi/2026-11-29-rogue-utility-kit/probe-results.md`:
    - R8 (footlocker soft-interact) is "NOT YET RUN" (L65).
    - R6: the Pick Lock macro works on a bag box (Practice Lock, item 6712) (L87-90). The macro uses the spell name; no spell ID is recorded.
    - R7: bag tooltip line 2 reads "Locked" and disappears once the box is picked (L62-63, L92-93).
    - R5: skill line 633 is read via `GetSkillLineInfoByID` with fields `rank`/`maxRank` (L55-60).
  - `thoughts/qrspi/GH-22-forever-fishing-addon/probe-results.md`:
    - Run 6A (L144-149): `C_Map` position and `GetPlayerFacing` are readable. `WorldMapFrame.AddDataProvider` exists. `SoftTargetInteract=1`.
    - Run 6B (L151-155): on a fishing pool, `GameTooltipTextLeft1` is readable out of combat, but soft-interact is false/nil. Pools never become soft-interact targets.
    - Run 4 (L43-45): LOOT_READY fires about 10 ms after CHANNEL_STOP, once.
  - `thoughts/qrspi/2026-11-23-tacklebox-weapon-swap-one-click/research.md:147-169` reports, from the wiki and not checked in game, that there is no `/interact` macro command. It also lists PLAYER_SOFT_INTERACT_CHANGED and PLAYER_SOFT_TARGET_INTERACTION.
  - Nothing in the repo notes covers soft-interact or tooltip text on a lockbox, chest or other non-pool game object, or spell IDs or events for Opening or Pick Lock on a world object.

## Q3: How is RogueUtilityKit structured today?

### Findings
- **Load order**
  - `RogueUtilityKit/RogueUtilityKit.toc:9-15` loads Data, Logic, Core, UI, Coats, Settings, Probe, with Interface 16001 (L1).
  - `Bindings.xml` is not listed in the toc. The client loads it by convention. Binding labels are set in `UI.lua:5-10`.
  - Every file shares `local ADDON, RUK = ...`.
  - `Logic.lua` contains only pure functions (L2). `tests/run.lua:3-4` loads only Data and Logic.
- **Dispatch**
  - `RUK.On(event, fn)` appends a handler. It registers the event on one shared frame the first time that event is seen, and there is no unregister (`Core.lua:8-15`).
  - ADDON_LOADED merges defaults (`Core.lua:23-29`).
  - PLAYER_LOGIN gates on class ROGUE, sets `RUK.active`, runs `RUK.inits` in order, then calls `RUK.Refresh` (`Core.lua:41-46`).
  - PLAYER_ENTERING_WORLD sets `enteredAt` (`Core.lua:47`). PLAYER_REGEN_ENABLED triggers a refresh (`Core.lua:48`).
  - Coats.lua registers SKILL_LINES_CHANGED, UNIT_SPELLCAST_SUCCEEDED, UNIT_INVENTORY_CHANGED (player only), WEAPON_ENCHANT_CHANGED and BAG_UPDATE_DELAYED (`Coats.lua:184-201`).
  - UI.lua registers MODIFIER_STATE_CHANGED → `ApplyVisibility` (`UI.lua:350`).
- **Refresh**
  - `RUK.Refresh` runs all `RUK.refreshers` once, 0.1 s later, through a pending flag (`Core.lua:31-39`).
  - Refresher order: `UpdateCoats` (`Coats.lua:128`), then `UpdateLock` (`Coats.lua:183`), then `UpdateKit`, which is added from a UI init (`UI.lua:349`).
  - BAG_UPDATE_DELAYED refreshes only when a signature of tracked-item counts changes (`Coats.lua:194-201`). `TrackedIDs` is all poison and stone ranks plus `DATA.extraTracked`, which includes every lockbox ID (`Coats.lua:30-38`, `Data.lua:47,57`).
  - A 5 s backup ticker compares a per-hand `has:charges:minutes` signature (`Coats.lua:204-214`).
  - The login grace period is `RUK.InGrace(now, enteredAt, CONST.graceSec=5)` (`Logic.lua:29`, `Data.lua:11`).
- **Lockpicking path**
  - `RUK.ReadSkill` (`Coats.lua:131-150`) tries `C_SkillInfo.GetSkillLineInfoByID(633)` in pcall first, then scans `GetSkillLineInfo`. It returns `{level=rank, max=maxRank}` only when neither value is secret.
  - `DATA.lockboxes` maps itemID to required skill (`Data.lua:51-56`). It holds Classic values, marked unverified, plus Practice Lock 6712=1.
  - `IsLocked(bag,slot)` (`Coats.lua:153-161`) scans `C_TooltipInfo.GetBagItem(...).lines[i].leftText` for `_G.LOCKED or "Locked"`. If no tooltip data is available, it assumes the box is locked.
  - `RUK.BagBoxes()` returns `{id,bag,slot}` for every bag item that is in `DATA.lockboxes` and still locked (`Coats.lua:162-171`).
  - `RUK.PickBox(items, boxes, skill)` returns the lowest-requirement box the player can open, plus `nextReq`, the lowest requirement above the player's skill (`Logic.lua:132-143`).
  - `RUK.LockText` returns `"Lockpicking L/M"`, plus `" · next box needs N"` when there is a next box (`Logic.lua:145-150`).
  - `RUK.PickMacro("macro", item)` returns `"/cast Pick Lock\n/use <bag> <slot>"` (`Logic.lua:153-157`; `CONST.pickForm` at `Data.lua:12`).
  - `RUK.UpdateLock` (`Coats.lua:173-182`) sets `RUK.skill` and `RUK.pick` and writes `line2`. It sets the Lockbox icon, desaturated when there is no pick. Out of combat only, it sets the Lockbox button's macrotext.
- **Ring** (`UI.lua`)
  - `RUKRing` (`UI.lua:191-216`) has a fixed radius R=58, CORE=44, BTN=36 (L132), and a rim, disc and swirl "poison circle" (L193-201). It is positioned by `MakeMovable(f,"ring",0,-200)`.
  - `RUKCore` is a plain, non-secure Button with an icon, a fail count and a glow. It has drag forwarding only and no click handler (L202-211). Its tooltip is `RUK.KitTooltip` (L268-275).
  - `line1` (y=18) and `line2` (y=4) sit at the ring bottom (L212-213). `line1` = `CoatText(CoatPart...)`, joined with " · " (`Coats.lua:121-124`). `line2` = `LockText` (`Coats.lua:173-182`).
  - `RUK.ORBIT = {"Coat_mh","Coat_oh","Lockbox","Tea","Poisons","Flash"}` (L255). `LayoutRing` (L256-265) returns in combat and places each button at `RingPoint(i,n,R,0)` (`Logic.lua:65-68`).
  - `OrbitButton(key, secure)` creates `RUK<key>` with `SecureActionButtonTemplate` when secure (L242-252).
  - Tea, Poisons, Flash and Lockbox are created in UI inits (L323-347). Coat_mh and Coat_oh are created in a Coats init (`Coats.lua:63-76`).
  - `RUKAlert` is a plain frame, so it can show in combat (L219-226).
- **Visibility**
  - `RUK.RingVisible(fails, peek, always, inCombat, wasShown)` keeps the current state in combat. Otherwise it returns `always or peek or fails>0` (`Logic.lua:125-128`).
  - `ApplyVisibility` maps `db.peek` (alt/ctrl/shift/none) to a key-down check and calls SetShown only when the wanted state changes (`UI.lua:277-284`).
- **Kit check**
  - `RUK.KitCheck(s,o)` returns a `{key, ok, text}` list plus a fail count (`Logic.lua:91-122`).
  - Each hand adds a `coat` line (stone counts as ok) and a `spare` line.
  - `flash`, `blinding` and `tools` lines are added only when the matching spell is known. A `tea` line is added once tea has been seen. The skill line is informational and always ok.
- **Secure attributes**: every state-dependent `SetAttribute` is guarded by `not InCombatLockdown()` (`Coats.lua:98-101,181`; `UI.lua:257`). Static attributes are set once in inits.
- **Slash commands**: `/ruk` [config | probe | family | stone | ignore | stones | set | always | sound | lock | peek | reset] (`Core.lua:50-78`).
- **Tests** (`tests/run.lua`)
  - Plain Lua with an `eq` helper (L6). The sections are labelled Phase 1–5: MergeDefaults; coat status/name/text; BestRank, CoatMacro, LearnEnchant, RingPoint; KitCheck, RingVisible; PickBox, LockText, PickMacro and extraTracked (L10-111).
  - Nothing in Coats, UI, Core or Settings is tested.

## Q4: What tabbed and standalone window patterns exist?

### Findings
- **BusinessCard** (`BusinessCard/Panel.lua`)
  - The only use of real `PanelTemplates`.
  - `BusinessCardWin` is a BackdropTemplate frame, 540×560, DIALOG strata (L93-95).
  - Two `PanelTabButtonTemplate` tabs sit under the frame, with `PanelTemplates_TabResize` and `PanelTemplates_SetNumTabs(win,2)` (L115-124).
  - `SetView` stores `BC.db.view`, calls `PanelTemplates_SetTab`, then refreshes (L42). OnShow re-applies the tab (L156).
  - Each tab shows or hides its own child widgets: the list and filter bar, or the card (L160-190).
  - Position is saved to `BC.db.frames.win` on drag stop and skipped when locked (L96-104).
  - The window is added to `UISpecialFrames` (L105). There is no combat handling.
  - Rows come from `WowScrollBoxList` + `MinimalScrollBar` + `CreateScrollBoxListLinearView` (L137-145), with `SetElementInitializer("Button", InitRow)`. The ScrollBox recycles rows. `InitRow` builds a row's children once and rebinds data on each call (L45,70). Data is set with `CreateDataProvider` + `RetainScrollPosition`. Refresh is debounced by 0.1 s (L167-186).
- **TackleBox panel** (`TackleBox/Panel.lua`)
  - `TBPanel` is a BackdropTemplate frame, 320 wide, MEDIUM strata, anchored to the 1×1 `TBDock` (L24-35, L72-75). The comment says secure bars anchor to the dock, never the panel (L22-23).
  - Custom tabs: `MakeTab` creates plain Buttons with an icon, label, badge and underline (L205-220). Labels are hidden when there are 6 or more tabs (L213-215). Clicking sets `TB.db.tab` and refreshes (L220). `RenderTabs` (L229-240) builds from `TB.sections` (`{key,title,tab,icon,empty,build}`, L310).
  - Rows: `GetRow(i)` creates rows on demand inside a `UIPanelScrollFrameTemplate` and never destroys them (L149-165). `RenderPanel` shows/hides and rebinds them (L267-291). Up to 10 rows are visible, with an empty-state icon and text (L292-304).
  - Dock drag is Shift-only, refused when locked or in combat, and saved to `TB.db.frames.dock` (L38-49). There is no UISpecialFrames entry.
- **TackleBox settings** (`TackleBox/Options.lua`)
  - `TBConfig` is a BackdropTemplate frame, 460×600, DIALOG strata, toplevel, clamped, with a plain drag. Its position is not saved (L57-90).
  - It is added to `UISpecialFrames` (L65).
  - The AceConfig root uses `childGroups="tab"` with a Settings tab and a Profiles tab (AceDBOptions) (L15-53, L108-110). `TB.OpenConfig` hosts an AceGUI SimpleGroup inside the frame and releases it on hide (L87, L92-105).
  - The keybind option is disabled in combat (L43-46).
- **WUK shared skin**
  - `WUK.Skin(f,title,opts)` (`WarlockUtilityKit/UI.lua:36-93`) adds a 1px backdrop, a shade, an optional swirl, a halo, a 22px title bar, an optional close button and a 0.18 s fade-in.
  - `WUK.MakeMovable(f,key,x,y,free)` (L133-147): `free` gives a plain drag with clamping. Otherwise dragging needs Shift, an unlocked frame and no combat. Position is saved to `db.frames[key]`.
- **WUKBoard** (`Board.lua:96-172`)
  - Built lazily: Skin with close and swirl, a free drag, and a `UISpecialFrames` entry.
  - It makes a fixed pool of MAX_ROWS plain Frames up front, each with 3 `WowStyle1DropdownTemplate` dropdowns, and no scroll (L108-138).
  - `win:Sync` binds the rows to the group's warlocks, enables controls only for the lead, and runs on OnShow and GROUP_ROSTER_UPDATE (L149-185).
- **WUKSummon** (`Summon.lua:95-155`)
  - Created at init, with Shift-drag rules.
  - It holds a pool of `SecureActionButtonTemplate` rows. `UpdateSummonRows` returns early in combat (L55). The rows are re-applied by the PLAYER_REGEN_ENABLED → Refresh path (`WarlockUtilityKit/Core.lua:160`). Toggling is refused in combat (L80).
- **WUKSettings** (`WarlockUtilityKit/Settings.lua:25-83`) and **RUKSettings** (`RogueUtilityKit/Settings.lua:33-103`)
  - Both are lazy, static check/dropdown windows with a free drag and a `UISpecialFrames` entry. Every option runs through the slash handler via `Run(cmd)` (RUK L5), and `win:Sync` runs on OnShow (RUK L97-101).
  - RUK's window is 340×490 and uses `RUK.Skin` with a close button and no swirl.
- **RUK** reuses the same `MakeMovable` (`RogueUtilityKit/UI.lua:136-150`).

## Q5: How do WUK's ring views work, and how does RUK's ring differ?

### Findings
- **WUK data**
  - `WUK.VIEWS` defines party, buff and demon key lists, and `VIEW_ORDER` is {party, buff, demon} (`WarlockUtilityKit/Logic.lua:189-194`).
  - `NextView` wraps through the order; an unknown view maps to party (L196-200).
  - `ViewKeys(view, known, has)` keeps keys that are present and either in `ALWAYS` (healthstone, soulstone, armor, pet) or known (L203-211).
- **WUK tests**: NextView wrap and bogus input, and ViewKeys filtering (`WarlockUtilityKit/tests/run.lua:112-123`). SetView, LayoutRing, TINT and CIRCLE are untested.
- **WUK UI flow**
  - `strip.view="party"` (`UI.lua:304`). `CurrentKeys()` = `ViewKeys(strip.view, known, icons)` (L153).
  - `LayoutRing` returns in combat. It places the current keys at `RingPoint(i,n,radius,angle)` with alpha and mouse input tied to the radius, and hides keys from other views (L156-179).
  - `TINT` colours the core icon and `CIRCLE` colours the rim and disc for each view (L218-225).
  - `SetView` does nothing in combat or when the view is unchanged. Otherwise it sets the view, resets the radius to 0 so the ring re-blooms, repaints, lays out and animates (L230-241).
  - The collapsed ring resets to party in `Step` (L201). `CombatFreeze` on PLAYER_REGEN_DISABLED forces party and a static layout (L244-250, L350).
  - The core `WUKStone_shard` is secure with a nil macro. An OnClick hook calls `SetView(NextView(...))` (L315, L337-341), and its tooltip hints at the next view (L292-295).
- **RUK differences**
  - RUK has no views: no matches for SetView, NextView, ViewKeys or VIEWS in `RogueUtilityKit/`.
  - It has one fixed `ORBIT` list (`UI.lua:255`) at a fixed radius and angle 0, with no animation, collapse or spin (L256-265).
  - The core is a plain Button with no click handler (L202-211).
  - `RingPoint` has the same form as in WUK (`Logic.lua:65-68` vs `WarlockUtilityKit/Logic.lua:183-186`).
  - There is no CombatFreeze equivalent. The PLAYER_REGEN_DISABLED handler in RUK is probe-only (`Probe.lua:175`).

## Q6: How are SavedVariables defaulted, versioned and migrated in RUK and TackleBox?

### Findings
- **Shared pattern**
  - Each addon has its own pure `MergeDefaults(sv, defaults)`: a non-table becomes `{}`, nested tables are recursed into, and a value is filled only when it is nil, so a saved `false` survives. Keys are never removed (`RogueUtilityKit/Logic.lua:4-11`, `TackleBox/Logic.lua:3-10`).
  - Defaults are merged in ADDON_LOADED, which runs before PLAYER_LOGIN, and the globals are reassigned. That makes them safe when SavedVariables load as nil, per the comment at `RogueUtilityKit/Core.lua:25`.
  - No code references ForeverSVFix. It appears only in a comment at `BusinessCard/Core.lua:24`.
- **RUK** (`RogueUtilityKit/Core.lua:17-29`)
  - The comment reads "version 1. Bump + migrate here on schema change". `version=1` is stored but never read, and no migration exists.
  - Account-wide `RUK.db` keys:

    | Key | Default |
    |---|---|
    | `version` | 1 |
    | `locked` | false |
    | `shown` | true (unreferenced) |
    | `frames` | {} (`UI.lua:145`) |
    | `lastProbe` | {} |
    | `minimapAngle` | 160 |
    | `warnMin` | 5 |
    | `warnCharges` | 10 |
    | `sound` | false |
    | `spare` | 2 |
    | `flash` | 2 |
    | `blinding` | 1 |
    | `always` | false |
    | `peek` | "alt" |

    `probeGrace` is set at runtime only (`Probe.lua:169,185`).
  - Per-character `RUK.char` keys:
    - `enchants` = {}
    - `ignore` = {mh=false, oh=false}
    - `stoneOn` = false
    - `teaSeen` = false
    - `pref` = {mh={family="instant", stone="sharpening"}, oh={family="crippling", stone="sharpening"}}
  - Tests: only two MergeDefaults assertions (`tests/run.lua:11-12`).
- **TackleBox** (`TackleBox/Core.lua:17-44`)
  - ADDON_LOADED runs four steps:
    1. `TackleBoxDB = TB.MigrateDB(TackleBoxDB)`.
    2. AceDB `New(..., DEFAULTS, true)`, which uses the shared "Default" profile.
    3. `TB.db` / `TB.global` are set.
    4. The per-character table is merged with plain `MergeDefaults`.
  - `TB.ApplyProfile` re-points `TB.db` when the profile changes and re-places frames, pins and the panel (L34, L38-44). `TB.global` is not re-pointed.
  - `TB.MigrateDB` (`Logic.lua:12-21`) passes through nil, AceDB-shaped data, and data without `version`. It splits a flat v2 table: `GLOBAL_KEYS` {pools, lastProbe, cvarBackup} go to `global`, the rest go to `profiles.Default`, and `version` is dropped.
  - Profile keys: `locked`, `shown`, `frames`, `minimapAngle`, `tab`, `flash`, `expanded`, `pins{map,minimap}`, `detect`, `lureAlert`, `lureMode`, plus `castKey` at runtime.
  - Global keys: `pools`, plus `lastProbe` and `cvarBackup` at runtime.
  - Character keys: `catches`, plus `weapons` at runtime.
  - Tests: MergeDefaults, MigrateDB nil and passthrough, and a full flat→AceDB split that keeps `false` and drops `version` (`TackleBox/tests/run.lua:11-19`). AceDB itself is not exercised.
- **WUK**: same shape as RUK, with no version and no migration (`WarlockUtilityKit/Core.lua:19-28`). BusinessCard nils a removed key in an ad hoc way (`BusinessCard/Core.lua:27`).

## Q7: How are RUK's coat preferences chosen and applied today?

### Findings
- **Where values live**: preferences are in `RUK.char` (per character); warnings and ring options are in `RUK.db` (`Core.lua:18-21`).
- **Choosing**
  - `UpdateCoatButtons` (`Coats.lua:79-103`) reads `RUK.char.pref[hand]` (L84) and sets `b.item = BestRank(DATA.poisons[pref.family], counts)` (L91). `BestRank` returns the highest rank with count > 0 (`Logic.lua:71-77`).
  - `b.stone = char.stoneOn and BestRank(DATA.stones[pref.stone], counts)` (L92).
- **Applying**
  - Both coat buttons have `type1` and `type2` = "macro" (`Coats.lua:66`).
  - Out of combat, they get `macrotext1 = CoatMacro(b.item, slot)` and `macrotext2 = CoatMacro(b.stone, slot)`. Both are nil when the hand is "skip" (L98-101).
  - `CoatMacro` = `"/use item:<id>\n/use <16|17>"` (`Logic.lua:80`; `SLOT` at `Coats.lua:45`).
  - The tooltip shows the stone line and an "apply stone first" hint only when `stoneOn` (`Coats.lua:48-61`).
- **Enchant learning**
  - PreClick (button-up only) stores `RUK.pending[hand] = {item, t, prevID}` (`Coats.lua:67-72`).
  - The next update calls `LearnEnchant(char.enchants, p, coat.enchantID, now)`, which writes `map[newID]=item` if the ID changed within 3 s (`Coats.lua:86-90`; `Logic.lua:83-89`).
  - `EnchantItem` prefers learned entries over `DATA.enchantSeed` {323=6947, 22=3775, 40=2862} (`Logic.lua:32`; `Data.lua:33`). A stone item gives status "stone" (`Coats.lua:21`; `Logic.lua:22`).
- **Ignore**: `char.ignore[h]` → `CoatStatus` "skip" (`Coats.lua:117`; `Logic.lua:19`). A skipped hand is removed from line1, has its macrotext cleared, is desaturated and is left out of KitCheck (`Logic.lua:105`). A hand with no weapon is also "skip" (`Coats.lua:5-10`; `Logic.lua:14`).
- **Settings**
  - Each hand has a family dropdown (`DATA.families`), a stone dropdown {sharpening, weight} and an "ignore" check. There is also a "Right-click applies a stone" check (`Settings.lua:42-54`).
  - Dropdowns use `WowStyle1DropdownTemplate` + `SetupMenu` + `CreateRadio` (L22-31). Changes go through `Run("family|stone|ignore|stones ...")` to the slash handler (`Core.lua:57-64`).
- **Readers**
  - `pref`: `Coats.lua:56,58,84`; `UI.lua:304` → `KitCheck` (`Logic.lua:108-109`); `Settings.lua:45,47`.
  - `ignore`: `Coats.lua:117`; `Settings.lua:48`.
  - `stoneOn`: `Coats.lua:57,69,92`; `Settings.lua:53`.
  - `enchants`: `Coats.lua:19,53,88,122`.
  - No named presets or loadouts exist anywhere in the repo. TackleBox's AceDB profiles are the only named-settings mechanism (Q6).

## Cross-Cutting Observations
- **One table per addon**: every addon uses `local ADDON, X = ...`. Pure logic lives in `Logic.lua` and is the only part covered by the plain-Lua `tests/run.lua`.
- **Init and refresh**: `X.On(event, fn)` dispatch, `X.inits` run at PLAYER_LOGIN, and `X.refreshers` coalesced through a 0.1 s pending refresh (RUK, WUK and TackleBox follow the same shape).
- **Settings**: settings windows route every change through the slash handler (`Run(cmd)` → `SlashCmdList`), so each option has a slash equivalent.
- **Frame positions**: saved as `db.frames[key] = {p, rp, x, y}` through `MakeMovable` (WUK/RUK) or custom drag code (TackleBox, BusinessCard).
- **Combat**: secure attributes, layout and visibility changes are skipped under `InCombatLockdown()` and re-applied on PLAYER_REGEN_ENABLED → Refresh.
- **Secret values**: values are guarded with a `Secret(v)` check before comparison (TackleBox `TB.Secret`, RUK `ReadSkill` and `IsLocked`).
- **Libraries**: only TackleBox embeds libraries (LibStub, CallbackHandler, Ace3, HereBeDragons). RUK, WUK and BusinessCard embed none.

## Open Areas
- No in-game record exists for soft-interact, tooltip text or spell/loot events when the player targets or opens a lockbox, footlocker or other locked world object (R8 not run).
- Whether HereBeDragons' bundled version resolves Forever's map IDs for zones outside the ones TackleBox has used was not checked.
- `Probe.lua` was only grepped, not read in full.
