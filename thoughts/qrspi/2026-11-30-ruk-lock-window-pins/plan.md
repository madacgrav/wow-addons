# Implementation Plan — RUK phase 2 (`ruk-v0.2.0`)

## Overview
This release adds the lockpicking half of RogueUtilityKit:
- a route suggestion on line2 under the ring, with a busy flag;
- seeded chest pins on the world map and minimap that become "confirmed by you" when you open the chest;
- a Lock window with Route, Boxes and Chests tabs;
- lockbox skill values read from bag tooltips.

An in-game probe comes first.

## Conventions (all phases)
- **Tests.** Run `lua RogueUtilityKit/tests/run.lua` from the repo root. It must print `all tests passed`. New test sections go before the final `print`, labelled `-- P2 Phase N`.
- **Lint.** Run `bash "C:/Users/madac/.claude/plugins/cache/wow-forever-addon-marketplace/wow-forever-addon/1.0.0/skills/wow-forever-addon/scripts/lint.sh" RogueUtilityKit`. It must report no errors. Add missing Forever globals to `RogueUtilityKit/.luacheckrc` with a comment. Never silence real warnings.
- **Deploy after every phase.** Run this from PowerShell, because Git Bash rewrites `/MIR`. Exit codes 0–7 are OK. Then ask the user for the in-game check.
  `robocopy "D:\Source\wow-addons\RogueUtilityKit" "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\RogueUtilityKit" /MIR /XD tests /NJH /NJS /NP /NDL`
- **Lua with backslashes** (texture paths) goes through Write/Edit, never a heredoc.
- **Logic and data.** Pure logic goes in `Logic.lua` (no WoW API). Static data goes in `Data.lua`. Events use `RUK.On`. Redraws use `table.insert(RUK.refreshers, fn)`. Inits use `table.insert(RUK.inits, fn)`.
- **Slash verb.** `/ruk lock` already toggles frame lock (`Core.lua:73`). The Lock window opens with **`/ruk picks`**, the name the source doc uses. This deviates from the design's `/ruk lock`.
- **Commits.** Commit at the end of each phase as `RUK phase 2.N: <name>`.

---

## Phase 1: Probe gate — `/ruk probe lock`

### Changes

#### 1. Lock probe and trace
**File**: `RogueUtilityKit/Probe.lua`
**Action**: modify. Add a `lock` mode and a 60 s event trace. Keep all existing modes.

```lua
-- R8/R11 + open-spell trace: hover/target/open a locked chest within 60s of /ruk probe lock
local traceUntil = 0
local function Trace(k, v) if GetTime() < traceUntil then P(k, v) end end
local lastCast = 0

local function LockBase()
  P("ctx", tostring((GetBuildInfo())) .. " combat " .. tostring(InCombatLockdown()))
  Try("map", function()
    local m = C_Map.GetBestMapForUnit("player")
    local info = m and C_Map.GetMapInfo(m)
    local pos = m and C_Map.GetPlayerMapPosition(m, "player")
    local x, y = pos and pos:GetXY()
    P("map", S(m) .. " " .. S(info and info.name) .. string.format(" %.4f %.4f", tonumber(x) or -1, tonumber(y) or -1))
  end)
  Try("softinteract", function()
    if not UnitExists("softinteract") then P("softinteract", "none"); return end
    P("softinteract", S(UnitName("softinteract")) .. " obj " .. S(UnitIsGameObject("softinteract"))
      .. " guid " .. S(UnitGUID("softinteract")))
  end)
  Try("tooltip", function()
    for i = 1, 4 do
      local fs = _G["GameTooltipTextLeft" .. i]
      if fs and fs:IsShown() then P("  tt" .. i, S(fs:GetText())) end
    end
  end)
  Try("bag lockpick lines", function()
    EachBagSlot(function(bag, slot)
      local tip = C_TooltipInfo and C_TooltipInfo.GetBagItem and C_TooltipInfo.GetBagItem(bag, slot)
      if not (tip and tip.lines) then return end
      for _, l in ipairs(tip.lines) do
        local t = l.leftText
        if t and not RUK.Secret(t) and t:lower():find("lockpick", 1, true) then
          P("bag " .. tostring(C_Container.GetContainerItemID(bag, slot)), t)
        end
      end
    end)
  end)
end

RUK.On("UNIT_SPELLCAST_SENT", function(u, _, _, spellID)
  if u == "player" then Trace("SENT", S(spellID) .. " " .. S(C_Spell.GetSpellName and C_Spell.GetSpellName(spellID))) end
end)
RUK.On("UNIT_SPELLCAST_SUCCEEDED", function(u, _, spellID)
  if u ~= "player" then return end
  lastCast = GetTime()
  Trace("OK", S(spellID) .. " " .. S(C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)))
end)
RUK.On("LOOT_READY", function() Trace("LOOT_READY", string.format("%.2fs after cast", GetTime() - lastCast)) end)
RUK.On("LOOT_OPENED", function() Trace("LOOT_OPENED", string.format("%.2fs after cast", GetTime() - lastCast)) end)
RUK.On("PLAYER_SOFT_INTERACT_CHANGED", function()
  if GetTime() < traceUntil and UnitExists("softinteract") then
    Trace("SOFT", S(UnitName("softinteract")) .. " " .. S(UnitGUID("softinteract")))
  end
end)
```

In `RUK.Probe`, add a branch before the final `else`:
```lua
elseif mode == "lock" then
  LockBase(); traceUntil = GetTime() + 60; RUK.Print("trace armed 60s: target/open a chest")
```
Add `lock` to the usage string.

Two notes on this code:
- `RUK.On` calls every handler for an event, so this coexists with Coats.lua's `UNIT_SPELLCAST_SUCCEEDED` handler.
- `P` appends to `RUK.db.lastProbe`. Trace lines therefore build up after the reset that `RUK.Probe` does on entry.

#### 2. Lint globals
**File**: `RogueUtilityKit/.luacheckrc`
**Action**: modify, only if lint flags them. Add any of `C_Spell`, `UnitGUID` or `C_Map` that the std lacks to `read_globals`, with the comment `-- lock probe`.

#### 3. Probe results file
**File**: `thoughts/qrspi/2026-11-30-ruk-lock-window-pins/probe-results.md`
**Action**: create once the user pastes the output (or `RogueUtilityKitDB.lastProbe` from SavedVariables). Record each item as OBSERVED, PARTLY or NOT RUN, then a **Decisions** block:
- `openSpells`: the spell IDs seen on `OK` when opening a world chest. Pick Lock is 1804. Add Opening and any others.
- `confirmEvent`: `"cast"` if `OK` fires on open; `"loot"` if only `LOOT_OPENED` fires within 2 s of a `SENT`.
- `objFromGUID`: true if the soft-interact GUID on a chest is `GameObject-...-<objID>-...`.
- `lockReqPattern`: the exact bag line, for example `Requires Lockpicking (175)`.
- `mapCheck`: the probe's map ID and name at the Ratchet ship (expect 1413 The Barrens) and at Zoram Strand (expect 1440 Ashenvale), plus the x,y readings next to the seeded points.

