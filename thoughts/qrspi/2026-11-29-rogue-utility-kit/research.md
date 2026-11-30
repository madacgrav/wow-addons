# Research Findings

All paths are relative to `D:\Source\wow-addons`. Abbreviations: WUK = WarlockUtilityKit, TB = TackleBox, WCK = WarlockCombatKit, BC = BusinessCard, PP = ProfessionPlanner.

## Q1: How is WarlockUtilityKit's ring UI built, and how do its secure buttons handle combat?

### Bootstrap
- `WUK.On(event, fn)` is a single event frame that keeps a list of handlers per event (`WarlockUtilityKit/Core.lua:10-17`).
- Each file appends closures to two lists, `WUK.inits` and `WUK.refreshers` (`Core.lua:3`).
- `ADDON_LOADED` merges the saved variables with their defaults (`Core.lua:22-28`).
- `PLAYER_LOGIN` is the only place frames get created (`Core.lua:151-158`):
  - it returns early for non-warlocks;
  - it sets `WUK.active` and runs `ScanSpells`, which fills `WUK.known`;
  - it runs every init in toc order, then calls `WUK.Refresh()`.
- `WUK.Refresh` (`Core.lua:145-149`) rescans bags and then runs every refresher.
  - It fires on `BAG_UPDATE_DELAYED`, `PLAYER_REGEN_ENABLED`, `SPELLS_CHANGED`, `UNIT_AURA` (player) and `UNIT_PET` (`Core.lua:159-163`).
  - It has no debounce.

### Frames (created by inits at PLAYER_LOGIN)
- **Strip.** `WUKStrip` is a plain Frame (`UI.lua:298-351`).
  - Constants: `R=58, CORE=44, BTN=36, LABELS=30` (`UI.lua:10`).
  - State: `angle`, `radius`, `targetRadius`, `view="party"` (`UI.lua:303-304`).
- **Ring art.** Three masked textures built by `Disc()`: `rim`, `disc` and `swirl` (`UI.lua:182-188, 306-309`). The swirl has a looping Rotation animation (`UI.lua:310-312`).
- **Core badge.** This is the "shard" button: 44 px, frame level +3 so it sits above the orbit (`UI.lua:314-318`).
  - Any click cycles the view through a HookScript (`UI.lua:337-341`).
  - `StoneMacro` returns nil for the shard, so the core has no macro (`Logic.lua:27`).
- **Orbit buttons.**
  - Four stone buttons, `WUKStone_<kind>`, built as `Button` + `SecureActionButtonTemplate` (`UI.lua:314-342`). Each has glow, icon, count text, a shine animation and a tooltip.
  - `WUKArmorButton` and `WUKPetButton` (`Prep.lua:4-12, 28-36`).
  - Seventeen `WUKSpell_<key>` buttons, hidden at creation (`Prep.lua:62-72`).
  - All are registered in `strip.icons` with `RegisterForClicks("AnyUp","AnyDown")`.
- **Text lines.**
  - `strip.stone` is anchored at BOTTOM 0,20 (`UI.lua:343-344`). A 1 s ticker writes "Soulstone: <target> m:ss" into it (`Prep.lua:53-56`).
  - `strip.assign` is anchored at BOTTOM 0,6 (`UI.lua:345-346`). A Board refresher writes into it (`Board.lua:190-195`).

### Views and redraw
- `WUK.VIEWS` defines three views (party, buff, demon). Each lists its orbit keys clockwise from 12 o'clock (`Logic.lua:189-194`). `NextView` cycles through them (`Logic.lua:196-200`).
- `ViewKeys` keeps a key if it is always shown, or if its spell is known (`Logic.lua:203-211`).
- `WUK.SetView` (`UI.lua:230-241`):
  - returns if in combat or if the view is unchanged;
  - sets `radius=0`, tints the core (`TINT`, `UI.lua:218`) and repaints the circle (`CIRCLE`, `UI.lua:220-228`);
  - calls `LayoutRing()` and `Animate()`, so the ring re-blooms from the centre.
- `WUK.LayoutRing` (`UI.lua:156-179`):
  - opens with `if InCombatLockdown() then return end`;
  - places each button at `RingPoint(i,n,radius,angle)` (`Logic.lua:183-186`);
  - sets alpha to `radius/R` and calls `EnableMouse(radius>0)`;
  - hides only buttons that are not in the current view (`UI.lua:169-171`).
- The stone refresher (`UI.lua:353-371`) updates icon, desaturation, alert, count text and shine for each stone, then calls `LayoutRing(); Animate()`.
- Collapsed state means alpha 0 plus `EnableMouse(false)`. The buttons stay shown and stack under the core because of frame levels (`UI.lua:166, 318`).

