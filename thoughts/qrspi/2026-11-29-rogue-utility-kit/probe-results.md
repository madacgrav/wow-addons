# Probe results — `/ruk probe` on the user's rogue

Client: `1.60.1 71139`, out of combat (run 1, 2026-11-29, from screenshots). Build 71139 is the live build. verification.md said "build 71139 is wrong (71091)", but the live client reports 71139.

## R1 — temp-enchant APIs (out of combat): OBSERVED

`GetWeaponEnchantInfo()` (global) returns 12 values, all non-secret out of combat:

`true 232967 43 323 | true 1775894 0 22 | false nil nil nil`

| Hand | has | ms left | charges | enchant ID | equipped item |
|---|---|---|---|---|---|
| MH | true | 232967 (3.9 min) | 43 | 323 | 5321 |
| OH | true | 1775894 (29.6 min) | **0** | 22 | 16890 |
| Ranged/3rd | false | nil | nil | nil | — |

- **Crippling Poison reports 0 charges** while coated, which confirms the design's "charges 0 or nil means time only" rule. The OH coat was fresh Crippling: 29.6 min left, item 3775 in bags.
- MH: 43 charges at enchant ID 323. This matches Instant Poison (6947 in bags; tooltip "60 charges").
- Enchant IDs 323 (Instant I) and 22 (Crippling I) match the Classic enchant IDs. Learn-on-apply stays, but these can seed `char.enchants`.
- `C_Item.GetWeaponEnchantInfo` takes a slot argument and returns a table (`Usage: local enchants = C_Item.GetWeaponEnchantInfo(weaponSlot)`). The probe called it with no argument, so it errored. It isn't needed.
- `C_PaperDollInfo.GetTemporaryEnchantmentInfo(16|17)` returns a table, but the probe didn't print its contents. It isn't needed.
- **Decision:** `CONST.enchantAPI = "global"`.

## R1 — in combat: OBSERVED (run 3, open world, Hillsbrad)
`ctx: 1.60.1 71139 combat true`. `GetWeaponEnchantInfo()` returned `true 1731763 58 323 | true 1387288 0 22 | false nil nil nil`, so **no value is secret in combat**. The coat alert can read live values in combat. Inside an instance is untested.

## R2 — stone and poison on one weapon: PARTLY (run 2)
Run 2 had a Rough Sharpening Stone applied to the MH. `ctx … last used 3775`.

`GetWeaponEnchantInfo()` returned `true 1789829 0 40 | true 1684403 0 22 | false nil nil nil`.
- MH: enchant **40** (Rough Sharpening Stone, the Classic enchant ID), **0 charges**, 29.8 min.
- OH: enchant 22 (Crippling), still 28 min.

**Only one enchant per hand is reported.** The earlier Instant coat (323) had 3.9 min left in run 1. It may have expired before the stone went on, or the stone may hide it. **Open:** apply Instant over the stone and re-probe. Two results are possible:
- if MH then shows 323, poison wins the report;
- if it shows 40, the API reports the stone and poison detection on that hand is blind.

**Run 3:** Instant was applied over the stone (Instant 12 → 11 in bags). MH then reported **323, 58 charges, 28.9 min**. Applying a poison after a stone makes the poison the reported enchant.

Whether the stone survives underneath is unknown, and the API can't show it. Taken with run 2, the read appears to report the **most recent** coat on each hand.

Rules adopted for Phase 2:
- a hand whose reported enchant is a known stone gets status `"stone"`: no poison warning, text `MH stone 29m`;
- the coat tooltip advises applying the stone first, then the poison.

Either way, a stone shows up as a temp enchant with 0 charges, so **a stone enchant ID must never count as a poison coat**. Seed `char.enchants` with 40 → 2862, and classify by item family.
Rough Sharpening Stone item 2862 is confirmed. Its tooltip reads "Increase sharp weapon damage by 2 for 30 minutes. (1 Sec Cooldown)".

## R3 — enchant ID per poison: PARTLY
323 is Instant I (inferred: charges, and Instant in bags). 22 is Crippling I (0 charges, fresh 30 min). Confirm with `coat` clicks (`after click` lines).

