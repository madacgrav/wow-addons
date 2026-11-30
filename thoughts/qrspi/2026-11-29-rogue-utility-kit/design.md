# Design Discussion — RogueUtilityKit (RUK) probe + MVP

Scope of this cycle: **Phase 0 (`/ruk probe`) and Phase 1 MVP (`ruk-v0.1.0`)**. The later phases (Lock window and pins, Comm, Board and shopping list) each get their own QRSPI cycle once probe results exist. Inputs are task.md, research.md and verification.md. The source review is `source-rogue-addon-review.md`.

## Current State

- **No rogue code exists.** Nothing in the repo reads Lockpicking skill, casts Pick Lock, handles lockboxes, or reads more than the first return of `GetWeaponEnchantInfo` (research Q2, Open Areas).
- **Closest template: WUK's ring.**
  - `PLAYER_LOGIN` inits create every frame and secure button (`WarlockUtilityKit/Core.lua:151-158`).
  - A core badge sits inside 6 orbit buttons, with two text lines underneath (`UI.lua:298-351`).
  - `LayoutRing` and `SetView` are guarded against combat (`UI.lua:156-179, 230-241`).
  - `CombatFreeze` forces the ring open on `PLAYER_REGEN_DISABLED` (`UI.lua:243-250`).
  - Only `macrotext` changes after creation, and only out of combat (`UI.lua:365-368`).
- **Closest enchant code: TackleBox's lure check.**
  - It uses a boolean read only (`TackleBox/Core.lua:176-180`).
  - Refresh is debounced by 0.1 s (`Core.lua:45-53`).
  - Its triggers are `UNIT_INVENTORY_CHANGED` filtered to the player (`:69`), `WEAPON_ENCHANT_CHANGED` (`:200`), and a 5 s backup ticker that runs only while a lure is on (`:202-204`).
  - It has no login grace and no `PLAYER_ENTERING_WORLD` handler (research Q2).
- **Slot use pattern.** A secure macro uses the item, then the slot: `"/use item:<id>\n/use 16"` (`TackleBox/Actions.lua:107`).
- **Item counting.**
  - WUK classifies by item name (`WarlockUtilityKit/Core.lua:30-44`).
  - TackleBox counts by ID with `C_Item.GetItemCount(id[, true])` (`TackleBox/Core.lua:90-94`, `Actions.lua:126`).
- **Shared conventions** (research Q6) cover the toc, `MergeDefaults`, the one-line `Secret`, `NS.On`, `inits` and `refreshers`, the probe's `P`/`S`/`Try` helpers saving to `db.lastProbe`, and `tests/run.lua` loading Data and Logic under lua5.1.
- **Release.** Releases use a `package-*.yml` per addon, with the version read from the toc and a `<prefix>-v` tag. Each addon is listed in `docs/index.html` `ADDONS` and the root README (research Q7).

## Desired End State

### Phase 0: `ruk-v0.0.x`, probe only, deployed but not released

