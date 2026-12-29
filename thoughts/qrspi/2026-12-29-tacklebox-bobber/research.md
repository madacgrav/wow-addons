# Research Findings

Paths are relative to the repo root. `T/` = `thoughts/qrspi/`. Evidence labels:
**[GAME]** recorded in this repo's in-game probes · **[DOC]** wiki or Blizzard UI source · **[SRC]** read in another addon's published source · **[CLAIM]** listing, README, issue or forum text.
Web pages were read through a summarizing fetch tool, some from stored copies (Nov-Dec 2026); check exact strings before relying on them.

## Q1: Trace a fishing cast from channel start to stop and loot. Which handlers run, what state do they set, and how do outcomes differ?

### Findings
- **Dispatch:** one frame; `TB.On` appends to `handlers[event]`, and handlers run in registration order with no pcall (`TackleBox/Core.lua:8-15`). All handlers below are in `Core.lua`, so line order is run order.
- **CHANNEL_START**
  1. `:125` traces `SOFT@CAST` with the soft-interact name.
  2. `:126-131` sets `TB.lastChannelInfo`; traces `CHANNEL_START`.
  3. `:144-146` sets `TB.lastChannel = {spellID, t}` when the spell ID is not secret.
  4. `:239-249` sets or clears `TB.castPool`.
  5. `:275-281` fishing only: `TB.StartCastBar(st, et)`, then `TB.ReelMode(true)`. Times fall back to now + 30 s if missing or secret.
- **CHANNEL_STOP**
  1. `:132` traces.
  2. `:147-149` sets `lastChannel.stopT`.
  3. `:282-293` stops the cast bar, calls `ReelMode(false)`, and 1 s later adds a miss if `IsMiss(stopT, lastLootT)`. Gated on `lastChannel.spellID`, not the event's spell ID.
- **LOOT_READY:** `:133-141` snapshots loot; `:297-314` records the catch, learns the pool and refreshes when `IsFishingCatch` (`TackleBox/Logic.lua:102-105`).
- Fishing spell IDs: 7620, 7731, 7732, 18248 (`TackleBox/Data.lua:6`).

| Outcome | What the code sees |
|---|---|
| Catch | STOP, then LOOT_READY about 10 ms later; no miss (`Logic.lua:158-160`) |
| Miss, timeout, moved | Same path: STOP with no loot, `session.misses + 1`. Nothing tells them apart; no INTERRUPTED, FAILED or movement handler |
| Starts in combat | Trace and cast bar run; `ReelMode(true)` returns early (`TackleBox/Actions.lua:65`) |
| Ends in combat | Cast bar stops; `ReelMode(false)` returns early, so CVars and key stay changed until `PLAYER_REGEN_ENABLED` (`Core.lua:78`) |

- **Timing [GAME]** (`T/GH-22-forever-fishing-addon/probe-results.md`): 30,000 ms channel, times not secret (`:19-21`); one no-loot stop at 20.81 s (`:22`); one stop about 1.6 s past the nominal end (`:30`); no-loot stops at 22.6 s and 13.5 s, a catch at 9.9 s (`:46-49`).
- "Early no-loot stop = missed bite" is marked unconfirmed (`probe-results.md:23-25`); what the player did on those casts is unrecorded (`:35`).

## Q2: How does the client represent the fishing bobber to addons?

### Findings
**In this repo**
- No probe output about the bobber exists: no name, GUID, tooltip, mouseover or nameplate. No `SOFT` or `SOFT@CAST` line is recorded in any probe file; the strings exist only in the emitting code (`TackleBox/Core.lua:124-125`). "Cast-at-pool trace not yet captured" (`T/GH-22-forever-fishing-addon/probe-results.md:156`).
- Pools are a separate case. **[GAME]** Standing at a pool with `SoftTargetInteract` 1, `softinteract` was false and only the hover tooltip gave the name (`probe-results.md:151-153`).
- `/tb probe` prints softinteract exists/object/name/GUID, the tooltip and `SoftTargetInteract` (`Core.lua:352-357`). `SoftName()` records no GUID (`Core.lua:116-123`).
- No probe shows `INTERACTTARGET` reeling in a bobber; the README says it does (`TackleBox/README.md:85`).