### Bloom animation
- The strip's OnUpdate runs `Step` (`UI.lua:197-211`). `Animate` installs that OnUpdate only out of combat (`UI.lua:214-216`).
- `BLOOM=0.2` s is the time for a full radius change. `SPIN=6` °/s advances the angle when `db.spin` or `db.collapse` is set (`UI.lua:190, 202-208`).
- `Target()` returns 0 only when `db.collapse` is set, the player is out of combat and the mouse is not over the strip. Otherwise it returns R (`UI.lua:193-195`).
- `Step` removes the OnUpdate once idle (`UI.lua:210`). If the ring is collapsed at radius 0 in a non-party view, it resets to party (`UI.lua:201`).

### Secure attributes
- Nothing is created at file load. All secure buttons are created in PLAYER_LOGIN inits.
- `type` is set once, at creation:
  - stones use `type="macro"`;
  - the healthstone uses `type1="macro"` so right-click stays free for the trade hook (`UI.lua:321, 332-336`);
  - armor, pet and spell buttons use `type="macro"` (`Prep.lua:8, 32, 64`);
  - summon rows set `type1` and `ctrl-type1` (`Summon.lua:117`).
- `macrotext` is the only attribute that changes. It is rewritten in refreshers, guarded by `if not InCombatLockdown()`:
  - stones: `UI.lua:365-368`;
  - armor, pet and spell buttons: `Prep.lua:19, 43, 77`;
  - summon rows: `Summon.lua:60-61`.
- `WUK.StoneMacro` (`Logic.lua:26-36`) builds the stone macros:
  - `/use item:ID`;
  - for the soulstone, `/use [@target] item:ID`, or `[help]…; [@player]…` when there is no stored target;
  - `/cast <create spell>` when the stone isn't held;
  - nil otherwise.

### Combat lockdown
- There are no pending flags. Deferred work happens because `PLAYER_REGEN_ENABLED` triggers `WUK.Refresh`, which re-applies everything (`Core.lua:160`; comments at `Summon.lua:55, 92`).
- `WUK.CombatFreeze` runs on `PLAYER_REGEN_DISABLED`, before lockdown starts (`UI.lua:243-250, 350`). It forces the party view, stops the OnUpdate, sets the ring to full open, and lays it out. The ring therefore enters combat open, with mouse input enabled.
- Showing and hiding:
  - `/wuk show|hide` is refused in combat (`Core.lua:252`), and so are other toggles (`Core.lua:264, 269`).
  - `ApplyShown` itself has no combat check (`UI.lua:149-151`).
  - The summon panel refuses to open in combat (`Summon.lua:80`).
- Moving needs Shift held, `not db.locked` and `not InCombatLockdown()` (`UI.lua:137`).
- `Dock.lua:7` returns in combat. Its SetPoint hook defers with `C_Timer.After(0)` (`Dock.lua:17-26`).
- Glow, alert and shine are texture animations, so they keep running in combat (`UI.lua:252-267`).
- Position is saved as `db.frames[key] = {point, relPoint, x, y}` on drag stop (`UI.lua:139-143`) and restored at creation (`UI.lua:144-146`). The table lives in `WarlockUtilityKitDB.frames` (`Core.lua:19`).

## Q2: How does TackleBox read weapon temporary enchants?

### Findings
- Only the global `GetWeaponEnchantInfo()` is called, in two places: `TackleBox/Actions.lua:196` and `TackleBox/Core.lua:177`.
  - No code calls `C_Item.GetWeaponEnchantInfo` or `C_PaperDollInfo.GetTemporaryEnchantmentInfo`.
  - `C_Item.GetWeaponEnchantInfo` appears only in the 1.60.1 API diff notes (`thoughts/qrspi/2026-10-21-forever-fishing-addon-gaps/research.md:84`).
- **Return values.** Only the first return is used: a boolean meaning "the main hand has a temp enchant". Expiration, charges, enchant ID and every off-hand return are never read.
  - `Core.lua:172` carries the comment "the expiry time is unverified on Forever".
  - Any temp enchant counts. No ID is compared.
- **Hands.** Only the main hand is checked.
  - `GetInventoryItemID("player", 16)` (`Core.lua:179`).
  - The lure macro is `/use item:<id>\n/use 16` (`Actions.lua:107`).
  - Slot 17 is only snapshotted for swapping back, never checked for an enchant (`Actions.lua:182`).

### Trigger chain
1. `UNIT_INVENTORY_CHANGED` is filtered to `u == "player"` (`Core.lua:69`) and calls `TB.Refresh`.
2. `TB.Refresh` (`Core.lua:45-53`) debounces:
   - it returns if `not TB.active` or a refresh is already pending;
   - otherwise it sets `pending` and schedules `C_Timer.After(0.1)`;
   - when that fires it runs `TB.ReadSkill()` and then every refresher.
