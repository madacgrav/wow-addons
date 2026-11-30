# Research Findings

All paths relative to `D:\Source\wow-addons\` unless noted. TackleBox files under `TackleBox/`.

## Q1: How is TackleBox's saved state structured and loaded?

### Findings
- TOC: `## SavedVariables: TackleBoxDB` (account) at `TackleBox.toc:6`, `## SavedVariablesPerCharacter: TackleBoxCharDB` at `:7`. Load order `:9-19`: LibStub, CallbackHandler, HereBeDragons, HBD-Pins, Data, Logic, Core, Actions, Panel, Map, CastBar. TOC `## Version` 1.4.0 (`:4`), separate from DB `version`.
- `DEFAULTS` (`Core.lua:19-20`, account): `version = 2, locked = false, shown = true, frames = {}, minimapAngle = 200, tab = "where", flash = true, expanded = false, pools = {}, pins = { map = true, minimap = true }, detect = true, lureAlert = true`.
- `CHAR_DEFAULTS` (`Core.lua:21`): `catches = {}`.
- Comment `Core.lua:17`: schema v2 added pools/pins/detect; "migration would go here". No migration code exists; `version` only set via defaults.
- Keys written but absent from DEFAULTS (nil until set): `db.castKey` (`Core.lua:480,485`), `db.cvarBackup` (`Actions.lua:60,67-70`), `db.lastProbe` (`Core.lua:304,409`), `db.frames.dock` (`Panel.lua:44`), `char.weapons` (`Actions.lua:182`).
- Load: `TB.On("ADDON_LOADED")` `Core.lua:23-29` — `TackleBoxDB = TB.MergeDefaults(TackleBoxDB, DEFAULTS)` (`:26`), same for char (`:27`), then `TB.db, TB.char = TackleBoxDB, TackleBoxCharDB` (`:28`). Comment `:25`: nil-safe because Forever beta loader can leave SVs nil.
- `PLAYER_LOGIN` (`Core.lua:55-59`): `TB.active = true`, runs `TB.inits`, then `TB.Refresh()`. `TB.Refresh` bails when `not TB.active` (`:46`). `PLAYER_LOGOUT` runs `TB.RestoreCVars()` if `TB.db` (`:64`).
- `TB.MergeDefaults` (`Logic.lua:3-10`): non-table `sv` replaced by `{}`; table defaults recurse (deep merge, `:6`); scalar filled only when `sv[k] == nil` (`:7`), so saved `false` survives. Extra keys untouched; nothing removed. Tested `tests/run.lua:11`.
- Account vs character: everything in `TB.db` is account-wide (toggles, learned `pools`, panel position, castKey). `TB.char` holds only `catches`, `weapons`.

### Every read/write of `TB.db` / `TB.char`
- `Core.lua`: 26-28 load; 64 guard; 153 `detect`; 156, 188 `flash`; 196 `lureAlert`; 243-244 write `pools[map]`; 257 `shown`/`expanded`/`tab`; 295 write `char.catches`; 304/306/409/411 `lastProbe`; 313 `castKey`; 351 `pools`; 461-485 slash handler.
- `Actions.lua`: 53, 65, 74 `castKey`; 57-60, 67-72 `cvarBackup`; 140-143 `expanded`; 149 `shown`; 182/186 `char.weapons`.
- `Panel.lua`: 28/44 `frames.dock`; 38 `locked`; 85 `shown=false`; 125-127, 254 `expanded`; 217, 409 `tab`; 364, 369 `char.catches`; 383 `pools[map]`; 400, 443 `shown`; 425, 436 `minimapAngle`.
- `Map.lua`: 39 `pools`; 41 `pins.map`; 42 `pins.minimap`.
- `CastBar.lua`, `Data.lua`: no DB access. `Logic.lua` receives tables as args.

## Q2: What user-facing options exist, and how is each toggled?

