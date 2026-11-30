# Structure Outline

## Approach
Build a new self-contained `RogueUtilityKit/` addon by copying the WUK ring and settings code and the TackleBox refresh, slot-macro and probe patterns. Phase 1 ships the probe and stops for an in-game run. Phases 2–6 grow the MVP one usable slice at a time, each deployed to `_forever_\Interface\AddOns` and checked in game. Phase 6 releases `ruk-v0.1.0`.

---

## Phase 1: Skeleton + probe (gate)
A loadable addon that does nothing on non-rogues. On a rogue, `/ruk probe` records every unknown the MVP depends on.

**Files**:
- New: `RogueUtilityKit/RogueUtilityKit.toc`, `Data.lua`, `Logic.lua`, `Core.lua`, `Probe.lua`, `tests/run.lua`, `.luacheckrc`.

**Key changes**:
- toc:
  - `## Interface: 16001`, `## Version: 0.0.1`
  - `SavedVariables: RogueUtilityKitDB`, `SavedVariablesPerCharacter: RogueUtilityKitCharDB`
- `Core.lua`:
  - `RUK.Secret(v)`, `RUK.On(event, fn)`, `RUK.Print(msg)`
  - `RUK.inits`, `RUK.refreshers`, `RUK.Refresh()` with a 0.1 s debounce
  - `DEFAULTS { version=1, locked, shown, frames={}, lastProbe={} }`
  - `CHAR_DEFAULTS { enchants={} }`
  - `PLAYER_LOGIN` returns unless the class is `ROGUE`
  - `SLASH_ROGUEUTILITYKIT1="/ruk"`
- `Logic.lua`: `RUK.MergeDefaults(sv, defaults)`, copied verbatim.
- `Data.lua`: `RUK.DATA.probeNames` (name fragments used only by the R9 dump).
- `Probe.lua`:
  - `RUK.Probe(mode)`, where mode is `nil | "combat" | "coat mh" | "coat oh" | "pick"`
  - local `S`, `P`, `Try` helpers writing to `db.lastProbe`
  - R1–R3 reads all three enchant APIs: all 8 returns per API, plus `GetInventoryItemID(16/17)`
  - R4/R6 use the `RUKProbeButton` secure test button
  - R5 is the skill line 633 chain
  - R7/R9 are bag tooltip lines and the item-ID dump
  - R8 is soft-interact
  - R12 is `/cast Poisons`
  - grace timing records the seconds from `PLAYER_ENTERING_WORLD` to the first non-nil enchant read

**Verify**:
- `lua5.1 RogueUtilityKit/tests/run.lua` passes (MergeDefaults).
- In game, after deploy:
  - On a non-rogue, `/ruk` prints "rogues only" and there are no errors.
  - On the rogue, every probe mode prints `key: value` lines and they survive `/reload` in `lastProbe`.
- **Checkpoint:** the user runs the probe. I write `probe-results.md` and set the Phase 2+ constants: enchant API choice, grace seconds, Pick Lock macro form, Poisons opener, item IDs.

---

## Phase 2: Coat watch (read-only)
The ring frame shows the coat line, and a plain in-combat alert fires when a coat drops or runs low. There are no buttons yet.

**Files**:
- New: `RogueUtilityKit/UI.lua`, `Coats.lua`.
- Modified: `Logic.lua`, `Data.lua`, `Core.lua`, `RogueUtilityKit.toc`, `tests/run.lua`.

**Key changes**:
- `RUK.ReadCoats() -> { mh = Coat|nil, oh = Coat|nil }`, using the API chosen in Phase 1.
  - `Coat { has: bool, msLeft: number|nil, charges: number|nil, enchantID: number|nil, weapon: bool }`
  - Secret values give nil fields, and the last state is kept.
- `RUK.IsWeapon(slot) -> bool` (`classID == 2`).
- `Logic.CoatStatus(coat, opts) -> "ok" | "low" | "none" | "skip" | "unknown"`
  - nil or 0 charges with `has` true means time is checked only.
  - "skip" means not a weapon, or the hand is ignored.
