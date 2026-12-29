# Bobber probe results

**Status: ring is a go** (run 2). Its position, the splash slider and the event check are still open; the slider answer gates Phase 2.

## Run 1: 2026-12-29, build 1.60.1 71619, Feralas / The Forgotten Coast

Cast key bound (backtick), fishing 300, spell 18248 (Artisan, first time seen in a Forever trace).

- **Bobber identity:** `GameObject-0-37934-1-15376644-35591-EA764F3547`, name `Fishing Bobber`. Entry ID 35591 confirmed on two casts (second GUID ends `47D3E88243`). Neither GUID nor name is secret.
- **`UnitExists("softinteract")` is false** while `UnitIsGameObject`, `UnitName` and `UnitGUID` all answer for the bobber. Code that checks `UnitExists` first sees "none" (that is why the `SOFT` lines end in `none`). Don't gate on it.
- **Order:** `SOFT@CAST none` and `CHANNEL_START` at +40.75, then `SOFT <guid>` at +40.83. The bobber becomes the soft target about 0.08 s after the channel starts.
- **Plate:** `plate false` for both casts, with `SoftTargetInteract` 3, `Range` 60, `Arc` 2, `SoftTargetNameplateInteract` 1. The probe only tried `GetNamePlateForUnit("softinteract")`. It did not search the visible plates by GUID, and its `PLATE+` line depended on `UnitIsUnit`, so it could have missed one.
- **Volumes before any change:** effects 0.10, music 0.15, ambience 0.35; all sound and effects enabled.

Not answered: ring pulse, clicks, fit, events at the splash, whether the effects slider controls the splash.

## Run 2: 2026-12-29, same build, same character

- **Plate found:** `plate added nameplate1 GameObject-0-15800-1-15396858-35591-628A670F03`, then `plate direct of 1`. `GetNamePlateForUnit("softinteract")` works; the scan by GUID was not needed.
- **What changed from run 1:** `SoftTargetIconGameObject` 1 and `SoftTargetIconInteract` 1 were added. Which of the two is needed was not separated. Phase 3 sets both.
- **Nameplate settings:** `nameplateShowAll` 1, `nameplateShowEnemies` 1, `nameplateShowFriendlyNPCs` 0, `nameplateShowFriends` nil (not on this client), `SoftTargetNameplateSize` 19.
- **Ring drawn** on the plate, bright and hollow. The game's gear icon shows just above it.
- **Fit:** the plate sits above the bobber. In the screenshot the ring's centre is about 57 UI units too high (estimated from the ring's known size). The gap probably changes with distance and zoom.

## Run 3 (to do)

Ring starts at offset -57; `/tb bobber test <number>` changes it live. Still open: offset near and far, pulse, clicks, no plate with enemy nameplates off, events at the splash, effects slider.