### Verification
#### Automated
- [x] `lua RogueUtilityKit/tests/run.lua` prints `all tests passed`.
- [x] Lint shows no errors.
- [x] Deploy exits 0–7.

#### Manual
- [x] The user runs `/ruk probe lock` next to a Ratchet ship chest. Within 60 s they target it, hover it and open it with Pick Lock.
- [ ] They repeat the same steps at a footlocker (Zoram or Stonetalon), if their skill allows. (not run)
- [ ] With a lockbox in bags, `/ruk probe lock` prints a `bag <id>` line containing "Lockpicking". (not run: plan default pattern kept)
- [x] `probe-results.md` is written with its Decisions block. **Stop here.** Phases 4 and 5 read these decisions.

---

## Phase 2: Route suggestion + busy flag on line2

### Changes

#### 1. Route data
**File**: `RogueUtilityKit/Data.lua`
**Action**: append. Each spot's coordinates are one seeded chest from that spot (0–1 floats, Classic uiMapIDs). `map = nil` means there is no waypoint (an instance).

```lua
-- route by required skill: first spot is the default, the rest are alternatives (source review route table;
-- crowding is the pain, so every spot that fits a bracket is listed). Classic uiMapIDs, checked by probe R11.
RUK.CONST.busyMin = 30
RUK.DATA.route = {
  { req = 1,   spots = { { key = "ratchet", name = "Ratchet pirate ship", map = 1413, x = 0.6506, y = 0.4545 } } },
  { req = 70,  spots = { { key = "zoram", name = "Zoram Strand", map = 1440, x = 0.1345, y = 0.1497 },
                         { key = "windshear", name = "Windshear Crag", map = 1442, x = 0.6784, y = 0.5658 },
                         { key = "durnlow", name = "Durnholde lower", map = 1424, x = 0.7940, y = 0.4614 } } },
  { req = 110, spots = { { key = "wsmine", name = "Windshear Mine", map = 1442, x = 0.7367, y = 0.6002 },
                         { key = "durnup", name = "Durnholde upper", map = 1424, x = 0.8054, y = 0.4053 } } },
  { req = 150, spots = { { key = "angorup", name = "Angor Fortress upstairs", map = 1418, x = 0.4138, y = 0.2616 },
                         { key = "sartheris", name = "Sar'theris Strand", map = 1443, x = 0.3544, y = 0.2078 } } },
  { req = 175, spots = { { key = "angordown", name = "Angor Fortress downstairs", map = 1418, x = 0.4072, y = 0.2807 },
                         { key = "swamp", name = "Swamp of Sorrows", map = 1435, x = 0.6968, y = 0.6117 },
                         { key = "desolace", name = "Desolace coast", map = 1443, x = 0.3471, y = 0.1261 } } },
  { req = 200, spots = { { key = "slaglow", name = "Slag Pit lower", map = 1427, x = 0.4040, y = 0.3818 } } },
  { req = 225, spots = { { key = "slagup", name = "Slag Pit upper", map = 1427, x = 0.4575, y = 0.2833 },
                         { key = "azshara", name = "Azshara", map = 1447, x = 0.5790, y = 0.5665 },
                         { key = "riggers", name = "Lost Rigger Cove", map = 1446, x = 0.7287, y = 0.4586 } } },
  -- Shadowforge Lock grey point is disputed (265 vs 280): it is listed first and Tyr's Hand is the alternative
  { req = 250, spots = { { key = "shadowforge", name = "Shadowforge Lock (BRD)" },
                         { key = "tyrshand", name = "Tyr's Hand", map = 1423, x = 0.7214, y = 0.6821 } } },
}
```

#### 2. Route logic
**File**: `RogueUtilityKit/Logic.lua`
**Action**: append, and replace `RUK.LockText`.

```lua
-- busy = { [spotKey] = expiry }
function RUK.BusyActive(busy, key, now) return busy[key] ~= nil and busy[key] > now end

-- drop expired flags and flags for spots on another map (leaving the zone clears them)
function RUK.BusyPrune(busy, now, mapID, route)
  local spotMap = {}
  for _, b in ipairs(route) do for _, s in ipairs(b.spots) do spotMap[s.key] = s.map end end
  for k, t in pairs(busy) do
    if t <= now or (mapID and spotMap[k] and spotMap[k] ~= mapID) then busy[k] = nil end
  end
  return busy
end

-- highest bracket with req <= skill; first spot not busy. Returns spot, skipped (first busy one), allBusy
function RUK.RouteSpot(route, skill, busy, now)
  if not skill then return nil end
  local bracket
  for _, b in ipairs(route) do if b.req <= skill then bracket = b end end
  if not bracket then return nil end
  local skipped
  for _, s in ipairs(bracket.spots) do
    if RUK.BusyActive(busy, s.key, now) then skipped = skipped or s else return s, skipped, false end
  end
  return nil, skipped, true
end

function RUK.LockText(skill, nextReq, spot, skipped, allBusy)
  if not skill then return "" end
  local s = "Lockpicking " .. skill.level .. "/" .. skill.max
  if allBusy then return s .. " · " .. skipped.name .. " (all busy)" end
  if spot and skipped then return s .. " · " .. skipped.name .. " (busy: try " .. spot.name .. ")" end
  if spot then return s .. " · " .. spot.name end
  if nextReq then s = s .. " · next box needs " .. nextReq end
  return s
end
```

When a route spot exists it takes line2's place. The "next box needs N" text then shows only in the Lockbox tooltip (change 3). That keeps line2 to one suggestion.

#### 3. Wire into UpdateLock
**File**: `RogueUtilityKit/Coats.lua`
**Action**: modify `RUK.UpdateLock` (`Coats.lua:173-182`).

```lua
RUK.busy = RUK.busy or {}
function RUK.UpdateLock()
  RUK.skill = RUK.ReadSkill()
  local pick, nextReq = RUK.PickBox(RUK.BagBoxes(), RUK.DATA.lockboxes, RUK.skill and RUK.skill.level or 0)
  RUK.pick, RUK.nextReq = pick, nextReq
  local spot, skipped, allBusy = RUK.RouteSpot(RUK.DATA.route, RUK.skill and RUK.skill.level, RUK.busy, GetTime())
  RUK.spot = spot or skipped
  RUK.ring.line2:SetText(RUK.LockText(RUK.skill, nextReq, spot, skipped, allBusy))
  -- unchanged below: Lockbox icon, desaturation, macrotext out of combat
```
**File**: `RogueUtilityKit/UI.lua`. In the Lockbox tooltip (`UI.lua:344-347`), after the `SetBagItem` / "No lockbox" line, add:
`if RUK.nextReq then GameTooltip:AddLine("Next box needs " .. RUK.nextReq, 0.7, 0.7, 0.7) end`

