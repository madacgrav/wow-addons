# Rogue Utility Kit

Rogue kit ring for WoW Forever. It watches the poison coat on each weapon, checks that you are carrying what a rogue forgets (spare poisons, Flash Powder, Blinding Powder, Thieves' Tools, Thistle Tea), and stays hidden until something needs your attention. One click coats a hand, opens the Poisons window, drinks Thistle Tea or picks a lockbox. Every action needs your click or key press.

- Client: WoW Forever (Interface 16001)
- Rogues only: on other classes `/ruk` prints "rogues only" and nothing is created.
- Poisons, stones and kit items are recognised by item and enchant ID, not by name.

## Install

1. Download `RogueUtilityKit-X.Y.Z.zip` from the repo's GitHub releases (tag `ruk-vX.Y.Z`).
2. Extract it so that the folder `RogueUtilityKit` sits in `World of Warcraft\_forever_\Interface\AddOns\`.
3. Restart the client.

## The ring

A round rogue badge sits in the middle with buttons around it and two text lines underneath.

- **Line 1:** each hand's coat with charges, or minutes left when the coat has no charge count, for example `MH Instant I 58 · OH Crippling I 24m`. Hands holding a shield, an off-hand item or a fishing pole are left out.
- **Line 2:** your Lockpicking skill and the spot to level it, for example `Lockpicking 80/150 · Zoram Strand`. **Alt-click** it when the spot is crowded: it reads `Zoram Strand (busy: try Windshear Crag)` until you Alt-click again, 30 minutes pass, or you leave the zone. A plain click opens the Lock window. The Lockbox button's tooltip says when your bags hold a box above your skill.

The ring is **hidden while you are fully kitted**. It appears when a kit check fails, while you hold the peek key (Alt by default), or always with **Always show**. It never moves or hides in combat. When a coat runs low or drops off, red text ("MH poison low", "OH no poison") pulses above the ring's spot, in combat too, even while the ring is hidden. Shift-drag the badge to move the ring.

For a few seconds after login, `/reload` or a loading screen the game has not reported weapon enchants yet. The coat line shows `MH ...` and nothing warns until the first real read.

## Kit check

Hover the badge for the list, green when fine and red when failing. The badge turns orange with the number of failures.

| Check | Fails when |
|---|---|
| Main / off hand coat | uncoated, under the coat-minutes threshold, or under the charges threshold (charges only count when the coat reports them; Crippling reports none) |
| Spare poisons | fewer than N of the hand's chosen poison family in bags |
| Flash Powder | fewer than N, once you know Vanish |
| Blinding Powder | fewer than N, once you know Blind (the line says when you could craft it from Fadeleaf) |
| Thieves' Tools | none, once you know Pick Lock |
| Thistle Tea | none, once you have carried any |
| Lockpicking | never: shown for information only |

A stone on a weapon is shown by name and never counts as a missing poison.

## Buttons

| Button | Does |
|---|---|
| Main hand / Off hand coat | **Left-click:** your highest rank of that hand's chosen poison family onto that hand. **Right-click** (when stones are on): that hand's stone. Glows when the hand needs a coat |
| Lockbox | Pick Lock on the locked box in your bags with the lowest requirement your skill can open; boxes already picked are skipped |
| Thistle Tea | Drinks one |
| Poisons | Opens the Poisons window |
| Flash Powder | Count only |

The game reports **one coat per hand**: the most recent one. Put the stone on first, then the poison, or the poison read is hidden behind the stone.

The first time you apply a poison through a coat button, the addon learns its enchant ID, so the line names it from then on. Instant Poison I, Crippling Poison I and Rough Sharpening Stone are known from the start.

## Lockpicking

**Chest pins.** Footlockers and strongboxes from the Ratchet pirate ship to Tyr's Hand appear on the world map, and on the minimap for your current zone. Hover a pin for its name and required skill; click it for a waypoint.

- **Reported** (faded): seeded location, not yet opened by you.
- **Confirmed by you** (gold): you opened a chest with Pick Lock within 10 yards of it. Saved for all your characters.
- **Red**: above your skill. **Grey**: no more skill-ups (setting: +65, +80 or +100 over the requirement; the real value is unsettled).

The game does not say which chest you opened, so confirmation goes by position: picking a box from your bags while standing next to a chest also confirms that chest.

**Lock window** (`/ruk picks`, or click line 2):

| Tab | Shows |
|---|---|
| Route | Every skill bracket with its spots; yours is lit, busy ones are red. Click for a waypoint, Alt-click to mark busy |
| Boxes | Each lockbox with its required skill and the source: **tooltip** (read from a box in your bags) or **Classic** |
| Chests | Each chest type per zone with how many of its pins you have confirmed |

## Settings

`/ruk` (or the minimap button) opens the window:

- Per hand: poison family, stone type, and **Don't warn (swap weapon)**.
- **Right-click applies a stone.**
- Warnings: coat minutes, coat charges, spare poisons, Flash Powder and Blinding Powder counts.
- Ring: Always show, Sound on alert (off by default), Lock frames, Peek key, Reset position.
- Lockpicking: Map pins, Minimap pins, the grey offset, and a Lock window button.

Key bindings for the coat, Lockbox, Thistle Tea and Poisons buttons are under **Options > Keybindings > AddOns > Rogue Utility Kit**.

## Slash commands

| Command | Does |
|---|---|
| `/ruk`, `/ruk config` | Settings window |
| `/ruk family mh\|oh <instant\|deadly\|wound\|crippling\|mindnumbing>` | Poison family for a hand |
| `/ruk stone mh\|oh <sharpening\|weight>` | Stone type for a hand |
| `/ruk stones` | Right-click stones on/off |
| `/ruk ignore mh\|oh` | Don't warn for that hand on/off |
| `/ruk set warnmin\|warncharges\|spare\|flash\|blinding\|grey <n>` | Warning thresholds and pin grey offset (any number) |
| `/ruk picks` | Lock window |
| `/ruk busy` | Mark the suggested lockpicking spot busy, or clear it |
| `/ruk pins map\|minimap` | Map or minimap chest pins on/off |
| `/ruk always` | Always show the ring on/off |
| `/ruk peek alt\|ctrl\|shift\|none` | Peek key |
| `/ruk lock` | Lock frames on/off |
| `/ruk sound` | Alert sound on/off |
| `/ruk reset` | Reset the ring position |
| `/ruk probe [combat\|coat mh\|coat oh\|pick\|poisons\|grace\|lock]` | Diagnostics (below) |

## Probe

`/ruk probe` prints what the client reports: every weapon-enchant value, Lockpicking skill, kit item IDs and their tooltip lines. The modes test one thing each: `combat` reads enchants after you enter combat, `coat mh|oh` and `pick` and `poisons` show a test button to click, `grace` measures the login delay after a `/reload`, and `lock` prints your map and target, then traces casts and loot for 60 seconds while you open a chest. The last run is saved in `RogueUtilityKitDB.lastProbe`.

## Notes

- Since the 25 November 2026 hotfix, rogue poisons and Blinding Powder are bind-on-pickup, so the kit only counts your own stock.
- Lockbox skill requirements are Classic values; the Forever database shows placeholders. If a box's tooltip disagrees, the tooltip is right.
- Blinding Powder, Fadeleaf, most poison ranks and stones use Classic item IDs that have not been seen in game yet.

## Data and credits

- Lockbox skill table: GogoLoot (MIT), cross-checked against ConquestCapped's Forever lockpicking guide.
- Chest object IDs, names and required skill: Lockbox Sparkles, Copyright (c) 2026 Josh McCann (jghost7), MIT. Reading Lockpicking skill through `C_SkillInfo` follows the same addon.
- Chest coordinates: compiled from public data originally from QuestieDB, used to cross-check. Spots and alternatives follow Forever lockpicking guides (Warcraft Tavern, ConquestCapped, wow-professions).
- Map pins: HereBeDragons by Nevcairiel (`Libs/HereBeDragons/LICENSE.txt`), with LibStub and CallbackHandler-1.0.

## Companions

- [Open Sesame](https://github.com/Gogo1951/Open-Sesame) opens unlocked boxes automatically.
- [Kaydee's Pockets](https://www.curseforge.com/wow/addons/kaydees-pockets) shares pickpocket records with your group.
- Poison item IDs are Classic IDs cross-checked against public databases.

## Development

`lua5.1 RogueUtilityKit/tests/run.lua` runs the pure-logic tests (CI runs the same). The version in `RogueUtilityKit.toc` drives the `ruk-v` release when a change reaches `main`.
