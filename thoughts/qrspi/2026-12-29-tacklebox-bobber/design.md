# Design Discussion

Based on `task.md`, `research.md` and four answers from Adam (2026-12-29): louder splash as the bite cue, a pulsing glow ring, a marker for everyone who fishes, and a cast-bar hint when the bobber can't be marked.

## Current State

- **Cast:** channel start runs `TB.StartCastBar` then `TB.ReelMode(true)`; channel stop reverses both (`TackleBox/Core.lua:275-293`).
- **Bobber:** nothing marks it. TackleBox's own code has never been shown to see it: no probe recorded a bobber as `softinteract` (research Q2).
- **Targeting CVars:** `ReelMode` sets `SoftTargetInteract` 3 and `SoftTargetInteractRange` 60, only with a cast key bound and out of combat (`TackleBox/Actions.lua:47,65`). It backs them up in `TB.global.cvarBackup` and restores them after the cast, after combat, at logout and at next login (`Actions.lua:56-61,76-77,90`; `Core.lua:78,80`).
- **Known gap in that code:** removing the cast key while the line is out leaves the CVars changed until logout (`Actions.lua:65`).
- **Bite:** the README says there is no bite alert because the game gives addons no bite event (`TackleBox/README.md:66` and Notes). Research found several Forever authors saying the same and no working counterexample (Q4).
- **Proof it can be done:** Obvious Fishing (Forever) finds the bobber through `softinteract` and anchors its own icon to `C_NamePlate.GetNamePlateForUnit("softinteract")` (Q2, Q3).

## Desired End State

While your line is out, a gold ring pulses around your bobber and follows it on screen. The splash is loud and music and ambience are quiet. When the line comes in, the ring disappears and every setting returns to what you had.

**How we know it works (in game):**
1. Cast facing the water, no cast key set: the ring appears on the bobber within about 1 second of it landing.
2. The bobber's dip can still be seen inside the ring.
3. Right-clicking the bobber through the ring still reels in.
4. Turn away from the bobber: the cast bar says "Face your bobber". Turn back: the ring returns and the hint clears.
5. Fish next to a friend: the ring stays on your bobber, not theirs.
6. After fishing, the seven CVars read the same as before. Repeat with `/reload` mid-cast, logout mid-cast, and combat mid-cast.
7. Changing a volume slider mid-cast keeps the new volume.
8. One-key cast and reel works as before.

**In tests:** bobber GUID check, bobber claim rule, and CVar restore rule pass in `TackleBox/tests/run.lua`.

## Patterns to Follow

- **Pulse:** the kits' `AddGlow` / `SetAlert` shape: additive texture, BOUNCE alpha group, play and show together, guarded so repeat calls do nothing (`WarlockCombatKit/Panel.lua:29-43`, `RogueUtilityKit/UI.lua:153-167`).
- **Plate access under pcall**, and doing nothing when there is no plate (`WarlockCombatKit/Panel.lua:49-65`).
- **Secret guard:** `TB.Secret` before using any GUID or name (`TackleBox/Core.lua:5,116-123`). Obvious Fishing has no such guard; we keep ours.
- **CVar safety:** back up once, skip CVars that don't exist, restore at every exit (`Actions.lua:56-77`).
- **Options:** default in `DEFAULTS.profile`, a `Toggle` under Alerts, a slash toggle (`Core.lua:19-23,482-483`; `Options.lua:4-7,24-28`). New keys need no migration.
- **Pure logic in `Logic.lua`**, tested in plain Lua (`tests/run.lua:2-4`).
- **Probe first:** record facts with `Trace` and `/tb probe` before relying on them (`Core.lua:112-114,319-415`).

**Do not follow:**
- **Gating CVars on the cast key** (`Actions.lua:65`): it causes the known gap and hides the marker from players without a key.
- **Parenting to `plate.UnitFrame`** (`WarlockCombatKit/Panel.lua:56`): another addon broke the game's icon by changing `UnitFrame` (Q3). Parent to `UIParent` and anchor to the plate instead.
- **Reading the plate's position:** `GetCenter()` on an anchored frame errors (Q3). Only anchor, never measure.
- **Unconditional restore** (`Actions.lua:59`): it would overwrite a volume you changed mid-cast.

## Design Decisions

1. **Bite cue: the splash, not a color.** No second color is shown, because the addon can't know when a fish bites and a wrong flash would teach you to ignore it. The README keeps saying there is no bite alert and explains the splash boost.