3. Other callers of `TB.Refresh` (`Core.lua:55-69, 80-81`): PLAYER_LOGIN, SKILL_LINES_CHANGED, PLAYER_REGEN_ENABLED, BAG_UPDATE_DELAYED, BANKFRAME_OPENED, PLAYERBANKSLOTS_CHANGED, ZONE_CHANGED_NEW_AREA, UNIT_AURA (player only), BAG_UPDATE_COOLDOWN.
4. Refresher 1 is the fishing bar (`Actions.lua:178-198`). Only while a pole is equipped (`Actions.lua:166-171`), it calls `TB.PickLure(lures, counts, (GetWeaponEnchantInfo()), skill)`.
   - `PickLure` returns nil if the enchant flag is set (`Logic.lua:197-211`).
   - `Apply()` then redraws the bar. It is skipped in combat (`Actions.lua:96`).
5. Refresher 2 is `TB.CheckLure` (`Core.lua:192-199`).
   - `ReadLureState` (`Core.lua:176-180`) returns nil on `TB.Secret(has)`, which keeps the previous state. Otherwise it returns `{item=slot16 id, pole=bool, lure=bool}`.
   - `TB.LureExpired(prev,cur)` (`Logic.lua:303-305`) is true only when the previous state had a lure, the current one doesn't, the pole is still equipped and it is the same item. It is tested at `tests/run.lua:187-192`.
   - `TB.LureAlert` (`Core.lua:182-190`) uses `pcall(RaidNotice_AddMessage…)`, falls back to `UIErrorsFrame`, then prints, flashes if the option is on, and plays a sound.
6. `WEAPON_ENCHANT_CHANGED` calls `TB.CheckLure` directly (`Core.lua:200`), with no debounce and no unit argument.
7. A 5 s ticker created in inits calls `CheckLure` only while the last state had both a lure and a pole (`Core.lua:202-204`).

### Login and reload
- `PLAYER_LOGIN` (`Core.lua:55-59`) sets `TB.active`, runs the inits and calls `Refresh`. The first read therefore lands about 0.1 s after login.
- `lureState` starts as nil, so the first read never raises an alert.
- There is no PLAYER_ENTERING_WORLD handler in addon code; only inside the HereBeDragons libs. There is no other login delay.

### Notes in `thoughts/`
- `GH-22-forever-fishing-addon/probe-results.md` has no output for `GetWeaponEnchantInfo`. It records:
  - lure items are class 0/8 consumables (`:12`);
  - a "Fishing Lure" aura, 1277246 (`:111`).
- In the `2026-11-24-tacklebox-lure-expiry-alert/` folder:
  - `research.md` records that the enchant ID is unchecked (`:29-30`), and that it is unverified whether WEAPON_ENCHANT_CHANGED fires on expiry on Forever (`:102`);
  - `design.md:49, 81-83` lists unknowns: the expiry return, the secret status in combat, and read glitches during a pole swap.
- No recorded in-game values for this API exist anywhere in the repo.

## Q3: How are items counted, bag items used by secure buttons, and the trade window filled?

### Counting by item ID
- TB uses `C_Item.GetItemCount(id)` (bags only) at `Actions.lua:126, 194, 201, 216-221` and `Panel.lua:335-336`.
- `TB.CountItems` uses `GetItemCount(id, true)`, which includes the bank. Its comment reads "PP probe: works on Forever" (`TackleBox/Core.lua:90-94`).
- TB's `BagItems()` loops `bag=0..NUM_BAG_SLOTS` with `GetContainerNumSlots`/`GetContainerItemID` and collects `{id, classID, subID, bag, slot, link}`. It is used to find the pole and weapon, not to count (`Actions.lua:152-164`).
- `WUK.ScanBags` (`WarlockUtilityKit/Core.lua:30-44`):
  - loops bags `0..NUM_TOTAL_EQUIPPED_BAG_SLOTS` using `C_Container.GetContainerItemInfo`;
  - classifies items by **name** through `WUK.ClassifyItem(info.itemName or C_Item.GetItemInfo(id))`;
  - sums `stackCount` and remembers the first `ids[kind]` and `slots[kind]={bag,slot}`;
  - does not scan the bank.
- PP:
  - `ScanContainers` sums `stackCount` per `itemID` (`ProfessionPlanner/Core.lua:91-99`);
  - `PP.Have` scans bags up to `Enum.BagIndex.ReagentBag` and adds the cached `PP.char.bank` (`:101-105`);
  - `ScanBank` reads `CharacterBankTab_1..9` only while the bank is open (`:108-116`).
- BC calls `C_Item.GetItemCount(itemID, true)` for tooltip colouring (`BusinessCard/Card.lua:152-155`).
- No addon registers `BAG_UPDATE`; all of them use `BAG_UPDATE_DELAYED`:
  - TB: `Core.lua:65`, debounced;
  - WUK: `Core.lua:159`, not debounced;
  - PP: `Core.lua:185`, debounced in `Panel.lua:137`.

### How counts drive button state
- WUK (`UI.lua:353-371`):
  - `SetDesaturated(count==0)`;
  - the count is shown as text;
  - an alert shows at 0 when the create spell is known;
  - the shine plays on a 0→>0 change;
  - buttons are never hidden because of a count.
