# Probe notes

## 2026-12-05 — phase 1 `/wck probe` (build 1.60.1 71309, open world, out of combat)
- `specGroup: 1 activeSpec 1 follow false`
- `C_SpecializationInfo.GetActiveSpecGroup()` exists, returns a plain number (not secret) on Forever.
- Whether a group 2 exists / `ACTIVE_TALENT_GROUP_CHANGED` fires is still untested.

## 2026-12-05 — phase 4 in-game check
- "Follow game spec" switches to the game spec group (1) on tick and at login; buttons dim while on.
- Talent-group swap (`ACTIVE_TALENT_GROUP_CHANGED` path) is UNTESTED for now.
- Fix during verification: `WCK.Button` has no disabled look, so the Spec 1/2 buttons now dim to 0.35 alpha while Follow is on (`Settings.lua` specRow:Sync).
