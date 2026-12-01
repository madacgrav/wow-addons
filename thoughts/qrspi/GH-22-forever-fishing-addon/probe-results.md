# Probe Results — TackleBox

## Run 1 — 2026-10-22, site 1 (plain, Orgrimmar / Valley of Spirits)
Client `1.60.1 70450`, `WOW_PROJECT_ID` 18. Character at Fishing 1/75, out of combat. No fish, quest fish, Surfer Shoes or Draught in bags.

- **Skill read:** `GetProfessions()` → `7 8 5 9 6`; fishing index = 9.
  - `GetProfessionInfo(9)` → `Fishing | 136245 | 1 | 75 | 2 | 79 | 356 | 0 | -1 | 0 | Fishing`. So skillLevel 1, max 75, skillLine 356, skillModifier 0 (8th return). `TB.ReadSkill` reads this correctly.
  - `C_TradeSkillUI.GetProfessionInfoBySkillLineID(356)` → `0/0 mod 0`. The fallback path returns nothing useful on Forever (guarded by `maxSkillLevel > 0`).
- **Fishing spell:** `C_Spell.GetSpellInfo(7620)` → `Fishing id 7620`. 131474 → nil. Forever uses 7620.
- **`IsFishingLoot`:** a function exists. This settles the conflict between the wiki and the Fishing Buddy fork for this build.
- **Auras out of combat:** `GetAuraDataByIndex` gave `1086 Demon Armor exp 717156.77`; spellId, name and expirationTime are all plain, not secret. `GetPlayerAuraBySpellID(1086)` works and returns the same expiration.
- **Bag item classes:** fishing pole 6256 = class 2/20; Nightcrawlers 6530 = class 0/8 (consumable/other). Lures are consumables, not trade goods.
- **lastChannel / lastLoot:** none (no cast this session).

### Bug found
- The `/tb` usage line printed `/tb showide|lockeset|probe|flash`. A single `|` followed by `h` or `r` is a chat escape code, so `|h` and `|r` were eaten. Fixed by printing `||`. `flash` was also dropped from the usage line until Phase 3b adds it.

## Run 2 — 2026-10-22, site 3 (cast left alone, no click; same place)
- **Channel info:** `lastChannel: 7620 start 716446213 end 716476213 secret false`.
  - `UnitChannelInfo` start and end times are plain milliseconds, not secret.
  - The full channel is 30 000 ms, so a cast lasts **30 s**. `TB.DATA.castSeconds = 30` stays; the cast bar can use the real times.
- **Trace:** `+0.00 CHANNEL_START 7620`, then `+20.81 CHANNEL_STOP`, with no `LOOT_READY`.
  - The channel ended early at ~20.8 s, not at 30 s. This fits the Classic rule: an unclicked bite ends the cast ("fish got away") after its short window.
  - So a no-loot `CHANNEL_STOP` before the end time likely means a missed bite, while a stop at the end time means nothing bit. The addon still cannot see the bite itself.
  - This is one sample, not confirmed.
- **lastLoot:** none. This is consistent with no click.

## Run 3 — 2026-10-22, second cast, no loot (same place)
- **Channel info:** `lastChannel: 7620 start 716521695 end 716551695 secret false`. The channel is again 30 000 ms.
- **Trace:** `+75.48 CHANNEL_START 7620` and `+107.11 CHANNEL_STOP`, so the stop came 31.63 s after the start. That is about 1.6 s past the channel's end time. No `LOOT_READY`.
- **Reading:**
  - Cast 1 stopped well before the end time (20.8 s). Cast 2 stopped at or just after it.
  - If "early stop = missed bite" holds, cast 2 had no bite.
  - Either way, `CHANNEL_STOP` can arrive more than 1 s after the nominal end time. Any end-vs-early comparison needs about 2 s of slack.
- **Open:** what the player did on each cast (no click vs a click on the bobber) is not in the trace. Ask before relying on the early-stop rule.

## Run 4 — 2026-10-22, site 2 (after a catch; Orgrimmar / Valley of Honor)
- **Skill:** `GetProfessionInfo` → `2 | 75 | ... | 356 | 25`. Skill is 2/75 with **skillModifier 25**.
  - The fishing pole is no longer in bags, so it is equipped. The +25 most likely comes from the pole or a lure; the source is not confirmed.
  - This confirms the 8th return is the modifier.
- **Catch:** `lastLoot: hasAPI true fishing true`, loot 1 `[Raw Longjaw Mud Snapper] q1 x1`. Bag item `6289 Raw Longjaw Mud Snapper q1 class 7/8`.
  - Common fish are quality 1, class 7 (trade goods), subclass 8 (meat).
