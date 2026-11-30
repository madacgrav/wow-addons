# Task

Build **RogueUtilityKit (RUK)**, a new WoW Forever addon for the user's rogue and their friend group. It mirrors WarlockUtilityKit's ring: a kit check ("am I ready?") with one click per failure. It covers poison coats on each hand (with time and charge thresholds, optional sharpening stone), spare reagents and Thistle Tea, Lockpicking skill and route, verified chest pins, a lockbox button, and later friend sync over addon messages.

Source: `source-rogue-addon-review.md` in this folder, copied from `Downloads\Rogue addon comments and other sites.md`. It is the second-pass review of CurseForge, GitHub, wago.io and the forums. Its RUK section is the brief, and its rules come from comments on shipped addons:
- Hidden until action is needed.
- Poisons detected by item ID and enchant ID, never by name.
- Login grace before the first enchant read.
- Crippling Poison has no charges.
- Poison and stone can sit on one weapon.
- Narrow event handling.
- Sounds and chat are off by default.
- Settings live in RUK's own window.
- Buttons are bindable through `Bindings.xml`.

Phased build: phase 0 is `/ruk probe`, phase 1 is the `ruk-v0.1.0` MVP ring, phase 2 is the Lock window and pins, phase 3 is Comm, and phase 4 is the Board and shopping list. The doc's Rogue Combat Kit (RCK) half is out of scope; it comes after RUK phase 2.

**Read `verification.md` before the design phase.** It records these corrections to the source doc:
- QuestieDB is not cleanly GPLv3; use it only to cross-check.
- Shadowforge Lock may go grey at 280, not 265.
- The poison quest chain is wrong in the doc.
- The doc's "tooltip-confirmed" lockbox values are really Classic values.
- The hotfix build number is wrong.
- "Wick's Poisons and Things" calls itself "the rogue kit for WoW Forever".

Name: keep the folder `RogueUtilityKit`. Avoid "Rogue Kit" in titles because of collisions. The repo is GPLv3, so MIT and GPL data tables such as Lockbox Sparkles, Picky and QuestieDB can be seeded with attribution.
