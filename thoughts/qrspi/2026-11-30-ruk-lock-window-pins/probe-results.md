# Probe results — `/ruk probe lock` (run 1, 2026-11-30, from screenshot)

Client `1.60.1`, out of combat. Location: Ratchet pirate ship, The Barrens.

## R11: map ID and position — OBSERVED
- `map: 1413 The Barrens 0.6505 0.4543`.
- Classic uiMapID 1413 is correct for The Barrens.
- Player position 0.6505, 0.4543 is next to the seeded Buccaneer's Strongbox points (65.08,45.42 / 65.06,45.50 …). That is a gap of under 0.0005, about a yard. The seeded Barrens coordinates land on the boxes.
- The other zones are not checked.

## R8: soft-interact on a world chest — NOT OBSERVED
- `softinteract: none` at both probe calls. No `SOFT` trace line appeared during the 60 s window while opening.
- No tooltip lines were printed, so nothing was hovered at probe time.
- No object ID is available from this run.

## Open spell — OBSERVED
- `SENT: 1804 Pick Lock` was followed by `OK: 1804 Pick Lock`.
- Then `LOOT_READY 0.00s`, `LOOT_OPENED 0.25s` and `LOOT_READY 0.25s` after the cast, ending with "You loot 1 Copper".
- Picking a world chest fires `UNIT_SPELLCAST_SUCCEEDED` with spell 1804, and the loot window follows within 0.25 s.
- An "Opening" spell was not seen. It is not needed for locked chests.

## Bag lockbox tooltip — NOT RUN
No lockbox was in bags, so no `bag <id>` line appeared.

## Footlocker — NOT RUN

## Decisions
- `openSpells = { [1804] = true }`.
- `confirmEvent = "cast"`.
- `objFromGUID = false`. There is no soft-interact identity, so confirmation is position-only and learned pins are off. The `ObjFromGUID` helper stays, tested but unused, so a later probe can turn it on.
- `lockReqPattern`: keep the plan default `"Lockpicking %((%d+)%)"` plus the localised fallback. If parsing fails, the row stays "Classic".
- `mapCheck`: Barrens 1413 is confirmed. The other Classic uiMapIDs are assumed until pins are checked in phase 3.