2. **Marker: one pulsing gold ring.** Hollow, so the dip stays visible. Gold because blue vanishes on water and amber already means "lure expired" (`Core.lua:189`). Fixed color and size in this version. The frame is non-secure with the mouse off, so clicks reach the bobber.

3. **Finding your bobber.** Read `UnitGUID("softinteract")`. Accept a GameObject with entry ID 35591, or a name containing "bobber". The ID comes from another addon, so the probe confirms it first. The name fallback is English only, like the rest of TackleBox.

4. **Only your bobber.** Every player's bobber is the same object. The addon claims the first new bobber targeted after your cast, ignores the one from your previous cast, and keeps the claim until the line comes in. This is a best guess, not proof of ownership.

5. **When it updates.** On soft-target and nameplate events, plus a 0.2 s check that runs only while the line is out.

6. **One owner for temporary settings.** A small settings lease replaces the CVar half of `ReelMode`, with two groups:

   | Group | On for | CVars |
   |---|---|---|
   | Targeting | marker on, or a cast key set | `SoftTargetInteract` 3, `SoftTargetInteractRange` 60, `SoftTargetInteractArc` 2, `SoftTargetNameplateInteract` 1 |
   | Sound | splash boost on | `Sound_SFXVolume` 1, `Sound_MusicVolume` 0, `Sound_AmbienceVolume` 0 |

   `ReelMode` keeps only the key binding. The last two targeting CVars are new. They also apply to cast-key users, whose reel key should then find the bobber over a wider angle.

7. **Restore rule.** A CVar is put back only if it still holds the value we set; otherwise your change wins. The backup stays in `TB.global.cvarBackup` with the same shape, so a backup left by 1.5.0 still restores.

8. **Sound returns 10 seconds after the last cast ends,** so music doesn't cut in and out between casts. Targeting returns at once.

9. **Respect muting.** Master volume is never touched. If all sound or sound effects are turned off, the boost does nothing.

10. **Combat.** No settings change in combat. A cast started in combat gets no new settings, and restores wait for combat to end. The ring is not a secure frame, so it can still hide.

11. **Hint.** If no bobber is marked 2 seconds after the cast, the cast bar's label changes from "Line in the water" (`CastBar.lua:20`) to "Face your bobber". It reverts once the ring shows. No hint in combat or with the marker off.

12. **Options.** `bobberMarker` and `splashBoost`, both on by default, under Alerts, with `/tb bobber` and `/tb splash`. The changelog says music goes quiet while fishing and how to turn it off.

13. **Probe before build.** The first slice only records facts: softinteract GUID and name, whether a plate exists, and whether a test texture can pulse on it. If it fails:
    - no plate for the bobber: fall back to the game's own icon (`SoftTargetIconGameObject`);
    - pulsing causes errors: use a bright, still ring;
    - a different object ID: use the recorded one.

14. **Release:** TackleBox 1.6.0, with README and changelog updated. This replaces the GH-22 design's "no soft-target CVar changes, no splash sound" line.

## What We're NOT Doing

- No bite detection, bite color, or anything that claims a fish is on.
- No "usual bite time" marker and no result flash after the cast (offered, not chosen).
- No automatic casting, reeling or key presses.
- No color, size or shape settings, and no box or extra icon.
- No marker on other players' bobbers or on fishing pools.
- No change to the "got away" count, pool alerts or lure alert.
- No master volume change and no "play sound in background" setting.

## Open Risks

- **The core assumption is untested here.** The bobber's plate and ID come from another addon's code. Decision 13 checks this first.
- **Animating the ring.** Obvious Fishing's notes say its marker must not animate, without a reason; Fishing Alert says its icon pulses. Needs our own check.
- **Ring art.** No round ring texture has been confirmed for this use. The kits' glow is a square button border, so it needs an in-game look.
- **Offset and size.** The plate may sit above the bobber, and we can't measure the gap. The ring may need a fixed offset that looks right at some distances only.
- **Distance.** Far bobbers may get no plate. The hint would then say "Face your bobber" even when you are facing it.
- **Secret values.** If the bobber's GUID is secret in some places, there is no ring there.
- **Crowded docks.** A friend's new bobber could be claimed if it is targeted before yours lands.
- **Interact key.** During a cast, players without a cast key also get wide interact targeting, so their interact key may pick a nearby NPC.
- **Other fishing addons.** Bobber, BetterFishing and similar change the same settings. The restore rule limits the damage but can't prevent every clash.
- **A crash** can lose the backup if the game doesn't save. That risk exists today, but now covers volume too.