## R4 — `/use item` then `/use 17` coats the off hand: OBSERVED
The user ran `/ruk probe coat oh` and the `RUKProbeButton` test button appeared. One click coated the off hand. No replace dialog was reported. The `after click` enchant line was not captured. The secure macro form `"/use item:<id>\n/use 17"` works, and by the same pattern `/use 16` covers the main hand (TackleBox lure precedent).

## R5 — Lockpicking skill: OBSERVED
- `C_SkillInfo.GetSkillLineInfoByID(633)` returns a table, with fields:
  - `rank` 135, `maxRank` 135, `name` "Lockpicking", `skillID` 633, `modifier` 0;
  - also `tempPoints`, `rankCost`, `stepCost`, `costType`, `isHeader`, `isCollapsed`, `isAbandonable`, `minLevel`, `parentSkillLineID`, `skillLineCategoryID` 9, `description`.
  - **The field names are `rank` / `maxRank`, not `skillLevel` / `maxSkillLevel`.**
- `C_SkillInfo.GetNumSkillLines` / `C_SkillInfo.GetSkillLineInfo(i)` also return the same table shape. Fallback confirmed.

## R7 — bag tooltip lines: OBSERVED
`C_TooltipInfo.GetBagItem(bag, slot).lines[i].leftText` is readable: "Soulbound", "Use: …", "Classes: Rogue", "Requires Level 20". No locked box was in bags, so "Locked" is untested.

## R8 — footlocker soft-interact: NOT YET RUN

## R9 — item IDs: OBSERVED (Classic IDs hold)

| Item | ID | Status |
|---|---|---|
| Thistle Tea | 7676 | confirmed. "Instantly restores 100 energy. (5 Min Cooldown)", Requires Level 5 |
| Instant Poison (I) | 6947 | confirmed. Soulbound (BoP). "60 charges", lasts 30 min |
| Crippling Poison (I) | 3775 | confirmed. Soulbound. 30% chance, 50% slow 12 s, 30 min |
| Leaded Vial | 3372 | confirmed |
| Flash Powder | 5140 | confirmed |
| Thieves' Tools | 5060 | confirmed. Soulbound, Unique, Requires Level 15 |
| Swiftthistle | 2452 | confirmed |
| Blinding Powder | 5530 | not in bags, unconfirmed |
| Fadeleaf | 3818 | not in bags, unconfirmed |
| Other poison ranks, stones | — | not in bags, unconfirmed |

Side note: Apothecary Vials 279395 is a quest item that matched "vial". Harmless.

## R12 — Poisons skill line: OBSERVED (info only)
`C_TradeSkillUI.GetProfessionInfoBySkillLineID(40)` returns `Poisons 74/135`, so skill line 40 is right for the `"window"` fallback. **`/cast Poisons` from the secure test button opened the Poisons window** (user confirmed). `CONST.poisonsForm = "cast"`.

## R6 — Pick Lock macro on a bag box: OBSERVED (works)
- The bag held two **Practice Lock** boxes, item **6712**, at 0,3 and 0,8. Their names match none of lockbox, junkbox or locked chest, so the probe's tooltip fallback found them.
- First click, `/cast Pick Lock\n/use 0 3`: the next `/ruk probe pick` saw only one locked box and targeted `/use 0 8`. **The macro form picks a bag box.** `CONST.pickForm = "macro"`.
- The `after click` enchant reads were unchanged, as expected.

## R7 — "Locked" readable from a bag tooltip: OBSERVED
`C_TooltipInfo.GetBagItem` line 2 reads `Locked` on a locked box, and disappears once the box is picked. Phase 5 can use it to skip boxes that are already picked: an item ID still in bags but no longer locked.

**Phase 5 data:** add `[6712] = 1` (Practice Lock) to `RUK.DATA.lockboxes`.
## Grace timing: OBSERVED
`grace first read: 3.2s has=true` after `/reload`. Before that, `GetWeaponEnchantInfo()`'s first return was nil. `CONST.graceSec = ceil(3.2) + 1 = 5`, the default, unchanged.