**Other Forever addons**
- **[SRC]** Obvious Fishing finds the bobber through `UnitGUID("softinteract")`, or the second argument of `PLAYER_SOFT_INTERACT_CHANGED`. It accepts a `GameObject` GUID with object ID `35591`, or a name containing "bobber" ([ObviousFishing.lua](https://raw.githubusercontent.com/tehwave/wow-obvious-fishing/main/ObviousFishing.lua)).
- **[SRC]** It gets a plate with `C_NamePlate.GetNamePlateForUnit("softinteract")`, falling back to matching GUIDs over `C_NamePlate.GetNamePlates()` (same file).
- **[CLAIM]** The bobber only has a nameplate while it is in front of the player ([README](https://github.com/tehwave/wow-obvious-fishing)).
- **[CLAIM]** Every player's bobber is the same object, entry 35591. The addon has no owner check; it locks onto the first new bobber soft-targeted after the player's own cast ([AGENTS.md](https://raw.githubusercontent.com/tehwave/wow-obvious-fishing/main/AGENTS.md)).
- Whether a soft-interact GUID or name can be secret on Forever is unverified (`T/2026-11-23-tacklebox-ui-polish-locations-pools/research.md:136`). The wiki reports the event as `SecretWhenUnitIdentityRestricted` (`:108`). **[GAME]** Creature GUIDs and names were readable in the open world and secret in dungeon combat (`T/GH-23-warlock-combat-kit/probe-results.md:36,190`).

## Q3: Which client settings and APIs affect how interactable world objects are drawn or marked?

### Findings
Defaults are from the general [wiki CVar list](https://warcraft.wiki.gg/wiki/Console_variables) **[DOC]**, not Forever-specific. "Used on Forever" is **[SRC]** from Obvious Fishing (OF) and [Bobber](https://github.com/averagenative/bobber/blob/main/Casting.lua) (B).

| CVar | Default | Effect | Used on Forever |
|---|---|---|---|
| `SoftTargetInteract` | 1 | when soft interact is on; 3 = every input type | 3 (OF, B, TackleBox) |
| `SoftTargetInteractRange` | 10 | max range | 30 (OF), 60 (B, TackleBox) |
| `SoftTargetInteractArc` | 0 | search arc; 2 = widest | 2 (OF, B) |
| `SoftTargetIconGameObject` | 0 | icon on soft-interact objects | 1 (OF, B optional) |
| `SoftTargetIconInteract` | 1 | icon on the soft-interact target | 1 (OF, B optional) |
| `SoftTargetNameplateInteract` | 0 | always show its nameplate | 1 (OF) |
| `SoftTargetNameplateSize` | 19 | icon size on nameplates | not seen |
| `SoftTargetLowPriorityIcons` | 0 | icon even beside other indicators | set by Fishing Alert **[CLAIM]** |

- TackleBox sets only the first two, and only with a cast key bound (`TackleBox/Actions.lua:47,65`).
- **Drawing on the bobber [SRC]:** OF parents its own frame to `UIParent` (strata HIGH) and anchors it with `SetPoint("CENTER", plate, "CENTER", x, y)`. It refreshes on nameplate and soft-target events, plus a 0.2 s poll while fishing.
- **Position cannot be read [CLAIM]:** `GetCenter()` on a frame anchored to the plate errors with "Can't measure restricted regions" ([AGENTS.md](https://raw.githubusercontent.com/tehwave/wow-obvious-fishing/main/AGENTS.md)).
- **Animation:** OF's AGENTS.md says its marker must not animate, without a reason in the text read. [Fishing Alert](https://bookofmedivh.com/addon/howlsome/fishing-alert) **[CLAIM]** describes an icon with a coloured border and a pulsing arrow above the bobber, plus a see-through box, all following it.
- **Blizzard's icon [DOC, live branch]:** the nameplate code shows the soft-target icon from `PLAYER_SOFT_INTERACT_CHANGED` via `SetUnitCursorTexture` ([Blizzard_NamePlates.lua](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_NamePlates/Blizzard_NamePlates.lua)). An addon that reparented `UnitFrame` hid this icon on Forever **[CLAIM]** ([EllesmereUI PR 3161](https://github.com/EllesmereGaming/EllesmereUI/pull/3161)).
- **In combat:** B wraps sets in pcall, noting "Some CVars can't change during combat" ([CVarLease.lua](https://github.com/averagenative/bobber/blob/main/CVarLease.lua)); it releases them on `PLAYER_REGEN_DISABLED` and re-applies afterwards. OF defers restoring until combat ends. Which CVars are blocked is not recorded.
- **Outline CVars:** the wiki lists `RAIDOutlineEngineMode` and `raidGraphicsOutlineMode`; the non-raid entries were not read, and no evidence was found of outlines on bobbers.
- **Repo precedent for plates:** WCK creates a child frame on `plate.UnitFrame` under pcall, for enemies in the open world only (`WarlockCombatKit/Panel.lua:46-77`).

## Q4: What does the client expose to addons while a fishing channel is running?

### Findings
| Signal | When | Evidence |
|---|---|---|
| `UNIT_SPELLCAST_CHANNEL_START` / `STOP` | cast and end | **[GAME]** `T/GH-22-forever-fishing-addon/probe-results.md:22,43` |
| `UnitChannelInfo` start and end | from start; not secret | **[GAME]** `probe-results.md:19-21` |
| `LOOT_READY` | about 10 ms after stop, catches only | **[GAME]** `probe-results.md:43-45` |
| `PLAYER_SOFT_INTERACT_CHANGED`, `NAME_PLATE_UNIT_ADDED` / `REMOVED` | bobber becomes or stops being the target or plated | **[SRC]** Obvious Fishing |
| Bobber movement or splash | no signal found | see below |

- **No signal at the bite, per authors who say they checked [CLAIM]:** Fishing Alert says it was tested thoroughly on Forever: no game event fires, the splash sound is never visible to addons, and the bobber's screen position is withheld, so its dip cannot be measured ([page](https://bookofmedivh.com/addon/howlsome/fishing-alert)). The absence is also stated by Obvious Fishing, [EzFishing Forever](https://www.curseforge.com/wow/addons/ezfishing-forever) and [Bobber](https://github.com/averagenative/bobber).
- **One contrary claim, not supported by its source [SRC]:** [ByJTT's addon](https://github.com/ByJTT/wow-forever-fishing-addon) says it detects bites from a "bobber emote". Its [code](https://raw.githubusercontent.com/ByJTT/wow-forever-fishing-addon/main/ForeverFishing.lua) looks for "bites" or "splash" in `CHAT_MSG_MONSTER_EMOTE` and `CHAT_MSG_TEXT_EMOTE` while fishing. No evidence was found that the client sends such an emote on a bite.
- **This repo has not tested it.** "No bite event" (`TackleBox/README.md:66` and Notes) traces back to one addon page (`T/2026-10-21-forever-fishing-addon-gaps/research.md:105`). No probe here listened for emotes, soft-target changes at the splash, or cursor changes.
- **Soft-target change at the splash:** an [open question in one issue](https://github.com/moust4ki/EasyControllerWowForever/issues/8), closed as not planned with no result.
- **What other Forever addons present instead [CLAIM]:**
  - louder splash with music and ambience muted (EzFishing, Obvious Fishing, [FishMate](https://www.curseforge.com/wow/addons/fishmate-one-key-fishing));
  - a learned "usual bite window" or "typical bite" marker on the cast bar (FishMate, EzFishing);
  - an amber cursor bobber shortly before the line comes in, then green for a catch or red for a miss ([Luredon](https://www.curseforge.com/wow/addons/luredon/files/9659580));
  - screen flashes after the cast ends: red for got away, yellow for no bite, orange for a missed cast (Fishing Alert).
- No official Blizzard statement was found.

## Q5: How does `TB.ReelMode` change, back up and restore CVars, and what gates it?

### Findings
- **Gate for both on and off:** a cast key, the binding APIs, and out of combat (`TackleBox/Actions.lua:48,65`). `castKey` has no default (`TackleBox/Core.lua:19-23`), so nothing changes for players without one.
- **On:** backs up current values once into `TB.global.cvarBackup`, sets CVars whose backup is non-nil, binds the key to `INTERACTTARGET`, sets `TB.reeling` (`Actions.lua:66-75`).
- **Off:** `RestoreCVars()`, `BindCast()`, `reeling = false` (`Actions.lua:76-77`). `RestoreCVars` itself has no gate (`:56-61`).
- **Other restore points:** `PLAYER_REGEN_ENABLED` (`Core.lua:78`), `PLAYER_LOGOUT` (`Core.lua:80`), and the next login for crashes (`Actions.lua:90`). The backup is account-wide.
- **Key removed while the line is out:** `ReelMode(false)` stops at the cast-key gate, so CVars stay changed until logout or next login (`Core.lua:499-501`, `Actions.lua:65`).
- **Other CVar use:** `/tb probe` reads `SoftTargetInteract` (`Core.lua:357`); WUK reads `cooldownViewerEnabled` (`WarlockUtilityKit/Core.lua:194`). HereBeDragons reads minimap CVars (`TackleBox/Libs/HereBeDragons/HereBeDragons-Pins-2.0.lua:122-125`). No other addon writes CVars.

## Q6: What visual-effect patterns exist across the repo's addons?

### Findings
| Pattern | Where | Start / stop | Combat |
|---|---|---|---|
| Full-screen tinted flash, one-shot, additive, mouse off | `TackleBox/CastBar.lua:25-35,56` | `TB.Flash(r, g, b)` restarts it; blue for pools, amber for lures (`Core.lua:172,204`) | no check in `TB.Flash`; pool alert skips combat (`Core.lua:169`) |
| Looping button ripple (BOUNCE alpha) | `TackleBox/Actions.lua:27-31` | plays from creation | secure parent |
| Glow with `AddGlow` / `SetAlert(b, on)` | `WarlockCombatKit/Panel.lua:29-43`, `WarlockUtilityKit/UI.lua:253-267`, `RogueUtilityKit/UI.lua:153-167` | show and play / stop and hide, guarded by `b.alerting` | textures only; WCK comments say it works in combat (`Panel.lua:28`) |
| Pulsing text alert on `UIParent` | `RogueUtilityKit/UI.lua:230-250` | show / hide | usable in combat (comment `:230`) |
| Spin, breathe, pop | `WarlockCombatKit/Panel.lua:94-111`, `BusinessCard/Skin.lua:34-67` | mixed | no checks |
| Static nameplate marker | `WarlockCombatKit/Panel.lua:46-77` | show / hide per plate | world only |
| `OnUpdate` cast bar | `TackleBox/CastBar.lua:39-54` | set on start, cleared on stop | no check |

- `ProfessionPlanner` has no animations or glows.

## Q7: How does a TackleBox option travel from defaults to use, and what do the probe, trace and tests cover?

### Findings
- **Defaults:** `DEFAULTS.profile` (`TackleBox/Core.lua:19-23`), loaded through `TB.MigrateDB` and AceDB into `TB.db` (`:26-31`). Migration moves every flat key except pools, probe and CVar backup into `profiles.Default` (`Logic.lua:13-21`), so new keys need no migration entry.
- **Settings window:** `Toggle(order, key, name, desc)` reads and writes `TB.db[key]`, then refreshes (`Options.lua:4-7`). `lureAlert` and `flash` sit in the "Alerts" section (`:24-28`).
- **Slash commands:** `/tb flash` and `/tb lure` flip the value and print it (`Core.lua:482-483`); the usage line is `:506`.
- **Use:** `flash` is read at `Core.lua:172` and `:204`; `lureAlert` in `TB.CheckLure` (`:208-214`).
- **Trace:** in memory, last 20 `{time, event, detail}` entries (`Core.lua:112-114`). **Probe:** `/tb probe` prints and saves to `TackleBoxDB.global.lastProbe`, trace included (`:319-415`); `/tb camp` overwrites the same slot (`:424-472`).
- **Tests:** load only `Data.lua` and `Logic.lua`, with no WoW API stubs (`TackleBox/tests/run.lua:2-4`). Core, Actions, CastBar and Options are untested, including `ReelMode` and `TB.Flash`.

## Cross-Cutting Observations
- Alerts in the repo are plain, non-secure frames driven by an event handler plus an option check.
- Repo code guards values with `TB.Secret` and pcall before use; Obvious Fishing's source has no secret-value handling.
- TackleBox's soft-target changes depend on the one-key cast being set up; Obvious Fishing, Bobber and Fishing Alert apply theirs for the cast or while the pole is equipped.
- TackleBox already sets `SoftTargetInteractRange` 60; the two published values on Forever are 30 and 60, and the effective maximum is not recorded.

## Open Areas
- No in-game check in this repo of the bobber as `softinteract`, its GUID or its nameplate. All bobber evidence comes from other addons.
- Whether anything fires at the splash. The best evidence says no, but it is an author's statement, not a published trace.
- How far away a bobber can be and still get a plate, and how it behaves with other nameplate addons or nameplates turned off.
- Which soft-target CVars are blocked in combat on Forever.
- Whether animating a texture anchored to the plate has side effects; the two addons differ and neither gives a reason.
- Not read: Fishing Alert, Luredon, BetterFishing and EzFishing source; EllesmereUI PR 4094 (rate-limited).