### Findings
- Slash: `SLASH_TACKLEBOX1 = "/tb"` (`Core.lua:458`); command word parsed `:460`. Handlers `Core.lua:461-486`:
  - `show`/`hide` set `db.shown` (`:461`); bare `/tb` toggles it (`:462`)
  - `lock` toggles `db.locked` (`:463`)
  - `reset` → `wipe(TB.db.frames)`, "/reload to apply" (`:464`)
  - `probe` → `TB.Probe()` (`:465`); `camp` → `TB.CampProbe()` (`:468`)
  - `flash` toggles `db.flash` (`:466`); `lure` toggles `db.lureAlert` (`:467`); `detect` toggles `db.detect` (`:469`)
  - `pins map|minimap` toggles `db.pins[which]` then `TB.Pins.Refresh()` (`:470-473`)
  - `bind <KEY>` → `TB.NormalizeKey`, refuses in combat or without bind API, sets `db.castKey`, `TB.BindCast()` (`:474-482`); `unbind` clears (`:483-485`)
  - unknown → usage line (`:486`)
- No settings frame, no Settings-API registration, no scale/alpha option in TackleBox.
- Non-slash controls: panel close → `shown=false` (`Panel.lua:85`); minimap button left-click toggles `shown`, right-click prints skill, drag writes `minimapAngle` (`Panel.lua:415-451`); expand button toggles `expanded` (`Panel.lua:125`); tabs write `tab` (`Panel.lua:217`); Shift+drag moves dock when `not locked` and out of combat, saves `frames.dock` (`Panel.lua:35-46`, default `TOPLEFT,UIParent,CENTER,140,150` at `:29`; attached to action bar `Actions.lua:85`).
- Consumers:
  - `shown`: panel `Panel.lua:400`, action bar `Actions.lua:149`, Spots ticker `Core.lua:257`
  - `expanded`: panel layout `Panel.lua:254`, bar layout (1 column vs 2 rows) `Actions.lua:140-143`
  - `flash`: pool alert `Core.lua:156`, lure alert `Core.lua:188`; `TB.Flash` def `CastBar.lua:56`
  - `detect`: `Alert()` gate `Core.lua:153` (also suppressed in combat); 60s per-pool cooldown `Core.lua:154` / `TB.ShouldAlert` `Logic.lua:295-299`
  - `lureAlert`: `TB.CheckLure` `Core.lua:196` (state tracking continues regardless, `:197`)
  - `pins.map` / `pins.minimap`: `Map.lua:41-42`
  - `castKey`: override binding `Actions.lua:53`; swaps to `INTERACTTARGET` while line out `:74`
  - `cvarBackup`: `REEL_CVARS = {SoftTargetInteract="3", SoftTargetInteractRange="60"}` `Actions.lua:47`, applied/restored `:56-79`, `Core.lua:63-64`
- Cast bar has no toggle; always created (`CastBar.lua:5-36`), docks under `TBPanel` if shown else `CENTER 0,-180` (`:42-46`).
- Hardcoded tunables: `TB.POOL_OFFSET, POOL_MERGE, HOVER_SECONDS = 15, 15, 60` (`Core.lua:144`); pool alert cooldown 60s (`:154`); lure poll 5s (`:203`); Spots ticker 2s (`:257`); Refresh debounce 0.1s (`:48`); miss delay 1s (`:271`); loot lookback 0.5s (`Logic.lua:148`); catch fallback window 30s (`Logic.lua:93`); `castSeconds = 30` (`Data.lua:7`); panel sizes `Panel.lua:3-8` (`WIDTH=320`, `VISIBLE=10`); button 40x40, pitch 44 (`Actions.lua:13,146`); cast bar 220x24 (`CastBar.lua:8`); lure alert color/sound (`Core.lua:173,189`).

## Q3: How do other addons build settings UIs; any profiles?

### Findings
- Addons (by `.toc`): BusinessCard, ProfessionPlanner, RogueUtilityKit (RUK), TackleBox, WarlockCombatKit (WCK), WarlockUtilityKit (WUK).
- No addon uses `Settings.RegisterCanvasLayoutCategory`, `RegisterVerticalLayoutCategory`, `InterfaceOptions_AddCategory`, AceConfig, AceDB or AceGUI (repo grep). All settings UIs are custom standalone frames named `<ADDON>Settings`.
- `WarlockUtilityKit/UI.lua` holds the shared skin, not options: `WUK.Skin` (`:36`), `WUK.Header` (`:105`), `WUK.Button` (`:114`), `WUK.MakeMovable` (`:133`), `WUK.AttachTooltip` (`:277`). The WUK window lives in `WarlockUtilityKit/Settings.lua`.

