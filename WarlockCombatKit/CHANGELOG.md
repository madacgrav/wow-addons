# Changelog — Warlock Combat Kit

All notable changes to this addon. Versions match `## Version` in `WarlockCombatKit.toc`; each version is published as a `wck-vX.Y.Z` GitHub release.

## [0.5.0] — 2026-12-05

### Added
- Dual spec: two config sets per character (Spec 1 and Spec 2), each with its own rotation rules, cast slots and alt clicks. Pick the active set from the new SPEC row in the settings window. Spec 2 starts as a copy of Spec 1.
- "Copy other spec" button that overwrites the active set with the other one, after a confirm.
- "Follow game spec" option, off by default, that switches sets with your talent spec.
- `/wck probe` reports the game spec group and the active set.

### Changed
- Saved rotation rules, cast slots and alt clicks move into Spec 1 automatically.

## [0.4.0] — 2026-11-23

### Changed
- Settings window redesigned: themed to match Warlock Utility Kit, split into General, Rotation, Cast slots and Alt clicks tabs, and it remembers its position and last tab.
- Rotation rules show spell icons and use arrow and remove buttons; every setting has a hover tip.

## [0.3.0] — 2026-11-23

### Added
- Rotation bar buttons can cast a situational spell on right-click and another on Shift+click, chosen per spell in the new "Alt clicks" settings section. Unset clicks cast the button's own spell.

## [0.2.2] — 2026-11-23

### Added
- `/wck probe` reports secret-identity checks (`C_Secrets`) and the pet's target; the trace logs the row key chosen for each cast (`KEY`) and casts dropped because the game hid their spell or cast ID (`DROP`).

### Fixed
- In dungeons, rows show the mob's name even though the game hides it from addons (the name is handed to the game to display).
- In dungeons, each target you switch to gets its own row instead of every cast sharing one "Target" row. A row with no name at all shows "Enemy 1", "Enemy 2"…; the succubus's Seduction target gets its own "Pet target" row.
- In dungeons, a dead target's row clears even though the game hides its GUID.

## [0.2.1] — 2026-11-23

### Changed
- Rotation buttons stay in colour and grey out only while their spell is on cooldown (not the global cooldown), then return to colour when it is ready. The suggested spell is shown by its purple pulse alone. Shadow Bolt, Fear and Banish are included.

## [0.2.0] — 2026-11-16

### Fixed
- Rule and slot spell menus list every active spell in your spellbook, grouped by spellbook tab, instead of a fixed list. Wrack and other talent spells now appear. (#28)

### Added
- **Rotation buttons.** A movable bar of round, clickable buttons: one per spell in your rules, then Shadow Bolt, Fear and Banish in a fixed group at the end. The suggested spell pulses purple. Rule edits made in combat apply after combat. Toggle with "Show rotation buttons". (#28)
- Bar buttons other than the suggested spell are greyed out (still clickable); the Shadow Bolt button glows fel green during Nightfall. Right-click the circle to open options. (#28)

### Changed
- The summoning circle's core is now a clickable **Life Tap** button (it pulses when a rule suggests Life Tap), and the rotation bar is docked to its right; the circle and bar move together. The suggestion now shows as a pulsing bar button instead of the core icon. (#28)

## [0.1.0] — 2026-10-22

First release: an in-combat helper for warlocks, separate from Warlock Utility Kit.

### Added
- **Summoning-circle panel.** No box:
  - a breathing purple aura, a turning rune ring and a shadow swirl around a round next-spell core;
  - enemy rows hang off a fading cord as purple soul bands with round spell icons.
- **Cast map panel.**
  - One row per enemy you cast on, keyed by GUID. Rows show icons for your DoTs, curses, banes and CC, fading with age.
  - Casts are paired from your own cast events.
  - Seduction lands on the pet's target.
  - Rows clear when the mob dies (nameplates on) or when combat ends.
- **CC highlight.**
  - Rows with a fresh Fear, Banish, Seduction, Death Coil or Howl of Terror pulse purple.
  - Optional Fear marker above enemy nameplates, open world only and off by default.
- **Nightfall alert.** A proc icon that lights up, pulses and plays a sound while Shadow Bolt is instant.
- **Rotation helper.**
  - The panel core shows the first matching rule from a per-character list.
  - Conditions: off cooldown, not cast on target in N s, proc up, target marked, usable.
  - Rule editor in settings.
  - Display only.
- **Mouseover cast slots.**
  - Six `Bindings.xml` slots, bound in Blizzard's Key Bindings.
  - Each casts its spell on your hostile mouseover, or your target.
- **Settings window, minimap button,** and the slash commands `/wck config`, `show`, `hide`, `lock`, `reset`.
- **`/wck probe` diagnostics.**
  - Prints in-combat API facts, the cast-map rows and a 40-event trace.
  - Saves its output to `WarlockCombatKitDB.lastProbe`.
