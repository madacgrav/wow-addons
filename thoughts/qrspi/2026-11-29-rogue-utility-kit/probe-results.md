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

## R1 — in combat: NOT YET RUN
`armed: enter combat` printed, but no `ench combat` line yet.

## R2 — stone and poison on one weapon: NOT YET RUN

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
`C_TradeSkillUI.GetProfessionInfoBySkillLineID(40)` returns `Poisons 74/135`, so skill line 40 is right for the `"window"` fallback. Whether `/cast Poisons` opens the window is NOT YET RUN.

## R6 — Pick Lock macro on a bag box: NOT YET RUN
## Grace timing: NOT YET RUN