- **What ships.** A loadable `RogueUtilityKit` addon. For non-rogues, `/ruk` prints "rogues only" and the addon makes no frames. On a rogue, `/ruk probe` prints and saves `key: value` lines for:
  - **R1.** All 8 `GetWeaponEnchantInfo` returns, plus `C_Item.GetWeaponEnchantInfo` and `C_PaperDollInfo.GetTemporaryEnchantmentInfo` if present. Read out of combat, and again in combat via `/ruk probe combat`, which arms a read on the next `PLAYER_REGEN_DISABLED` plus 1 s. Each value is shown as `SECRET` when it is secret.
  - **R2.** The same reads with a stone and a poison on one weapon (user runs it after applying both).
  - **R3.** A dump of the enchant ID for each equipped coat, alongside the item the user last used.
  - **R4.** Whether `/use item:X` then `/use 17` coats the off hand, and whether a replace dialog appears. `/ruk probe coat <mh|oh>` is a test button the user clicks.
  - **R5.** `C_SkillInfo.GetSkillLineInfoByID(633)`, with fallbacks to `GetSkillLineInfo` and `GetProfessionInfo` (Lockbox Sparkles' order, verification.md).
  - **R6.** A test button whose macro is `/cast Pick Lock` followed by `/use <bag> <slot>` on the first locked box in bags.
  - **R8.** A soft-interact name and tooltip line when targeting a footlocker.
  - **R9.** An item-ID dump: every bag item whose name matches poison, powder, vial, Thieves' Tools, Thistle Tea, Fadeleaf, Swiftthistle, or a stone. Name matching is used here only, in the probe, to discover IDs. Also `C_TooltipInfo.GetBagItem` lines, to test whether a "Locked" flag is readable (R7).
  - **R12.** Whether `/cast Poisons` opens the Poisons window.
- **Checkpoint.** The user runs the probe on their rogue. I transcribe the output into `probe-results.md`. Phase 1's detection constants are set from those results.

### Phase 1: `ruk-v0.1.0` MVP

- **The ring.** A WUK-style ring, **hidden until action is needed**.
  - **Core: kit badge.** Green tick when ready, amber or red count of failures otherwise. Hovering lists every kit line and its state. There is a single "Kit" view; the Poison and Lock views are left out of the MVP.
  - **Six orbit buttons:**
    1. Main-hand coat.
    2. Off-hand coat.
    3. Lockbox (Pick Lock on the first box in bags whose required skill is at or below your skill).
    4. Thistle Tea.
    5. Poisons window.
    6. Flash Powder counter (count only, no action).
  - **Text line 1.** For example `MH Instant VI 212 · OH Crippling II`: poison name, rank and charges where reported, or minutes left when no charges are reported.
  - **Text line 2.** For example `Lockpicking 212/250 · next box needs 225`.
- **Kit check.** A pure `Logic.KitCheck(state, opts)` returns failures for:
  - each weapon hand that is uncoated, under its time threshold, or under its charge threshold (charges are only checked when the game reports them);
  - spare poisons below N for each hand's preferred family;
  - Flash Powder below N;
  - Blinding Powder below N, with a Fadeleaf hint when Fadeleaf is held;
  - no Thieves' Tools;
  - no Thistle Tea, only once the recipe or item has been seen;
  - Lockpicking skill below cap.
- **Coat buttons.**
  - **Left-click** uses your highest owned rank of that hand's preferred family, then the slot (`/use 16` or `/use 17`).
  - **Right-click** applies that hand's preferred stone, if the stone option is on.
  - When the hand is not a weapon (shield, held-in-off-hand item, empty), the button is desaturated and that kit line is skipped.
  - A per-hand "ignore" setting silences warnings for a swap weapon.
- **Visibility.**
  - The ring shows when a kit line fails, when the peek modifier is held (Alt by default), or when "Always show" is on.
  - **Out of combat:** buttons show, hide and lay out normally.
  - **In combat:** secure frames freeze. A separate plain, non-secure "coat alert" texture and text pulses when a coat drops. A hidden ring keeps `EnableMouse(false)`.
- **Settings.** RUK's own window, built like `WarlockUtilityKit/Settings.lua:25-83`:
  - preferred poison family per hand (dropdown);
  - preferred stone per hand (dropdown);
  - the stone option on or off;
  - time threshold (minutes) and charge threshold;
  - spare-count thresholds;
  - Always show, the peek modifier, and lock frames;
  - a per-hand ignore setting;
  - sounds (off by default, each mutable) and chat (off by default).
  - A minimap button opens the window.
- **Bindings.** Each orbit button is bindable through `Bindings.xml` CLICK bindings (`WarlockCombatKit/Bindings.xml:1-8`).
- **Release.**
  - `package-ruk.yml` with tag `ruk-v0.1.0`.
  - `ADDONS += { dir: "RogueUtilityKit", prefix: "ruk" }` and a root README line.
  - The addon's own README covers credits and licences, and CHANGELOG starts at 0.1.0.

### Verification

- `lua5.1 RogueUtilityKit/tests/run.lua` passes. It covers `KitCheck`, the coat classifier, the nil-charges rule, login grace, the best-rank picker, the lockbox picker, the text-line formatters and the enchant-learning merge.
- **In game:**
  - On a rogue, the ring is hidden while kitted and appears when a coat is under its threshold.
  - Each coat button applies to the correct hand.
  - The Lockbox button picks a box from bags.
  - There are no false "uncoated" warnings for 5 s after login, `/reload` or a loading screen.
  - The in-combat alert fires without errors.
  - On a non-rogue alt there are no frames and no Lua errors.
  - Deploy to `_forever_\Interface\AddOns` before each in-game test.

## Patterns to Follow

- **Skeleton.**
  - `local ADDON, RUK = ...` at the top of every file.
  - toc load order: Data, Logic, Core, UI files. Interface 16001, `SavedVariables: RogueUtilityKitDB`, `SavedVariablesPerCharacter: RogueUtilityKitCharDB` (`TackleBox/TackleBox.toc:1-18`).
  - `MergeDefaults` copied verbatim (`TackleBox/Logic.lua:3-10`), with `version = 1` and a bump-and-migrate comment (`TackleBox/Core.lua:17`).
- **Guards and events.**
  - Secret guard one-liner (`TackleBox/Core.lua:5`), applied to every enchant, skill, tooltip and unit read.
  - `RUK.On` dispatcher (`TackleBox/Core.lua:8-15`).
  - `inits`/`refreshers` lists with `PLAYER_LOGIN` as the single creation point. Return early for non-rogues (`WarlockUtilityKit/Core.lua:151-158`).
- **Refresh.** Debounced by 0.1 s (`TackleBox/Core.lua:45-53`), not WUK's undebounced refresh (`WarlockUtilityKit/Core.lua:145-149`).
- **Secure buttons.**
  - Created in inits. `type` is set once; only `macrotext` is updated, in refreshers guarded by `if not InCombatLockdown()` (`WarlockUtilityKit/UI.lua:321, 365-368`).
  - Catch up on `PLAYER_REGEN_ENABLED` by calling Refresh (`WarlockUtilityKit/Core.lua:160`).
- **Ring.**
  - Copy `RingPoint`, `LayoutRing`, `MakeMovable`, `Skin`, glow and shine from `WarlockUtilityKit/UI.lua` and `Logic.lua:183-211`.
  - Collapsed means alpha 0 plus `EnableMouse(false)` (`UI.lua:166`).
- **Coat macro.** Item, then slot (`TackleBox/Actions.lua:107`).
- **Counts.** `C_Item.GetItemCount(id)` by item ID (`TackleBox/Actions.lua:126`). Bank counts are left out of the MVP.
- **Probe.**
  - Copy `S`, `P` and `Try`, saving to `db.lastProbe`, with a leading `ctx` line (`WarlockCombatKit/Core.lua:318-326`).
  - Output is `key: value`, with `SECRET` or `ERROR` markers.
- **Settings.** The `Check` helper, `WowStyle1DropdownTemplate` + `SetupMenu`, `UISpecialFrames`, and `Run(cmd)` through the slash handler (`WarlockUtilityKit/Settings.lua:5, 14-23, 53-61`).
- **Tests.** `tests/run.lua` loads Data and Logic with `eq()`, `-- Phase N` blocks, and `print("all tests passed")` (`TackleBox/tests/run.lua:1-8`).
- **Credits.** A "Libraries / Data" section in the README, as in `TackleBox/README.md:114-121`. Provenance comments sit above each data table (`TackleBox/Data.lua:39`).

### Do NOT follow

- **WUK's name-based item classification** (`WarlockUtilityKit/Core.lua:30-44`). It fails on non-English clients. Use item IDs.
- **TackleBox's boolean-only enchant read** (`TackleBox/Core.lua:177`). RUK needs time, charges and enchant ID per hand.
- **WUK's `CombatFreeze`, which forces the ring open into combat** (`UI.lua:243-250`). RUK freezes the ring in its current state and uses a non-secure alert instead.
- **WUK's undebounced Refresh**, which rescans bags on every `BAG_UPDATE_DELAYED` (`Core.lua:145-149, 159`).

## Design Decisions

1. **Cycle scope: probe plus MVP only.** The later phases rest on probe results; WUK grew the same way, one cycle per version.
2. **Probe before MVP, with a hard checkpoint.** Enchant returns 2–8, their secret status, the off-hand macro and Pick Lock on bag items are all unrecorded (research Open Areas). Phase 1 constants come from `probe-results.md`, not guesses.
3. **Hidden until needed, frozen in combat.** This was the most repeated user request in the review. Secure frames can't be shown or moved in combat, so the in-combat signal is a separate plain frame. "Always show" stays available as a setting.
4. **One preferred family per hand, best owned rank.** Predictable and needs no loadouts. The dropdown follows WUK's pet picker (`Settings.lua:53-61`). The stone goes on the right-click of the same button (`type2`/`macrotext2`), so the orbit stays at 6.
5. **Copy, don't share.** Ring, comm and settings code are copied into RUK; every addon in the repo is self-contained (research Q6).
6. **Identify by ID.** Bag items by item ID (`Data.lua` tables). Coats by enchant ID through **learn-on-apply**:
   - when an RUK coat button uses item X on a hand and that hand's enchant ID changes to Y within 3 s, store `char.enchants[Y] = X`;
   - it is seeded from the probe's R3 dump;
   - a coat whose ID is unknown shows "Coated" with time and charges and still passes the kit check.

   Shipping a full static enchant table would rest on unverified rank data (verification.md).
7. **Charges rule.** When the game reports no charge count for a coat (nil or 0) but the enchant is present, the hand counts as coated and only the time threshold applies. This covers Crippling either way; verification.md marks Crippling's charges unproven.
8. **Login grace.** No enchant verdict for 5 s after `PLAYER_ENTERING_WORLD`, which covers login, reload and loading screens. The kit badge shows a neutral state until the first valid read. TackleBox has no such handler; RUK adds one.
9. **Narrow events.**
   - `UNIT_INVENTORY_CHANGED` filtered to the player; `WEAPON_ENCHANT_CHANGED`; `BAG_UPDATE_DELAYED` filtered on "any tracked ID changed"; `SKILL_LINES_CHANGED`; `PLAYER_REGEN_ENABLED`/`DISABLED`; `PLAYER_ENTERING_WORLD`.
   - A 5 s ticker does one enchant read and redraws only when the state changes.
   - There is no `GET_ITEM_INFO_RECEIVED` handler.
10. **Enchant API choice.** Use whichever of the global, `C_Item` or `C_PaperDollInfo` the probe shows returning non-secret values, wrapped in one `RUK.ReadCoats()` function. The wiki marks the global as deprecated in 12.1.0, while Forever is 16001 (verification.md).
11. **Lockbox data.**
    - Item skill levels come from the GogoLoot table (MIT) and are cross-checked against ConquestCapped. They are marked "Classic values, check tooltip"; verification.md found none confirmed on Forever.
    - QuestieDB is not used (licence risk). Roguetastiq is used only to cross-check IDs.
    - Skill is read with `C_SkillInfo.GetSkillLineInfoByID(633)` (Lockbox Sparkles, MIT, credited).
12. **Naming.** The folder, title and tag are `RogueUtilityKit`, "Rogue Utility Kit" and `ruk-v`. The wording "rogue kit" is never used because "Wick's Poisons and Things" calls itself that (verification.md). The slash command is `/ruk`, with no known collision.
13. **Quiet by default.** Sounds and chat output are off, and each alert has its own mute.

## What We're NOT Doing

- The Lock window, Route, Boxes and Doors tabs, chest pins, HereBeDragons, alternative spots and the busy flag (phase 2 cycle).
- Comm, friend sync, the Board, assignments and `/ruk picks` (phase 3–4 cycles).
- The shopping list, bank counts, vendor stack rounding and the Fadeleaf conversion button (phase 4).
- Named loadouts, the Poison and Lock views, and view switching on the core.
- The trade-slot Pick Lock, the lockbox request queue, chest-callout parsing and the BusinessCard service.
- Vendor auto-buy, the pickpocket ledger, the quest checklist and the craft plan.
- Hooking bag item clicks (two shipped addons broke bag addons in combat this way).
- Any supply-a-friend poison feature (poisons are bind-on-pickup since the Nov 25 hotfix).
- Rogue Combat Kit.
- Controller support beyond `Bindings.xml`.

## Open Risks

- **Enchant reads may go secret in combat.** If so, the in-combat alert can only use the 5 s ticker's last valid read and the expiry time extrapolated from it. Decided after the probe (R1).
- **Replace dialog.** `/use 16` and `/use 17` might raise a replace-enchant dialog when a stone and a poison are both on one weapon, or might put the poison on the wrong hand (R2, R4).
- **Pick Lock macro.** `/cast Pick Lock` followed by `/use <bag> <slot>` might not target a bag item on Forever (R6). The fallback is a two-click flow: cast, then a prompt to click the box.
- **Poisons window.** `/cast Poisons` might not open it (R12). The fallback is `C_TradeSkillUI.OpenTradeSkill` with the Poisons skill line ID, as TackleBox's camp craft does (`TackleBox/Actions.lua:109-110, 121`).
- **Unconfirmed item IDs.** Flash Powder, Blinding Powder, Fadeleaf, Swiftthistle, Thieves' Tools and Thistle Tea come from Classic memory until the R9 dump. Deadly V and the four "new" beta poisons have no IDs.
- **Thistle Tea.** It is a quest unlock (2478); the kit line must not nag before it is seen.
- **Bind-on-pickup hotfix.** It may be reversed. That doesn't affect the MVP.
- **Login grace length.** 5 s is a guess based on PoisonUP's "few seconds". Logging the first valid read time in the probe would confirm it.