- **Event order:** `+398.34 CHANNEL_STOP`, then `+398.35 LOOT_READY 1`.
  - Loot arrives about 10 ms **after** the stop. `TB.IsMiss` (loot ≥ stop − 0.5 s) treats this as a catch.
  - `LOOT_READY` fired once for this window.
- **Other casts in the same trace:**
  - 156.41→179.02 (22.6 s): stopped, no loot.
  - 373.12→386.65 (13.5 s): stopped, no loot.
  - 388.40→398.34 (9.9 s): catch.
  - Early no-loot stops are common at this skill level, which fits missed or escaped bites.
- Every channel is again 30 000 ms, never secret.

## Run 5 — 2026-11-23, Orgrimmar / Valley of Honor, Fishing 205/225
- **Trace:** `CHANNEL_START 7732`. The channel spell is the Fishing rank, not 7620: at skill 205 it is 7732 (Expert).
- **Effect:** with only 7620 in `fishingSpells`, the cast bar, miss count and one-key reel never ran. All four Classic rank IDs (7620, 7731, 7732, 18248) are now listed.
- **Override bindings:** `SetOverrideBinding`, `SetOverrideBindingClick` and `ClearOverrideBindings` exist (`override bindings: true`).

## Item IDs from client data (wago.tools DB2, build 1.60.1.70450, same build as the probes)
- **Source:** `ItemSparse` and `Item` CSV for `?build=1.60.1.70450`. This is the build string the probe reported, so the IDs are the client's own.
- **Check:** each ID can be confirmed in game with `/dump C_Item.GetItemInfo(<id>)`.

| ID | Name | Quality | Class/sub |
|---|---|---|---|
| 16967 | Feralas Ahi | 1 | 15/0 |
| 16970 | Misty Reed Mahi Mahi | 1 | 12/0 (quest) |
| 16968 | Sar'theris Striker | 1 | 12/0 (quest) |
| 16969 | Savage Coast Blue Sailfin | 1 | 12/0 (quest) |
| 8827 | Draught of Water Walking | 1 | 0/2 |
| 276274 | Surfer Shoes | 3 | 4/1 (cloth feet) |
| 6529 / 6530 / 6532 / 6811 / 7307 / 6533 | Shiny Bauble / Nightcrawlers / Bright Baubles / Aquadynamic Fish Lens / Flesh Eating Worm / Aquadynamic Fish Attractor | 1 | 0/8 (Attractor 0/14) |
| 279965 / 279966 / 279967 | Fishing Rack / Fishing Hut / Fish Bowl (placeables) | 1 | 0/8 |
| 273141 / 273119 | Blueprint: Fishing Rack / Fishing Hut | 2 | 9/9 |
| 273636 | Chef's Knife | 1 | 7/11 |
| 273295 | Seasonal Fish Steaks ("seasonal fish ready to be used in recipes"); likely the knife product, unconfirmed | 1 | 7/8 |
| 274026 | Extravagant Extravaganza Coin | 3 | 15/4 |

- The item is spelled **"Draught of Water Walking"**, not "Waterwalking". The probe's name filter missed it, so it was searched by name here.
- **No separate Uncommon/Rare fish items exist** in this build. The only quality ≥ 2 fish are the old Bloated/Angelfish containers and quest fish.
  - So Forever's Uncommon/Rare catches are most likely the same item IDs with a higher quality at loot time (item bonus).
  - **Impact on Phase 3:** read quality from the loot slot (`GetLootSlotInfo` quality) and store the best seen per catch. `C_Item.GetItemQualityByID` returns base quality only.
- **No "Unique Fish" item** was found by name. Unique fish stay unlisted until a catch shows one.
- Rack/Hut buff spell IDs are not in item data. They still need probe site 4.

## Forever lures, web-sourced (2026-11-30, verify in game)

| ID | Name | Effect | Source |
|---|---|---|---|
| 291005 | Camper's Lure | +60 Fishing, 5 min, conjured, looted from Fishing Hut; guides say Fishing 50 | wowhead.com/forever/item=291005 |
| 259846 | Wide-Brimmed Fishing Hat | cloth head; use attaches a +25 lure for 10 min (spell 1265220 Fishing Hat Lure) | wowhead.com/forever/spell=1265220, outof.games item 259846 |

- **291005 confirmed in game (2026-11-30, `/dump C_Item.GetItemInfo`):** "Camper's Lure", quality 1, item level 20, required level 0, Consumable/Devices (class 0/14, same as Aquadynamic Fish Attractor), stacks to 20. GetItemInfo has no skill field; `req = 50` still rests on the guides until a tooltip shows "Requires Fishing".

Not added: "Secret" Bait (+25, 10 min per guides). No item ID was found. Confirm the others with `/dump C_Item.GetItemInfo(291005)`.