**RogueUtilityKit** (`RogueUtilityKit/Settings.lua`, comment line 2: "WarlockUtilityKit/Settings.lua shape")
- Frame `CreateFrame("Frame","RUKSettings",UIParent,"BackdropTemplate")` (`:34`), `RUK.Skin(win,title,{close=true})` (`:36`), `tinsert(UISpecialFrames,"RUKSettings")` for Esc (`:38`).
- Opened by `/ruk` or `/ruk config` (`RogueUtilityKit/Core.lua:56`) → `RUK.ToggleSettings` (`Settings.lua:105`, lazy build); minimap button `RUKMinimapButton` (`:127-138`, angle in `RUK.db.minimapAngle`).
- Widgets: checkbox `UICheckButtonTemplate` (`:10-19`); dropdown `WowStyle1DropdownTemplate` + `SetupMenu`/`CreateRadio` (`:22-31`), also used as numeric preset pickers (`:59-80`).
- Binding: every widget calls `Run(cmd)` = `SlashCmdList.ROGUEUTILITYKIT(cmd)` (`:5`). Slash handler writes DB and calls `RUK.Refresh()` (`Core.lua:57-77`). Window never writes SVs directly.
  ```lua
  cb:SetScript("OnClick", function(self) onClick(self:GetChecked()); self:SetChecked(get()) end)  -- :16
  cb.Sync = function(self) self:SetChecked(get()) end                                            -- :17
  ```
- Refresh: `win:Sync()` runs each `cb:Sync()` and `dd:GenerateMenu()` (`:97-100`), hooked `OnShow` (`:101`).

**WarlockUtilityKit** (`WarlockUtilityKit/Settings.lua`)
- Frame `WUKSettings` (`:26`), `WUK.Skin(...,{close=true,swirl=true})`, UISpecialFrames (`:30`). Opened by `/wuk config` (`Core.lua:258`), minimap left-click (`Settings.lua:112-114`).
- Checkboxes (`:14-23`); pet dropdown via `CreateRadio` (`:53-61`, comment "Mainline 11.0+ menu API (UIDropDownMenu is deprecated)"); buttons `Run("reset")` etc. (`:67-69`). Same `Run(cmd)` binding (`:5`). Sync on OnShow (`:71-76`).

**WarlockCombatKit** (`WarlockCombatKit/Settings.lua`)
- Frame `WCKSettings` 460x520 (`:211-216`) with tabs: registry `WCK.settingsTabs = {}` (`:4`) of `{title, hint, build(page, win)}`; tabs General (`:31`), Rotation (`:60`), Cast slots (`:127`), Alt clicks (`:162`); active tab saved `WCK.db.settingsTab` (`:226`).
- Widgets: `WCK.Check` with optional tooltip (`:7-16`); dropdown with submenus (`:22-29`, `:69-84`); numeric `InputBoxTemplate` EditBox (`:85-90`); icon buttons (`:91-93`).
- Binding: writes SVs directly, e.g. `function(on) WCK.db.shown = on; WCK.Refresh() end` (`:38-39`); `Changed()` = `win:Sync(); WCK.Refresh()` (`:63`). Each tab pushes `{Sync=fn}` into `win.syncs`; `win:Sync()` loops them (`:244`), OnShow hook (`:245`).
- Keybinds via Blizzard Key Bindings only; hint text `:127`, rows read `GetBindingKey(...)` (`:151`).
- Resets: "Restore defaults" copies `WCK.DATA.defaultRules` into `WCK.char.rules` (`:104-105`); "Reset positions" wipes `WCK.db.frames` (`:54-55`).

**No settings UI**: BusinessCard (`/bcard`, `BusinessCard/Core.lua:177`), ProfessionPlanner (`/pp` probe only, `ProfessionPlanner/Core.lua:273`), TackleBox.

