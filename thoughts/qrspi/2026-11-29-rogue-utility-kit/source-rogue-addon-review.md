# Comments reshape two rogue kit designs

The two-addon plan survives the new evidence, but its claim to uniqueness narrows and the poison half of the Rogue Utility Kit (RUK) has to behave differently from the first design. Reading about 200 CurseForge listings with their comment threads, GitHub, WoWInterface, wago.io and the Blizzard forums shows that **integrated rogue suites do exist** in early form (the largest, Slice Reminder, has 2.9K downloads; the most ambitious, Forever Rogue on GitHub, was tested on a level-4 character), that **WeakAura-style packs are available** through the ForeverAuras fork, and that **exactly one rogue addon syncs data between players**: Kaydee's Pockets, for pickpocketing only. What still exists nowhere is the combination the first design was built around: a kit check, lockpicking pins that are verified in game, and sharing of chest state among friends. Comments add a clear behavioural brief. The most repeated request across nine addons is "show it only when I need to act"; five addons broke on non-English clients because they matched poison names; four drew performance complaints for reacting to every item event; and charges, not the 30-minute timer, are what players say runs out. Of the 19 in-game probes the first design listed, third-party evidence now answers 2, partly answers 9 and leaves 8 open; none has been run on the user's own rogue, so every "answered" below means "reported by another author", not "measured". Limits carry through: Reddit, Wago Addons and all GitHub issue text were unreadable, the busiest comment threads were retrieved incompletely, and the forum sample is eight short threads.

## Six earlier claims need correcting, and one is confirmed

The first review rested on CurseForge listings and author descriptions alone, with no user comments and roughly 130 of 167 "rogue" results unopened. This pass read all nine "rogue" and four "poison" result pages plus the "pickpocket" and "lockpick" searches, and pulled comment text from CurseForge's own comment feed. The table records what changed.