## Spell and skill data from client DB2 (build 1.60.1.70450)
Sources are `SpellName`, `SpellEffect` and `ItemSparse.RequiredSkill/RequiredSkillRank`.

**Unlock skills (Fishing = skill line 356)**

| Item | Required Fishing |
|---|---|
| Blueprint: Fishing Rack | 140 |
| Fishing Rack | 140 |
| Blueprint: Fishing Hut | 300 |
| Fishing Hut | 300 |
| Fish Bowl | 20 |
| Chef's Knife | 275 (plus level 35) |

This settles the Rack ~140 / Hut 300 conflict in the guides.

**Placeable spells**
- **Rack (1307247) and Hut (1307246):** each summons a game object (effect 50) and creates an area trigger (effect 179; misc 43850 for the Rack, 43851 for the Hut). Neither applies an aura directly.
- **Craft spells:** 1262990 makes the Rack and 1262998 makes the Hut (effect 24).

**Candidate buff auras** (effect 6, aura 4 = dummy)
- `1280341 Uncommon Fishing`
- `1280342 Rare Fishing`
- The guides say the Rack allows Uncommon catches and the Hut allows Rare. So the likely mapping is Rack = 1280341 and Hut = 1280342, applied by the area triggers. **Needs an in-game check at a camp.**

**Other auras found**
- `1225455 Luremaster` (aura 4)
- `1277246 Fishing Lure`
- `1299323 Master Angler!`
- Fish Bowl's buff aura was not identified: 1255254 triggers 1229745, which only creates an item.

**Water-walking auras** (aura 104 = water walk)
- `11319 Water Walking`: the Draught's aura in Classic.
- `1299351` and `1310296 Water Walking`: likely Surfer Shoes or other new sources.
- `546` (shaman) and `1221095 Water Walk`.
- Spell 11447 "Draught of Water Walking" creates an item (crafting), so it is not an aura.

## Still needed
- Site 4: at a Campsite Fishing Rack / Fishing Hut.
- Site 5: with water-walking active.
- Item IDs: the four Artisan quest fish, Surfer Shoes, Draught of Waterwalking, any Uncommon/Rare/Unique fish, and the Chef's Knife product.

## Run 6: pools, position, map hooks (2026-11-23)

### Library licences (offline)
- HereBeDragons 2.18-release (2026-10-03): BSD 3-clause per CurseForge (repo has no LICENSE file). Bundling OK with notice reproduced; no endorsement by name.
- LibStub: public domain (file header).
- CallbackHandler-1.0: Ace3 LICENSE.txt, BSD-style plus "Redistribution of a stand alone version is strictly prohibited". Embedded copies inside addons are the standard Ace3 use; ship LICENSE.txt alongside.

### In-game, probe A (no pool targeted, no cast), build 1.60.1 71037
- `map: 1413 pos 0.46504247188568,0.38428139686584 facing 2.0246276855469` in The Barrens / Lushwater Oasis: C_Map position and GetPlayerFacing readable, not secret.
- `map hooks: AddDataProvider function mixin table`: WorldMapFrame data providers exist.
- `SoftTargetInteract: 1`: soft-interact on.
- `softinteract: false obj false name nil guid nil`, `tooltip: false nil`: nothing targeted or hovered at probe time.
- `lastChannel: none`, no trace: no cast yet. GetProfessionInfo(fishing) level 206/225 mod 0.

### In-game, probe B (mouse over pool), The Barrens / The Stagnant Oasis
- `tooltip: true School of Deviate Fish`: pool name readable from GameTooltipTextLeft1, not secret, out of combat.
- `softinteract: false obj false name nil guid nil` while standing at the pool with SoftTargetInteract 1: fishing pools do not become soft-interact targets.
- `map: 1413 pos 0.56155204772949,0.43042528629303 facing 1.97043633461`.
- Conclusion: learning and detection use the tooltip path. Pool name must come from a hover at or shortly before the cast (cache last hovered pool with a timestamp).
- Cast-at-pool trace not yet captured.
Steps: face a pool and run `/tb probe`; mouse over it and run `/tb probe`; cast and catch, then `/tb probe`. Paste `TackleBoxDB.lastProbe` here.

## Run 7: camp (2026-11-23)