- `Logic.InGrace(now, enteredAt, graceSec) -> bool`
- `Logic.CoatText(mh, oh, names) -> string`, e.g. `"MH Instant VI 212 · OH 18m"`
- `Data.lua`:
  - `RUK.DATA.poisons[family] = { {id, rank, name}, ... }`, using Phase 1 IDs
  - `RUK.DATA.stones`
- `UI.lua`:
  - `RUKRing` frame: core badge, 2 text lines, `MakeMovable`, `Skin`
  - `RUKAlert` plain frame: pulse texture and text, safe to show in combat
- Events:
  - `UNIT_INVENTORY_CHANGED` (player only), `WEAPON_ENCHANT_CHANGED` and `PLAYER_ENTERING_WORLD` trigger Refresh
  - a 5 s ticker redraws on state change only

**Verify**:
- tests: CoatStatus (all 5 states, Crippling nil-charges), InGrace, CoatText.
- In game:
  - Apply poisons and the line shows each hand.
  - No warning for the grace window after `/reload`.
  - Let a coat run low in combat and `RUKAlert` fires with no errors.

---

## Phase 3: Coat buttons + preferences
One click coats each hand with the preferred family; right-click applies the preferred stone. The addon learns enchant IDs as you apply, and gets its first Settings window.

**Files**:
- New: `RogueUtilityKit/Settings.lua`.
- Modified: `UI.lua`, `Coats.lua`, `Logic.lua`, `Core.lua`, `tests/run.lua`.

**Key changes**:
- `Logic.BestRank(family, counts) -> itemID | nil`, the highest owned rank.
- `Logic.CoatMacro(itemID, slot) -> string`, `"/use item:%d\n/use %d"`.
- `Logic.LearnEnchant(map, prevID, newID, itemID, dt) -> map`. It records `newID -> itemID` when `dt <= 3`.
- `RUKCoat_mh` and `RUKCoat_oh`:
  - `SecureActionButtonTemplate`, created in an init
  - `type1` / `type2` = `"macro"`
  - `macrotext1` / `macrotext2` set in a refresher, out of combat only
- `char` defaults gain: `pref = { mh = {family, stone}, oh = {family, stone} }`, `stoneOn = false`, `ignore = { mh = false, oh = false }`.
- `Settings.lua`:
  - `RUKSettings` window with the Check helper
  - family and stone dropdowns per hand
  - stone toggle and per-hand ignore
  - all changes applied via `Run(cmd)`, which goes through the slash handler
  - `/ruk config`

**Verify**:
- tests: BestRank, CoatMacro, LearnEnchant (in window, out of window, overwrite).
- In game:
  - Left-click coats the correct hand.
  - Right-click stones it.
  - The line now names the poison after the first apply.
  - Clicks in combat do nothing harmful, and the macros update after combat.

---

## Phase 4: Kit check + hidden-until-needed ring
The core badge becomes the readiness verdict. The ring shows only when needed or on peek, and gains the Thistle Tea, Poisons-window and Flash Powder orbit buttons.

**Files**:
- Modified: `RogueUtilityKit/Logic.lua`, `UI.lua`, `Core.lua`, `Data.lua`, `Settings.lua`, `tests/run.lua`.

**Key changes**:
- `Logic.KitCheck(state, opts) -> { {key, ok, text} ... }, failCount`
  - `state { coats, counts, hasTea, teaSeen, skill }`
  - It is tested here with skill absent; the skill line arrives in Phase 5.
- `Logic.RingVisible(failCount, peek, always, inCombat, wasShown) -> bool`
  - In combat it always returns `wasShown`.
- `Logic.RingPoint(i, n, r, angle)`, copied.
- `RUK.ScanCounts() -> {[itemID]=n}`. It reads tracked IDs only via `C_Item.GetItemCount`.
- `BAG_UPDATE_DELAYED` only refreshes when a tracked count changed.
- Orbit buttons:
  - `RUKTea`: `type=item`.
  - `RUKPoisons`: a macro, or a PostClick `OpenTradeSkill`, per Phase 1.
  - `RUKFlash`: a plain count, not secure.
- Settings additions:
  - thresholds (minutes, charges, spares)
  - Always show
  - peek modifier (`IsAltKeyDown` / Ctrl / Shift)
  - lock
  - sounds (off by default)