- TB `Apply` (`Actions.lua:95-150`):
  - `Hide()` when the action is nil;
  - desaturated with alpha 0.5 when not usable, and `type` is set to nil (`:101-102, 125`);
  - count text from `GetItemCount`;
  - the bar shows if `n>0 and db.shown`.

### Secure use of items and slots
- TB `TBAction_<key>` buttons are created at `Actions.lua:12`. Attributes are set only out of combat (`:96`):
  - pole: `type=macro`, `/equip item:<id>` (`:103-104`);
  - lure: `type=macro`, `/use item:<id>\n/use 16`, which uses the item and then applies it to slot 16 (`:107`);
  - water and camp: `type=item`, `item="item:<id>"`. For camp the first click opens a placement cursor and the second places it, per probe run 7B (`:111-112`);
  - camp craft: `type=nil` plus a PostClick that runs `C_TradeSkillUI.OpenTradeSkill(356)`. The comment says `/cast` and `type=spell` do not craft, per probe run 7 (`:109-110, 121`);
  - fallback: `type=spell` (`:114`).
- No code uses a `target-slot` attribute. It appears only in notes about FishingBuddy (`thoughts/.../2026-10-21-forever-fishing-addon-gaps/research.md:126`).
- The `TBCastKey` hidden secure button is bound at runtime with `SetOverrideBindingClick` (`Actions.lua:53, 87-89`).
- WUK stone buttons use the macros from `StoneMacro` (see Q1).

### WUK Trade.lua
- **Right-click path.** Right-clicking the healthstone runs `WUK.TradeHealthstone` (`Trade.lua:13-24`, hook at `UI.lua:332-336`).
  - It checks: not in combat; the target is a friendly player and not self; `CheckInteractDistance("target",2)`; at least one healthstone.
  - It sets `hsQueue[name]=time()`, then calls `InitiateTrade("target")`.
- **Whisper path.** `CHAT_MSG_WHISPER` runs `IsHealthstoneRequest` (`:27-33`).
  - It replies once per requester (TTL 600 s): READY or EMPTY.
  - It queues the requester.
- **Trade window opens.** On `TRADE_SHOW` (`:34-43`):
  - the partner comes from `UnitName("NPC")`, passed through Ambiguate "none"; it returns if the name is nil or secret;
  - it needs a fresh queue entry, a known slot and an empty cursor;
  - it then calls `C_Container.PickupContainerItem(bag,slot)` and `ClickTradeButton(1)` if that exists, else prints a hint;
  - it never references `TradeFrame`.
- **Completion.** `UI_INFO_MESSAGE == ERR_TRADE_COMPLETE` clears the queue entry (`:44-46`). `TRADE_CLOSED` clears `tradingWith` after 1 s (`:47`).

## Q4: How do WUK Comm, Board and Settings work?

### Comm.lua (37 lines)
- **Prefix.** `PREFIX="WUKB"` (`Comm.lua:2`). `RegisterAddonMessagePrefix` is called in an init (`:26-27`), so only warlocks register it.
- **Version.** The first `|` field is `PROTO="1"` (`Logic.lua:137`). `Decode` drops any message whose version differs (`Logic.lua:152`). There is no negotiation.
- **Format** (`Logic.lua:141-160`).
  - `Encode(kind,...)` joins with `|`; nil or "" becomes `-`.
  - Message kinds: `L|rev` (lead claim), `A|rev|warlock|curse|mark|ss` (assignment row), `R` (sync request), `E|rev` (end of sync).
  - `Decode` checks the field count and calls tonumber on numeric fields.
- **Queue.**
  - `WUK.Send` enqueues only when `Channel()` is non-nil and fewer than 64 messages are queued (`Comm.lua:24`).
  - A 0.25 s ticker calls `Flush` (`:28`). `Flush` sends one message, then `nextSend=now+0.5` (`:9, 16`).
  - Success means the send returned `0` or `true` (`:15`).
  - On failure:
    - the backoff is `min(30, 2^failures)`;
    - a one-time warning prints "board sync unavailable (code N)" (`:17-19`);
    - after three failures the whole queue is wiped (`:20`).
- **Channels.** `RAID` if `IsInRaid()`, `PARTY` if `IsInGroup()`, otherwise nil (`:5-7`). It never uses GUILD, WHISPER or INSTANCE_CHAT. A nil channel at flush time wipes the queue (`:12-13`).
- **Combat.** There are no combat checks. Instance lockdown shows up as a failed send (the comment cites code 11, `:17`) and goes through the backoff.
- **Receive** (`:29-35`).
  - `CHAT_MSG_ADDON` checks the prefix, rejects `Secret(text)` or `Secret(sender)`, applies `Ambiguate(sender,"none")` and drops the player's own messages.
  - It then calls `Decode` and `WUK.OnBoardMessage`.