#### 4. Busy toggle, line2 hit button, zone prune
**File**: `RogueUtilityKit/UI.lua`
**Action**: append inside the ring init (after `f.line2` is created, `UI.lua:213`):

```lua
  -- plain button over line2: Alt-click flags the suggested spot busy; plain click opens the Lock window (phase 5)
  local l2 = CreateFrame("Button", "RUKLine2", f)
  l2:SetPoint("BOTTOM", 0, 0); l2:SetSize(size, 16); l2:RegisterForClicks("LeftButtonUp")
  l2:SetScript("OnClick", function()
    if IsAltKeyDown() then RUK.ToggleBusy() elseif RUK.ToggleLock then RUK.ToggleLock() end
  end)
  RUK.AttachTooltip(l2, function()
    GameTooltip:AddLine("Lockpicking route")
    if RUK.spot then GameTooltip:AddLine(RUK.spot.name, 1, 1, 1) end
    GameTooltip:AddLine("Click: Lock window   Alt-click: spot busy", 0.7, 0.7, 0.7)
  end)
```
The ring frame `f` is a plain Frame, so a plain child Button adds no taint.

**File**: `RogueUtilityKit/Coats.lua`
**Action**: append after UpdateLock.

```lua
-- key = spot key, or the current suggestion; session-only (expiry makes it disposable)
function RUK.ToggleBusy(key)
  key = key or (RUK.spot and RUK.spot.key)
  if not key then return end
  if RUK.BusyActive(RUK.busy, key, GetTime()) then RUK.busy[key] = nil
  else RUK.busy[key] = GetTime() + RUK.CONST.busyMin * 60 end
  RUK.Refresh()
end
RUK.On("ZONE_CHANGED_NEW_AREA", function()
  RUK.BusyPrune(RUK.busy, GetTime(), C_Map.GetBestMapForUnit("player"), RUK.DATA.route); RUK.Refresh()
end)
-- expiry needs a redraw even when nothing else changes; piggyback the 5s backup ticker cadence
table.insert(RUK.inits, function()
  C_Timer.NewTicker(30, function()
    local n = 0; for _ in pairs(RUK.busy) do n = n + 1 end
    if n > 0 then RUK.BusyPrune(RUK.busy, GetTime(), nil, RUK.DATA.route); RUK.Refresh() end
  end)
end)
```

#### 5. Slash verb
**File**: `RogueUtilityKit/Core.lua`
**Action**: add `elseif cmd == "busy" then RUK.ToggleBusy()` and add `busy` to the usage string.

#### 6. Tests
**File**: `RogueUtilityKit/tests/run.lua`
**Action**: add a `-- P2 Phase 2` block.

```lua
local Rt = RUK.DATA.route
local sp = RUK.RouteSpot(Rt, 1, {}, 0); eq(sp.key, "ratchet", "route 1")
sp = RUK.RouteSpot(Rt, 149, {}, 0); eq(sp.key, "wsmine", "route 149")
sp = RUK.RouteSpot(Rt, 150, {}, 0); eq(sp.key, "angorup", "route 150 boundary")
sp = RUK.RouteSpot(Rt, 300, {}, 0); eq(sp.key, "shadowforge", "route 300")
eq(RUK.RouteSpot(Rt, 0, {}, 0), nil, "route below 1")
eq(RUK.RouteSpot(Rt, nil, {}, 0), nil, "route no skill")
local sk, all
sp, sk = RUK.RouteSpot(Rt, 80, { zoram = 100 }, 50); eq(sp.key, "windshear", "busy -> alt"); eq(sk.key, "zoram", "skipped")
sp = RUK.RouteSpot(Rt, 80, { zoram = 100 }, 200); eq(sp.key, "zoram", "busy expired")
sp, sk, all = RUK.RouteSpot(Rt, 210, { slaglow = 100 }, 0); eq(sp, nil, "all busy"); eq(all, true, "all busy flag")
local bz = RUK.BusyPrune({ zoram = 100, slagup = 100, old = 1 }, 50, 1440, Rt)
eq(bz.zoram, 100, "prune keeps same map"); eq(bz.slagup, nil, "prune other map"); eq(bz.old, nil, "prune expired")
local S = { level = 80, max = 150 }
eq(RUK.LockText(S, nil, { name = "B" }, { name = "A" }, false), "Lockpicking 80/150 · A (busy: try B)", "text busy")
eq(RUK.LockText(S, nil, { name = "B" }), "Lockpicking 80/150 · B", "text spot")
eq(RUK.LockText(S, nil, nil, { name = "A" }, true), "Lockpicking 80/150 · A (all busy)", "text all busy")
for _, b in ipairs(Rt) do for _, s in ipairs(b.spots) do
  if s.map then eq(s.x > 0 and s.x < 1 and s.y > 0 and s.y < 1, true, "spot coords " .. s.key) end
end end
```
The existing Phase 5 `LockText` assertions keep passing, because the new arguments are optional.

### Verification
#### Automated
- [x] Tests print `all tests passed`.
- [x] Lint shows no errors.
- [x] Deploy exits 0–7.

#### Manual
- [x] Line2 reads `Lockpicking N/M · <spot for your bracket>`. Peek with Alt if the ring is hidden.
- [x] Alt-click line2 → `· <spot> (busy: try <alt>)`. Alt-click again → back.
- [x] `/ruk busy` toggles the same flag. Zoning to another continent clears it.

---

## Phase 3: Reported chest pins on world map + minimap

### Changes

#### 1. Libraries
**Action**: copy from `TackleBox/Libs/` into `RogueUtilityKit/Libs/`, licence files included:
- `LibStub/LibStub.lua`
- `CallbackHandler-1.0/CallbackHandler-1.0.lua` and `LICENSE.txt`
- `HereBeDragons/HereBeDragons-2.0.lua`, `HereBeDragons-Pins-2.0.lua` and `LICENSE.txt`

Use PowerShell `Copy-Item -Recurse`, not robocopy `/MIR` into the source tree.

**File**: `RogueUtilityKit/RogueUtilityKit.toc`
**Action**: modify. The file list becomes:
```
Libs\LibStub\LibStub.lua
Libs\CallbackHandler-1.0\CallbackHandler-1.0.lua
Libs\HereBeDragons\HereBeDragons-2.0.lua
Libs\HereBeDragons\HereBeDragons-Pins-2.0.lua

Data.lua
Logic.lua
Core.lua
UI.lua
Coats.lua
Map.lua
Settings.lua
Probe.lua
```

**File**: `RogueUtilityKit/.luacheckrc`. Add `exclude_files = { "Libs/**" }`. Add `LibStub`, `HBD_PINS_WORLDMAP_SHOW_PARENT`, `UiMapPoint` and `C_SuperTrack` to `read_globals` if the std lacks them. Mirror `TackleBox/.luacheckrc` if it has these lines.

