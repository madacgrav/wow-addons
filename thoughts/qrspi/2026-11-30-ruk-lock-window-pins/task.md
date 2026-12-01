# Task

Build **phase 2 of RogueUtilityKit (RUK)**, release `ruk-v0.2.0`, on top of the shipped `ruk-v0.1.0` MVP (ring, coat buttons, kit check, lockpicking line, lockbox button). Phase 2 is the lockpicking half:
- a **Lock window** with Route, Boxes and Doors tabs;
- **chest pins** on world map and minimap, seeded as "reported" and marked "confirmed by you" when the player opens one (friend confirmation waits for phase 3 Comm);
- a **route with alternative spots** per skill bracket and a local "spot busy" flag that moves the suggestion to the next spot (the second ring text line, e.g. "Lockpicking 212/250 · Slag Pit lower (busy: try Azshara)");
- the **lockbox table checked against bag tooltips** ("Requires Lockpicking (N)") rather than trusted;
- **named poison loadouts**, deferred from the MVP.

Source brief: `thoughts/qrspi/2026-11-29-rogue-utility-kit/source-rogue-addon-review.md` (RUK section, phase 2 row, "Locked world objects and the route" section). Read `thoughts/qrspi/2026-11-29-rogue-utility-kit/verification.md` and `probe-results.md` before design. Key corrections:
- QuestieDB coordinates are not cleanly GPLv3. Seed chest objects from Lockbox Sparkles (MIT) first; use Questie only to cross-check.
- Shadowforge Lock may go grey at 280, not 265. The 250+ bracket and the grey offset are settings, and skill-ups get logged.
- No lockbox row is tooltip-confirmed for Forever.
- Probe R8 (identify a footlocker when opened) and R11 (do seeded coordinates land on boxes) are still open. They decide how "confirmed by you" is detected.

Out of scope: Comm/friend sync (phase 3), Board, shopping list, request queue (phase 4), Rogue Combat Kit.