### Board.lua
- **State.** `WUK.board = {lead, rev, rows}` (`Board.lua:6`).
- **Message handling** (`OnBoardMessage`, `:56-70`):
  - `L` is accepted from the current lead, or when `rev > board.rev` (`Logic.lua:162`);
  - `A` is accepted from the lead when `rev >= board.rev` (`Logic.lua:163`);
  - `R` makes the lead run `SendFullBoard` (L, then each A, then E; `:47-52`);
  - `E` is ignored.
- **Revisions.**
  - `NextRev = max(time, rev+1)` (`Logic.lua:135`).
  - Only the lead can call `SetAssignment`; the first edit claims the lead (`Board.lua:23-40`).
- **Persistence.** `WUK.char.board` is written only by the lead (`:13-16`).
  - It is restored on init only when the player is in a group, followed by `RequestSync` (`:176-178`).
  - On `GROUP_ROSTER_UPDATE`, leaving the group resets the board and joining sends R (`:180-187`).
- **Window** (`:96-164`).
  - Up to 10 warlock rows, each with Curse, Banish raid-mark and Soulstone dropdowns. Only the lead's dropdowns are enabled.
  - A "Lead:" line, plus Take lead, Sync and Announce buttons.
  - `Announce` sends to RAID_WARNING, RAID or PARTY at 0.3 s spacing, or prints when ungrouped (`:72-81`).
- **What it lacks.** There is no hello or version handshake, no peer roster and no expiry of stale data.

### Compared with BusinessCard/Comm.lua (95 lines)
- **Same skeleton:** a 64-message queue, a 0.25 s ticker, the same Secret and Ambiguate guards, `PROTO="1"` (`BusinessCard/Comm.lua:56-60`, `Logic.lua:118`).
- **Differences:**
  - each queued item is `{msg, ch, to}`, and the addon uses GUILD and WHISPER (`:30, 37, 63, 81`);
  - it waits 1 s after a whisper and 0.5 s otherwise (`:12`);
  - on failure codes 3, 8 or 11 it keeps the message and backs off; any other failure drops just that message (`:13-15`);
  - a `commOff` flag covers trial accounts (`:49-54`);
  - each sender gets at most one answer per 30 s (`:40-47`);
  - guild broadcasts are debounced by 10 s (`:34-38`);
  - peer cards are stored with `at` timestamps, and `SeenPrune` runs at init (`:55`).

### Settings.lua (123 lines)
- **Window.** A lazy `WUKSettings` frame, 320×336, DIALOG strata, `BackdropTemplate`. It is movable and listed in `UISpecialFrames` so Escape closes it (`Settings.lua:25-30`). `/wuk config` opens it (`Core.lua:258`).
- **Checkboxes.** A `Check(parent,label,y,get,onClick)` helper builds them on `UICheckButtonTemplate` (`:14-23`). Sections:
  - Strip & ring: show, spin, collapse, dock (`:34-40`);
  - Frames: lock (`:64-65`).
- **Pet dropdown.** `DropdownButton` + `WowStyle1DropdownTemplate` + `SetupMenu`/`CreateRadio` (`:53-61`).
- **Buttons.** Reset, Board and Summon (`:67-69`).
- **Applying options.** Every control goes through `Run(cmd)`, which calls `SlashCmdList.WARLOCKUTILITYKIT(cmd)` (`:5`).
  - The slash handler mutates `WUK.db`/`WUK.char` and then calls `ApplyShown`, `ApplyDock` or `Refresh` (`Core.lua:249-272`).
  - Each checkbox re-reads its stored value after the click, so a toggle blocked in combat flips back.
  - `win:Sync()` runs on OnShow (`:71-76`).
- **Minimap button.** `WUKMinimapButton` is placed at `db.minimapAngle` and can be dragged (`atan2`). Left click opens settings; right click opens the board (`:85-122`).

## Q5: How does TackleBox store and show location data?

### Static data
- `TackleBox/Data.lua` has no coordinates, uiMapIDs or area IDs.
- `pools` (`Data.lua:41-55`) is an array of 13 entries `{key, name (exact tooltip title), loot, icon}`.
- `zones` and `spots` are keyed by zone **name** (`:58-82`).
- Provenance comment at `:39`: "warcraft.wiki.gg … WarcraftTavern … Forever placement unverified".

### Learned data
- Locations are learned at runtime into `TackleBoxDB.pools[uiMapID] = { {x, y, t=poolKey, n, last} }` (`Core.lua:17-20`).
  - x and y are 0–1 zone coordinates, never 0–100.
  - A map's list is created on first learn (`Core.lua:243`).
- No area-ID to uiMapID conversion exists. The map ID comes from `HBD:GetPlayerZonePosition()`.
- **Learning.** On `UNIT_SPELLCAST_CHANNEL_START` the addon captures `{key,x,y,map,facing}` (`Core.lua:223-233`). `TB.LearnPool` (`:235-248`) then:
  - offsets the point 15 yd along facing, using `HBD:GetZoneSize` (`Logic.lua:269-271`);
  - calls `TB.MergePool` (`Logic.lua:274-284`). A same-type point within 15 yd is running-averaged and gets `n+1`; anything else is appended.
  - Constants are at `Core.lua:144`.