#### 2. Chest seed data
**Action**: fetch the Lockbox Sparkles table (MIT) with the web-fetch agent:
`https://raw.githubusercontent.com/jghost7/LockboxSparkles/HEAD/LockboxSparkles/Data.lua`
Ask it for every gameobject ID with its name and required Lockpicking skill. Reconcile with the object table in `thoughts/qrspi/2026-11-29-rogue-utility-kit/source-rogue-addon-review.md:205-216`:
- Where the required skill conflicts, Sparkles wins. Note the doc's value in a comment.
- If the fetch fails, use the doc's table and note `-- Sparkles unreachable: doc values`.

**File**: `RogueUtilityKit/Data.lua`
**Action**: append.

```lua
-- Locked world chests. Object IDs + required skill: Lockbox Sparkles Data.lua (MIT, (c) jghost7), reconciled with
-- the source review. Coordinates: source review block (QuestieDB origin, cross-check use; accepted for this addon).
-- Map percentages /100; Classic uiMapIDs (Barrens 1413, Ashenvale 1440, Stonetalon 1442, Hillsbrad 1424, Badlands 1418,
-- Desolace 1443, Swamp of Sorrows 1435, Searing Gorge 1427, Tanaris 1446, Azshara 1447, Eastern Plaguelands 1423).
-- Every pin starts "reported"; RogueUtilityKitDB.chests marks the ones you opened.
RUK.CONST.confirmYards = 10
RUK.DATA.chests = {
  [123330] = { name = "Buccaneer's Strongbox", req = 1, map = 1413, pts = { { 0.6508, 0.4542 }, --[[ ... ]] } },
  -- ... one entry per object ID per map
}
```

Transcribe the full coordinate block from `source-rogue-addon-review.md:219-245`:
- Divide each `x,y` by 100.
- Give each object a single `map`. An object that spans two zones (179486/179488 Stonetalon+Hillsbrad, 179493 Desolace+Swamp, 179496 Searing+Tanaris) needs a second table keyed by map. So `RUK.DATA.chests` becomes a **list**:
  `{ { obj = 179486, name = "Battered Footlocker", req = 70, map = 1442, pts = {...} }, { obj = 179486, ..., map = 1424, pts = {...} }, ... }`
- Object 123462 (Barrens, no skill given) gets `req = 1` with a `-- skill unknown` comment.
- Gallywix's Lockbox 129127 has no coordinates in the block, so it is left out.

#### 3. Pin logic
**File**: `RogueUtilityKit/Logic.lua`
**Action**: append.

```lua
-- stable pin identity: seeded = obj:map:index; learned = obj:map:x:y (3 dp)
function RUK.PinKey(obj, map, i) return obj .. ":" .. map .. ":" .. i end
function RUK.LearnedKey(obj, map, x, y) return string.format("%d:%d:%.3f:%.3f", obj, map, x, y) end

-- seeded list + learned table -> flat pin list { key, obj, name, req, map, x, y, learned }
function RUK.AllPins(chests, learned, names)
  local out = {}
  for _, c in ipairs(chests) do
    for i, p in ipairs(c.pts) do
      out[#out + 1] = { key = RUK.PinKey(c.obj, c.map, i), obj = c.obj, name = c.name, req = c.req, map = c.map, x = p[1], y = p[2] }
    end
  end
  for key, l in pairs(learned or {}) do
    local n = names[l.obj] or {}
    out[#out + 1] = { key = key, obj = l.obj, name = n.name or "Locked chest", req = n.req or 1, map = l.map, x = l.x, y = l.y, learned = true }
  end
  return out
end

-- obj -> { name, req } from the seed (for learned pins and the Chests tab)
function RUK.ChestNames(chests)
  local t = {}
  for _, c in ipairs(chests) do t[c.obj] = t[c.obj] or { name = c.name, req = c.req } end
  return t
end

-- red: can't open yet; grey: no skill-ups (offset is a setting: +65..+100 unsettled); confirmed = gold icon
function RUK.PinStyle(req, skill, greyOffset, confirmed)
  local s = { icon = confirmed and "Interface\\Icons\\INV_Misc_Lockbox_1" or "Interface\\Icons\\INV_Box_02",
    desat = not confirmed, r = 1, g = 1, b = 1 }
  if skill and req > skill then s.r, s.g, s.b = 1, 0.25, 0.25
  elseif skill and skill >= req + greyOffset then s.r, s.g, s.b = 0.55, 0.55, 0.55 end
  return s
end
```

#### 4. Map module
**File**: `RogueUtilityKit/Map.lua`
**Action**: create. Model it on `TackleBox/Map.lua`.

```lua
local ADDON, RUK = ...
-- chest pins via HereBeDragons-Pins (map canvas, minimap zoom/rotation); same model as TackleBox/Map.lua
local Pins = LibStub("HereBeDragons-Pins-2.0")
local HBD = LibStub("HereBeDragons-2.0")
RUK.HBD = HBD
RUK.Pins = {}
local frames, used = {}, 0

function RUK.PlayerPos()
  local x, y, map = HBD:GetPlayerZonePosition()
  if not x or RUK.Secret(x) or not map then return end
  return x, y, map
end

function RUK.Waypoint(map, x, y)
  if not map then return RUK.Print("no waypoint for this spot") end
  if not C_Map.CanSetUserWaypointOnMap(map) then return RUK.Print("can't set a waypoint on this map") end
  C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(map, x, y))
  C_SuperTrack.SetSuperTrackedUserWaypoint(true)
end

local function Acquire()
  used = used + 1
  local f = frames[used]
  if not f then
    f = CreateFrame("Button", nil, UIParent); f:SetSize(12, 12); f:RegisterForClicks("LeftButtonUp")
    f.icon = f:CreateTexture(nil, "ARTWORK"); f.icon:SetAllPoints(); f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    f:SetScript("OnEnter", function(self)
      local p = self.pin
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(p.name)
      GameTooltip:AddLine("Requires Lockpicking " .. p.req, 1, 1, 1)
      GameTooltip:AddLine(self.confirmed and "Confirmed by you" or "Reported", 0.7, 0.7, 0.7)
      GameTooltip:AddLine("Click: waypoint", 0.4, 1, 0.4)
      GameTooltip:Show()
    end)
    f:SetScript("OnLeave", GameTooltip_Hide)
    f:SetScript("OnClick", function(self) RUK.Waypoint(self.pin.map, self.pin.x, self.pin.y) end)
    frames[used] = f
  end
  f:Show()
  return f
end

local function Fill(f, p, skill)
  f.pin, f.confirmed = p, RUK.db.chests[p.key] ~= nil
  local s = RUK.PinStyle(p.req, skill, RUK.db.greyOffset, f.confirmed)
  f.icon:SetTexture(s.icon); f.icon:SetDesaturated(s.desat); f.icon:SetVertexColor(s.r, s.g, s.b)
  return f
end

-- ponytail: full rebuild on every change (~150 pins); diff if it ever stutters
function RUK.Pins.Refresh()
  if not RUK.active then return end
  Pins:RemoveAllWorldMapIcons(RUK.Pins); Pins:RemoveAllMinimapIcons(RUK.Pins)
  for i = 1, used do frames[i]:Hide() end
  used = 0
  local _, _, cur = RUK.PlayerPos()
  local skill = RUK.skill and RUK.skill.level
  RUK.names = RUK.names or RUK.ChestNames(RUK.DATA.chests)
  RUK.pins = RUK.AllPins(RUK.DATA.chests, RUK.db.learned, RUK.names)
  for _, p in ipairs(RUK.pins) do
    if RUK.db.pins.map then Pins:AddWorldMapIconMap(RUK.Pins, Fill(Acquire(), p, skill), p.map, p.x, p.y, HBD_PINS_WORLDMAP_SHOW_PARENT) end
    if RUK.db.pins.minimap and p.map == cur then Pins:AddMinimapIconMap(RUK.Pins, Fill(Acquire(), p, skill), p.map, p.x, p.y, false, false) end
  end
end

table.insert(RUK.inits, function()
  HBD.RegisterCallback(RUK.Pins, "PlayerZoneChanged", RUK.Pins.Refresh)
  RUK.Pins.Refresh()
end)
-- tint follows skill: redraw when it changes
local lastSkill
table.insert(RUK.refreshers, function()
  local s = RUK.skill and RUK.skill.level
  if s ~= lastSkill then lastSkill = s; RUK.Pins.Refresh() end
end)
```
Map.lua's refresher is registered at file load, after Coats.lua's, so `RUK.skill` is already updated when it runs.