**Profiles**
- No named profiles, AceDB, or profile copy/delete/reset anywhere (grep `profile|Profile` in `*/*.lua`: comments only).
- Only per-character mechanism: `<Name>DB` + `<Name>CharDB` SV split in every TOC (lines 6-7), each addon with its own `MergeDefaults` in `Logic.lua` (e.g. `RogueUtilityKit/Logic.lua:4`, `WarlockUtilityKit/Logic.lua:16`).
- Bundled libs: only TackleBox (`TackleBox.toc:9-12`): LibStub, CallbackHandler-1.0, HereBeDragons-2.0, HereBeDragons-Pins-2.0, for map pins. No Ace3, LibDataBroker or LibDBIcon anywhere.
- `thoughts/qrspi/2026-11-17-businesscard-ace3-ui-review/research.md:76-103` records the wow-forever-addon skill's Ace3 guidance: `ace3-vs-vanilla.md:9-10` rule (vanilla when no options panel and ≤3 settings; Ace3 for options UI, profiles, modules, LDB); `scaffold --ace3` produces AceDB `New(name, defaults, true)` with `{profile, global}`, AceDBOptions panel, `AceConfigDialog AddToBlizOptions/Open`, libs via `.pkgmeta` externals; single `<Name>DB` vs repo's DB+CharDB split (`:140`). Open areas `:143-145`: no Forever verification for AceGUI, `AddToBlizOptions` vs Forever Settings panel, or AceComm.

## Q4: How does lure data and the lure-button flow work?

### Findings
- `Data.lua:2`: "Hand-maintained. Every ID must trace to a line in thoughts/qrspi/GH-22-forever-fishing-addon/probe-results.md". `:29-31`: sorted by bonus; IDs from wago DB2 build 70450; bonuses from Forever guides (Classic values); `req` = ItemSparse RequiredSkillRank on Fishing (356).
- `TB.DATA.lures` (`Data.lua:30-38`), fields `id, name, bonus, req` (no duration):
  - 6529 Shiny Bauble 25/0 (`:32`); 6530 Nightcrawlers 50/50 (`:33`); 6811 Aquadynamic Fish Lens 50/50 (`:34`); 6532 Bright Baubles 75/100 (`:35`); 7307 Flesh Eating Worm 75/100 (`:36`); 6533 Aquadynamic Fish Attractor 100/100 (`:37`).
- Zones reference lures by bonus only: 275-301 band `lure = 75` (`Data.lua:25-26`).
- `TB.PickLure(lures, counts, lureActive, skill)` (`Logic.lua:195-211`):
  - `lureActive` truthy → `nil` (`:198`)
  - iterates in table order, owned only (`counts[l.id] > 0`, `:201`)
  - usable if `skill >= req`; keeps strictly higher bonus, so first entry wins ties (`:202-203`)
  - else tracks locked lure with lowest `req` (`:204-205`)
  - returns `best.id, true` or `locked.id, false, locked.req`, or nil (`:209-210`)
  - tests `tests/run.lua:91-97`