**Verify**:
- tests: KitCheck (each line, Fadeleaf hint, Tea not nagged before it is seen), RingVisible (combat freeze).
- In game:
  - Fully kitted means the ring is hidden.
  - Dropping below a spare count shows it.
  - Alt peeks.
  - A hidden ring takes no clicks.
  - Entering combat doesn't move or hide the ring.

---

## Phase 5: Lockpicking line + lockbox button
The second text line shows skill against cap and the next box. One click picks the first lockbox in your bags that your skill can open.

**Files**:
- Modified: `RogueUtilityKit/Data.lua`, `Logic.lua`, `UI.lua`, `Core.lua`, `tests/run.lua`.

**Key changes**:
- `RUK.DATA.lockboxes[itemID] = req`, from GogoLoot (MIT), with a provenance comment saying "Classic values".
- `RUK.ReadSkill() -> {level, max} | nil` (`C_SkillInfo.GetSkillLineInfoByID(633)`, plus the fallbacks).
- `Logic.PickBox(bagItems, lockboxes, skill) -> {bag, slot, id} | nil, nextReq`
- `Logic.LockText(skill, nextReq) -> string`, e.g. `"Lockpicking 212/250 · next box needs 225"`
- `RUKLockbox`: secure, with `macrotext` using the Pick Lock form proven in Phase 1. It is desaturated when there is no box.
- KitCheck gains the skill line. `SKILL_LINES_CHANGED` triggers Refresh.

**Verify**:
- tests: PickBox (skill gates, picks the lowest, `nextReq`), LockText, KitCheck skill line.
- In game:
  - With a box in your bags, one click picks it.
  - The line updates on a skill-up.

---

## Phase 6: Bindings, docs, release `ruk-v0.1.0`
The addon becomes bindable, documented, listed and auto-packaged.

**Files**:
- New:
  - `RogueUtilityKit/Bindings.xml`, `README.md`, `CHANGELOG.md`
  - `.github/workflows/package-ruk.yml`
- Modified:
  - `RogueUtilityKit/Settings.lua` (minimap button)
  - `RogueUtilityKit/RogueUtilityKit.toc` (`Version: 0.1.0`)
  - `docs/index.html` (ADDONS), root `README.md`

**Key changes**:
- `Bindings.xml`: `CLICK RUKCoat_mh:LeftButton` and the same for oh, Tea, Poisons, Lockbox. `BINDING_HEADER_RUK` and the `BINDING_NAME_*` globals.
- `RUKMinimapButton`: left-click opens settings.
- `package-ruk.yml`: a copy of `package-wuk.yml` with the path `RogueUtilityKit/**`, the tag `ruk-v`, and the title "Rogue Utility Kit".
- `ADDONS += { dir: "RogueUtilityKit", prefix: "ruk" }`.
- The README credits section names GogoLoot (MIT) and Lockbox Sparkles (MIT, skill-read approach), and says lockbox values are Classic until a tooltip confirms them.

**Verify**:
- tests pass, and the luacheck lint is clean.
- Key bindings appear under AddOns in the game's binding menu and fire.
- After merge, the workflow creates the `ruk-v0.1.0` release.
- The docs site lists the addon.

---

## Testing Checkpoints
1. **After Phase 1:** the addon loads, the rogue gate works, and `/ruk probe` output is saved. **Stop here** until `probe-results.md` exists and the constants are set.
2. **After Phase 2:** the coat state reads correctly per hand, with the grace window, the coat line and the combat alert.
3. **After Phase 3:** both coat buttons apply family and stone, enchant IDs are learned, and Settings opens.
4. **After Phase 4:** the kit badge verdict shows, the ring is hidden until needed with peek, the ring freezes in combat, and the 3 extra orbit buttons are there.
5. **After Phase 5:** the skill line shows, and the lockbox picks from bags.
6. **After Phase 6:** the addon is bindable, has a README and CHANGELOG, a `ruk-v0.1.0` release exists, and the site lists it.

Each phase: tests pass, deploy to `_forever_`, then the user checks it in game before the next phase starts.