#### 5. Defaults and slash verbs
**File**: `RogueUtilityKit/Core.lua`
**Action**: modify. Extend `DEFAULTS` with:
`pins = { map = true, minimap = true }, greyOffset = 100, chests = {}, learned = {}, lockReq = {}, lockTab = 1`
Keep `version = 1`; the change is additive.

Add these slash branches:
```lua
elseif cmd == "pins" then
  if rest == "map" or rest == "minimap" then RUK.db.pins[rest] = not RUK.db.pins[rest]; RUK.Pins.Refresh()
  else RUK.Print("/ruk pins map||minimap") end
```
Add `grey = "greyOffset"` to the `set` OK table. After a `set grey` call, also run `RUK.Pins.Refresh()`. Update both usage strings: `set` gains `grey`, and the main usage gains `pins`.

#### 6. Tests
**File**: `RogueUtilityKit/tests/run.lua`
**Action**: add a `-- P2 Phase 3` block.

```lua
eq(RUK.PinKey(179486, 1442, 3), "179486:1442:3", "pin key")
eq(RUK.LearnedKey(179486, 1442, 0.12345, 0.5), "179486:1442:0.123:0.500", "learned key")
local ps = RUK.PinStyle(225, 200, 100, false); eq(ps.r, 1, "red r"); eq(ps.g, 0.25, "red g"); eq(ps.desat, true, "reported desat")
ps = RUK.PinStyle(70, 200, 100, true); eq(ps.g, 0.55, "grey"); eq(ps.desat, false, "confirmed colour")
ps = RUK.PinStyle(150, 200, 100, false); eq(ps.g, 1, "normal")
local nPins, names = 0, RUK.ChestNames(RUK.DATA.chests)
for _, c in ipairs(RUK.DATA.chests) do
  eq(type(c.obj) == "number" and type(c.req) == "number" and type(c.map) == "number" and #c.pts > 0, true, "chest row " .. tostring(c.obj))
  for _, p in ipairs(c.pts) do eq(p[1] > 0 and p[1] < 1 and p[2] > 0 and p[2] < 1, true, "chest coords " .. c.obj) end
  nPins = nPins + #c.pts
end
local all = RUK.AllPins(RUK.DATA.chests, { ["179486:1442:0.500:0.500"] = { obj = 179486, map = 1442, x = 0.5, y = 0.5 } }, names)
eq(#all, nPins + 1, "all pins incl learned"); eq(all[#all].learned, true, "learned flag"); eq(all[#all].req, 70, "learned req from seed")
```

### Verification
#### Automated
- [x] Tests print `all tests passed`.
- [x] Lint shows no errors, with `Libs/` excluded.
- [x] Deploy exits 0–7, and `Libs\` is present in the AddOns folder.

#### Manual
- [x] World map, Barrens: desaturated pins on the Ratchet ship. Ashenvale: pins along Zoram Strand.
- [x] The minimap shows pins only in the current zone.
- [x] Pin tooltip: name, required skill, "Reported", "Click: waypoint". Clicking sets a waypoint.
- [x] Pins for chests above your skill are red. `/ruk pins minimap` hides the minimap pins and the setting survives `/reload`.
- [x] No Lua errors with TackleBox also loaded (shared LibStub libraries).

---

## Phase 4: Confirm a pin on open

### Changes

#### 1. Data from the probe
**File**: `RogueUtilityKit/Data.lua`
**Action**: append, using the values in `probe-results.md`'s Decisions block.
```lua
-- spells that open a locked world chest (probe: spell IDs on UNIT_SPELLCAST_SUCCEEDED while opening)
RUK.DATA.openSpells = { [1804] = true --[[ , [<Opening id>] = true ]] }
RUK.CONST.confirmEvent = "cast" -- "cast" | "loot" (probe decision)
RUK.CONST.objFromGUID = false   -- probe decision: soft-interact GUID carries the object ID
```

#### 2. Distance and nearest pin
**File**: `RogueUtilityKit/Logic.lua`
**Action**: append.
```lua
-- yards between two zone-fraction points on a w x h yard map; nil when the size is unknown
function RUK.Yards(x1, y1, x2, y2, w, h)
  if not (w and h) or w == 0 then return nil end
  local dx, dy = (x2 - x1) * w, (y2 - y1) * h
  return math.sqrt(dx * dx + dy * dy)
end

-- nearest unconfirmed pin on map within maxYd; obj narrows to that chest type when known
function RUK.NearestPin(pins, confirmed, map, x, y, w, h, maxYd, obj)
  local best, bestD
  for _, p in ipairs(pins) do
    if p.map == map and not confirmed[p.key] and (not obj or p.obj == obj) then
      local d = RUK.Yards(x, y, p.x, p.y, w, h)
      if d and d <= maxYd and (not bestD or d < bestD) then best, bestD = p, d end
    end
  end
  return best and best.key, bestD
end

-- object ID from a GameObject GUID: "GameObject-0-<server>-<instance>-<zone>-<objID>-<spawn>"
function RUK.ObjFromGUID(guid)
  if type(guid) ~= "string" then return nil end
  local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
  return kind == "GameObject" and tonumber(id) or nil