- Button (`Actions.lua`): `ORDER = { "pole", "lure", "water", "camp", "cast" }` (`:5`); `TIPS.lure` (`:6`). `MakeButton` → `CreateFrame("Button","TBAction_lure",bar,"SecureActionButtonTemplate")` 40x40 (`:10-42`); bar `TBActionBar` parented to UIParent, not the panel (`:82`, rationale `:3`). Tooltip `SetItemByID` + red `need` (`:32-38`).
- `Apply()` (`Actions.lua:95-150`): returns if `InCombatLockdown()` (`:96`). Locked → `type=nil`, visible but inert (`:101-102`). Usable → `type="macro"`, `macrotext = "/use item:"..a.item.."\n/use 16"` (`:105-107`). Icon/desaturate/alpha 0.5/count (`:124-126`). Button hidden when `TB.actions[key]` nil (`:132-134`). Bar shown only if any button shown and `db.shown` (`:149`).
- Refresher builds `A.lure` (`Actions.lua:178-198`) only inside the `TB.PoleEquipped()` branch (`:185`). Counts via `C_Item.GetItemCount` for each `TB.DATA.lures` entry (`:193-194`). `lureActive = (GetWeaponEnchantInfo())` — first return only, any temp enchant, no lure-ID match (`:195-196`). Skill passed is base `TB.skill.level` (`:196`). `A.lure = { item, usable = ok, need = "Requires Fishing "..req }` (`:197`).
- Result: lure button hidden when no pole, when any MH temp enchant active, or when no lure owned. No option controls this.
- Refresh triggers (`Core.lua`): debounced `TB.Refresh` (`:45-53`) on `PLAYER_LOGIN`, `SKILL_LINES_CHANGED`, `PLAYER_REGEN_ENABLED`, `BAG_UPDATE_DELAYED`, `BANKFRAME_OPENED`, `PLAYERBANKSLOTS_CHANGED`, `ZONE_CHANGED_NEW_AREA`, `UNIT_INVENTORY_CHANGED` (player), `UNIT_AURA` (player), `BAG_UPDATE_COOLDOWN` (`:55-81`). No `WEAPON_ENCHANT_CHANGED` → Refresh link except via `CheckLure` refresher registration.
- Lure expiry alert (`Core.lua:171-204`): `TB.ReadLureState` (`:176-180`) returns `{item, pole, lure}` from MH item ID + `GetWeaponEnchantInfo()` first return (nil if secret). `TB.CheckLure` (`:192-198`) alerts when `db.lureAlert and TB.LureExpired(prev, cur)`; `TB.LureExpired` (`Logic.lua:303-305`) = prev had lure, cur not, cur pole, same item; tests `run.lua:186-192`. `TB.LureAlert` (`:182-190`) raid notice (pcall, fallback UIErrorsFrame), print, `TB.Flash` if `flash`, raid warning sound. Triggers: refresher (`:199`), `WEAPON_ENCHANT_CHANGED` (`:200`), 5s ticker while lured (`:202-204`).
- Other uses: `LureFor` (`Logic.lua:44-46`) first lure with `bonus >= need`; `ZoneRow` appends ", needs <name>" when `skill.modifier < z.lure` (`Logic.lua:49-61`), used by `WhereRows`/`ZoneStatus` → `Panel.lua:327,410`. Probe bag filter words include "Lure", "Bauble" (`Core.lua:300,379`).

## Q5: How does catch/miss ("got away") tracking work?

### Findings
- `TB.On(event, fn)` (`Core.lua:8-15`): list per event, single frame, handlers run in registration order. `CHANNEL_START` has 6 handlers, `CHANNEL_STOP` 3.
- Per-cast state:
  - `TB.lastChannel = { spellID, t = GetTime() }` on any non-secret player `CHANNEL_START` (`Core.lua:128-130`); `t` is never read
  - `.stopT = GetTime()` on `CHANNEL_STOP` (`:131-133`), registered before the miss handler so it is set first
  - `TB.lastChannelInfo = {spellID, start, finish, secret}` from `UnitChannelInfo` (`:110-115`), probe only
- Fishing `CHANNEL_START` (`Core.lua:259-265`): `st, et` from `UnitChannelInfo` returns 4-5 (ms); if nil/secret, `st = GetTime()*1000`, `et = st + castSeconds*1000` (`:262`); `TB.StartCastBar(st, et)`, `TB.ReelMode(true)`.
- Fishing `CHANNEL_STOP` (`Core.lua:266-277`): stop bar, `ReelMode(false)`, `stopT = GetTime()`, then `C_Timer.After(1, ...)`: if `TB.IsMiss(stopT, TB.lastLootT)` → `TB.session.misses += 1`, `TB.Refresh()`.
- `TB.IsMiss` (`Logic.lua:146-149`):
  ```lua
  -- loot lands ~10ms after CHANNEL_STOP (probe run 4); allow 0.5s either way
  function TB.IsMiss(stopT, lastLootT)
    return not (lastLootT and lastLootT >= stopT - 0.5)
  end
  ```
  Inputs are stop time and last loot time only; no start time or duration. Tests `run.lua:59-60`.
