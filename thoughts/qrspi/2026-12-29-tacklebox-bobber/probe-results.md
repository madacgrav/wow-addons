# Bobber probe results

**Status: undecided.** Run 1 found the bobber but no nameplate. The probe was too narrow, so run 2 is needed before the go / no-go.

## Run 1: 2026-12-29, build 1.60.1 71619, Feralas / The Forgotten Coast

Cast key bound (backtick), fishing 300, spell 18248 (Artisan, first time seen in a Forever trace).

- **Bobber identity:** `GameObject-0-37934-1-15376644-35591-EA764F3547`, name `Fishing Bobber`. Entry ID 35591 confirmed on two casts (second GUID ends `47D3E88243`). Neither GUID nor name is secret.
- **`UnitExists("softinteract")` is false** while `UnitIsGameObject`, `UnitName` and `UnitGUID` all answer for the bobber. Code that checks `UnitExists` first sees "none" (that is why the `SOFT` lines end in `none`). Don't gate on it.
- **Order:** `SOFT@CAST none` and `CHANNEL_START` at +40.75, then `SOFT <guid>` at +40.83. The bobber becomes the soft target about 0.08 s after the channel starts.
- **Plate:** `plate false` for both casts, with `SoftTargetInteract` 3, `Range` 60, `Arc` 2, `SoftTargetNameplateInteract` 1. The probe only tried `GetNamePlateForUnit("softinteract")`. It did not search the visible plates by GUID, and its `PLATE+` line depended on `UnitIsUnit`, so it could have missed one.
- **Volumes before any change:** effects 0.10, music 0.15, ambience 0.35; all sound and effects enabled.

Not answered: ring pulse, clicks, fit, events at the splash, whether the effects slider controls the splash.

## Run 2 (to do)

The probe now also sets `SoftTargetIconGameObject` 1 and `SoftTargetIconInteract` 1, searches all visible plates by GUID, reports every GameObject plate added, and prints the nameplate settings.
