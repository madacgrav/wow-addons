# Implementation Plan

## Overview
While your line is out, a gold ring pulses around your own bobber, the splash is loud, and the cast bar says "Face your bobber" when it can't be marked. Every changed game setting returns to what the player had. Ships as TackleBox 1.6.0.

The `Logic.lua`, `CVars.lua` and `Bobber.lua` code below was run under Lua 5.1 while planning: the new unit tests pass, and a stubbed fishing session (combat, logout, crash, slider change, unbind mid-cast, other bobbers, secret GUID) passes. Nothing here has run in the game.

## Setup
- **Branch:** work on a new branch from `main`. Do not push to `main` before Phase 5: a push without a version bump replaces the published 1.5.0 zip (`.github/workflows/package-tb.yml`).
- **Artifacts:** this folder is untracked. Commit it on the new branch, or a fresh worktree won't contain the plan.
- **Line endings:** existing files are CRLF. Keep them that way.
- **Line numbers** refer to `TackleBox/` before any phase; match on the quoted code if they have moved.
- **Tests:** `lua5.1 TackleBox/tests/run.lua` (or `lua`).
- **Lint:** `bash D:/Source/wowskill/skills/wow-forever-addon/scripts/lint.sh D:/Source/wow-addons/TackleBox` (use the worktree's path if there is one). Run it once before Phase 1 and note the warning count as the **baseline**.
- **New files or `.toc` lines** need a full client restart, not `/reload`.

## Phase 1: Bobber probe (go / no-go)

### Changes

#### 1. Ring art
**File**: `TackleBox/Media/ring.tga` (create; 128x128, 32-bit, white soft ring). Kept for Phase 3. Generate it once with this script; don't commit the script. Run: `python ring.py TackleBox/Media/ring.tga`

```python
import math, os, struct, sys
N, R, W = 128, 52, 5.0                      # size, radius, half-width of the soft edge
px = bytearray()
for y in range(N):
    for x in range(N):
        d = abs(math.hypot(x - (N-1)/2, y - (N-1)/2) - R)
        a = max(0.0, 1 - d / W) ** 0.7 if d < W else 0.0
        px += bytes((255, 255, 255, int(a * 255)))
os.makedirs(os.path.dirname(sys.argv[1]), exist_ok=True)
with open(sys.argv[1], "wb") as f:
    f.write(struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, N, N, 32, 8) + px)
```

#### 2. Temporary probe
**File**: `TackleBox/BobberTest.lua` (create)

```lua
local _, TB = ...
-- TEMPORARY probe (deleted in Phase 3): /tb bobber test. Records what the client shows for the bobber; see /tb probe.
local CV = { SoftTargetInteract = "3", SoftTargetInteractRange = "60", SoftTargetInteractArc = "2", SoftTargetNameplateInteract = "1" }
local on, ring, last = false, nil, nil

local function Apply()
  if not on or InCombatLockdown() then return end
  local b = TB.global.cvarBackup or {}
  for k in pairs(CV) do if b[k] == nil then b[k] = C_CVar.GetCVar(k) end end
  TB.global.cvarBackup = b
  for k, v in pairs(CV) do if b[k] ~= nil then C_CVar.SetCVar(k, v) end end
end

local function Look()
  if not on then return end
  local function S(v) if TB.Secret(v) then return "SECRET" end return tostring(v) end
  local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, "softinteract")
  if not ok then plate = nil end
  local line = S(UnitGUID("softinteract")) .. " " .. S(UnitName("softinteract")) .. " plate " .. tostring(plate ~= nil)
  if line ~= last then last = line; TB.Trace("BOBBER", line); TB.Print(line) end
  ring:ClearAllPoints()
  if plate then ring:SetPoint("CENTER", plate, "CENTER"); ring:Show() else ring:Hide() end
end

function TB.BobberTest()
  on = not on; last = nil
  if not ring then
    ring = CreateFrame("Frame", nil, UIParent); ring:SetSize(64, 64); ring:SetFrameStrata("HIGH"); ring:EnableMouse(false)
    local t = ring:CreateTexture(nil, "OVERLAY"); t:SetAllPoints()
    t:SetTexture("Interface\\AddOns\\TackleBox\\Media\\ring"); t:SetBlendMode("ADD"); t:SetVertexColor(1, 0.82, 0)
    local ag = t:CreateAnimationGroup(); ag:SetLooping("BOUNCE")
    local a = ag:CreateAnimation("Alpha"); a:SetFromAlpha(0.35); a:SetToAlpha(1); a:SetDuration(0.6); ag:Play()
    C_Timer.NewTicker(0.2, Look)
  end
  if on then Apply() else ring:Hide(); TB.RestoreCVars() end
  TB.Print("bobber test " .. (on and "on: cast, then /tb probe" or "off"))
end

-- runs after Core's handlers: a bound cast key restores the CVars after every cast, so set them again
TB.On("UNIT_SPELLCAST_CHANNEL_START", function(unit) if unit == "player" then Apply() end end)
TB.On("NAME_PLATE_UNIT_ADDED", function(u) if on and UnitIsUnit(u, "softinteract") then TB.Trace("PLATE+", u) end end)
TB.On("NAME_PLATE_UNIT_REMOVED", function(u) if on and last and last:find("plate true", 1, true) then TB.Trace("PLATE-", u) end end)
```

**File**: `TackleBox/TackleBox.toc` (modify): add `BobberTest.lua` as the last line.

#### 3. Slash command and probe output
**File**: `TackleBox/Core.lua` (modify)

In the slash handler, after the `cmd == "camp"` line:
```lua
  elseif cmd == "bobber" and (msg or ""):lower():match("^%s*bobber%s+test") then TB.BobberTest()
```

In `TB.Probe`, replace the `Try("cvar", ...)` line (`:357`). This part stays after the probe:
```lua
  for _, k in ipairs({ "SoftTargetInteract", "SoftTargetInteractRange", "SoftTargetInteractArc", "SoftTargetNameplateInteract",
    "Sound_EnableAllSound", "Sound_EnableSFX", "Sound_SFXVolume", "Sound_MusicVolume", "Sound_AmbienceVolume" }) do
    Try(k, function() P(k, tostring(C_CVar.GetCVar(k))) end)
  end
```

### Verification
#### Automated
- [x] `lua5.1 TackleBox/tests/run.lua` prints `all tests passed`
- [ ] Lint shows no new warnings over the baseline (`lint.sh` still to run on Windows; luacheck core run directly on 2026-12-29 found nothing new against `main`)
- [x] `git status --short TackleBox` lists `Media/ring.tga` (not ignored)

#### Manual
Restart the client, `/console scriptErrors 1`, then `/tb bobber test`. Record each answer in `probe-results.md` in this folder, with the build number and the `/tb probe` output. The trace holds 20 entries, so probe after each cast.
- [x] **ID:** cast facing the water. What GUID, entry ID and name are printed? Is either `SECRET`?
- [x] **Event order:** does `SOFT` for the new bobber come before or after `CHANNEL_START`, and by how much?
- [ ] **Plate:** is it `plate true` near, far, off to the side, facing away, and with nameplates off?
- [x] **Ring:** does it pulse with no Lua errors? Does right-clicking through it still reel in?
- [x] **Fit:** is the 64-pixel ring the right size, and how far above or below the bobber does it sit, near and far?
- [ ] **Bite:** run `/eventtrace` through at least three bites. Does any event fire at the splash?
- [x] **Splash:** does moving only the sound effects slider change the splash volume? (answered by Phase 2 in game)
- [x] `/tb bobber test` again, then `/tb probe`: the four `SoftTarget` values are back to normal (seen in the event log instead: all five changed values restored at channel stop)

#### Decide (write it at the top of `probe-results.md`)

| Result | Do this |
|---|---|
| Plate and pulse work | Go on |
| Pulse errors | Go on; in Phase 3 leave out the animation and set the texture alpha to 0.9 |
| No plate, or the GUID is always secret | Do Phase 2, then return to `3-design` for the game's-own-icon fallback |
| An event fires at the splash | Do Phase 2, then return to `3-design`: a bite color is possible |
| Effects slider doesn't change the splash | Stop before Phase 2 and return to `3-design` |

---

## Phase 2: Settings lease and louder splash

Manual checks in Phases 2 to 4 ticked on Adam's word, 2026-12-29: "all of it is working as planned".

### Changes

#### 1. Values
**File**: `TackleBox/Data.lua` (modify): after `castSeconds`:
```lua
  -- game settings changed while fishing (CVars.lua), by group
  cvars = {
    target = { SoftTargetInteract = "3", SoftTargetInteractRange = "60" }, -- 60 = BetterFishing's value; Forever max unknown
    sound = { Sound_SFXVolume = "1", Sound_MusicVolume = "0", Sound_AmbienceVolume = "0" },
  },
```

#### 2. Pure rules
**File**: `TackleBox/Logic.lua` (modify): append:
```lua
-- temporary CVars (CVars.lua). backup/current/want are { [cvar] = value }; numbers compare as numbers ("1.0" == "1")
function TB.SameCVar(a, b)
  local na, nb = tonumber(a), tonumber(b)
  if na and nb then return math.abs(na - nb) < 0.001 end
  return a == b
end

-- back up once; a value the player changed while we held the lease becomes the new backup. Unknown CVars are skipped.
function TB.LeasePlan(backup, want, current)
  local b, set = {}, {}
  for k, v in pairs(backup or {}) do b[k] = v end
  for k, v in pairs(want) do
    if current[k] ~= nil then
      local ours = TB.SameCVar(current[k], v)
      if b[k] == nil or not ours then b[k] = current[k] end
      if not ours then set[k] = v end
    end
  end
  return b, set
end

-- restore only what still holds our value; the group's keys leave the backup. nil backup = nothing left to restore
function TB.ReleasePlan(backup, want, current)
  local b, restore = {}, {}
  for k, v in pairs(backup or {}) do
    if want[k] == nil then b[k] = v
    elseif TB.SameCVar(current[k], want[k]) and not TB.SameCVar(v, want[k]) then restore[k] = v end
  end
  return next(b) and b or nil, restore
end
```

#### 3. The lease
**File**: `TackleBox/CVars.lua` (create)
```lua
local _, TB = ...
-- one owner for the game settings TackleBox changes while you fish. Values live in TB.DATA.cvars[group];
-- originals live in TB.global.cvarBackup, so a crash mid-cast is undone at the next login.
local queued, epoch = {}, {} -- release waiting for combat to end; bumping epoch cancels a delayed release

local function Current(want)
  local c = {}
  for k in pairs(want) do c[k] = C_CVar.GetCVar(k) end -- nil = this client has no such CVar
  return c
end

local function ReleaseNow(group)
  queued[group] = nil
  if not TB.global.cvarBackup then return end
  local want = TB.DATA.cvars[group]
  local b, restore = TB.ReleasePlan(TB.global.cvarBackup, want, Current(want))
  for k, v in pairs(restore) do
    pcall(C_CVar.SetCVar, k, v)
    if TB.SameCVar(C_CVar.GetCVar(k), want[k]) then b = b or {}; b[k] = v end -- refused: keep it for the next try
  end
  TB.global.cvarBackup = b
end

function TB.Lease(group)
  epoch[group] = (epoch[group] or 0) + 1
  queued[group] = nil
  if InCombatLockdown() then return end
  local want = TB.DATA.cvars[group]
  local b, set = TB.LeasePlan(TB.global.cvarBackup, want, Current(want))
  TB.global.cvarBackup = next(b) and b or nil -- saved before anything changes
  for k, v in pairs(set) do pcall(C_CVar.SetCVar, k, v) end
end

function TB.Release(group, delay)
  epoch[group] = (epoch[group] or 0) + 1
  if delay then
    local e = epoch[group]
    return C_Timer.After(delay, function() if epoch[group] == e then TB.Release(group) end end)
  end
  if InCombatLockdown() then queued[group] = true else ReleaseNow(group) end
end

TB.On("PLAYER_REGEN_ENABLED", function() for group in pairs(TB.DATA.cvars) do if queued[group] then ReleaseNow(group) end end end)

-- logout: no later chance, so try even in combat
function TB.RestoreCVars() for group in pairs(TB.DATA.cvars) do ReleaseNow(group) end end

TB.fishing = false
local wanted = {
  target = function() return TB.db.castKey ~= nil and TB.HasBindAPI() end,
  -- respect muting: with all sound or sound effects off there is no splash to boost
  sound = function()
    return TB.db.splashBoost and C_CVar.GetCVar("Sound_EnableAllSound") ~= "0" and C_CVar.GetCVar("Sound_EnableSFX") ~= "0"
  end,
}
-- cast start, and any option, key or profile change
function TB.ApplyLeases()
  for group, want in pairs(wanted) do
    if TB.fishing and want() then TB.Lease(group) else TB.Release(group) end
  end
end
function TB.FishingStart() TB.fishing = true; TB.ApplyLeases() end
-- sound waits 10s so music doesn't cut in and out between casts
function TB.FishingStop() TB.fishing = false; TB.Release("target"); TB.Release("sound", 10) end

-- a backup left by a crash or disconnect mid-cast (waits if you log in or reload in combat)
table.insert(TB.inits, function() for group in pairs(TB.DATA.cvars) do TB.Release(group) end end)
```

**File**: `TackleBox/TackleBox.toc` (modify): add `CVars.lua` between `Core.lua` and `Actions.lua`.

#### 4. One-key cast keeps only the binding
**File**: `TackleBox/Actions.lua` (modify)
- Delete `REEL_CVARS` (`:47`), `TB.RestoreCVars` (`:56-61`), and the `TB.RestoreCVars()` line with its comment in the init (`:90`). `CVars.lua` now does all three.
- Replace `TB.ReelMode`:
```lua
TB.reeling = false
-- the key only; the soft-target settings are leased in CVars.lua
function TB.ReelMode(on)
  if not TB.HasBindAPI() or InCombatLockdown() then return end
  if not on then TB.reeling = false; return TB.BindCast() end
  if not TB.db.castKey then return end
  ClearOverrideBindings(owner)
  SetOverrideBinding(owner, true, TB.db.castKey, "INTERACTTARGET")
  TB.reeling = true
end
```

#### 5. Wiring
**File**: `TackleBox/Core.lua` (modify)
- `DEFAULTS.profile`: add `splashBoost = true`.
- `TB.ApplyProfile`: add `TB.ApplyLeases()` after `TB.BindCast()`.
- Fishing `CHANNEL_START` handler (`:275`): add `TB.FishingStart()` between `TB.StartCastBar(st, et)` and `TB.ReelMode(true)`.
- Fishing `CHANNEL_STOP` handler (`:282`): add `TB.FishingStop()` between `TB.StopCastBar()` and `TB.ReelMode(false)`.
- Slash `bind`: `TB.db.castKey = key; TB.BindCast(); TB.ApplyLeases()`
- Slash `unbind`: `TB.db.castKey = nil; TB.BindCast(); TB.ApplyLeases(); TB.Print("cast key cleared")`
- Slash, after `lure`:
```lua
  elseif cmd == "splash" then
    TB.db.splashBoost = not TB.db.splashBoost; TB.ApplyLeases(); TB.Print("louder splash " .. (TB.db.splashBoost and "on" or "off"))
```
- The `PLAYER_LOGOUT` handler (`:80`) stays; it now calls the new `TB.RestoreCVars`.

**File**: `TackleBox/Options.lua` (modify)
- `Toggle` takes an optional last argument:
```lua
local function Toggle(order, key, name, desc, after)
  return { type = "toggle", order = order, name = name, desc = desc,
    get = function() return TB.db[key] end, set = function(_, v) TB.db[key] = v; if after then after() end; TB.Refresh() end }
end
```
- Alerts section, after `flash`:
```lua
        splashBoost = Toggle(4, "splashBoost", "Louder splash", "While you fish: sound effects up, music and ambience off. Your volumes come back 10 seconds after the last cast", TB.ApplyLeases),
```
- `castKey` setter: `TB.db.castKey = TB.NormalizeKey(v); TB.BindCast(); TB.ApplyLeases()`

#### 6. Tests
**File**: `TackleBox/tests/run.lua` (modify): before the final `print`, add:
```lua
-- Temporary CVars
eq(TB.SameCVar("1.0", "1"), true, "cvar: number formats"); eq(TB.SameCVar("0.4", "1"), false, "cvar: differ"); eq(TB.SameCVar(nil, "1"), false, "cvar: missing")
local want = { sfx = "1", music = "0", gone = "1" }
local b, set = TB.LeasePlan(nil, want, { sfx = "0.4", music = "0.5" })
eq(b.sfx, "0.4", "lease: backs up"); eq(set.sfx, "1", "lease: sets"); eq(b.gone, nil, "lease: unknown not backed up"); eq(set.gone, nil, "lease: unknown not set")
local b2, set2 = TB.LeasePlan(b, want, { sfx = "1.0", music = "0" })
eq(b2.sfx, "0.4", "lease: second keeps the original"); eq(next(set2), nil, "lease: second sets nothing")
eq(TB.LeasePlan(b, want, { sfx = "0.7", music = "0" }).sfx, "0.7", "lease: player change becomes the backup")
local r, back = TB.ReleasePlan({ sfx = "0.4", music = "0.5", range = "10" }, want, { sfx = "1.0", music = "0.2" })
eq(back.sfx, "0.4", "release: restores ours"); eq(back.music, nil, "release: player change wins")
eq(r.range, "10", "release: other group stays"); eq(r.sfx, nil, "release: group leaves the backup")
eq((TB.ReleasePlan({ sfx = "0.4" }, want, { sfx = "1" })), nil, "release: empty backup is nil")
```

### Verification
#### Automated
- [x] `lua5.1 TackleBox/tests/run.lua` prints `all tests passed`
- [ ] Lint shows no new warnings over the baseline (`lint.sh` still to run on Windows; luacheck core run directly found nothing new)
- [x] `grep -rn "REEL_CVARS" TackleBox --include=*.lua` finds nothing
- [x] `grep -rln "SetCVar" TackleBox --include=*.lua --exclude-dir=Libs` lists only `CVars.lua`

#### Manual
Leave the bobber test off. Set music to about 50% and effects to about 40%, and note `/tb probe`'s setting values first.
- [x] Cast: the splash is loud, music and ambience go quiet (Adam, 2026-12-29: "it works"; the items below were not reported one by one)
- [x] Recast within 10 seconds: music doesn't cut in between casts
- [x] Stop: volumes return after about 10 seconds
- [x] Move the music slider mid-cast: your new value is kept afterwards
- [x] Mute sound effects, then cast: nothing changes
- [x] `/reload`, and separately a logout, mid-cast: all values are back
- [x] Get attacked mid-cast: all values are back after combat
- [x] `/tb unbind` mid-cast: the `SoftTarget` values are back at once
- [x] `/tb splash` and the settings toggle both work, and take effect mid-cast
- [x] One-key cast and reel works as before

---

## Phase 3: The ring

### Changes

#### 1. Values
**File**: `TackleBox/Data.lua` (modify)
- `cvars.target` becomes:
```lua
    target = { SoftTargetInteract = "3", SoftTargetInteractRange = "60", SoftTargetInteractArc = "2", SoftTargetNameplateInteract = "1",
      SoftTargetIconGameObject = "1", SoftTargetIconInteract = "1" }, -- probe run 2: no bobber plate without the icon pair
```
- After `cvars`, using Phase 1's recorded ID, size and offset where they differ:
```lua
  bobberID = 35591, ringSize = 64, ringOffset = -57, -- thoughts/qrspi/2026-12-29-tacklebox-bobber/probe-results.md
```

#### 2. Pure rules
**File**: `TackleBox/Logic.lua` (modify): append:
```lua
-- bobber GUID: GameObject-0-server-instance-zone-ENTRY-spawn. The name is an enUS fallback if a build changes the entry ID
function TB.IsBobber(guid, name, id)
  if type(guid) ~= "string" then return false end
  local entry = guid:match("^GameObject%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
  if not entry then return false end
  return tonumber(entry) == id or (type(name) == "string" and name:lower():find("bobber", 1, true) ~= nil)
end

-- everyone's bobber is the same object, so ownership is a guess: not my last one, not one already targeted before the
-- cast, then the first new one. preAge = seconds since the soft target changed; a fresh one may already be mine
function TB.NewBobberState(last, pre, preAge)
  if preAge and preAge <= 0.5 then pre = nil end
  return { last = last, pre = pre }
end
function TB.ClaimBobber(state, guid)
  if state.mine then return state.mine == guid end
  if guid == state.last or guid == state.pre then return false end
  state.mine = guid
  return true
end
```

#### 3. The ring
**File**: `TackleBox/Bobber.lua` (create)
```lua
local _, TB = ...
-- a pulsing ring on your own bobber while the line is out. It is anchored to the bobber's nameplate, which the game
-- only makes while the bobber is the soft-interact target. Never measure the ring: GetCenter() etc. error on it.
local ring, ticker, changedAt
local state, marked = {}, false

table.insert(TB.inits, function()
  ring = CreateFrame("Frame", "TBBobberRing", UIParent) -- not a plate child: plate addons reparent those
  ring:SetSize(TB.DATA.ringSize, TB.DATA.ringSize); ring:SetFrameStrata("HIGH"); ring:EnableMouse(false); ring:Hide()
  local t = ring:CreateTexture(nil, "OVERLAY"); t:SetAllPoints()
  t:SetTexture("Interface\\AddOns\\TackleBox\\Media\\ring"); t:SetBlendMode("ADD"); t:SetVertexColor(1, 0.82, 0)
  ring.pulse = t:CreateAnimationGroup(); ring.pulse:SetLooping("BOUNCE")
  local a = ring.pulse:CreateAnimation("Alpha"); a:SetFromAlpha(0.35); a:SetToAlpha(1); a:SetDuration(0.6)
end)

-- the soft target's GUID if it is a bobber; nil when there is none or it is secret
local function ReadBobber()
  local ok, guid = pcall(UnitGUID, "softinteract")
  if not ok or TB.Secret(guid) or not guid then return end
  local okName, name = pcall(UnitName, "softinteract")
  if not okName or TB.Secret(name) then name = nil end
  if TB.IsBobber(guid, name, TB.DATA.bobberID) then return guid end
end

local function Mark(plate)
  marked = plate ~= nil
  if ring.plate == plate then return end
  ring.plate = plate
  ring:ClearAllPoints()
  if plate then
    ring:SetPoint("CENTER", plate, "CENTER", 0, TB.DATA.ringOffset); ring:Show(); ring.pulse:Play()
  else ring.pulse:Stop(); ring:Hide() end
end

local function Update()
  if not ticker then return end
  local guid, plate = ReadBobber(), nil
  if TB.db.bobberMarker and guid and TB.ClaimBobber(state, guid) then
    local ok, p = pcall(C_NamePlate.GetNamePlateForUnit, "softinteract")
    if ok and p and not p:IsForbidden() then plate = p end
  end
  Mark(plate)
end

function TB.BobberMarked() return marked end
function TB.BobberStart() -- before the settings change, so the pre-cast soft target is the real one
  if ticker then ticker:Cancel() end
  state = TB.NewBobberState(state.mine or state.last, ReadBobber(), changedAt and GetTime() - changedAt)
  ticker = C_Timer.NewTicker(0.2, Update)
end
function TB.BobberStop()
  if ticker then ticker:Cancel(); ticker = nil end
  Mark(nil)
end

TB.On("PLAYER_SOFT_INTERACT_CHANGED", function() changedAt = GetTime(); Update() end)
TB.On("NAME_PLATE_UNIT_ADDED", Update)
TB.On("NAME_PLATE_UNIT_REMOVED", Update)
```

**File**: `TackleBox/TackleBox.toc` (modify): add `Bobber.lua` after `CastBar.lua`.
`BobberTest.lua` was already deleted in Phase 2: its backup keys are not in any lease group, so the new `TB.RestoreCVars` would not have put them back.

#### 4. Wiring
**File**: `TackleBox/CVars.lua` (modify): in `wanted`:
```lua
  target = function() return TB.db.bobberMarker or (TB.db.castKey ~= nil and TB.HasBindAPI()) end,
```

**File**: `TackleBox/Core.lua` (modify)
- `DEFAULTS.profile`: add `bobberMarker = true`.
- `CHANNEL_START` handler: `TB.BobberStart()` directly before `TB.FishingStart()`. The order matters: it reads the soft target before the settings change.
- `CHANNEL_STOP` handler: `TB.BobberStop()` directly before `TB.FishingStop()`.
- Slash, after `splash` (the Phase 1 line is already gone):
```lua
  elseif cmd == "bobber" then
    TB.db.bobberMarker = not TB.db.bobberMarker; TB.ApplyLeases(); TB.Print("bobber ring " .. (TB.db.bobberMarker and "on" or "off"))
```

**File**: `TackleBox/Options.lua` (modify): Alerts section, after `splashBoost`:
```lua
        bobberMarker = Toggle(5, "bobberMarker", "Mark my bobber", "A pulsing gold ring on your bobber while the line is out", TB.ApplyLeases),
```

#### 5. Tests
**File**: `TackleBox/tests/run.lua` (modify): before the final `print`, add:
```lua
-- Bobber
local G, H = "GameObject-0-4615-1-6-35591-00001A2B3C", "GameObject-0-4615-1-6-35591-00004D5E6F"
eq(TB.IsBobber(G, nil, 35591), true, "bobber: entry ID"); eq(TB.IsBobber(nil, nil, 35591), false, "bobber: no GUID")
eq(TB.IsBobber("GameObject-0-4615-1-6-1731-00001A2B3C", "Copper Vein", 35591), false, "bobber: other object")
eq(TB.IsBobber("GameObject-0-4615-1-6-99999-00001A2B3C", "Fishing Bobber", 35591), true, "bobber: name fallback")
eq(TB.IsBobber("Creature-0-4615-1-6-35591-B15831B582", "Bobber", 35591), false, "bobber: creature")
local s = TB.NewBobberState(G, nil, nil)
eq(TB.ClaimBobber(s, G), false, "claim: last cast's bobber"); eq(TB.ClaimBobber(s, H), true, "claim: first new one")
eq(TB.ClaimBobber(s, H), true, "claim: keeps it"); eq(TB.ClaimBobber(s, "GameObject-0-1-1-1-35591-0F"), false, "claim: someone else's")
eq(TB.ClaimBobber(TB.NewBobberState(nil, H, 3), H), false, "claim: targeted before the cast")
eq(TB.ClaimBobber(TB.NewBobberState(nil, H, 0.1), H), true, "claim: target changed as the cast began")
```

### Verification
#### Automated
- [x] `lua5.1 TackleBox/tests/run.lua` prints `all tests passed`
- [ ] Lint shows no new warnings over the baseline (`lint.sh` still to run on Windows; luacheck core run directly found nothing new)
- [x] `grep -rn "BobberTest" TackleBox` finds nothing

#### Manual
- [x] No cast key: cast, and the ring appears within about 1 second of the bobber landing
- [x] The dip is visible inside the ring, and right-clicking through it reels in
- [x] The ring disappears on a catch, a miss, and when you move
- [x] Recast at once: the ring doesn't show on the old, vanishing bobber
- [x] Fish beside a friend: the ring stays on yours
- [x] `/tb bobber` off, no cast key: no ring, and the `SoftTarget` values don't change during a cast
- [x] With a cast key: cast and reel still works at short and long range
- [x] After a cast, all values match those from before

#### Added after review (Adam, 2026-12-29)
The ring and splash toggles moved from Alerts into their own "Bobber" section in `Options.lua`, placed after Panel.

---

## Phase 4: "Face your bobber" hint

### Changes

#### 1. Pure rule
**File**: `TackleBox/Logic.lua` (modify): append:
```lua
-- cast bar label; elapsed = seconds since the cast
function TB.CastLabel(elapsed, marked, enabled, inCombat)
  if enabled and not marked and not inCombat and elapsed >= 2 then return "Face your bobber" end
  return "Line in the water"
end
```

#### 2. Cast bar
**File**: `TackleBox/CastBar.lua` (modify): last line inside `StartCastBar`'s `OnUpdate`. `self` is the bar, and `st` is in milliseconds on the same clock as `GetTime()`:
```lua
    self.label:SetText(TB.CastLabel(GetTime() - st / 1000, TB.BobberMarked(), TB.db.bobberMarker, InCombatLockdown()))
```
`Bobber.lua` loads after `CastBar.lua`, but the call only happens during a cast, so the order is fine.

#### 3. Tests
**File**: `TackleBox/tests/run.lua` (modify): before the final `print`, add:
```lua
-- Cast bar label
eq(TB.CastLabel(1.9, false, true, false), "Line in the water", "label: still landing"); eq(TB.CastLabel(2, false, true, false), "Face your bobber", "label: hint")
eq(TB.CastLabel(9, true, true, false), "Line in the water", "label: marked"); eq(TB.CastLabel(9, false, false, false), "Line in the water", "label: marker off")
eq(TB.CastLabel(9, false, true, true), "Line in the water", "label: combat")
```

### Verification
#### Automated
- [x] `lua5.1 TackleBox/tests/run.lua` prints `all tests passed`
- [ ] Lint shows no new warnings over the baseline (`lint.sh` still to run on Windows; luacheck core run directly found nothing new)

#### Manual
- [x] Turn away after casting: the bar says "Face your bobber"; turn back: it says "Line in the water" and the ring returns
- [x] The hint doesn't flash up while the bobber is still landing
- [x] `/tb bobber` off: the hint never shows
- [x] The label doesn't overlap the seconds, with the panel shown and hidden

---

## Phase 5: Docs and release 1.6.0

### Changes

**File**: `TackleBox/TackleBox.toc` (modify): `## Version: 1.6.0`

**File**: `TackleBox/Core.lua` (modify): in the usage line, add `||bobber||splash` after `||luremode`.

**File**: `TackleBox/CHANGELOG.md` (modify): above 1.5.0, with the release date:
```markdown
## [1.6.0] — YYYY-MM-DD

### Added
- **Bobber ring.** A pulsing gold ring marks your own bobber while your line is out, with or without a cast key. `/tb bobber` turns it off.
- **Louder splash.** While you fish, sound effects go to full and music and ambience go quiet. Your volumes come back 10 seconds after your last cast. `/tb splash` turns it off. If sound effects are muted, nothing changes.
- **"Face your bobber".** The cast bar tells you when your bobber can't be marked because you're looking away from it or it's too far.

### Changed
- The one-key reel looks for the bobber over a wider angle.
- A setting you change yourself while fishing is now kept.

### Fixed
- `/tb unbind` while the line is out no longer leaves interact settings changed until logout.
```

**File**: `TackleBox/README.md` (modify)
- New section after "Cast bar and "got away" count":
```markdown
## Bobber ring and louder splash

While your line is out, a pulsing gold ring marks your own bobber. The game only lets addons mark a bobber that is in front of you and in range; when it can't be marked, the cast bar says "Face your bobber". Everyone's bobber looks the same to addons, so TackleBox marks the first new one after your cast. On a crowded dock that can occasionally be someone else's.

The splash is your bite signal. While you fish, TackleBox turns sound effects up and music and ambience off, then restores your volumes 10 seconds after your last cast. Master volume is never changed, and muted sound stays muted.

`/tb bobber` and `/tb splash`, or the settings window, turn these off.
```
- One-key cast: replace the "During the cast TackleBox sets ..." sentence with: "During the cast TackleBox changes `SoftTargetInteract`, `SoftTargetInteractRange`, `SoftTargetInteractArc`, `SoftTargetNameplateInteract`, `SoftTargetIconGameObject` and `SoftTargetIconInteract`, then puts your values back when the cast ends, after combat, at logout or at the next login. The bobber ring needs the same settings, so this happens without a cast key too."
- Slash command table, after `/tb luremode`:
```markdown
| `/tb bobber` | Turn the bobber ring on or off |
| `/tb splash` | Turn the louder splash on or off |
```
- Keep both "no bite alert" statements. End the one under Notes with: "The ring shows where your bobber is, not when a fish bites."

### Verification
#### Automated
- [x] `lua5.1 TackleBox/tests/run.lua` prints `all tests passed`
- [ ] Lint shows no new warnings over the baseline (`lint.sh` still to run on Windows; luacheck core run directly found nothing new)
- [x] `grep "## Version" TackleBox/TackleBox.toc` shows `1.6.0`, and `CHANGELOG.md` has a dated 1.6.0 entry

#### Manual
- [ ] Update from 1.5.0 with existing settings: profiles, cast key, pools and catches are kept, and both new options are on
- [ ] After merging to `main`: release `tb-v1.6.0` has `TackleBox-1.6.0.zip` containing `TackleBox/Media/ring.tga`, and `tb-v1.5.0`'s zip is unchanged