- Fishing `LOOT_READY` (`Core.lua:279-298`): `looted` guard reset on `LOOT_CLOSED` (`:280`); `TB.IsFishingCatch(isFL, TB.lastChannel, GetTime(), spells)` (`Logic.lua:91-94`: uses `IsFishingLoot()` if available, else 30s window after `stopT`); on catch `TB.LearnPool()`, `TB.lastLootT = GetTime()` (`:286-288`), `TB.RecordCatch(TB.char.catches, ...)`. `lastLootT` is a single global, never reset.
- `TB.session = { misses = 0 }` (`Core.lua:135`): runtime only, not saved; only write is `:273`; resets on `/reload`/relog.
- Display: `panel.misses` FontString + fish icon top-right (`Panel.lua:116-119`), `"got away: " .. misses` (`Panel.lua:252`), fed by `TB.session.misses` (`Panel.lua:412`).
- No handlers for `UNIT_SPELLCAST_INTERRUPTED`, `_FAILED`, `_STOP`, `CHANNEL_UPDATE`, or bobber events. `UNIT_SPELLCAST_SUCCEEDED` only traces (`Core.lua:138`).
- Classification: every fishing `CHANNEL_STOP` without loot in `[stopT-0.5, stopT+1]` is a miss, whether the channel lasted 2s or 30s and whether the player recast, moved, or let it expire. A recast during an active channel produces a `CHANNEL_STOP` for the old cast that goes through the same path.
- Cast bar timing: `TB.StartCastBar(st, et)` (`CastBar.lua:39-53`) OnUpdate uses `TB.CastProgress(st, et, GetTime()*1000)` (`Logic.lua:139-144`); end is nominal channel end. `TB.StopCastBar()` (`CastBar.lua:54`).
- Misses do not call `TB.Flash`; CHANGELOG.md:70 still describes a got-away flash; `structure.md:153` of GH-22 planned one.
- Probe timing facts (`thoughts/qrspi/GH-22-forever-fishing-addon/probe-results.md`):
  - run 2 (`:18-26`): channel 30000 ms, times not secret; no-click cast stopped at +20.81s with no loot ("one sample, not confirmed")
  - run 3 (`:28-35`): stop 31.63s after start, ~1.6s past nominal end; note says end-vs-early comparison needs ~2s slack; player actions per cast not in trace
  - run 4 (`:37-50`): `CHANNEL_STOP` +398.34 then `LOOT_READY` +398.35; no-loot stops at 22.6s and 13.5s, a catch at 9.9s; "early no-loot stops are common at this skill level"

## Q6: What sources say about WoW Forever fishing lures?

### Findings
- Lure IDs: `probe-results.md:58-60,70` — wago.tools DB2 `ItemSparse`/`Item`, build 1.60.1.70450; all six IDs listed, quality 1, class 0/8 (Attractor 0/14); `:60` says confirm with `/dump C_Item.GetItemInfo(<id>)`.
- In-game: `probe-results.md:12` — Nightcrawlers 6530 class 0/8 seen in bag probe; only lure observed live.
- `req`: from DB2 `ItemSparse.RequiredSkillRank` (`Data.lua:31`, `probe-results.md:85`); no per-lure probe line quoting values.
- Bonuses/durations: third-party. `thoughts/qrspi/2026-10-21-forever-fishing-addon-gaps/research.md:73` cites warcrafttavern Forever fishing guide (Classic values; 10 min, Attractor 5 min, one lure at a time; wiki +3/+5/+7/+9 retail-scaled, not applicable). GH-22 `research.md:329-336` repeats; gaps `design.md:80` lists durations as unverified. `TackleBox/README.md:113`: bonuses from "Forever fishing guides".
- Probe run 4 (`probe-results.md:38-39`): skillModifier 25 at skill 75, source unconfirmed.
- DB2 auras (`probe-results.md:110-112`): `1225455 Luremaster`, `1277246 Fishing Lure`, `1299323 Master Angler!` — no further notes. Legacy talent Luremaster "50%" unverified (gaps `research.md:76`).
- Forever-specific / non-Classic lures: none recorded in any code or doc. `thoughts/qrspi/2026-11-23-tacklebox-ui-polish-locations-pools/research.md:68`: "6 Classic lures kept". No item IDs for new lures exist in the repo.
- wow-forever-addon skill (`C:\Users\madac\.claude\plugins\cache\wow-forever-addon-marketplace\wow-forever-addon\1.0.0\skills\wow-forever-addon\references\forever-api-index.md`): no lure/fishing content; lists `GetWeaponEnchantInfo` (`:646`). Lure-expiry research (`2026-11-24-tacklebox-lure-expiry-alert/research.md:52-58,101-102`): returns 2+ of `GetWeaponEnchantInfo` (expiry, charges, enchant ID), secret behavior, and expiry event unverified on Forever. Patch 1.60.1 notes list `C_Item.GetWeaponEnchantInfo` (gaps `research.md:84`).
- Third-party lure application (gaps `research.md:126`): Fishing Buddy uses secure `type=item` + `target-slot` or `type=toy`, detects via `GetWeaponEnchantInfo()`. TackleBox uses macro `/use item:<id>` + `/use 16`.
- `/tb probe` (`Core.lua:303-306`) has no lure section; does not call `GetWeaponEnchantInfo`.
- Repo-root PRD: no lure mentions.