end
```

#### 3. Confirm handler
**File**: `RogueUtilityKit/Map.lua`
**Action**: append.
```lua
-- confirm the nearest reported pin when the player opens a chest; learn a new pin if the object is known
local sizeWarned = {}
local function Confirm()
  local x, y, map = RUK.PlayerPos()
  if not map then return end
  local w, h = HBD:GetZoneSize(map)
  if not w then
    if not sizeWarned[map] then sizeWarned[map] = true; table.insert(RUK.db.lastProbe, "no zone size for map " .. map) end
    return
  end
  local obj = RUK.CONST.objFromGUID and UnitExists("softinteract") and RUK.ObjFromGUID(UnitGUID("softinteract")) or nil
  if obj and RUK.Secret(obj) then obj = nil end
  local key = RUK.NearestPin(RUK.pins or {}, RUK.db.chests, map, x, y, w, h, RUK.CONST.confirmYards, obj)
  if key then RUK.db.chests[key] = { c = time() }
  elseif obj and RUK.names[obj] then
    local lk = RUK.LearnedKey(obj, map, x, y)
    RUK.db.learned[lk] = { obj = obj, map = map, x = x, y = y }; RUK.db.chests[lk] = { c = time() }
  else return end
  RUK.Pins.Refresh(); RUK.Refresh()
end

local lastOpenCast = 0
RUK.On("UNIT_SPELLCAST_SUCCEEDED", function(u, _, spellID)
  if u ~= "player" or RUK.Secret(spellID) or not RUK.DATA.openSpells[spellID] then return end
  if RUK.CONST.confirmEvent == "cast" then Confirm() else lastOpenCast = GetTime() end
end)
RUK.On("LOOT_OPENED", function()
  if RUK.CONST.confirmEvent == "loot" and GetTime() - lastOpenCast < 2 then Confirm() end
end)
```
The handler runs in combat too. It touches no secure frames.

Pick Lock (1804) on a **bag** box also fires this handler. The 10 yd radius usually stops it from confirming anything, but a box picked from your bags while you stand at a footlocker would confirm that pin. Accept this; note it in the README.

#### 4. Tests
**File**: `RogueUtilityKit/tests/run.lua`
**Action**: add a `-- P2 Phase 4` block.
```lua
eq(RUK.Yards(0, 0, 0.1, 0, 1000, 1000), 100, "yards x")
eq(RUK.Yards(0, 0, 0, 0, nil, nil), nil, "yards no size")
local pins = { { key = "a", obj = 1, map = 9, x = 0.500, y = 0.500 }, { key = "b", obj = 2, map = 9, x = 0.505, y = 0.500 },
  { key = "c", obj = 1, map = 8, x = 0.5, y = 0.5 } }
eq((RUK.NearestPin(pins, {}, 9, 0.501, 0.5, 1000, 1000, 10)), "a", "nearest in range")
eq((RUK.NearestPin(pins, {}, 9, 0.6, 0.5, 1000, 1000, 10)), nil, "out of range")
eq((RUK.NearestPin(pins, { a = {} }, 9, 0.501, 0.5, 1000, 1000, 10)), "b", "skips confirmed")
eq((RUK.NearestPin(pins, {}, 9, 0.501, 0.5, 1000, 1000, 10, 2)), "b", "obj filter")
eq((RUK.NearestPin(pins, {}, 9, 0.5, 0.5, nil, nil, 10)), nil, "no zone size")
eq(RUK.ObjFromGUID("GameObject-0-1234-0-12-179486-0000ABCD"), 179486, "guid obj")
eq(RUK.ObjFromGUID("Creature-0-1234-0-12-3100-0000ABCD"), nil, "guid creature")
eq(RUK.ObjFromGUID(nil), nil, "guid nil")
```

### Verification
#### Automated
- [x] Tests print `all tests passed`.
- [x] Lint shows no errors.
- [x] Deploy exits 0–7.

#### Manual
- [x] Open a Ratchet ship chest: that pin turns gold with a "Confirmed by you" tooltip. Other pins stay reported.
- [x] `/reload`: the pin is still gold.
- [x] Open a lockbox from your bags away from any chest: no pin changes.
- [ ] If `objFromGUID` is true: opening a chest with no pin nearby adds a gold learned pin.

---

## Phase 5: Lock window + tooltip-checked lockboxes

### Changes

#### 1. Tooltip skill parse
**File**: `RogueUtilityKit/Logic.lua`
**Action**: append. Use the pattern from `probe-results.md` (`lockReqPattern`). The default below matches `Requires Lockpicking (175)`.
```lua
-- "Requires Lockpicking (175)" -> 175; locale-proof fallback: any "(N)" on a line naming the skill
function RUK.ParseLockReq(text, skillName)
  if type(text) ~= "string" then return nil end
  local n = text:match("Lockpicking %((%d+)%)")
  if not n and skillName and text:find(skillName, 1, true) then n = text:match("%((%d+)%)") end
  return tonumber(n)
end
function RUK.BoxReq(id, lockReq, boxes) return lockReq[id] or boxes[id] end
```

**File**: `RogueUtilityKit/Coats.lua`
**Action**: modify `IsLocked` so it also captures the requirement, and make `UpdateLock` use the tooltip values.
```lua
local SKILL_NAME = _G.LOCKPICKING or "Lockpicking"
local function IsLocked(bag, slot, id)
  local tip = C_TooltipInfo and C_TooltipInfo.GetBagItem and C_TooltipInfo.GetBagItem(bag, slot)
  if not (tip and tip.lines) then return true end
  local locked = false
  for _, l in ipairs(tip.lines) do
    local t = l.leftText
    if t and not RUK.Secret(t) then
      if t == LOCKED_TEXT then locked = true end
      local n = RUK.ParseLockReq(t, SKILL_NAME)
      if n and id then RUK.db.lockReq[id] = n end
    end
  end
  return locked
