# Verification of the source review (2026-11-29)

This checks `source-rogue-addon-review.md` against three things:
- the web, through two fact-check passes;
- this repo's code;
- the Forever API index in the wow-forever-addon skill.

Statuses:
- **OK** = confirmed.
- **PARTLY** = some details confirmed, others not.
- **WRONG** = contradicted.
- **OPEN** = unverifiable from outside the game.

Read by: design, structure and plan phases. Not read by research.

## Corrections that change the design

| Doc claim | Status | Finding | Design effect |
|---|---|---|---|
| QuestieDB coordinates are reusable under GPLv3 | **WRONG / risk** | Questie's LICENSE.md is "all rights reserved" except GPLv3-consenting contributions (consent date 21.10.2026). The name and logo are excluded. The team can't speak for every former contributor. | Don't copy QuestieDB coordinates outright. Seed chest objects from Lockbox Sparkles (MIT) first. Use Questie only to cross-check, or attribute it and accept the risk. |
| Roguetastiq tables are cross-check only | OK, firmer | There is no LICENSE file and a "license-pending" badge. Its catalog has no Flash Powder, Blinding Powder, Fadeleaf or Thistle Tea IDs. | Those four IDs still need an in-game dump (R9). |
| Shadowbound and Emboscao are GPL-3.0 | **OPEN** | Neither repo could be found. | Don't plan on reusing them. |
| Shadowforge Lock goes grey around 265 | **WRONG / conflict** | ConquestCapped says Shadowforge gates give a point from 280. The Wowhead article would not load. | Make the route's 250+ bracket a setting. Log skill-ups. Don't hardcode 265. |
| Poisons unlock at 20 through quest 2478, ending in Hillsbrad | **WRONG** | Quest 2478 teaches Thistle Tea (Barrens, then Shenthul in Orgrimmar). The Horde poison quests are 2479 and 2480 ("Hinott's Assistance", Tarren Mill). Crippling comes from a trainer at 20, Mind-numbing at 24, Deadly at 30, Wound at 32. | Fix the quest checklist data (late phase). Kit check: Thistle Tea is a quest unlock. |
| Hotfix build 71139 | **WRONG** | The linked build is 1.60.1.71091. The BoP text is confirmed for Nov 25, 2026, marked temporary with no end date. No reversal found (search index weak after Nov 17). | Count only the player's own stock. Recheck the Blizzard hotfix thread before shipping. |
| Come & Get It merged into Tracking Eye | **PARTLY** | Tracking Eye Revisited reads as including it, but a separate Come & Get It addon still exists. | The chest-callout parser should accept both message formats. Check the actual text in game. |
| Open Sesame is a companion addon | **PARTLY** | It supports Forever, but its README says it is the final release and points to GogoLoot. | The README companion list should name GogoLoot as well. |
| ForeverAuras has about 291K downloads | **PARTLY** | The CurseForge page shows 2.48M, v1.4.22, Forever 1.60.1. | Only background; RCK competes with it even more than the doc says. |

## Claims still unverified (need in-game probes)

- **Crippling Poison has no charges.** No readable source. Classic lost poison charges entirely in TBC, and Forever says every poison type has a charge limit. Logic still treats "enchant present, no charges" as coated, which is safe either way. Probe R1.
- **Reinforced Locked Chest needs 250.** Picky comments were unreadable, and ConquestCapped doesn't list it. ConquestCapped also says its lockbox values are Classic values, with the Forever DB showing a placeholder of 1. **None of the lockbox table is confirmed for Forever by tooltip** (the doc's "tooltip-confirmed" rows rested on unreadable Picky comments). Check tooltips (R7).
- **Venom 6s, +30% damage, +20% application.** wowfdb returned 403. Only Shank's 10s cooldown is confirmed. This is RCK scope.
- **Instant VI had 115 charges in Classic.** Not on the cited page. 250 in Forever is OK.
- **Whether `GetWeaponEnchantInfo` goes secret in combat.** No source covers it. The repo's own WCK research (2026-10-21, line 172) lists "rogue poisons" as whitelisted non-secret spells (aura whitelist, 12.0.1 notes). That is about spells and auras, not the weapon enchant read. Probe R1 with `issecretvalue` in combat.
- **`/ruk` slash collision.** None found; GitHub code search was unavailable.
- **Kaydee's Pockets interval ranges** (1–60 min, 1–120 min). Defaults of 2 and 10 are OK; the ranges are unverified.