- **Position.** `TB.PlayerPos` wraps `HBD:GetPlayerZonePosition()` and returns nil when x is secret (`Core.lua:217-221`).
  - Raw `C_Map.GetBestMapForUnit` and `GetPlayerMapPosition` appear only in the probe (`Core.lua:343-352`).
- **Distance.**
  - `Yards` = `sqrt(((dx)*w)^2+((dy)*h)^2)` (`Logic.lua:266`).
  - `TB.NearestPools` sorts by distance and keeps the nearest 10 (`:286-292`).
- **Waypoint** (`TB.Waypoint`, `Core.lua:250-254`):
  - checks `C_Map.CanSetUserWaypointOnMap` and prints a message if it is false;
  - otherwise calls `C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(map,x,y))` and `C_SuperTrack.SetSuperTrackedUserWaypoint(true)`;
  - its only caller is the Spots row click (`Panel.lua:391`).

### HereBeDragons
- Toc load order: LibStub, CallbackHandler-1.0, HBD-2.0, HBD-Pins-2.0, then the addon files (`TackleBox.toc:9-18`).
- The addon gets the libraries with `TB.HBD = LibStub("HereBeDragons-2.0")` (`Core.lua:143`) and `LibStub("HereBeDragons-Pins-2.0")` (`Map.lua:3`).
- The HBD-2.0 version is MINOR 35 (`HereBeDragons-2.0.lua:3-9`).
- `.luacheckrc:4-7` whitelists `HBD_PINS_WORLDMAP_SHOW_PARENT`.
- `Map.lua` (51 lines):
  - frames are pooled, with a tooltip showing "seen Nx" (`:8-24`);
  - `TB.Pins.Refresh` (`:34-45`) removes all pins, then calls `AddWorldMapIconMap(..., HBD_PINS_WORLDMAP_SHOW_PARENT)` when `db.pins.map` is on, and `AddMinimapIconMap` for the current map only when `db.pins.minimap` is on;
  - the `PlayerZoneChanged` callback triggers a refresh (`:47-50`).
- **Spots tab** (`Panel.lua:379-398`).
  - With no map position it shows "No map position here".
  - Otherwise it shows "Nearby pools": up to 10 rows of `name`, `N yd - seen Nx`, hint "Click: set waypoint".
  - Below that are "Best spots" from `TB.SpotsRows` (`Logic.lua:243-264`).
  - A 2 s ticker refreshes the tab while it is visible (`Core.lua:256-258`).

### Credits and licences
- Root `LICENSE` is GPLv3.
- `TackleBox/Libs/HereBeDragons/LICENSE.txt:1-3` is a note written in the repo: HBD 2.18 by Nevcairiel, BSD per the library's TOC and CurseForge; upstream ships no licence file. The BSD text follows.
- `Libs/CallbackHandler-1.0/LICENSE.txt:1` has the Ace3 copyright.
- `Libs/LibStub/LibStub.lua:1-2` has a public-domain header. There is no licence file.
- `TackleBox/README.md:121` has a "Libraries" section listing all three, with "licence texts in `Libs/`".
- `TackleBox/README.md:114-115` credits warcraft.wiki.gg and WarcraftTavern for data, noting that Forever placement is unverified.
- `TackleBox/CHANGELOG.md:42` records when the libraries were embedded.
- No other README, CHANGELOG, toc or `docs/index.html` contains credit or licence text.

## Q6: What skeleton conventions do the addons share?

### Toc
- Every toc has: `Interface: 16001`, Title, Notes, Version, IconTexture, `SavedVariables: <Addon>DB`, `SavedVariablesPerCharacter: <Addon>CharDB` (`WarlockUtilityKit.toc:1-7`, `TackleBox.toc:1-7`).
- File order is Data (when the addon has one), then Logic, Core, and UI files:
  - WUK: Logic, Core, UI, Prep, Summon, Trade, Comm, Board, Dock, Settings (`WarlockUtilityKit.toc:9-18`). There is no Data.lua;
  - WCK: Data, Logic, Core, UI, Actions, Panel, Rotation, Settings;
  - BC: Data, Logic, Core, Comm, Skin, Panel, Card;
  - PP: Data, Logic, Core, Panel, plus `## OptionalDeps: Auctionator, QuestieDB` (toc `:8`);
  - only TB lists Libs.
- `Bindings.xml` is not listed in any toc. WCK and BC each have one in the addon folder.