| Earlier claim | What the new evidence shows | Effect on the designs |
|---|---|---|
| No single addon covers poisons, restock, lockpicking and pickpocketing; the closest hubs are Rogue Business and RogueMadeEasy | **Wrong as stated.** CurseForge carries Slice Reminder (2.9K), StBu Rogue Helper, Master Thief (about 143), Ravenholdt, RogueKit (about 32), Rogue's Toolkit by Xalaras (11), a launcher-style Rogue Toolkit (24) and Shadowpick (10) ([search page 3](https://www.curseforge.com/wow/search?search=rogue&version=1.60.1&page=3), [page 7](https://www.curseforge.com/wow/search?search=rogue&version=1.60.1&page=7)). GitHub adds Forever Rogue, Roguetastiq, Tinker's Belt, Shadowbound and Emboscao ([Forever Rogue](https://github.com/ninepointlabs/forever-rogue), [Roguetastiq](https://github.com/fantastiqlabs/roguetastiq)) | "One integrated kit" is no longer a differentiator on its own. The differentiators left are verified pins, friend sync and a kit check tuned to this group |
| No listing describes a combined readiness check | **Partly wrong.** Forever Rogue describes reminders for poisons, reagents, Thieves' Tools and class quests, including on leaving a capital ([README](https://github.com/ninepointlabs/forever-rogue)) | The kit check stays the core of RUK, justified by fit and by sync, not by absence |
| Friend-group features of any kind are absent | **Wrong.** Kaydee's Pockets (8.4K) shares pickpocket records over party, raid and guild ([Kaydee's Pockets](https://www.curseforge.com/wow/addons/kaydees-pockets)); ARS Intel is a private Alliance guild's map-sharing tool. A GitHub search for Forever rogue sync returned nothing ([search](https://github.com/search?q=forever+rogue+sync&type=repositories)) | Sync of chest state, skill and assignments remains unoccupied; Kaydee's is the precedent to study |
| WeakAura packs are not an option on Forever | **Wrong.** Official WeakAuras has no Forever build, but the ForeverAuras fork (about 291,500 CurseForge downloads) and Musca Auras run packs, and wago.io has a "ForeverAuras" import type with at least ten rogue packs ([ForeverAuras](https://www.curseforge.com/wow/addons/foreverauras), [wago.io search](https://data.wago.io/search/es?q=forever%20rogue&mode=wow&page=0)) | RCK competes with aura packs as well as addons; see the RCK section |
| Thistle Tea appears in no Forever source | **Wrong.** The recipe (item 18160) is in Wowhead's Forever database ([Wowhead](https://www.wowhead.com/forever/item=18160/recipe-thistle-tea)) | The Thistle Tea button and kit line stay |
| Install folder | **Confirmed.** The first design's `_forever_\Interface\AddOns\` is right; the `_classic_beta_` path recorded from beta-era CurseForge pages in the earlier notes is obsolete, and WowUp identifies Forever by the `_forever_` folder ([wowforeveraddons.com](https://wowforeveraddons.com/articles/wow-forever-addon-api), [Lockbox Sparkles](https://github.com/jghost7/LockboxSparkles)) | No change; one GitHub repo still says `_classic_`, so friends' install notes should spell the path out |
| Shank and Venom tracking is a Forever-only gap | **Narrowed.** Shank tracking was requested in Rogue Arsenal, Thousand Knives, Rogue HUD and RogueResources, and has shipped in at least two of them ([Thousand Knives comments](https://www.curseforge.com/wow/addons/thousand-knives-combo-points-for-rogues/comments), [Rogue HUD comments](https://www.curseforge.com/wow/addons/rogue-hud/comments)) | The Shank core stays in RCK but is no longer its selling point |

The suites are thin evidence of a filled niche. StBu's only comment calls it unusable because of constant Lua errors ([StBu comments](https://www.curseforge.com/wow/addons/stbu-rogue-helper-forever/comments)); Slice Reminder's most serious comment reports the CPU pegged for about 30 seconds at login ([Slice Reminder comments](https://www.curseforge.com/wow/addons/slicereminder/comments)); and the authors of Forever Rogue, Roguetastiq and Five Finger Rebate each state that behaviour is not yet verified in the live client ([Forever Rogue status](https://raw.githubusercontent.com/ninepointlabs/forever-rogue/HEAD/STATUS.md), [Roguetastiq](https://github.com/fantastiqlabs/roguetastiq), [Five Finger Rebate](https://github.com/plvsplvs/FiveFingerRebate)). The small CurseForge suites were read only as one-line search descriptions, so their real feature depth is unknown.

**Naming needs a decision before the first tag.** A CurseForge addon is already called RogueKit, a GitHub repo is `roguekit`, and three more projects are named Rogue Toolkit or Rogue's Toolkit ([search page 3](https://www.curseforge.com/wow/search?search=rogue&version=1.60.1&page=3), [GitHub search](https://github.com/search?q=forever+rogue+in%3Aname%2Cdescription&type=repositories)). The planned folder names `RogueUtilityKit` and `RogueCombatKit` do not collide with any folder seen, and should be kept in full; the umbrella name "Rogue Kit" should be avoided in titles, the site and release notes, because friends searching for it will find someone else's addon. Whether another addon registers `/ruk` or `/rck` was not established.

Where the other sites stand is quickly told. WoWInterface is irrelevant: its "Forever" category holds 16 to 21 general files and none for rogues ([WoWInterface](https://www.wowinterface.com/downloads/cat166.html)). GitHub is the real second shelf, with at least 40 Forever rogue repositories, nearly all created in November 2026 with zero or one star. wago.io's rogue packs are small (67 to about 1,200 views) and cover energy, combo points, cooldowns and poison reminders; a search for lockpicking or pickpocket imports returned nothing ([wago.io](https://data.wago.io/search/es?q=forever%20lockpicking%20OR%20pickpocket&mode=wow&page=0)). Wago Addons could not be read at all.

## Users ask for quiet, language-proof and light poison tools

Comment volume is lopsided. Rogue Arsenal has 121 comments, Lockbox Cracker 76 (almost all pre-Forever), Thousand Knives 48, PoisonUP 40, RogueResources 35 and Simple Poisons 33; the lockpicking map addons have 5, 7 and 0. Demand evidence is therefore strong for poisons and HUDs and weak for lockpicking, where complaints concern wrong data and not missing features. The table separates themes seen in several addons from single remarks.

| Theme | Where it appears | Weight |
|---|---|---|
| Hide elements until a threshold or combat | Simple Poisons (at least five users), Rogue Arsenal (at least four), PoisonUP, RogueResources, Slice Reminder, Poison Reminder Plus, NoPoizen, Sticky Fingers, Rogue HUD ([Simple Poisons](https://www.curseforge.com/wow/addons/simple-poisons/comments), [Rogue Arsenal](https://www.curseforge.com/wow/addons/roguearsenal/comments)) | Strongest recurring theme |
| Poison detection fails on non-English clients | Nightlock (Traditional Chinese), Simple Poisons (Portuguese), Rogue Arsenal (Russian), Poison Reminder Plus (German), Easy Poisons (Russian) ([Nightlock](https://www.curseforge.com/wow/addons/nightlock/comments), [Easy Poisons](https://www.curseforge.com/wow/addons/easy-poisons/comments)) | Recurring, five addons |
| Stutter or freezes from broad event handling | PoisonUP, Simple Poisons, Rogue Arsenal, Slice Reminder ([PoisonUP](https://www.curseforge.com/wow/addons/poisonup-forever/comments)) | Recurring, four addons |
| Poison and sharpening stone shown together | Simple Poisons, RoguePoison, Master Thief; stone mistaken for poison in Rogue Arsenal ([RoguePoison](https://www.curseforge.com/wow/addons/roguepoison/comments)) | Recurring, four addons |
| Warn on charges as well as time; sounds optional and mutable | PoisonUP (twice), Simple Poisons, NoPoizen; requests to silence sounds in Rogue Arsenal, Slice Reminder ([NoPoizen](https://www.curseforge.com/wow/addons/nopoizen/comments)) | Recurring |
| Features stop working in dungeons | Ultimate Rogue, Sticky Fingers, Kaydee's Pockets; Thousand Knives disables them on purpose ([Ultimate Rogue](https://www.curseforge.com/wow/addons/ultimate-rogue/comments)) | Recurring, four addons |
| Chat spam with no off switch | Cutpurse's Compass, Kaydee's Pockets ([Cutpurse's Compass](https://www.curseforge.com/wow/addons/cutpurses-compass/comments)) | Two addons |
| Crowded lockpicking spots | Two forum threads, Wowhead comments, three guides ([Blizzard forums](https://us.forums.blizzard.com/en/wow/t/lockpicking-pain/2427903), [Wowhead](https://www.wowhead.com/forever/news/the-best-way-to-level-lockpicking-to-max-in-wow-forever-383884)) | Recurring outside CurseForge |
| Poisons window hard to find, cannot be dragged to a bar | Two forum threads ([Blizzard forums](https://us.forums.blizzard.com/en/wow/t/poison-menu-on-action-bar/2407574)) | Two threads |
| Controller support for poison buttons | Two users of Simple Poisons | One addon |
| Silence warnings for a swap weapon | One PoisonFlow user ([PoisonFlow](https://www.curseforge.com/wow/addons/poisonflow/comments)) | Single remark |
| Missing footlocker spawns (two in the Slag Pit) | One Cutpurse's Compass user | Single remark |
| Shared drop list between users; doubt about peer-to-peer sharing | One Sticky Fingers user; one Kaydee's Pockets user | Single remarks, opposite directions |

The praise pattern matters as much as the complaints. Simple Poisons is liked for doing one thing, with one user contrasting it with addons that keep adding extras; Rogue Arsenal is repeatedly called the best all-round rogue addon and a replacement for an old WeakAura, and its author answers nearly every comment within a day or two. PoisonUP's and Thousand Knives' threads read the same way: request, then a release within days. A private addon cannot beat that responsiveness on general HUD features, which is a further reason not to compete there.

Forum discussion points the same direction from a different angle. No Blizzard forum thread read names a rogue addon at all; the community answer is a long macro post covering one-button poisons, stones and pickpocket openers ([Blizzard forums](https://us.forums.blizzard.com/en/wow/t/every-rogue-macro-you-will-ever-need-for-wow-forever/2416163)), and Method's Combat Rogue guide recommends no rogue-specific addon, steering players to Blizzard's Cooldown Manager and Personal Resource Display ([Method](https://www.method.gg/wow-forever/class-guides/combat-rogue/interface-addons-and-macros)). Three forum threads complain about burning through poison charges mid-fight; one live poster estimates a Deadly Poison coat at roughly 90 to 150 charges and a raid night at 10 to 15 gold in poisons and stones ([Blizzard forums](https://us.forums.blizzard.com/en/wow/t/forever-rogue-poison-changes-id-like-to-see/2422056)). That is a player estimate, not item data.

Several things the first design assumed players want were mentioned by nobody: Thistle Tea tracking, poison profiles by spec or zone, wrong pin coordinates, shared chest timers and poison assignment. With Reddit and Discord unsampled, that silence is a sampling limit and not proof of no demand; for a friends-only addon the group's own wishes outrank it anyway.

## Rogue Utility Kit: the same ring, quieter, keyed on IDs

**Purpose and scope.** RUK still answers "am I ready?" at a glance and gives one click per failure. It tracks and applies poisons, counts the consumables a rogue forgets, shows Lockpicking skill and where to raise it, pins locked chests, opens lockboxes, and shares pins, chest sightings, skill and assignments with friends who run it. It still does not rebuild vendor auto-buy, a full poison HUD, a stranger-facing lockpicking service or a pickpocket ledger. The companion list for the README grows: Open Sesame opens unlocked boxes automatically and marks Forever as supported ([Open Sesame](https://github.com/Gogo1951/Open-Sesame)), and Kaydee's Pockets covers pickpocket sharing.

| Feature | Status after this pass | Change driven by the new evidence |
|---|---|---|
| Kit check: both weapons coated, spare poisons, Flash Powder, Blinding Powder plus Fadeleaf, Thieves' Tools, Thistle Tea, skill versus cap | Keep; core | Add a charges threshold next to the time threshold. Count spares even when the Reagent Economy perk is active: players report Vanish still demanding Flash Powder with the perk, and Blind needs Blinding Powder regardless ([Half Baked Warcraft](https://halfbakedwarcraft.com/news/wow-forever-reagent-economy-perk-not-working/)). These are unconfirmed player reports |
| Coat buttons, one per hand, with named loadouts | Keep thin | Identify coatings by enchant ID and bag poisons by item ID, never by name. Add an optional stone per hand. Hidden until action is needed. Loadouts stay, but no comment asked for them, so they are a group preference, not a proven gap |
| Poisons-window opener | **New** | Players cannot find the Poisons list (it sits under Professions) and cannot drag it to a bar; the reported workaround is a `/cast Poisons` macro ([Blizzard forums](https://us.forums.blizzard.com/en/wow/t/poison-menu-on-action-bar/2407574)). Rogue Arsenal's author also says the window must be opened once for recipe data to be current ([Rogue Arsenal](https://www.curseforge.com/wow/addons/roguearsenal/comments)) |
| Shopping list counting bags and bank | Keep; list only | Round reagent counts to vendor stacks: items sold in fives cannot be bought singly ([PoisonRestock](https://www.curseforge.com/wow/addons/poisonrestock/comments)). Roguetastiq and Poison Satchel now describe vendor popups with missing-reagent cost, so this is overlap, not a gap |
| Lockpicking line and route | Keep | Add alternative spots per bracket and a friend "spot busy" signal; crowding is the documented pain |
| Chest pins with verification state | Keep; differentiator | Seed object IDs from Lockbox Sparkles' MIT table; keep "reported / confirmed by you / confirmed by a friend" |
| Locked chest and door table | Keep | Shadowforge Lock ceiling now rests on two sources |
| Box button for bag boxes and the trade slot | Keep thin | Do not hook bag item clicks: two addons that did stopped bag addons opening in combat ([Lockbox Cracker](https://www.curseforge.com/wow/addons/lockbox-cracker/comments), [EasyLockpick](https://www.curseforge.com/wow/addons/easylockpick/comments)). Recognise fished-up locked chests |
| Friend sync | Keep; phase 3 | Model on Kaydee's Pockets; drop any idea of handing poisons to friends |
| Pickpocket marks | Defer further | Kaydee's Pockets, Sticky Fingers, ZapZarap and Forever Rogue cover this; RUK keeps only the junkbox "skill met" line |
| Horde class-quest checklist | Late phase | A RestedXP rogue guide pack now covers the lockpicking and poison quests ([RXPGuides-Rogue](https://github.com/mutantsan/RXPGuides-Rogue)); lower priority |

**Design rules taken from comments.** Each rule below traces to a reported failure in a shipped addon.

*Show only when action is needed.* The ring's default becomes hidden, appearing when a kit item fails, a coat falls under its time or charge threshold, or the player holds a modifier key (a "peek" asked for in RogueResources). Simple Poisons' author first refused this because buttons are needed for switching poisons early, which is the steelman for an always-visible option; RUK keeps that as a setting. Two constraints follow from secure-button rules described by EllesmereUI Poisons' author: addons cannot show or move secure frames in combat ([EllesmereUI Poisons](https://www.curseforge.com/wow/addons/ellesmere-poisons/comments)), so the in-combat alert must be a plain, non-clickable indicator while the coat buttons change visibility only out of combat. Rogue Arsenal's hidden weapon icons stayed clickable, so a hidden RUK button must also have mouse input turned off.

*Identify by ID.* Nightlock's author moved from tooltip-name matching to the coating's enchant ID, which is identical in every language, after a Chinese client showed "No poison" on coated weapons; the tooltip fallback later misread a weapon's "wounds the target" proc line as Wound Poison ([Nightlock](https://www.curseforge.com/wow/addons/nightlock/comments)). The repo convention of matching English names stays for spells in RCK, but RUK's poison logic uses item IDs for bags and enchant IDs for weapons. A side benefit for this user: a fishing lure from TackleBox on the main hand is an enchant with a different ID, so it cannot be mistaken for a poison.

*Wait after login.* PoisonUP's author found the game has not reported weapon enchants immediately after login, producing a false expiry warning, and now delays checks a few seconds after login, reload and loading screens ([PoisonUP](https://www.curseforge.com/wow/addons/poisonup-forever/comments)). RUK's kit check does the same and shows a neutral state until the first valid read.

*Crippling has no charges.* Rogue Assistant's author reports Crippling was the one poison without charges, so a "charges greater than zero" test said it was missing ([Rogue Assistant](https://www.curseforge.com/wow/addons/rogue-assistant/comments)); a beta-era forum post says the same. `Logic.lua` treats "enchant present, no charge count" as coated and applies the charge threshold only to coatings that report charges.

*Poison plus stone on one weapon.* Simple Poisons' author confirms both can sit on a weapon in Forever, unlike Classic Era, and a guide adds that poisons stack with stones and Windfury ([Simple Poisons](https://www.curseforge.com/wow/addons/simple-poisons/comments), [ConquestCapped](https://conquestcapped.com/guides/wow-forever/wow-forever-combat-rogue-enchants/)). Each hand in RUK therefore carries two states. Simple Poisons' README says testing of simultaneous enchants is still pending ([Simple Poisons repo](https://github.com/Sukecz/SimplePoisons)), so how the client reports the pair remains a probe item. A non-weapon off hand counts as empty, a lesson from PoisonUP nagging about a shield.

*Narrow event handling.* PoisonUP's 230 to 265 ms freeze every five seconds came from a leftover diagnostic routine and from reacting to other players' inventory events, each rebuilding its menu; Simple Poisons dropped to about 30 FPS during auction scans because it handled every item-info event. RUK filters `UNIT_INVENTORY_CHANGED` to the player, ignores item events for IDs outside its own table, throttles bag scans, and keeps the repo's 5-second backup poll to a single enchant read that redraws only when state changed.

*Charge-based warnings.* PoisonUP added a charge threshold with a default of 10 after two requests. One guide puts Instant Poison VI at **250 charges** in Forever against 115 in Classic ([ConquestCapped](https://conquestcapped.com/guides/wow-forever/wow-forever-combat-rogue-enchants/)), so no Classic charge table can be reused; RUK reads charges at run time and ships the threshold as a setting. Sounds are off by default and each alert has its own mute, since requests to silence sounds are as common as requests to add them. Chat output is off by default.

*Other small rules.* Settings live in RUK's own window, as WUK's do; a Kaydee's Pockets user reported an options page embedded in Blizzard's settings interfering with the game's Discord sign-in (single report). A per-weapon "ignore" flag covers the swap-weapon case (single request). Buttons stay bindable through `Bindings.xml`, which also serves controller users.

**UI concept.** The ring keeps WUK's shape: a kit badge core, six orbit buttons, two text lines. The orbit changes by one slot: main-hand coat, off-hand coat, Lockbox, Thistle Tea, **Poisons window** (replacing the Blinding Powder button, whose count moves into the core's hover list along with the Fadeleaf conversion hint) and the Vanish-reagent counter. Each coat button shows a small stone pip when the stone option is on. The first text line now reads like "MH Instant VI 212 · OH Crippling II", charges where reported. The second line gains the alternative: "Lockpicking 212/250 · Slag Pit lower (busy: try Azshara)". Views (Kit, Poison, Lock), the Lock window with Route, Boxes and Doors tabs, the Board and `/ruk picks` are unchanged.

**File layout and conventions.** Unchanged from the first design: libraries, then `Data.lua`, `Logic.lua`, `Core.lua`, `UI.lua`, `Poisons.lua`, `Lock.lua`, `Map.lua`, `Trade.lua`, `Comm.lua`, `Board.lua`, `Panel.lua`, `Settings.lua`, with `tests/run.lua`; `## Interface: 16001`; SavedVariables `RogueUtilityKitDB` and `RogueUtilityKitCharDB`; tags `ruk-vX.Y.Z`; secure buttons created at load with attributes set out of combat; the `Secret(v)` guard; `/ruk probe`. `Data.lua` gains an enchant-ID table and a `stones` list; `Logic.lua` gains the login-grace, charge and alternative-spot functions, all testable under plain Lua 5.1.

**Probe status.** No probe has been run in game. The table records what other authors' statements now imply.

| Probe | Question | Status | New evidence |
|---|---|---|---|
| R1 | Are time, charges and enchant ID readable, for both hands, and do they go secret in combat? | Partly answered | Nightlock reads an enchant ID; PoisonUP ships time and charge thresholds ([Nightlock](https://www.curseforge.com/wow/addons/nightlock/comments), [PoisonUP](https://www.curseforge.com/wow/addons/poisonup-forever/comments)). No comment names the API call or addresses combat |
| R2 | With stone and poison together, what does the API report? | Partly answered | Coexistence confirmed; Simple Poisons draws the stone as a bar inside the poison button. Reporting order untested by its own author |
| R3 | Enchant ID per poison rank | Open | Nightlock's code holds such a table but it was not read; dump IDs in game |
| R4 | Does `/use 17` coat the off hand; is there a replace dialog? | Partly answered | Many shipped addons coat the off hand by click; PoisonUP once skipped the main hand and two HUDs lost click-to-apply after updates. Exact macro and the dialog are still unknown |
| R5 | How is Lockpicking skill exposed? | Partly answered | Lockbox Sparkles reads live skill including gear bonus and lists Lockpicking as skill line 633, matching the earlier guess ([Data.lua](https://raw.githubusercontent.com/jghost7/LockboxSparkles/HEAD/LockboxSparkles/Data.lua)). The call it uses was not identified |
| R6 | Secure Pick Lock on a bag item and on the trade slot | Partly answered | Click-to-pick on bag boxes works in EasyLockpick, Lazy LockBoxes and Lockbox Cracker; Pick Lock is spell 1804. Attribute form and trade slot remain open |
| R7 | Can "Locked" be read from a bag tooltip? | Open | Lockbox Sparkles parses "Requires Lockpicking (N)" from world-object tooltips, which hints tooltip reads work; nothing on bag items |
| R8 | Can a footlocker be identified when opened? | Partly answered | Lockbox Sparkles identifies world lockboxes through the soft-interact system plus tooltip parsing, and changes soft-interact settings only out of combat ([Lockbox Sparkles](https://github.com/jghost7/LockboxSparkles)) |
| R9 | Item IDs, Thistle Tea, duration, charges | Answered, pending an ID dump | Roguetastiq's catalogue repeats the poison IDs and supplies Leaded Vial 3372 and Crystal Vial 8925, which the first report had only from memory ([Catalog](https://raw.githubusercontent.com/fantastiqlabs/roguetastiq/HEAD/RoguetastiqCatalog.lua)); Thistle Tea exists; coats last 30 minutes; Instant VI has 250 charges. Flash Powder, Fadeleaf and Swiftthistle IDs are still unconfirmed |
| R10 | Addon whisper between ungrouped friends | Open | Kaydee's Pockets uses party, raid and guild only, which says nothing about whispers |
| R11 | Do seeded coordinates land on boxes? | Open | Guide coordinates for the Ratchet ship (about 65.0, 45.5) and Zoram Strand (about 11.3, 21.7) agree with the seed; a user found two Slag Pit boxes missing from Cutpurse's Compass |
| R12 | Craft a Poisons recipe through `C_TradeSkillUI` | Open | Only that the Poisons window must be opened for recipe data; Roguetastiq's crafting is unverified by its author |

**Friend sync after Kaydee's Pockets.** Kaydee's Pockets is the only working example of rogue data sync on Forever. It exchanges pickpocket records through in-game addon messages; party/raid and guild sharing are separate switches; records relay onward through other users; when one member robs a mob, the "pickpocketable" badge hides for the group and the refill timer syncs; it sends only changed data, pauses in combat, has configurable intervals (party 1 to 60 minutes, default 2; guild 1 to 120, default 10) and optional name sharing ([Kaydee's Pockets](https://www.curseforge.com/wow/addons/kaydees-pockets)). It is All Rights Reserved with no public repository, so its behaviour can be imitated and its code cannot.

Four implications follow. First, the pattern RUK planned is proven workable at 8.4K downloads: RUK's "opened" message for a footlocker is the direct analogue of Kaydee's "already robbed" state, and RUK should copy the change-only sends, the combat pause and the separate party and guild switches on top of WUK's paced queue. Second, a friend group does not need relaying or anonymity; leaving them out removes most of the complexity and the main privacy question. Third, Kaydee's complaints are a checklist: chat spam on every pick, lifetime totals resetting for two users, and no badges or registered picks inside dungeons, where the author says the game hides mob details ([Kaydee's Pockets comments](https://www.curseforge.com/wow/addons/kaydees-pockets/comments)). RUK's sync should be silent, version its saved data, and treat instances as local-only. Footlockers sit in the open world, so the dungeon limit costs RUK little. Fourth, nothing is known about whether Kaydee's sync crosses factions or works for ungrouped friends, so probe R10 keeps its place.

One planned idea dies. Since a 25 November hotfix, **all rogue poisons and Blinding Powder are bind-on-pickup**, described as temporary while a bug is fixed ([Systematic](https://systematic.gg/forums/rogue/t/rogue-after-launch-2-in-wow-forever-poisons-go-bop-poised-blade-flurry-fixes-reagent-economy-bugs-stormshroud-nerf-darkmantle-the-podcast#post-1)); a second source dates it to build 71139 and calls it unannounced ([WoW Forever DB](https://wowfdb.com/classes/rogue/changes/)). The Board can still say who coats with what, but every rogue must craft their own, so RUK's kit check counts only the player's stock and no "supply a friend" feature should be built until that changes. One addition comes from outside the rogue world: Come & Get It, now merged into Tracking Eye, lets a non-rogue right-click a locked chest and draft a chat callout with coordinates addressed to rogues ([Come & Get It](https://github.com/Gogo1951/Come-and-Get-It)). Parsing such a callout from party or guild chat into a "reported" pin is a cheap way to involve friends who do not play rogues, alongside the BusinessCard service idea from the first design.

**Revised build order.** Priorities shift in three ways: the MVP absorbs the comment-driven poison behaviour, crowd handling joins the Lock phase, and the lockbox request queue drops a phase because lockboxes are scarce (one forum poster found about five by level 60, and they cannot be auctioned) ([Blizzard forums](https://us.forums.blizzard.com/en/wow/t/where-are-the-lockboxes/2418182)).

| Phase | Tag | Contents | Change |
|---|---|---|---|
| 0 | none | `/ruk probe`: R1 to R6 first, then R8 and R10; R9 reduced to an item-ID dump | R9 mostly answered; R10 pulled forward because it decides the sync design |
| 1 (MVP) | `ruk-v0.1.0` | Ring hidden until needed; kit check with time and charge thresholds; ID-based detection; login grace; Crippling rule; two coat buttons with optional stone; Poisons-window button; Thistle Tea and box buttons; skill line | New behaviours added; Blinding Powder button replaced |
| 2 | `ruk-v0.2.0` | Lock window; pins seeded as "reported" and confirmed on open; alternative-spot suggestions; lockbox table checked against tooltips; loadouts | Alternatives added |
| 3 | `ruk-v0.3.0` | Comm: hello, pin, opened and "spot busy" messages; separate party and guild switches; change-only sends; combat pause | Busy signal added; request queue and trade pick moved out |
| 4 | `ruk-v0.4.0` | Board; shopping list with bank counts and stack rounding; Fadeleaf conversion; box request queue with owner tracking; trade-slot pick; chest-callout parsing | Request queue and trade pick arrive here |
| 5 | later | Quest checklist, optional buy-missing with confirmation, craft plan, pickpocket marks | Unchanged |

For the request queue, LockboxLedger shows the missing half of the workflow: it records who mailed each lockbox, lists who is owed boxes, and fills a return mail with only that person's picked boxes ([LockboxLedger](https://github.com/erikastr/LockboxLedger)). It states no licence, so the idea is reusable and the code is not.

**Open questions.** Whether weapon-enchant reads go secret in combat is still unknown; if they do, the in-combat alert can only repeat the last out-of-combat state. Deadly Poison's top rank is contradictory: Roguetastiq lists four Deadly item IDs, while one guide describes Deadly Poison V. Four new poisons (Occult, Atrophic, Numbing, Sebacious) appear in a page that calls itself beta-era data ([Realm First](https://realmfirst.net/news/wow-forever-rogue-poisons-guide/)), with no item IDs found. Thistle Tea's 100 energy and 5-minute cooldown come from one guide, not item data. The grey-offset setting stays unresolved, as the data section explains.

## Rogue Combat Kit: the cast map stays, the HUD claim shrinks

**Purpose and scope.** RCK still shows, during a fight, what you cast on each enemy, which mobs you controlled, what to press next and when a short window is open. It still draws no energy bar or combo points. New evidence strengthens that choice. Combo points are bound to the target and secret to addons; Blizzard called it a known issue and planned to put them on the Personal Resource Display, according to the thread opener's edit ([Blizzard forums](https://us.forums.blizzard.com/en/wow/t/combo-points-are-secret-values/2352853)), and a wago.io user could get an aura pack's combo bar to appear only after enabling that display ([wago.io](https://data.wago.io/lookup/wago?id=NK39Hktel)). Rogue Arsenal (54.2K) is praised as a WeakAura replacement and ships requests within days. RCK's remaining territory is what neither the HUDs nor the aura packs describe: a per-enemy cast map, mouseover cast slots and user-editable rotation rules. Aura packs cannot easily take it, because combat-log triggers do not fire on Forever and other units' data is hidden in combat ([Forever Guides](https://wowforeverguides.com/addons/weakauras)).

The honest counter-position is that RCK is optional. A friend who installs Rogue Arsenal, turns on the Cooldown Manager and the Personal Resource Display has most of what a Combat rogue needs, which is roughly what Method advises. RCK earns its place only if the group wants WCK's specific model on their rogues; it should be built after RUK reaches phase 2.

| Feature | Status | Change driven by the new evidence |
|---|---|---|
| Cast map with fading icons per enemy | Keep; main differentiator | Rows mean "cast", not "landed": Rogue CC Tracker's author could not stop timers starting on dodged or parried abilities ([Rogue CC Tracker](https://www.curseforge.com/wow/addons/rogue-cc-tracker/comments)) |
| Slice and Dice self row | Keep as a fade | Rogue Arsenal's author says talents are now readable, making a duration estimate better, yet a RogueResources user measured its counter about a second off after tuning ([RogueResources](https://www.curseforge.com/wow/addons/rogueresources/comments)). A fade that claims less remains the safer display; a Slice and Dice bar was requested for raid uptime, so this row is wanted |
| CC highlight | Keep | The game's nameplates now carry a crowd-control tracker, to which that author redirects users; RCK's version matters only as part of the map |
| Shank core with Venom fade | Keep; no longer unique | Re-read the cooldown on talent change: Thousand Knives showed a wrong Shank cooldown after a respec because the old value was cached |
| Proc orb (Riposte, Poised) | Keep | Riposte prompts ship in RogueResources and a GitHub addon plays a sound when Poised is ready, so detection is possible by some route |
| Rotation rules and bar | Keep | Do not ship fall-through macros: a "Shank, otherwise Sinister Strike" macro never fell through and was removed ([Thousand Knives](https://www.curseforge.com/wow/addons/thousand-knives-combo-points-for-rogues/comments)) |
| Mouseover cast slots, alt clicks | Keep | No overlap found in this pass either |

**Design rules taken from comments.** The panel fades or hides out of combat by default, with mouse input off while hidden. No string from a target is compared without the `Secret(v)` guard: Thousand Knives threw a secret-string error hundreds of times whenever a caster was targeted. Settings changes must not touch secure frames in a way that taints: the same addon produced an "action blocked" error on Escape after any setting change, and Roguetastiq had to fix tainted world-map pin refreshes. Rows never attach to friendly nameplates. Sounds are off by default. Position is stored relative to an anchor so a UI-scale change cannot make it drift, a bug Rogue Arsenal had. Enemy cast alerts stay out of scope, since other players' casts are hidden in combat.

**UI concept, file layout, data.** Unchanged: one movable panel with a round Shank core, a proc orb, a rotation bar and up to eight enemy rows; files `Data.lua`, `Logic.lua`, `Core.lua`, `UI.lua`, `Actions.lua`, `Panel.lua`, `Rotation.lua`, `Settings.lua`, `Bindings.xml`, `tests/run.lua`; slash `/rck config | show | hide | lock | reset | probe`; spells keyed by English name as in WCK. Seed timings are unchanged: Shank has a 10-second cooldown and Venom lasts 6 seconds ([Blizzard beta notes](https://us.forums.blizzard.com/en/wow/t/2360696/9)); WoW Forever DB now describes Venom as a passive triggered by Shank giving 30% more poison damage and 20% more application chance ([WoW Forever DB](https://wowfdb.com/classes/rogue/changes/)). Finisher durations and long cooldowns still have no fetched source and must come from in-game tooltips.

**Probe status.**

| Probe | Question | Status | New evidence |
|---|---|---|---|
| C1 | Do instant melee abilities fire cast events, including on a miss? | Partly answered | A shipped tracker starts timers on dodged and parried abilities and its author could not prevent it; plan for "pressed", confirm in game |
| C2 | Are energy and combo points secret in combat? | Answered for combo points; energy partly | Combo points secret per the forum thread and aura-pack behaviour. Several addons draw energy bars, while Musca's documentation says energy tick timers do not work |
| C3 | Is stealth state readable in combat? | Open | Only hints: one stealth screen effect drops when combat starts, with its author citing Blizzard restrictions |
| C4 | Does Riposte usability flip after a parry; does Poised change a readable cost? | Partly answered | Riposte and Poised alerts exist in shipped addons; the mechanism was not described |
| C5 | Is `C_AssistedCombat` available for rogues? | Open | Nothing found |
| C6 | Which rogue entries does the Cooldown Manager expose? | Open | Weapon enchants and poisons were on its known-issues list on 24 September, status since unconfirmed ([The Forever Guides](https://theforeverguides.com/addons/weakauras/)) |
| C7 | Dungeon and battleground behaviour | Partly answered | Forever Rogue's author says creature names and GUIDs are secret inside instances; Ultimate Rogue's combo points on target fail there; Thousand Knives disables features in dungeons and battlegrounds. Battleground detail is still unmeasured |

**Friend-group features** are unchanged: rule lists and cast-slot sets shared out of combat, and Sap and Kick assignments shown from RUK's Board.

**Revised build order.** One item moves. Failures inside dungeons are a recurring complaint across four addons, and a friend group plays dungeons together, so the slot fallback moves from phase 4 to phase 2.

| Phase | Tag | Contents | Change |
|---|---|---|---|
| 0 | none | `/rck probe` with a cast trace; C1, C3, C4 in the open world, C7 in one dungeon | C2 reduced to a confirmation |
| 1 (MVP) | `rck-v0.1.0` | Panel with out-of-combat fade, cast map, Slice and Dice self row, CC highlight, row clearing | Visibility rules added |
| 2 | `rck-v0.2.0` | Dungeon slot fallback, Shank core with Venom fade, rotation rules and bar | Fallback moved up |
| 3 | `rck-v0.3.0` | Proc orb, mouseover cast slots, alt clicks | Unchanged |
| 4 | `rck-v0.4.0` | Nameplate marker, Cooldown Manager dock, rule sharing | Fallback removed |

## Reusable tables exist, and licences decide which

The user's repository is licensed GPLv3 (root `LICENSE`), which settles most reuse questions: MIT and GPL-3.0 material can be incorporated with attribution, while unlicensed and All Rights Reserved material can only be used to cross-check values. This is a practical reading, not legal advice.

| Source | Contents | Licence | Use |
|---|---|---|---|
| Lockbox Sparkles `Data.lua` | GameObject IDs for open-world lockboxes and footlockers with required skill (Practice Lockbox 178244 at skill 1), skill line 633, Pick Lock spell 1804 ([Data.lua](https://raw.githubusercontent.com/jghost7/LockboxSparkles/HEAD/LockboxSparkles/Data.lua)) | MIT | Copy with attribution; best seed for object skill values |
| Forever Rogue `research/data.json` | About 724 KB of facts with source and check date, covering pickpocket targets, a lockpicking route and poisons ([data.json](https://raw.githubusercontent.com/ninepointlabs/forever-rogue/HEAD/research/data.json)) | MIT | Copy with attribution, as "reported": contents were not inspected, and the author calls the lockpicking facts unconfirmed |
| Picky | Lockbox thresholds corrected against in-game tooltips ([Picky](https://github.com/ari92p/Picky)) | MIT | Copy or cross-check |
| GogoLoot lockbox table | Item skill levels generated from client data (used in the first report) | MIT | Already the base of the item table |
| Roguetastiq `Catalog` and `Locations` | Poison, stone and reagent item IDs; Shady Dealer, poison vendor and trainer coordinates with Forever map IDs ([Locations](https://raw.githubusercontent.com/fantastiqlabs/roguetastiq/HEAD/RoguetastiqLocations.lua)) | None found | Cross-check only |
| Shadowbound, Emboscao | Poison card and reminder logic | GPL-3.0 | Compatible with a GPLv3 repo |
| QuestieDB | Object coordinates (used in the first report) | Copying permitted under GPLv3 terms per its licence file ([Questie](https://github.com/Questie/Questie/blob/master/LICENSE.md)) | Compatible with a GPLv3 repo; keep attribution |
| PoisonUP Forever, Hemlock Forever, LockboxLedger | Poison and mail-tracking code | None stated | Ideas only |
| Kaydee's Pockets | Sync implementation | All Rights Reserved, no repository | Behaviour only |

**Lockbox items: the first report's table holds.** Picky had refused Thorium Lockbox customers because it listed 250; its author corrected that and other rows against in-game tooltips to Thorium 225, Eternium 225, Ornate Bronze 1, Heavy Bronze 25 and Reinforced Locked Chest 250 ([Picky comments](https://www.curseforge.com/wow/addons/picky/comments)). Every one of those matches the table below, and a guide's table agrees on the rest, including junkboxes at 1 / 70 / 175 / 250 ([ConquestCapped](https://conquestcapped.com/guides/wow-forever/wow-forever-lockpicking/)). So five rows are now confirmed on Forever by tooltip, the others by two agreeing tables, and the lesson is to check each remaining row against a tooltip before trusting it.

| Item ID | Item | Skill | | Item ID | Item | Skill |
|---|---|---|---|---|---|---|
| 4632 | Ornate Bronze Lockbox | 1 (tooltip-confirmed) | | 16882 | Battered Junkbox | 1 |
| 4633 | Heavy Bronze Lockbox | 25 (tooltip-confirmed) | | 16883 | Worn Junkbox | 70 |
| 4634 | Iron Lockbox | 70 | | 16884 | Sturdy Junkbox | 175 |
| 4636 | Strong Iron Lockbox | 125 | | 16885 | Heavy Junkbox | 250 |
| 4637 | Steel Lockbox | 175 | | 6354 | Small Locked Chest | 1 |
| 4638 | Reinforced Steel Lockbox | 225 | | 6355 | Sturdy Locked Chest | 70 |
| 5758 | Mithril Lockbox | 225 | | 13875 | Ironbound Locked Chest | 175 |
| 5759 | Thorium Lockbox | 225 (tooltip-confirmed) | | 13918 | Reinforced Locked Chest | 250 (tooltip-confirmed) |
| 5760 | Eternium Lockbox | 225 (tooltip-confirmed) | | 12033 | Thaurissan Family Jewels | 275 |

**Locked world objects and the route with alternatives.** The object table is unchanged from the first report: IDs and coordinates from QuestieDB, required skill joined from the wiki, and only 179486 (70) and 179488 (110) confirmed on a database page. Lockbox Sparkles' MIT table is the first thing to compare it against.

| Object ID | Name | Skill | Zone | Skill status |
|---|---|---|---|---|
| 123330, 123331, 123333 | Buccaneer's Strongbox | 1 | The Barrens, pirate ship | Wiki only |
| 179487 / 179489 | Waterlogged Footlocker | 70 / 110 | Ashenvale, Zoram Strand | Inferred / guide |
| 179486 / 179488 | Battered Footlocker | 70 / 110 | Stonetalon, Hillsbrad | Confirmed |
| 179490 / 179492 | Battered / Dented Footlocker | 150 / 175 | Badlands, Angor Fortress | Inferred |
| 179491 | Waterlogged Footlocker | 150 | Desolace, Sar'theris Strand | Inferred |
| 179493 | Mossy Footlocker | 175 | Swamp of Sorrows, Desolace | Inferred |
| 179494 / 179496 | Dented Footlocker | 200 / 225 | Searing Gorge, Slag Pit; Tanaris | Inferred |
| 179497 | Mossy Footlocker | 225 | Azshara | Inferred |
| 179498 | Scarlet Footlocker | 250 | Eastern Plaguelands, Tyr's Hand | Inferred |
| 129127 | Gallywix's Lockbox | 70 | The Barrens | Wiki; guides say 70 to 80 |

```
-- Barrens 17
123330: 65.08,45.42 65.06,45.50 65.03,45.36 65.06,45.37 65.03,45.51 65.08,45.45
123331: 65.05,45.52 65.08,45.45      123333: 65.07,45.39      123462: 64.95,45.44
-- 179487 (70) Ashenvale 331
7.14,14.18 13.63,30.95 11.18,13.38 15.61,18.96 15.08,17.11 13.39,27.08 12.05,15.73 14.77,20.18 14.44,23.07 14.15,16.22 13.45,14.97
-- 179489 (110) Ashenvale 331:  10.69,17.25
-- 179486 (70)
Stonetalon 406: 63.30,51.21 71.37,52.63 62.91,53.18 70.18,48.74 71.50,56.79 61.90,51.51 61.36,55.56 71.86,49.53 67.84,56.58 59.73,53.51 66.09,50.89
Hillsbrad 267:  81.90,41.71 80.70,44.11 82.60,41.04 82.87,42.56 77.49,44.32 78.98,45.95 78.97,44.53 79.40,46.14 79.57,46.45 75.80,39.87
-- 179488 (110)
Stonetalon 406: 72.15,61.04 74.15,59.15 74.24,59.54 72.51,63.13 73.67,60.02
Hillsbrad 267:  77.87,39.10 78.30,43.55 77.48,39.04 83.07,39.96 80.54,40.53 82.92,44.01 79.35,41.15 75.09,37.73
-- 179490 (150) Badlands 3:  43.79,29.74 40.50,28.00 41.45,29.97 41.30,29.29 41.38,26.16 42.15,31.01
-- 179491 (150) Desolace 405: 31.65,22.52 36.56,22.11 37.18,21.96 37.47,21.30 37.63,22.90 34.05,20.70 35.44,20.78
-- 179492 (175) Badlands 3:  40.72,28.07 41.07,27.40 40.81,28.67 42.31,28.41
-- 179493 (175)
Desolace 405: 34.71,12.61 34.36,16.95 35.54,13.95
Swamp of Sorrows 8: 66.26,58.37 69.68,61.17 71.70,48.23 65.39,51.74 71.81,61.59 74.20,58.51
-- 179494 (200) Searing Gorge 51
35.91,45.23 42.28,29.48 39.07,24.43 38.43,50.83 40.40,38.18 40.61,52.84 38.00,45.86 40.73,31.17 44.58,54.15 42.30,54.08 42.36,44.09 36.90,39.89
-- 179496 (225)
Searing Gorge 51: 45.75,28.33 46.85,43.84 46.89,25.69 42.91,31.17 43.93,30.88
Tanaris 440: 71.28,48.37 70.86,47.39 74.82,45.51 74.64,47.31 74.20,46.96 75.63,45.10 72.87,45.86 74.81,47.07
-- 179497 (225) Azshara 16
57.90,56.65 71.29,74.35 77.96,44.90 61.25,71.14 59.17,43.09 60.64,50.75 49.87,63.53 58.25,42.93 55.13,48.29 73.11,40.90 56.38,58.24 49.55,41.67 78.52,85.69 46.44,42.43 78.64,39.09 82.53,30.71 52.62,59.51 50.51,64.82 77.50,45.59 66.04,32.67 47.44,46.21
-- 179498 (250) Eastern Plaguelands 139 -- Forever data set
68.48,64.91 69.43,69.14 72.93,71.43 68.07,68.37 77.38,74.41 76.72,69.44 74.14,69.23 72.14,68.21 70.86,72.25 74.55,67.97
```

Coordinates are map percentages keyed by area ID, which must be converted to `uiMapID`; the Eastern Plaguelands row uses QuestieDB's Forever data set, which differs from Classic ([QuestieDB](https://github.com/Questie/QuestieDB)). Roguetastiq's location file gives working examples of Forever map IDs (Hillsbrad 1424, Ironforge 1455, Darnassus 1457) for cross-checking the conversion.

The route gains a second column. A forum poster counted about 30 rogues at Zoram Strand and gained 5 points in roughly an hour despite waypoints for every box ([Blizzard forums](https://us.forums.blizzard.com/en/wow/t/lockpicking-pain/2427903)); guides call Angor Fortress "usually camped" and the Slag Pit often crowded ([Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/lockpicking/), [wow-professions](https://www.wow-professions.com/forever/lockpicking-leveling-guide)). The pain is contention, not ignorance of spots, so `Data.lua` stores every spot whose required skill fits a bracket and `Logic.lua` offers the next one when the first is flagged busy by the player or a friend.

| Required skill | First spot | Alternatives | Notes |
|---|---|---|---|
| 1 | Ratchet pirate ship | none needed | Eight chests side by side with near-instant respawn; one player reports 20 to 97 in 10 to 15 minutes ([Blizzard forums](https://us.forums.blizzard.com/en/wow/t/forever-lock-picking-need-some-help/2413624)) |
| 70 | Zoram Strand | Windshear Crag (Stonetalon), Durnholde lower | Zoram is the crowded one |
| 110 | Windshear Mine | Durnholde upper | |
| 150 | Angor Fortress upstairs | Sar'theris Strand (underwater) | Angor camped |
| 175 | Angor downstairs | Swamp of Sorrows, Desolace | |
| 200 | Slag Pit lower | none found | |
| 225 | Slag Pit upper | Azshara, Lost Rigger Cove | Named as alternatives by a guide ([ConquestCapped](https://conquestcapped.com/guides/wow-forever/wow-forever-lockpicking/)) |
| 250 | Shadowforge Lock to 265, then Tyr's Hand | none verified | Tyr's Hand boxes respawn slowly |

The Shadowforge Lock ceiling is firmer: Wowhead reports from testing that it goes grey around 265, and Warcraft Tavern agrees ([Wowhead](https://www.wowhead.com/forever/news/the-best-way-to-level-lockpicking-to-max-in-wow-forever-383884)); two other guides do not mention it. A Wowhead commenter's claim that the Tanaris pirate cove works from 265 to 300 conflicts with those boxes requiring 225 and should stay out of the route. No source gives a numeric respawn timer, so learning respawns from the group's sightings remains the plan.

The grey offset is still the weakest number. Two new data points pull against the shipped `GREY = +100` default without settling it: one guide says the Slag Pit's upper footlockers stay yellow until 290 and turn green after, which is green at about required skill plus 65 if those boxes require 225 as inferred; and a player saw Zoram chests still yellow near 132 while getting roughly one point per four or five chests. Keep the offsets as editable settings and log every skill-up against required skill.

**Poisons and kit items.** Item IDs for Instant (6947, 6949, 6950, 8926, 8927, 8928), Deadly (2892, 2893, 8984, 8985), Wound (10918, 10920, 10921, 10922), Crippling (3775, 3776) and Mind-numbing (5237, 6951, 9186), and reagents Dust of Decay 2928, Essence of Pain 2930, Empty Vial 3371, Leaded Vial 3372, Deathweed 5173, Essence of Agony 8923, Dust of Deterioration 8924 and Crystal Vial 8925, now appear in a second independent table ([Roguetastiq catalogue](https://raw.githubusercontent.com/fantastiqlabs/roguetastiq/HEAD/RoguetastiqCatalog.lua)), though its author has not verified behaviour in the live client. Deadly V (20844 in Classic) is absent from that table and stays unseeded. Each coat lasts 30 minutes ([ConquestCapped](https://conquestcapped.com/guides/wow-forever/wow-forever-combat-rogue-enchants/)). Poisons unlock at 20 through the chain starting with quest 2478 and ending in Hillsbrad ([Blizzard forums](https://us.forums.blizzard.com/en/wow/t/no-initial-poison-as-rogue-wow-forever/2428596)).

## Conclusion

The first report argued that the opportunity lay in the layer above single-purpose tools. Other people's November releases have started to fill that layer, so the argument has to be sharper: the opportunity is the part strangers cannot build for this group. Public suites must serve every rogue and so ship unverified data to everyone; a friends-only addon can afford pins that only count once one of them has opened the box, a "busy" flag that means a friend is standing there, and a kit check that knows this group's raid habits. Kaydee's Pockets shows players accept addon-to-addon sharing when it is quiet and bounded, and its complaint list shows what happens when it is not.

The comments also change how risk is spent. The first plan treated the API as the main unknown; the threads show the failures that actually cost authors goodwill were ordinary ones: name matching, a login race, one poison without charges, an event handler left too wide, a hidden button that still took clicks. Each is cheap to avoid when known in advance and each is now written into the design as a rule with a test. The evening of probes is still needed, but it is shorter, and its most valuable questions have moved: R10 (whisper sync outside a group) now decides more of the design than any poison read, because poison reads are reported working by several shipped addons and friend sync is working in one.