## Confirmed

- Lockbox Sparkles is MIT. Practice Lockbox is 178244 at skill 1, skill line 633, Pick Lock spell 1804. **Skill read: `C_SkillInfo.GetSkillLineInfoByID(633)` in pcall**, falling back to `GetSkillLineInfo` and then `GetProfessionInfo`. This answers most of R5.
- Forever Rogue is MIT and has `research/data.json`. Its STATUS says "verified headlessly, 2026-11-19" and not installed live.
- Picky is MIT.
- Roguetastiq's poison and vial IDs match the doc's list exactly.
- Kaydee's Pockets: 8,476 downloads, All Rights Reserved, party/raid and guild toggles, change-only sends, pauses in combat. v1.1.7 is dated Nov 22.
- Instant Poison VI has 250 charges. Poisons and stones last 30 minutes and stack with stones, weightstones and Windfury.
- Thistle Tea recipe 18160 is in Wowhead Forever.
- Players still need Flash Powder for Vanish under Reagent Economy (report dated Nov 16; may have been fixed since).
- Junkboxes 1/70/175/250, and Ornate Bronze 1, Heavy Bronze 25, Thorium 225, Eternium 225, all appear in ConquestCapped, which sourced them from Classic.
- Combo points are secret (beta forum post, Sept 17). Forever runs the Midnight secrets system.
- Naming: no addon is called RogueKit, Rogue Toolkit, Rogue's Toolkit or RogueUtilityKit (the doc's collision claims weren't reproduced). The closest is **"Wick's Poisons and Things", which calls itself "the rogue kit for WoW Forever"**. Keep the full name RogueUtilityKit and avoid "rogue kit" wording.

## Repo checks

| Doc claim | Status | Evidence |
|---|---|---|
| Repo is GPLv3 | OK | Root `LICENSE` |
| WUK ring has a core and six orbit buttons, with two text lines | OK | `WarlockUtilityKit/UI.lua:10`, `:300` (6 orbit buttons around the shard core, soulstone and assignment lines) |
| Views switch only out of combat | OK | `UI.lua:232` `if InCombatLockdown() ... return` |
| Settings live in the addon's own window | OK | `WarlockUtilityKit/Settings.lua:26` `WUKSettings` frame, plus minimap button `:86` |
| A 5-second backup poll is the repo convention | OK | `TackleBox/Core.lua:203` 5s ticker, reading only while lured |
| TackleBox's lure is detected by a different enchant ID | **Not in repo** | TackleBox reads only the first return of `GetWeaponEnchantInfo` (`Core.lua:172-178`). It never reads an enchant ID. That the doc's ID-based approach separates lure from poison is plausible but unverified. |
| Bindings.xml convention | PARTLY | Present in WCK and BusinessCard; WUK has none |
| File layout starts with "libraries" | PARTLY | Only TackleBox embeds libs (HereBeDragons). WUK has no `Data.lua`. |
| `_forever_\Interface\AddOns` install path | OK | Matches the deploy memory |

## API check (Forever API index)

All the calls RUK needs are listed:
- `C_Item.GetWeaponEnchantInfo`, global `GetWeaponEnchantInfo` (in luacheck std), and `C_PaperDollInfo.GetTemporaryEnchantmentInfo`. The wiki marks the global as deprecated in 12.1.0, while Forever is 16001. Prefer the `C_` form or confirm the global in the probe.
- `C_SkillInfo.GetSkillLineInfoByID`, `GetSkillLineInfo`, `GetProfessionInfo`.
- `C_TradeSkillUI.CraftRecipe` and `OpenTradeSkill` (Poisons window, R12).
- `C_TooltipInfo.GetBagItem` (R7), `GetWorldCursor`, `GetTradeTargetItem` and `GetTradePlayerItem`.
- `C_Map.GetBestMapForUnit`, `GetPlayerMapPosition`, `SetUserWaypoint` and `CanSetUserWaypointOnMap`.
- `C_ChatInfo` (addon messages), `UnitIsGameObject`, `issecretvalue`, `GetItemCount`, `GetInventoryItemID`, `InCombatLockdown`.

Listing doesn't mean the call behaves as expected on Forever. Probes R1–R12 still decide that.