### Namespace and file split
- Every file starts with `local ADDON, NS = ...`, where NS is TB, WCK, WUK, BC or PP.
- `Data.lua` holds static tables as `NS.DATA`.
- `Logic.lua` holds pure functions with no WoW API. Every addon has the same `MergeDefaults` (`TackleBox/Logic.lua:3-10`, `WarlockUtilityKit/Logic.lua:16`).
- `Core.lua` holds the Secret guard, `Print`, the event dispatcher, defaults, ADDON_LOADED, the probe, the slash command, and the `inits`/`refreshers` lists that PLAYER_LOGIN runs (`TackleBox/Core.lua:3, 55-59`).

### Defaults
- `ADDON_LOADED` follows one pattern: `XDB = NS.MergeDefaults(XDB, DEFAULTS)`, the same for CharDB, then `NS.db, NS.char = …`. The comment calls it "nil-safe: the Forever beta loader bug…".
  - TB: `Core.lua:19-29`; WCK: `:23-33`; BC: `:18-29`; WUK: `:22-26`.
- Variations:
  - TB has `version=2` with a "bump + migrate" comment (`Core.lua:17`);
  - PP passes its defaults inline (`Core.lua:19-20`);
  - WCK skips the merge for one list (`Core.lua:253`).

### Secret guard
- The guard is one line: `function NS.Secret(v) return issecretvalue ~= nil and issecretvalue(v) end`.
  - TB `Core.lua:5`, WCK `:6`, WUK `:7`, BC `:6`. PP has none.
- It is applied to:
  - addon-message text and sender (`WUK Comm.lua:30`, `BC Comm.lua:58`, `BC Core.lua:41`, `WUK Summon.lua:86`);
  - unit args (`WCK Core.lua:150`);
  - spellID and castGUID (`WCK Core.lua:115, 262`);
  - cooldown fields (`WCK Core.lua:189`);
  - weapon enchant (`TB Core.lua:178`);
  - position (`TB Core.lua:217-221`).
- WCK also has the wrappers `NonSecret` (`:112`) and `Clean` (`:213`).

### Event dispatch
- `NS.On(event, fn)`: one frame, a list per event, `RegisterEvent` on first use (`TackleBox/Core.lua:8-15`; same in BC `:9-16`, WUK `:10-17`).
- WCK's version registers through a pcall and returns false for unknown events (`WarlockCombatKit/Core.lua:11-18`).

### Slash commands and probe
- Slash command pattern: `SLASH_X1="/x"`, then `cmd = msg:lower():match("^%s*(%S*)")`, then an if-chain, then a usage line (`TackleBox/Core.lua:458-487`).
  - The usage line uses `||` to print one pipe (comment at `:486`).
  - Arguments are matched with `msg:match("^%s*%S+%s+(%S+)")`.
  - Commands: `/tb`, `/wck` (`:420`), `/wuk` (`:248`), `/bcard` (`:177`), `/pp` (`:273`).
- Probe helpers (`TackleBox/Core.lua:303-307`, WCK `:318-326`):
  - `S(v)` prints "SECRET" for secret values;
  - `P(k,v)` prints `key: value` and appends it to `db.lastProbe`, for `probe-results.md`;
  - `Try(k,fn)` runs `fn` in a pcall and prints `key: ERROR <err>` on failure.
  - WCK starts the probe with a `ctx` line (version, build, instance, combat).
  - WUK's `P` only prints (`Core.lua:179`). BC removed its probe in 0.8.6.

### Tests
- Each addon has `tests/run.lua` (`TackleBox/tests/run.lua:1-8`). It:
  - works out `dir` from `arg[0]`;
  - runs `assert(loadfile(dir.."/Data.lua"))("TackleBox", TB)` and the same for Logic.lua;
  - uses no WoW stubs;
  - checks results with `eq(got,want,label)`;
  - groups tests under `-- Phase N` comments;
  - ends with `print("all tests passed")`.
- WUK loads only Logic.lua.
- Run with `lua5.1 <Addon>/tests/run.lua`; CI uses the same command.

### Bindings
- `WarlockCombatKit/Bindings.xml:1-8` binds `CLICK WCKCast1..6:LeftButton`; the first binding carries `header="WCK" category="ADDONS"`.
  - Labels are set in Lua: `BINDING_HEADER_WCK` and `_G["BINDING_NAME_CLICK WCKCast"..i..":LeftButton"]` (`Actions.lua:3-4`).
- `BusinessCard/Bindings.xml:2` binds a global function, `BusinessCard_Toggle()`. The globals are set at `Panel.lua:208-210`.
- TB binds at runtime with `SetOverrideBindingClick` (`Actions.lua:53`).

### Lint config
- `.luacheckrc` exists only in TB and BC. Both extend `globals` or `read_globals` with an ipairs append loop.
  - TB adds the override-binding functions, LibStub and the HBD global (`:5-9`).
  - BC adds its saved variables and frame globals (`:3-6`).

## Q7: How is a new addon released and listed?

