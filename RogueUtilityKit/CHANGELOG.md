# Changelog — Rogue Utility Kit

Versions match `## Version` in `RogueUtilityKit.toc`; each version is published as a `ruk-vX.Y.Z` GitHub release.

## [0.2.0] — 2026-11-30

### Added
- **Route on line 2**: the lockpicking spot for your skill bracket. Alt-click line 2 (or `/ruk busy`) marks it busy and suggests the next spot; the flag clears after 30 minutes or when you leave the zone.
- **Chest pins** on the world map and minimap for 138 seeded footlockers and strongboxes, tinted red (too hard) or grey (no skill-ups). Click a pin for a waypoint.
- **Confirmed by you**: opening a chest with Pick Lock turns the nearest pin gold, saved account-wide.
- **Lock window** (`/ruk picks`, or click line 2) with Route, Boxes and Chests tabs.
- **Tooltip-checked lockboxes**: "Requires Lockpicking (N)" read from bag tooltips replaces the Classic value.
- Settings: map pins, minimap pins, grey offset, Lock window button. `/ruk pins`, `/ruk set grey`, `/ruk probe lock`.
- Embeds LibStub, CallbackHandler-1.0 and HereBeDragons.

## [0.1.0] — 2026-11-29

### Added
- **Kit ring** hidden until something is missing (hold Alt to peek); the badge lists every check and counts failures.
- **Coat watch** for each hand: poison name, charges or minutes left, login grace, stones shown but never treated as poison, and an alert that works in combat.
- **Coat buttons**: left-click your best rank of the chosen poison family, right-click your stone; poison names are learned as you apply them.
- **Kit checks** for spare poisons, Flash Powder, Blinding Powder, Thieves' Tools and Thistle Tea, each once you know the spell that needs it.
- **Thistle Tea, Poisons window and Flash Powder** buttons.
- **Lockpicking** line and a **lockbox** button that picks the next box you can open.
- Settings window, minimap button, key bindings and `/ruk probe` diagnostics.