end
```
In `BagBoxes`, change the call to `IsLocked(bag, slot, id)`.

`PickBox` takes a `boxes` map, so build a merged map once per call in UpdateLock:
```lua
local boxes = {}
for id, req in pairs(RUK.DATA.lockboxes) do boxes[id] = RUK.BoxReq(id, RUK.db.lockReq, RUK.DATA.lockboxes) end
local pick, nextReq = RUK.PickBox(RUK.BagBoxes(), boxes, RUK.skill and RUK.skill.level or 0)
```
`IsLocked` used to return true on the first Locked line. It now scans every line to catch the requirement. Behaviour is unchanged.

#### 2. Row builders
**File**: `RogueUtilityKit/Logic.lua`
**Action**: append.
```lua
-- Route tab: one row per bracket; current = the bracket the skill is in
function RUK.RouteRows(route, skill, busy, now)
  local rows, cur = {}, nil
  for i, b in ipairs(route) do if skill and b.req <= skill then cur = i end end
  for i, b in ipairs(route) do
    local spots = {}
    for _, s in ipairs(b.spots) do spots[#spots + 1] = { spot = s, busy = RUK.BusyActive(busy, s.key, now) } end
    rows[#rows + 1] = { req = b.req, spots = spots, current = i == cur }
  end
  return rows
end

-- Boxes tab: sorted by req then id; src "tooltip" when read from a bag tooltip
function RUK.BoxRows(boxes, lockReq, counts)
  local rows = {}
  for id, req in pairs(boxes) do
    rows[#rows + 1] = { id = id, req = lockReq[id] or req, src = lockReq[id] and "tooltip" or "Classic", count = counts[id] or 0 }
  end
  table.sort(rows, function(a, b) if a.req ~= b.req then return a.req < b.req end return a.id < b.id end)
  return rows
end

-- Chests tab: one row per object per map, with pin and confirmed tallies (learned pins counted on their object)
function RUK.ChestRows(pins, confirmed)
  local rows, idx = {}, {}
  for _, p in ipairs(pins) do
    local k = p.obj .. ":" .. p.map
    local r = idx[k]
    if not r then r = { obj = p.obj, name = p.name, req = p.req, map = p.map, pins = 0, confirmed = 0 }; idx[k] = r; rows[#rows + 1] = r end
    r.pins = r.pins + 1
    if confirmed[p.key] then r.confirmed = r.confirmed + 1 end
  end
  table.sort(rows, function(a, b) if a.req ~= b.req then return a.req < b.req end return a.map < b.map end)
  return rows
end
```

#### 3. Lock window
**File**: `RogueUtilityKit/Lock.lua`
**Action**: create. The toc gains `Lock.lua` after `Map.lua`.

```lua
local ADDON, RUK = ...
-- Lock window: Route / Boxes / Chests tabs. Skin + MakeMovable like Settings.lua; PanelTemplates tabs like
-- BusinessCard/Panel.lua:115-124; fixed row pools like WarlockUtilityKit/Board.lua (tables are small, no scroll).
local win
local W, ROW, MAXROWS = 420, 22, 20
local TABS = { "Route", "Boxes", "Chests" }

local function Row(i)
  local r = CreateFrame("Button", nil, win); r:SetSize(W - 24, ROW); r:SetPoint("TOPLEFT", 12, -34 - (i - 1) * ROW)
  r:RegisterForClicks("LeftButtonUp")
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(18, 18); r.icon:SetPoint("LEFT")
  r.a = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.a:SetPoint("LEFT", 24, 0); r.a:SetWidth(48); r.a:SetJustifyH("LEFT")
  r.b = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.b:SetPoint("LEFT", 76, 0); r.b:SetWidth(W - 190); r.b:SetJustifyH("LEFT")
  r.c = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.c:SetPoint("RIGHT", -4, 0); r.c:SetJustifyH("RIGHT")
  r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
  return r
end

local function Bind(r, icon, a, b, c, onClick, tip)
  r.icon:SetTexture(icon); r.a:SetText(a); r.b:SetText(b); r.c:SetText(c or "")
  r:SetScript("OnClick", onClick)
  if tip then RUK.AttachTooltip(r, tip) else r:SetScript("OnEnter", nil); r:SetScript("OnLeave", nil) end
  r:Show()
end

local function SpotText(spots)
  local t = {}
  for i, s in ipairs(spots) do t[i] = (s.busy and "|cffff6040" or (i == 1 and "|cffffffff" or "|cffaaaaaa")) .. s.spot.name .. "|r" end
  return table.concat(t, ", ")
end

local function MapName(map) local i = map and C_Map.GetMapInfo(map); return i and i.name or "?" end

local RENDER = {
  function(rows) -- Route
    for i, r in ipairs(RUK.RouteRows(RUK.DATA.route, RUK.skill and RUK.skill.level, RUK.busy, GetTime())) do
      local first = r.spots[1].spot
      Bind(win.rows[i], "Interface\\Icons\\INV_Misc_Lockbox_1", tostring(r.req), SpotText(r.spots), r.current and "you" or "",
        function()
          if IsAltKeyDown() then RUK.ToggleBusy(first.key) else RUK.Waypoint(first.map, first.x, first.y) end
        end,
        function() GameTooltip:AddLine("Click: waypoint to " .. first.name); GameTooltip:AddLine("Alt-click: mark busy", 0.7, 0.7, 0.7) end)
      win.rows[i].icon:SetDesaturated(not r.current)
    end
    return #RUK.DATA.route
  end,
  function() -- Boxes
    local rows = RUK.BoxRows(RUK.DATA.lockboxes, RUK.db.lockReq, RUK.counts or {})
    for i, r in ipairs(rows) do
      if i > MAXROWS then break end
      local name = C_Item.GetItemNameByID(r.id) or ("item " .. r.id)
      Bind(win.rows[i], C_Item.GetItemIconByID(r.id), tostring(r.req), name,
        (r.count > 0 and (r.count .. " in bags · ") or "") .. (r.src == "tooltip" and "|cff40ff40tooltip ✓|r" or "Classic"),
        nil, function() GameTooltip:SetItemByID(r.id) end)
    end
    return math.min(#rows, MAXROWS)
  end,
  function() -- Chests
    local rows = RUK.ChestRows(RUK.pins or {}, RUK.db.chests)
    for i, r in ipairs(rows) do
      if i > MAXROWS then break end
      Bind(win.rows[i], "Interface\\Icons\\INV_Box_02", tostring(r.req), r.name .. " · " .. MapName(r.map),
        r.confirmed .. "/" .. r.pins .. " confirmed", nil, nil)
    end
    return math.min(#rows, MAXROWS)
  end,
}

local function Build()
  win = CreateFrame("Frame", "RUKLock", UIParent, "BackdropTemplate")
  win:SetSize(W, 34 + MAXROWS * ROW + 12); win:SetFrameStrata("DIALOG")
  RUK.Skin(win, "Lockpicking", { close = true })
  RUK.MakeMovable(win, "lock", -260, 0, true)
  tinsert(UISpecialFrames, "RUKLock")
  win.rows = {}
  for i = 1, MAXROWS do win.rows[i] = Row(i) end
  for i, label in ipairs(TABS) do
    local t = CreateFrame("Button", "RUKLockTab" .. i, win, "PanelTabButtonTemplate")
    t:SetText(label); t:SetID(i)
    if i == 1 then t:SetPoint("TOPLEFT", win, "BOTTOMLEFT", 8, 2) else t:SetPoint("LEFT", _G["RUKLockTab" .. (i - 1)], "RIGHT", -14, 0) end
    t:SetScript("OnClick", function() RUK.db.lockTab = i; win:Sync() end)
    PanelTemplates_TabResize(t, 0)
  end
  PanelTemplates_SetNumTabs(win, #TABS)
  function win:Sync()
    PanelTemplates_SetTab(win, RUK.db.lockTab)
    local n = RENDER[RUK.db.lockTab] and RENDER[RUK.db.lockTab]() or 0
    for i = n + 1, MAXROWS do win.rows[i]:Hide() end
  end
  win:HookScript("OnShow", win.Sync)
  win:Hide()
end

function RUK.ToggleLock()
  if not win then Build() end
  win:SetShown(not win:IsShown())
end
-- live while open: busy, skill, confirmations and bag counts
table.insert(RUK.refreshers, function() if win and win:IsShown() then win:Sync() end end)
```

Notes:
- `RUK.db.lockTab` defaults to `1` (phase 3 defaults). It stores the tab index.
- Only the Route tab has more than 8 rows today, and the Boxes tab has 19. MAXROWS = 20 covers both. Chests rows are capped at 20 with a ponytail comment: `-- ponytail: 20-row cap, add a scroll box if the seed outgrows it`.

#### 4. Open from line2 and slash
**File**: `RogueUtilityKit/Core.lua`
**Action**: add `elseif cmd == "picks" then RUK.ToggleLock()` and add `picks` to the usage string. The line2 button from phase 2 already calls `RUK.ToggleLock` when it exists.

#### 5. Tests
**File**: `RogueUtilityKit/tests/run.lua`
**Action**: add a `-- P2 Phase 5` block. Replace the first string with the probe's exact line.
```lua
eq(RUK.ParseLockReq("Requires Lockpicking (175)", "Lockpicking"), 175, "parse req")
eq(RUK.ParseLockReq("Schlossknacken benötigt (175)", "Schlossknacken"), 175, "parse req locale fallback")
eq(RUK.ParseLockReq("Locked", "Lockpicking"), nil, "parse no req")
eq(RUK.ParseLockReq(nil, "Lockpicking"), nil, "parse nil")
eq(RUK.BoxReq(5759, { [5759] = 200 }, RUK.DATA.lockboxes), 200, "tooltip wins")
eq(RUK.BoxReq(5759, {}, RUK.DATA.lockboxes), 225, "classic fallback")
local br = RUK.BoxRows({ [1] = 50, [2] = 10, [3] = 50 }, { [3] = 40 }, { [2] = 4 })
eq(br[1].id, 2, "boxes sorted"); eq(br[1].count, 4, "box count"); eq(br[2].id, 3, "tooltip req re-sorts"); eq(br[2].src, "tooltip", "src")
local rr = RUK.RouteRows(RUK.DATA.route, 160, { angorup = 999 }, 0)
eq(rr[4].current, true, "current bracket"); eq(rr[4].spots[1].busy, true, "busy shown"); eq(rr[1].current, false, "not current")
local cr = RUK.ChestRows({ { key = "x1", obj = 5, name = "A", req = 70, map = 9 }, { key = "x2", obj = 5, name = "A", req = 70, map = 9 },
  { key = "y1", obj = 6, name = "B", req = 1, map = 9 } }, { x2 = {} })
eq(cr[1].obj, 6, "chests sorted by req"); eq(cr[2].pins, 2, "pin tally"); eq(cr[2].confirmed, 1, "confirmed tally")
```

### Verification
#### Automated
- [x] Tests print `all tests passed`.
- [x] Lint shows no errors.
- [x] Deploy exits 0–7.

#### Manual
- [x] `/ruk picks` and a plain click on line2 both open the window. Escape closes it, and its position survives `/reload`.
- [x] Route tab: the current bracket is highlighted. Clicking a row sets a waypoint; Alt-click marks it busy, it turns red, and line2 updates.
- [x] Boxes tab: with a lockbox in bags, its row shows "N in bags · tooltip ✓" and the tooltip's skill value.
- [x] Chests tab: one row per chest type and zone, and the confirmed count matches the gold pins.

---

## Phase 6: Settings, docs, release `ruk-v0.2.0`

### Changes

#### 1. Settings section
**File**: `RogueUtilityKit/Settings.lua`
**Action**: modify `Build`:
- Raise the window height from 490 to 570.
- After the Ring section, add `RUK.Header(win, "Lockpicking", 16, y, 308)` with:
  - `Check(win, "Map pins", ...)` → `Run("pins map")`, reading `RUK.db.pins.map`;
  - `Check(win, "Minimap pins", 172, ...)` → `Run("pins minimap")`;
  - `Dropdown(..., {65, 80, 100}, ...)` labelled "Grey at +", reading `RUK.db.greyOffset`, set via `Run("set grey " .. v)`;
  - `RUK.Button(win, "Lock window", 110, function() Run("picks") end)` placed at `BOTTOMRIGHT -16, 14`.

#### 2. Version, docs and changelog
- `RogueUtilityKit/RogueUtilityKit.toc`: `## Version: 0.2.0`. Notes stay as they are.
- `RogueUtilityKit/README.md`, features section:
  - route line and busy flag (Alt-click line2, `/ruk busy`);
  - chest pins, reported or confirmed, with waypoint clicks;
  - the Lock window (`/ruk picks`, click line2);
  - tooltip-checked lockbox values;
  - the new slash verbs `picks`, `busy`, `pins`, `set grey`;
  - a caveat: picking a bag box next to a footlocker may confirm that pin.

  Add a **Credits** section:
  - HereBeDragons (licence in `Libs/HereBeDragons/LICENSE.txt`);
  - Lockbox Sparkles by jghost7, MIT (object IDs and skill);
  - chest coordinates originally from QuestieDB, used to cross-check;
  - GogoLoot, MIT (lockbox table, already used).

  Add Open Sesame and Kaydee's Pockets to the companion list if they aren't there already.
- `RogueUtilityKit/CHANGELOG.md`: add a `## [0.2.0] — 2026-MM-DD` entry listing the features above.
- `docs/index.html`: no change. Its ADDONS entry has only `dir`/`prefix` (`docs/index.html:94`).

#### 3. Tag
After the user approves the in-game check: `git tag ruk-v0.2.0`. Push only if the user asks.
**Implementation note:** the RUK README says CI creates the `ruk-v` release from the toc version when the change reaches `main`. No manual tag is needed; merging the PR releases 0.2.0.

### Verification
#### Automated
- [x] Tests print `all tests passed`.
- [x] Lint shows no errors.
- [x] Deploy exits 0–7.
- [x] `grep -n "0.2.0" RogueUtilityKit/RogueUtilityKit.toc RogueUtilityKit/CHANGELOG.md` finds both.

#### Manual
- [ ] Settings → Lockpicking: both pin checkboxes toggle immediately. The grey-offset change retints pins. The Lock window button opens the window.
- [ ] With TackleBox disabled, RUK loads with no errors (its own `Libs/`).
- [ ] The user approves, and the `ruk-v0.2.0` tag is created.