### package-wuk.yml
- **Trigger.** A push to `main` touching `WarlockUtilityKit/**` or the workflow file itself, plus `workflow_dispatch` (`:3-7`). It needs `contents: write`.
- **Steps:**
  1. `actions/checkout@v4`.
  2. Install lua5.1 with apt and run `lua5.1 WarlockUtilityKit/tests/run.lua`.
  3. Read the version with ``sed -n 's/^## Version: *\([^[:space:]]*\).*/\1/p'`` from the toc. Fail if it is empty. Write it to `$GITHUB_OUTPUT` (`:23-28`).
  4. Build the zip with `zip -r WarlockUtilityKit-<ver>.zip WarlockUtilityKit -x 'WarlockUtilityKit/tests/*'`.
  5. Publish with `gh` and `TAG=wuk-v<ver>` (`:33-44`):
     - if the release already exists, `gh release upload --clobber`;
     - otherwise `gh release create "$TAG" "$ZIP" --target "$GITHUB_SHA" --title "Warlock Utility Kit $TAG" --generate-notes`. This also creates the tag.
- A comment says a new release needs the `## Version` line bumped.

### Other workflows
- The other workflows are identical apart from the path, tag prefix and title:
  - pp: `ProfessionPlanner/**`, `pp-v`;
  - tb: `TackleBox/**`, `tb-v`;
  - wck: `WarlockCombatKit/**`, `wck-v`;
  - bcard: `BusinessCard/**`, `bcard-v`.
- Only the pp zip also excludes `tools/*` (`package-pp.yml:31`).
- There is no `.pkgmeta`.

### Listing
- `docs/index.html:88-94` declares `const ADDONS = [{ dir: "ProfessionPlanner", prefix: "pp" }, …]` with the comment "new addon? add one line: folder name + release tag prefix".
  - `REPO="madacgrav/wow-addons"` (`:85`).
  - The page fetches each toc raw and parses `^## (\w+): *(.*?)\s*$` for title, notes and version. It loads releases with `per_page=100`, and README and CHANGELOG by path.
- Root `README.md:7-11` lists one addon per line: `- [Name](Folder/) — one-line description (`prefix-v` releases).` Line 3 says each folder has its own README, changelog and tag.
- Every addon folder has a README.md and a CHANGELOG.md.
  - `TackleBox/CHANGELOG.md:1-12`:
    - title `# Changelog — TackleBox`;
    - a line saying versions match `## Version` and are published as `tb-vX.Y.Z`;
    - entries like `## [1.4.0] — 2026-11-24`, newest first, with `### Added` / `### Changed` bullets that open with bold phrases.
  - TackleBox README sections, in order: Install, The panel, feature sections, Slash commands, Probe, Notes, Libraries, Development.

## Cross-Cutting Observations
- **One lifecycle everywhere.** Each addon follows the same sequence:
  1. `ADDON_LOADED` merges defaults;
  2. `PLAYER_LOGIN` sets `active`, runs `inits` (all frame and secure-button creation) and calls `Refresh`;
  3. events call `Refresh`, which runs `refreshers`;
  4. `PLAYER_REGEN_ENABLED` is the universal catch-up after combat.
  - TB debounces `Refresh` by 0.1 s. WUK does not.
- **Combat rules.** Secure-button attributes, layout, show/hide and moving all happen out of combat only. Texture animations run in combat. WUK puts the ring into a known state on `PLAYER_REGEN_DISABLED`.
- **Item identification.**
  - WUK classifies stones by item name.
  - TB matches lures and pools by item ID and by exact tooltip title.
  - The weapon-enchant read is a boolean only, with no ID.
- **Probe convention.** `key: value` lines, with `SECRET` and `ERROR` markers, saved to `db.lastProbe` and transcribed into `thoughts/.../probe-results.md`.
- **Two comm skeletons.**
  - WUK: group-only, one channel picked at send time, the queue wiped on failure.
  - BC: guild and whisper, the channel stored per message, per-code retry, trial-account flag, peer expiry.
- **Third-party material.** Credited only in TackleBox (README "Libraries" section and `Libs/*/LICENSE.txt`). Data provenance is noted in comments, for example `Data.lua:39`.

## Open Areas
- **Enchant returns.** No in-game values for `GetWeaponEnchantInfo` returns 2–8 (expiry, charges, enchant ID, off hand) are recorded anywhere. The same goes for their secret status in combat and whether `WEAPON_ENCHANT_CHANGED` fires on expiry on Forever.
- **WUK init order.** It follows toc order; the dependencies between inits were not traced in detail.
- **Bindings.xml loading.** It isn't in the toc and loads by the client's folder convention. Nothing in the repo confirms this on Forever beyond WCK and BC shipping one.
- **Other READMEs.** Their section order beyond TackleBox wasn't inspected.
- **Lockpicking / Pick Lock.** No code in the repo touches Lockpicking skill, Pick Lock, lockboxes or world-object tooltips. The closest reads are TB's soft-interact pool tooltip (`Core.lua:164-169`) and `ReadSkill`.
