# Implementation Plan

## Overview
TackleBox gains an AceConfig settings window (`/tb config`, minimap right-click) with AceDB named profiles, two WoW Forever lures (Camper's Lure, Wide-Brimmed Fishing Hat), a lure-button mode ("missing" / "always"), and a recast window so quick recasts don't count as "got away". Existing settings migrate into a "Default" profile.

Conventions: all paths are relative to repo root `D:\Source\wow-addons`. Write Lua with Write/Edit, not bash heredocs, because backslashes collapse. Tests: `lua TackleBox/tests/run.lua`, which CI runs as `lua5.1`. Lint, if luacheck is installed: `bash "C:/Users/madac/.claude/plugins/cache/wow-forever-addon-marketplace/wow-forever-addon/1.0.0/skills/wow-forever-addon/scripts/lint.sh" TackleBox`. Deploy after each phase:
```bash
robocopy "D:\Source\wow-addons\TackleBox" "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\TackleBox" /MIR /XD tests
```

---

## Phase 1: Recast window for got-away

> **Reverted 2026-11-30 (d7ba3aa), dropped for now.** In game, the build with this phase made the one-key reel recast instead of looting; restoring the 1.4.0 code fixed it. The user deprioritised the got-away change. Later phases skip `recastWindow`: no DEFAULTS key, no "Got away" options group, no `/tb recast`, no changelog/README lines for it.

### Changes

#### 1. `TackleBox/Logic.lua` (modify `TB.IsMiss`, line 146-149)
```lua
-- loot lands ~10ms after CHANNEL_STOP (probe run 4); allow 0.5s either way.
-- recast: a new fishing cast within `window` s of the stop is a deliberate recast (e.g. into a pool), not a miss
function TB.IsMiss(stopT, lastLootT, nextCastT, window)
  if lastLootT and lastLootT >= stopT - 0.5 then return false end
  if nextCastT and window and window > 0 and nextCastT >= stopT - 0.5 and nextCastT <= stopT + window then return false end
  return true
end
```
The `stopT - 0.5` lower bound tolerates START arriving just before STOP on a recast. Existing 2-arg calls keep their behavior.

#### 2. `TackleBox/Core.lua`
- In `DEFAULTS` (line 19-20), add `recastWindow = 2`.
- In the fishing `CHANNEL_START` handler (line 259-265), after the `IsFishing` guard, add `TB.lastCastT = GetTime()`.
- Replace the fishing `CHANNEL_STOP` timer (line 270-276):
```lua
  local stopT, window = GetTime(), TB.db.recastWindow or 0
  C_Timer.After(math.max(1, window), function()
    if TB.IsMiss(stopT, TB.lastLootT, TB.lastCastT, window) then
      TB.session.misses = TB.session.misses + 1
      TB.Refresh()
    end
  end)
```
- Update the comment at line 134: "...counts as a miss unless a new fishing cast starts within recastWindow s".
- Slash handler: add a branch before the final `else`, and add `||recast <s>` to the usage line:
```lua
  elseif cmd == "recast" then
    local n = tonumber((msg or ""):match("^%s*%S+%s+(%S+)"))
    if not n then TB.Print("usage: /tb recast <seconds 0-5>; now " .. TB.db.recastWindow .. "s")
    else TB.db.recastWindow = math.max(0, math.min(5, n)); TB.Print("recast window " .. TB.db.recastWindow .. "s") end
```

#### 3. `TackleBox/tests/run.lua` (append after line 60)
```lua
eq(TB.IsMiss(10, nil, 11.5, 2), false, "recast inside window"); eq(TB.IsMiss(10, nil, 12.5, 2), true, "recast after window")
eq(TB.IsMiss(10, nil, 11, 0), true, "window 0 = old behaviour"); eq(TB.IsMiss(10, nil, 9.8, 2), false, "start just before stop")
eq(TB.IsMiss(10, nil, 3, 2), true, "own cast start is not a recast"); eq(TB.IsMiss(10, 10.01, nil, 2), false, "loot still wins")
```

### Verification
#### Automated
- [x] `lua TackleBox/tests/run.lua` prints `all tests passed`
- [x] The lint script reports no new warnings in Logic.lua or Core.lua

#### Manual (after deploy)
- [ ] Cast, then recast within 2s (to move the bobber into a pool). "got away" does not change.
- [ ] Let a cast run out with no click. "got away" goes up by 1 about 2s after the bar ends.
- [ ] `/tb recast 0`, then a quick recast, counts a miss. `/tb recast 9` prints `recast window 5s`.

---

## Phase 2: Forever lures + lure-button mode

### Changes

#### 1. `TackleBox/Data.lua` (lures, line 29-38)
Add the optional `slot` field and two new rows, keeping bonus order:
```lua
  -- sorted by bonus; IDs from wago DB2 build 70450, bonuses from Forever guides (Classic values)
  -- Forever additions web-sourced (Wowhead Forever), verify in game; slot = equipped inventory slot used instead of a bag item
  lures = {
    -- req = ItemSparse RequiredSkillRank on Fishing (356)
    { id = 259846, name = "Wide-Brimmed Fishing Hat", bonus = 25, req = 0, slot = 1 }, -- before Shiny Bauble: free, wins the tie
    { id = 6529, name = "Shiny Bauble", bonus = 25, req = 0 },
    { id = 6530, name = "Nightcrawlers", bonus = 50, req = 50 },
    { id = 6811, name = "Aquadynamic Fish Lens", bonus = 50, req = 50 },
    { id = 291005, name = "Camper's Lure", bonus = 60, req = 50 }, -- conjured, from the Fishing Hut; 5 min
    { id = 6532, name = "Bright Baubles", bonus = 75, req = 100 },
    { id = 7307, name = "Flesh Eating Worm", bonus = 75, req = 100 },
    { id = 6533, name = "Aquadynamic Fish Attractor", bonus = 100, req = 100 },
  },
```

#### 2. `TackleBox/Logic.lua` (add after `TB.PickLure`, line 211)
```lua
-- bag lure: use the item; slot lure (the hat): use the equipped slot. Then /use 16 puts it on the pole.
function TB.LureMacro(l) return (l.slot and ("/use " .. l.slot) or ("/use item:" .. l.id)) .. "\n/use 16" end
```
The `PickLure` signature and logic are unchanged.

#### 3. `TackleBox/Actions.lua`
Replace lines 193-197 in the refresher:
```lua
    local counts, byId = {}, {}
    for _, l in ipairs(TB.DATA.lures) do
      byId[l.id] = l
      counts[l.id] = l.slot and (GetInventoryItemID("player", l.slot) == l.id and 1 or 0) or C_Item.GetItemCount(l.id)
    end
    -- 1st return of GetWeaponEnchantInfo: the main hand already has a temp enchant (a lure); "always" ignores it
    local lured = TB.db.lureMode ~= "always" and (GetWeaponEnchantInfo())
    local lure, ok, req = TB.PickLure(TB.DATA.lures, counts, lured, TB.skill and TB.skill.level)
    if lure then
      A.lure = { item = lure, slot = byId[lure].slot, macro = TB.LureMacro(byId[lure]), usable = ok,
        need = not ok and ("Requires Fishing " .. req) or nil }
    end
```
In `Apply()`:
- Line 105-107 becomes `b:SetAttribute("type", "macro"); b:SetAttribute("macrotext", a.macro)` and keeps the comment.
- Line 126 becomes `b.count:SetText(a.item and key ~= "pole" and not a.slot and C_Item.GetItemCount(a.item) or "")`. Equipped items aren't in `GetItemCount`.

#### 4. `TackleBox/Core.lua`
- In `DEFAULTS`, add `lureMode = "missing"`.
- Slash: add a branch, and add `||luremode` to the usage line:
```lua
  elseif cmd == "luremode" then
    TB.db.lureMode = TB.db.lureMode == "always" and "missing" or "always"; TB.Refresh()
    TB.Print("lure button: " .. (TB.db.lureMode == "always" and "always shown" or "only when no lure is on"))
```

#### 5. `TackleBox/tests/run.lua` (append after line 97)
```lua
eq(TB.PickLure(TB.DATA.lures, { [259846] = 1, [6529] = 3 }, false, 0), 259846, "hat wins the +25 tie")
eq(TB.PickLure(TB.DATA.lures, { [6530] = 1, [291005] = 1 }, false, 50), 291005, "Camper's beats Nightcrawlers")
eq(TB.PickLure(TB.DATA.lures, { [291005] = 1 }, false, 10), 291005, "Camper's locked below 50")
eq(TB.LureMacro({ id = 6529 }), "/use item:6529\n/use 16", "bag lure macro")
eq(TB.LureMacro({ id = 259846, slot = 1 }), "/use 1\n/use 16", "hat macro")
for i, l in ipairs(TB.DATA.lures) do
  assert(l.id and l.name and l.bonus and l.req, "lure data " .. i)
  assert(i == 1 or TB.DATA.lures[i - 1].bonus <= l.bonus, "lures sorted by bonus at " .. i)
end
```
The "always" mode is decided in Actions, which passes `false` as `lureActive`. That path is already covered by `"best usable lure"`.

#### 6. `thoughts/qrspi/GH-22-forever-fishing-addon/probe-results.md`
Add a section after the item ID table (line ~75):
```markdown
## Forever lures, web-sourced (2026-11-30, verify in game)

| ID | Name | Effect | Source |
|---|---|---|---|
| 291005 | Camper's Lure | +60 Fishing, 5 min, conjured, looted from Fishing Hut; guides say Fishing 50 | wowhead.com/forever/item=291005 |
| 259846 | Wide-Brimmed Fishing Hat | cloth head; use attaches a +25 lure for 10 min (spell 1265220 Fishing Hat Lure) | wowhead.com/forever/spell=1265220, outof.games item 259846 |

Not added: "Secret" Bait (+25, 10 min per guides). No item ID was found. Confirm the others with `/dump C_Item.GetItemInfo(291005)`.
```

### Verification
#### Automated
- [x] `lua TackleBox/tests/run.lua` prints `all tests passed`
- [x] The `real data: 13 starter zones` test (run.lua:39) still passes with 8 lures

#### Manual (after deploy)
- [ ] With Camper's Lure and Nightcrawlers in bags at skill 50 or more, the lure button shows Camper's Lure, and a click applies it.
- [ ] With the hat equipped and no bag lures, the button shows the hat icon with no count, and a click applies its lure. If the hat path fails, note it in Open Risks and remove the hat row.
- [ ] `/tb luremode` set to always: while lured, the button stays visible and a click reapplies. Toggle back and the button hides while lured.
- [ ] `/dump C_Item.GetItemInfo(291005)`: record the required skill. If it isn't 50, fix `req`.

---

## Phase 3: AceDB backing + migration

### Changes

#### 1. Vendor AceDB-3.0
Copy `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\AceDemo\Libs\AceDB-3.0\` to `TackleBox/Libs/AceDB-3.0/`. That copy is AceDB MINOR 40, newest of the installed copies.
```bash
cp -r "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/AceDemo/Libs/AceDB-3.0" /d/Source/wow-addons/TackleBox/Libs/
```

#### 2. `TackleBox/TackleBox.toc`
Add `Libs\AceDB-3.0\AceDB-3.0.xml` after the CallbackHandler line (line 10).

#### 3. `TackleBox/Logic.lua` (add after `MergeDefaults`, line 10)
```lua
-- v2 flat TackleBoxDB -> AceDB shape: settings into profiles.Default, shared data into global. AceDB-shaped or nil passes through.
local GLOBAL_KEYS = { pools = true, lastProbe = true, cvarBackup = true }
function TB.MigrateDB(sv)
  if type(sv) ~= "table" or sv.profiles or sv.version == nil then return sv end
  local profile, global = {}, {}
  for k, v in pairs(sv) do
    if GLOBAL_KEYS[k] then global[k] = v elseif k ~= "version" then profile[k] = v end
  end
  return { profiles = { Default = profile }, global = global }
end
```

#### 4. `TackleBox/Core.lua`
Replace line 17-29:
```lua
-- AceDB: profile = per-profile settings, global = data shared by all profiles. Flat v2 tables migrate via TB.MigrateDB.
-- global.pools[uiMapID] = { {x, y, t = poolKey, n, last} }, x/y are 0-1 zone coordinates
local DEFAULTS = {
  profile = { locked = false, shown = true, frames = {}, minimapAngle = 200, tab = "where", flash = true, expanded = false,
    pins = { map = true, minimap = true }, detect = true, lureAlert = true, lureMode = "missing", recastWindow = 2 },
  global = { pools = {} },
}
local CHAR_DEFAULTS = { catches = {} }

TB.On("ADDON_LOADED", function(name)
  if name ~= ADDON then return end
  -- nil-safe: the Forever beta loader bug can leave these nil every session
  TackleBoxDB = TB.MigrateDB(TackleBoxDB)
  TB.adb = LibStub("AceDB-3.0"):New("TackleBoxDB", DEFAULTS, true)
  TB.db, TB.global = TB.adb.profile, TB.adb.global
  TackleBoxCharDB = TB.MergeDefaults(TackleBoxCharDB, CHAR_DEFAULTS)
  TB.char = TackleBoxCharDB
  for _, ev in ipairs({ "OnProfileChanged", "OnProfileCopied", "OnProfileReset" }) do TB.adb.RegisterCallback(TB, ev, TB.ApplyProfile) end
end)

-- re-point TB.db and re-apply everything a profile controls (dock, minimap button, cast key, pins, panel)
function TB.ApplyProfile()
  TB.db = TB.adb.profile
  if not TB.active then return end
  TB.PlaceDock(); TB.PlaceMinimap()
  TB.BindCast() -- no-op in combat; the PLAYER_REGEN_ENABLED handler below re-binds
  TB.Pins.Refresh(); TB.Refresh()
end
```
- After line 63, add `TB.On("PLAYER_REGEN_ENABLED", function() if not TB.reeling then TB.BindCast() end end)`. This catches a profile switch in combat.
- Move `pools` call sites to `TB.global`: lines 243-244 (`TB.global.pools[c.map]`, twice) and line 351 (`pairs(TB.global.pools)`).
- Move `lastProbe` call sites to `TB.global`: lines 304, 306, 409 and 411 (`TB.global.lastProbe`). Update the comment at line 302 to `TackleBoxDB.global.lastProbe`.
- Slash `reset` (line 464): `wipe(TB.db.frames); TB.PlaceDock(); TB.Print("positions reset")`.

#### 5. `TackleBox/Actions.lua`
Lines 57-72: replace `TB.db.cvarBackup` with `TB.global.cvarBackup` (6 occurrences).

#### 6. `TackleBox/Map.lua`
Line 39: `pairs(TB.global.pools)`.

#### 7. `TackleBox/Panel.lua`
- Line 383: `TB.global.pools[map]`.
- Split dock placement out of `TB.Dock` (line 24-32):
```lua
function TB.PlaceDock()
  local d, pos = TB.Dock(), TB.db.frames.dock
  d:ClearAllPoints()
  if pos then d:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else d:SetPoint("TOPLEFT", UIParent, "CENTER", 140, 150) end
end
function TB.Dock()
  if TB.dock then return TB.dock end
  TB.dock = CreateFrame("Frame", "TBDock", UIParent)
  TB.dock:SetSize(1, 1); TB.dock:SetMovable(true)
  TB.PlaceDock()
  return TB.dock
end
```
- Minimap init (line 424-428): expose the local `Place` as `TB.PlaceMinimap = Place` right after its definition.

#### 8. `TackleBox/tests/run.lua` (append after line 11)
```lua
eq(TB.MigrateDB(nil), nil, "migrate nil")
local adb = { profiles = { Default = { flash = false } }, global = {} }; eq(TB.MigrateDB(adb), adb, "migrate AceDB passthrough")
local m = TB.MigrateDB({ version = 2, flash = false, shown = true, pools = { [1] = {} }, lastProbe = { "x" }, castKey = "F", frames = { dock = { "TOP" } } })
eq(m.profiles.Default.flash, false, "migrate keeps false"); eq(m.profiles.Default.castKey, "F", "migrate castKey to profile")
eq(m.profiles.Default.frames.dock[1], "TOP", "migrate dock"); eq(m.profiles.Default.version, nil, "migrate drops version")
eq(type(m.global.pools[1]), "table", "migrate pools to global"); eq(m.global.lastProbe[1], "x", "migrate probe to global")
eq(m.profiles.Default.pools, nil, "pools not in profile"); eq(m.version, nil, "no top-level version")
```

### Verification
#### Automated
- [ ] `lua TackleBox/tests/run.lua` prints `all tests passed`
- [ ] `grep -n "TB.db.pools\|TB.db.lastProbe\|TB.db.cvarBackup" TackleBox/*.lua` returns nothing

#### Manual (after deploy)
- [ ] First back up `WTF\Account\<account>\SavedVariables\TackleBox.lua`.
- [ ] Log in. Panel position, shown/expanded state, flash/detect/lure-alert toggles, cast key and learned pool pins all match before.
- [ ] `/reload`. Still the same. After logout, the SV file has `profileKeys`, `profiles = { Default = ... }` and `global = { pools = ... }`.
- [ ] Shift-drag the panel and `/reload`. The position is kept. `/tb reset` moves the panel back at once.
- [ ] No Lua errors (BugSack).

---

## Phase 4: Settings window with profiles

### Changes

#### 1. Vendor the remaining Ace3 libs
Copy from `AceDemo\Libs\`: `AceGUI-3.0/` (MINOR 41), `AceConfig-3.0/` (with its Registry, Cmd and Dialog subfolders; ConfigDialog MINOR 93), `AceDBOptions-3.0/` (MINOR 17).
```bash
for l in AceGUI-3.0 AceConfig-3.0 AceDBOptions-3.0; do cp -r "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/AceDemo/Libs/$l" /d/Source/wow-addons/TackleBox/Libs/; done
```
AceConfigCmd loads AceConsole on demand only for chat-command registration, which TackleBox doesn't use.

#### 2. `TackleBox/TackleBox.toc`
After the AceDB line, add:
```
Libs\AceDBOptions-3.0\AceDBOptions-3.0.xml
Libs\AceGUI-3.0\AceGUI-3.0.xml
Libs\AceConfig-3.0\AceConfig-3.0.xml
```
Add `Options.lua` after `CastBar.lua`.

#### 3. `TackleBox/Options.lua` (create)
```lua
local _, TB = ...

-- AceConfig get/set write the active profile (TB.db) directly; the /tb toggles write the same keys
local function Toggle(order, key, name, desc)
  return { type = "toggle", order = order, name = name, desc = desc, width = "full",
    get = function() return TB.db[key] end, set = function(_, v) TB.db[key] = v; TB.Refresh() end }
end
local function Pin(order, key, name)
  return { type = "toggle", order = order, name = name, width = "full",
    get = function() return TB.db.pins[key] end, set = function(_, v) TB.db.pins[key] = v; TB.Pins.Refresh() end }
end

function TB.OptionsTable()
  return { type = "group", name = "TackleBox", childGroups = "tab", args = {
    general = { type = "group", order = 1, name = "General", args = {
      shown = Toggle(1, "shown", "Show panel"),
      expanded = Toggle(2, "expanded", "Expanded panel", "Tabs and list instead of the compact header"),
      locked = Toggle(3, "locked", "Lock position", "Stops shift-drag from moving the panel and bar"),
      reset = { type = "execute", order = 4, name = "Reset position", func = function() wipe(TB.db.frames); TB.PlaceDock() end },
    } },
    alerts = { type = "group", order = 2, name = "Alerts", args = {
      detect = Toggle(1, "detect", "Pool alerts", "Say when you hover or soft-target a fishing pool"),
      lureAlert = Toggle(2, "lureAlert", "Lure expired alert"),
      flash = Toggle(3, "flash", "Screen flash", "Flash the screen edge with pool and lure alerts"),
    } },
    map = { type = "group", order = 3, name = "Map", args = {
      map = Pin(1, "map", "Learned pools on the world map"),
      minimap = Pin(2, "minimap", "Learned pools on the minimap"),
    } },
    lure = { type = "group", order = 4, name = "Lure button", args = {
      lureMode = { type = "select", order = 1, name = "Show the lure button", width = "double",
        values = { missing = "Only when no lure is on the pole", always = "Always (click reapplies)" },
        get = function() return TB.db.lureMode end, set = function(_, v) TB.db.lureMode = v; TB.Refresh() end },
    } },
    gotaway = { type = "group", order = 5, name = "Got away", args = {
      recastWindow = { type = "range", order = 1, name = "Recast window (seconds)", min = 0, max = 5, step = 0.5, width = "double",
        desc = "A cast you end by casting again within this many seconds is not counted as got away. 0 counts every cast.",
        get = function() return TB.db.recastWindow end, set = function(_, v) TB.db.recastWindow = v end },
    } },
    keybind = { type = "group", order = 6, name = "Keybind", hidden = function() return not TB.HasBindAPI() end, args = {
      castKey = { type = "keybinding", order = 1, name = "One-key cast",
        desc = "Casts Fishing; while the line is out the same key reels in. Needs Enable Interact Key in the game's options.",
        disabled = function() return InCombatLockdown() end,
        get = function() return TB.db.castKey or "" end,
        set = function(_, v)
          if InCombatLockdown() then return TB.Print("can't change the cast key in combat") end
          TB.db.castKey = TB.NormalizeKey(v); TB.BindCast()
        end },
    } },
    profiles = TB.profileOptions,
  } }
end

function TB.OpenConfig() LibStub("AceConfigDialog-3.0"):Open("TackleBox") end

table.insert(TB.inits, function()
  TB.profileOptions = LibStub("AceDBOptions-3.0"):GetOptionsTable(TB.adb)
  TB.profileOptions.order = 7
  LibStub("AceConfig-3.0"):RegisterOptionsTable("TackleBox", TB.OptionsTable)
  pcall(LibStub("AceConfigDialog-3.0").AddToBlizOptions, LibStub("AceConfigDialog-3.0"), "TackleBox", "TackleBox") -- Forever Settings panel unverified
end)
```

#### 4. `TackleBox/Core.lua` (slash)
Add `elseif cmd == "config" then TB.OpenConfig()` and put `config||` first in the usage line.

#### 5. `TackleBox/Panel.lua` (minimap button)
- Line 443: `if button == "RightButton" then TB.OpenConfig() else ...`.
- Line 448: tooltip `"Click: panel   Right-click: settings   Drag: move"`.

### Verification
#### Automated
- [ ] `lua TackleBox/tests/run.lua` prints `all tests passed`. Options.lua isn't loaded by the tests.
- [ ] The lint script is clean for Options.lua.

#### Manual (after deploy)
- [ ] `/tb config` and minimap right-click both open the "TackleBox" dialog with tabs General, Alerts, Map, Lure button, Got away, Keybind and Profiles.
- [ ] Each toggle takes effect without `/reload`: hide/show panel, expand, lock (shift-drag blocked), pins on and off on the map and minimap, lure mode (button behaviour), recast slider (matches the `/tb recast` result).
- [ ] Reset position snaps the panel back at once.
- [ ] Keybind: set F, and casting and reeling work. The control is greyed in combat.
- [ ] Profiles: on character A, create "Alt" and move the panel. Switch to "Default", and the position and cast key revert live. Log in on character B: it's on "Default" and unaffected. Copy, delete and reset work.
- [ ] Esc > Options > AddOns: note whether TackleBox appears there. Absent is acceptable.
- [ ] No Lua errors (BugSack).

---

## Phase 5: Docs + release

### Changes

#### 1. `TackleBox/TackleBox.toc`
`## Version: 1.5.0`.

#### 2. `TackleBox/CHANGELOG.md`
Add at the top:
```markdown
## [1.5.0] — 2026-11-30

### Added
- **Settings window.** `/tb config` or right-click the minimap button: every option in one place (panel, alerts, map pins, lure button, got-away recast window, one-key cast).
- **Profiles.** Named profiles, chosen per character (Ace3). Create, copy, delete and reset from the Profiles tab. Your existing settings become the "Default" profile.
- **Forever lures.** Camper's Lure (+60) and the Wide-Brimmed Fishing Hat (+25 while worn) are picked by the lure button.
- **Lure button mode.** Show it only when no lure is on (default) or always; in "always" a click reapplies.

### Changed
- Recasting within 2 seconds (for example to land the bobber in a pool) no longer counts as "got away". Adjust with `/tb recast <0-5>` or in settings.
- Right-click on the minimap button opens settings (your skill is on the panel).
- Learned pools, probe output and the CVar backup are shared by all profiles (`TackleBoxDB.global`).
```

#### 3. `TackleBox/README.md`
- Add rows to the slash table near line 103: `/tb config` (opens settings), `/tb recast <seconds>`, `/tb luremode`.
- Line 103 and 109: change `TackleBoxDB.lastProbe` to `TackleBoxDB.global.lastProbe`.
- Add a "Settings and profiles" paragraph (settings window, per-character profiles, Default migration) and add the new lures to the lure description.
- Credits/licence line: bundles Ace3 (AceDB, AceDBOptions, AceGUI, AceConfig), © Ace3 Development Team, BSD-style licence, https://www.wowace.com/projects/ace3.

### Verification
#### Automated
- [ ] `lua TackleBox/tests/run.lua` prints `all tests passed`
- [ ] `grep -n "^## Version: 1.5.0" TackleBox/TackleBox.toc` matches

#### Manual
- [ ] Deploy with robocopy. Full in-game pass: the Phase 1-4 manual checks still hold, there are no BugSack errors, and the addon list shows TackleBox 1.5.0.