### 7A: `/tb camp` away from a fire
- Item use spells (`C_Item.GetItemSpell`): Fish Bowl 279967 -> 1307245, Fishing Rack 279965 -> 1307247, Fishing Hut 279966 -> 1307246, Basic Campfire Kit 279981 -> 1307227 ("Basic Campfire").
- Journeyman 279961 / Expert 279974 kits: name nil, spell nil (not owned, item data not cached).
- `C_Container.GetItemCooldown` readable, not secret: 0/0/1 for all owned camp items (no cooldown running).
- `C_Spell.GetSpellCooldown` for place spells 1307247/1307246: 0/0.
- Recipe known: `C_SpellBook.IsSpellKnown(1229745)` true (Fish Bowl), false for Rack 1262990 / Hut 1262998 (not learned). `C_TradeSkillUI.GetRecipeInfo(id).learned` false for all three with the profession window closed: not usable as a known-check.
- Bags: Fish Bowl x6, Basic Campfire Kit x2, Bolt of Runecloth 14048 x1, Raw Brilliant Smallfish 6291 x3, Coated Cerulean Vial 17693 x1. No Empty Vial.
- No helpful auras at the time.

### 7B: kit from a secure `type=item` button
- Click opens a ground-target placement cursor; a second click places the campfire. Placement works from a secure item button (two clicks).

### 7C: `/tb camp` next to the placed Basic Campfire
- Aura `1283391 Campfire Nearby`, expirationTime 0 (lasts while near the fire): campfire detection = this aura.
- Kit consumed on use: Basic Campfire Kit x2 -> x1.
- All three campfire kits share a cooldown after placing: `GetItemCooldown` start 1092365.017, duration 300 (5 min) on 279981, 279961, 279974.
- Camp items unaffected by the kit cooldown: Fish Bowl / Rack / Hut still 0/0/1.
- Kit use spells: Journeyman Campfire Kit 279961 -> 1307252, Expert Campfire Kit 279974 -> 1307237 (now cached).
- Trace: `CAST_OK 1307227` with `BAG_UPDATE_COOLDOWN` around it.

### 7D: Fish Bowl placed at the campfire, craft buttons
- First bowl click: `UI_ERR You cannot place a feature that close to a creature or object.` Second try: `CAST_OK 1307245`, Fish Bowl consumed (x6 -> x5). Placement = ground-target cursor, like the kit.
- Shared camp cooldown: after the Bowl, `C_Container.GetItemCooldown` = start 1092461.161, duration 3600 on Fish Bowl, Fishing Rack and Fishing Hut (even unowned). `C_Spell.GetSpellCooldown` on place spells 1307247/1307246 = same 3600. Kits keep their separate 300 s cooldown. Cooldown source: item cooldown.
- Auras after placing (not seated a full minute): only `1283391 Campfire Nearby`. No Fish Bowl buff observed; the 1 h camp cooldown starting at placement stands in for "camp active".
- Craft: `api` button -> `pcall(C_TradeSkillUI.CraftRecipe, 1229745)` returned true (no error) but no CAST_OK/CRAFTED trace was captured (no Empty Vial in bags). `window` button -> `OpenTradeSkill(356)` returned true, true. macro / spell results pending.

### 7E: seated at the camp after placing the Fish Bowl
- Aura `1229741 Camp Benefits`, expirationTime 1096217.168 (~1 h after placement): the camp buff. One shared buff, not per item. Not secret out of combat.
- Rack/Hut-specific buffs (1280341/1280342) not observed (no Rack/Hut placed); "Camp Benefits" is the confirmed state.
- `C_TradeSkillUI.GetRecipeInfo(1229745).learned` now true: it only answers after the Fishing window has been opened once. `C_SpellBook.IsSpellKnown(recipe)` answers at any time: use it as the known-check.
- Clicking camp items during the shared cooldown: `UI_ERR Item is not ready yet.` (game handles it).
- `CAST_OK 1278067` seen once while seated (unidentified; likely the camp-benefit sit trigger).

### Run 7 conclusions
- Campfire detection: aura 1283391 "Campfire Nearby". Kits are consumed; all kits share a 300 s cooldown.
- Camp active: aura 1229741 "Camp Benefits" (~1 h).
- Shared camp cooldown: `C_Container.GetItemCooldown(<any camp item>)`, 3600 s, starts at placement (Bowl/Rack/Hut and their place spells).
- Placement: secure `type=item` click opens a ground-target cursor; second click places. Camp items are consumed.
- Known recipe: `C_SpellBook.IsSpellKnown(recipeSpell)`.
- Craft buttons (user report): `macro` (/cast Fish Bowl) -> "Item is not ready yet" (name resolves to the item, not the recipe); `spell` (type=spell 1229745) -> nothing happens.
- Craft method: one-click methods unproven (no reagents in bags; CraftRecipe pcall returned no error). Chosen: "window" (`C_TradeSkillUI.OpenTradeSkill(356)` returned true). Revisit with reagents in bags.
- Reagent IDs: Raw Brilliant Smallfish 6291, Bolt of Runecloth 14048 confirmed in bags. Empty Vial / Simple Wood / Seasonal Fish Steaks / Crystal Vial / Raw Mithril Head Trout not seen.