## Q7: How is TackleBox tested?

### Findings
- Run: `lua TackleBox/tests/run.lua` (`README.md:127-129`); CI `lua5.1 TackleBox/tests/run.lua` (`.github/workflows/package-tb.yml:21`). `.luacheckrc` is lint only.
- Loading (`tests/run.lua:1-4`): derives `dir` from `arg[0]`, `local TB = {}`, `loadfile(dir.."/Data.lua")("TackleBox", TB)` then Logic.lua. Core/Panel/CastBar/Actions/Map not loaded.
- No mock WoW API: Logic.lua is pure Lua; callers pass `GetTime()`/API results as args.
- Helpers: `eq(got, want, label)` (`run.lua:6-8`); plain `assert` for data-integrity loops (`:74-75`, `:136`); local `Pick` wrapper (`:158`), `r3` rounding (`:139`); ends `print("all tests passed")` (`:194`).
- Covered: MergeDefaults, FormatTime, SkillText, TabRows, QuestRows, WhereRows, IsFishingCatch, RecordCatch, CollectionView, TopZones, CastProgress, IsMiss, CampRows, CanCraft, WaterWalkPick, PickPole, PickLure, ZoneStatus, FindWeapon, WeaponsMacro, NormalizeKey, SpotsRows/PoolKey/PoolByKey, OffsetPos/MergePool/NearestPools, ShouldAlert, CampPick, CampCooldownText, LureExpired (`run.lua:11-192`). Data.lua structure checked at `:24,39,73-76,136`.
- Not covered: event handlers, 1s miss timer, `ReadSkill`, anything in Core/Panel/Actions.
- Pattern for new pure functions: add to Logic.lua with one-line comment, all inputs as args (e.g. `IsMiss` `Logic.lua:146`, `LureExpired` `:303`); call from Core/Actions passing API values; append `-- <Feature>` section to run.lua with labelled `eq` boundary pairs and small inline fixtures (e.g. `run.lua:151-154`, `:185-192`).

## Cross-Cutting Observations
- All six addons share the same conventions: `X.On(event, fn)` dispatcher, `MergeDefaults` in Logic.lua, account `<Name>DB` + per-character `<Name>CharDB`, debounced `X.Refresh()` running `refreshers`, `inits` on `PLAYER_LOGIN`.
- Pure logic lives in Logic.lua and is the only tested layer; Core/Actions/Panel adapt WoW API into args.
- Settings windows in repo are custom frames with a lazily built window, `UISpecialFrames` Esc close, `OnShow` sync, minimap button opener. Two binding styles: route through slash handler (RUK, WUK) or write DB directly + `Changed()` (WCK).
- Secret-value guards (`TB.Secret`) wrap Forever API returns (`Core.lua:129,177,262`).
- Secure button changes are deferred in combat (`Actions.lua:96`) and re-applied on `PLAYER_REGEN_ENABLED` (`Core.lua:61`).

## Open Areas
- No item IDs, names, bonuses or skill requirements for any non-Classic WoW Forever lure exist in the repo or skill docs; would require in-game probe or external source.
- `GetWeaponEnchantInfo` returns beyond the first (expiry ms, enchant ID) unverified on Forever; current code cannot tell which lure is applied.
- Lure durations on Forever unverified.
- Whether a quick recast produces distinct events (e.g. `INTERRUPTED`) vs. a natural early stop is not recorded in any probe; run 3 notes player actions were not traced.
- Ace3 (AceDB/AceConfig) compatibility with Forever's Settings panel unverified (per BusinessCard Ace3 review).
