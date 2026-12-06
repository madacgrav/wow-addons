# Implementation Plan

## Overview
WCK keeps two config sets per character. Each set holds its own rotation rules, cast slots and alt clicks. The active set is flipped from a spec row above the settings tabs, or follows `C_SpecializationInfo.GetActiveSpecGroup()` when "Follow game spec" is ticked; that option is off by default. Existing saves migrate into Spec 1 unchanged. Display, alert and position settings stay shared.

**Conventions (all phases)**
- **Tests:** run `lua WarlockCombatKit/tests/run.lua` from the repo root. It must print `all tests passed`.
- **Syntax:** run `luac -p WarlockCombatKit/*.lua`. It must print nothing.
- **Lint:** run `luacheck WarlockCombatKit --globals WCK` only if it ran cleanly before the change. Treat only new warnings as failures.
- **Deploy** after each phase, before asking for an in-game check. Exit codes 0-7 mean success.
  `robocopy "D:\Source\wow-addons\WarlockCombatKit" "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\WarlockCombatKit" /MIR /XD tests /NJH /NJS /NP /NDL`
- **Write Lua with the Write and Edit tools, not heredocs.** Backslashes in texture paths get collapsed in heredocs.
- **Keep these as they are:**
  - the `win.syncs` / `win:Sync()` OnShow model;
  - every existing "applies after combat" print;
  - the minimap block.
- No Ace3, no new libraries. WCK never calls `SetActiveSpecGroup`.

**Saved shape after this work**
```lua
WarlockCombatKitCharDB = {
  activeSpec = 1,            -- 1|2
  followSpec = false,
  specs = { [1] = { rules = {...}, slots = {...}, alts = {...} }, [2] = {...} }, -- [2] created on first use
}
```
`WCK.spec` always points at `WCK.char.specs[WCK.char.activeSpec]`.

---

## Phase 1: Spec sets under the hood (Spec 1 only)

### Changes

#### 1. Pure helpers
**File**: `WarlockCombatKit/Logic.lua`
**Action**: modify. Add these after `WCK.CastMacro` / `WCK.AltAttrs`, at the end of the file.

```lua
-- dual spec: rules/slots/alts live per set in char.specs[1|2]; old saves kept them on char itself
function WCK.MigrateSpecs(char)
  if type(char) ~= "table" then char = {} end
  if type(char.specs) ~= "table" then
    char.specs = { [1] = { rules = char.rules, slots = char.slots, alts = char.alts } }
  end
  char.rules, char.slots, char.alts = nil, nil, nil
  return char
end

-- fill a set's missing parts in place (nil set -> new); rules not via MergeDefaults so a saved list never mixes with defaults
function WCK.FillSpec(set, rulesDefault)
  if type(set) ~= "table" then set = {} end
  if type(set.rules) ~= "table" then set.rules = WCK.CopyRules(rulesDefault) end
  if type(set.slots) ~= "table" then set.slots = {} end
  if type(set.alts) ~= "table" then set.alts = {} end
  return set
end
```

#### 2. Saved variables and init
**File**: `WarlockCombatKit/Core.lua`
**Action**: modify.

- Line 25: `local CHAR_DEFAULTS = { activeSpec = 1, followSpec = false }`.
  - `slots` and `alts` leave the defaults. They now live in the sets.
- Line 31: migrate after the merge:
  ```lua
  WarlockCombatKitCharDB = WCK.MigrateSpecs(WCK.MergeDefaults(WarlockCombatKitCharDB, CHAR_DEFAULTS))
  ```
  The `WCK.db, WCK.char = ...` assignment at line 32 stays as it is.
- Lines 253-254, the first init: replace the lazy rules init with:
  ```lua
  -- active set: clamp the index, fill missing parts (rules from defaults, not via MergeDefaults)
  local c = WCK.char
  if c.activeSpec ~= 2 then c.activeSpec = 1 end
  c.specs[c.activeSpec] = WCK.FillSpec(c.specs[c.activeSpec], WCK.DATA.defaultRules)
  WCK.spec = c.specs[c.activeSpec]
  ```
  This must stay the first `WCK.inits` entry: Core loads before Actions, Panel, Rotation and Settings. That guarantees `WCK.spec` is set before any refresher or other init runs.
- Lines 185, 209, 233: change `WCK.char.rules` to `WCK.spec.rules`.
- `WCK.Probe` (line 323 onward): add this right after the `P("ctx", ...)` line:
  ```lua
  Try("specGroup", function()
    P("specGroup", S(C_SpecializationInfo.GetActiveSpecGroup()) .. " activeSpec " .. tostring(WCK.char.activeSpec)
      .. " follow " .. tostring(WCK.char.followSpec))
  end)
  ```
  `Try` reports `ERROR` if `C_SpecializationInfo` is nil. `S` (line 60) masks secret values.

#### 3. Consumers
**Action**: modify. Text-only renames from `WCK.char.<field>` to `WCK.spec.<field>`.
- `WarlockCombatKit/Actions.lua:19`: `WCK.spec.slots[i]`.
- `WarlockCombatKit/Rotation.lua:50`: `WCK.spec.alts[self.spell]`.
- `WarlockCombatKit/Rotation.lua:63`: `WCK.spec.rules`.
- `WarlockCombatKit/Rotation.lua:70`: `WCK.spec.alts[e.spell]`.
- `WarlockCombatKit/Settings.lua`:
  - Every `WCK.char.rules`, `WCK.char.slots` and `WCK.char.alts` changes to `WCK.spec.rules`, `WCK.spec.slots` and `WCK.spec.alts`. That covers lines 72, 73, 80, 81, 87, 91, 92, 93, 102, 105, 109, 140, 144, 145, 153, 168, 170, 178 and 198.
  - Also update the line 18 comment to `WCK.spec.rules`.
  - Line 105 (Restore defaults) becomes `WCK.spec.rules = WCK.CopyRules(WCK.DATA.defaultRules)`. Assigning the field on the set object keeps it in the saved table, because `WCK.spec` *is* `char.specs[i]`.

#### 4. Tests
**File**: `WarlockCombatKit/tests/run.lua`
**Action**: modify. Add a block before `print("all tests passed")`.

```lua
-- dual spec: migration and set filling
local old = { rules = { { spell = "Corruption", cond = "ready" } }, slots = { "Fear" }, alts = { Corruption = { right = "Fear" } }, activeSpec = 1 }
local m = WCK.MigrateSpecs(old)
eq(m.specs[1].rules[1].spell, "Corruption", "migrate: rules into set 1")
eq(m.specs[1].slots[1], "Fear", "migrate: slots into set 1")
eq(m.specs[1].alts.Corruption.right, "Fear", "migrate: alts into set 1")
eq(m.rules, nil, "migrate: top-level rules cleared"); eq(m.slots, nil, "migrate: slots cleared"); eq(m.alts, nil, "migrate: alts cleared")
eq(m.specs[2], nil, "migrate: no set 2 yet")
local again = WCK.MigrateSpecs(m)
eq(again.specs[1].rules[1].spell, "Corruption", "migrate: second run no-op")
local fresh = WCK.MigrateSpecs(nil)
eq(type(fresh.specs), "table", "migrate: nil char"); eq(fresh.specs[1].rules, nil, "migrate: nil char leaves rules for FillSpec")
local defs = { { spell = "Shadow Bolt", cond = "ready" } }
local f = WCK.FillSpec(nil, defs)
eq(f.rules[1].spell, "Shadow Bolt", "fill: rules from defaults"); eq(next(f.slots), nil, "fill: empty slots"); eq(next(f.alts), nil, "fill: empty alts")
f.rules[1].spell = "Fear"; eq(defs[1].spell, "Shadow Bolt", "fill: defaults not aliased")
local keep = WCK.FillSpec({ rules = {} }, defs)
eq(#keep.rules, 0, "fill: saved empty rule list kept")
```

### Verification
#### Automated
- [x] `lua WarlockCombatKit/tests/run.lua` prints `all tests passed`.
- [x] `luac -p WarlockCombatKit/*.lua` prints nothing.
- [x] Grep `WCK\.char\.(rules|slots|alts)` in `WarlockCombatKit/*.lua`: no matches.
- [x] Grep `WCK\.char\.` in `WarlockCombatKit/*.lua`: only `activeSpec`, `followSpec` and `specs` remain.
- [x] Lint shows no new warnings.
- [x] Deploy with robocopy.

#### Manual
- [x] After `/reload` on an existing warlock, the rotation rules, cast slots and alt clicks match the state before the change.
- [x] The rotation bar and the core suggestion behave as before.
- [x] The mouseover slot keys cast the same spells as before.
- [x] `/wck probe` prints a `specGroup: …` line. Record its value in `thoughts/qrspi/2026-12-05-wck-dual-spec/probe-notes.md`.
- [x] `/wck config` shows all tabs populated, and editing a rule, a slot or an alt still applies.

---

## Phase 2: Manual Spec 1 / Spec 2 toggle

### Changes

#### 1. Pure helpers
**File**: `WarlockCombatKit/Logic.lua`
**Action**: modify. Append:

```lua
-- deep copy of a set: no table shared between the two specs
function WCK.CopySpec(set)
  local slots, alts = {}, {}
  for i, s in pairs(set.slots or {}) do slots[i] = s end
  for spell, a in pairs(set.alts or {}) do alts[spell] = { right = a.right, shift = a.shift } end
  return { rules = WCK.CopyRules(set.rules or {}), slots = slots, alts = alts }
end

-- 2 only for exactly 2; anything else (nil, 1, out of range) is 1
function WCK.PickSpec(i) return i == 2 and 2 or 1 end

-- make specs[i] usable: first use copies the other set, else fill gaps; returns the set
function WCK.SeedSpec(specs, i, rulesDefault)
  local other = specs[3 - i]
  if specs[i] == nil and other ~= nil then specs[i] = WCK.CopySpec(WCK.FillSpec(other, rulesDefault)) end
  specs[i] = WCK.FillSpec(specs[i], rulesDefault)
  return specs[i]
end
```
`PickSpec` moves here from Phase 4 of the structure, because `SetSpec` needs it to clamp input.

#### 2. Switch function
**File**: `WarlockCombatKit/Core.lua`
**Action**: modify.

- Add this just above the init at line 252:
  ```lua
  -- the one way to change the active set; secure buttons follow on the next out-of-combat Refresh
  function WCK.SetSpec(i)
    local c = WCK.char
    i = WCK.PickSpec(i)
    WCK.spec = WCK.SeedSpec(c.specs, i, WCK.DATA.defaultRules)
    c.activeSpec = i
    WCK.Refresh()
    if WCK.SyncSettings then WCK.SyncSettings() end
    if InCombatLockdown() then WCK.Print("spec change applies after combat") end
  end
  ```
- The init body from Phase 1 becomes:
  ```lua
  local c = WCK.char
  c.activeSpec = WCK.PickSpec(c.activeSpec)
  WCK.spec = WCK.SeedSpec(c.specs, c.activeSpec, WCK.DATA.defaultRules)
  ```
  Don't call `SetSpec` here. Its Refresh and Sync are redundant at login, because PLAYER_LOGIN calls Refresh after the inits.

#### 3. Spec row in the settings window
**File**: `WarlockCombatKit/Settings.lua`
**Action**: modify `Build()` and add `WCK.SyncSettings`.

- Shift the tab strip and pages down 28px:
  - line 230: `b:SetPoint("TOPLEFT", 12 + (i - 1) * (tw + 4), -56)`
  - line 238: `p:SetPoint("TOPLEFT", 0, -84)`

  This fits: the Alt clicks page bottom is about 434px, plus 28 makes about 462, less than 520.
- In `Build()`, after `win.syncs = {}` and before the tab loop, add:
  ```lua
  -- spec row: which set the Rotation / Cast slots / Alt clicks tabs edit
  local specRow = { btn = {} }
  local label = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  label:SetPoint("TOPLEFT", 14, -33); label:SetText("SPEC")
  for i = 1, 2 do
    local b = WCK.Button(win, "Spec " .. i, 64, function() WCK.SetSpec(i) end)
    b:SetPoint("TOPLEFT", 46 + (i - 1) * 68, -28)
    b.line = b:CreateTexture(nil, "OVERLAY"); b.line:SetColorTexture(unpack(WCK.THEME.accent))
    b.line:SetPoint("BOTTOMLEFT", 1, 1); b.line:SetPoint("BOTTOMRIGHT", -1, 1); b.line:SetHeight(2)
    b:HookScript("OnLeave", function(self)
      if self.line:IsShown() then self:GetFontString():SetTextColor(unpack(WCK.THEME.accent)) end
    end)
    WCK.Tip(b, "Spec " .. i, "Edit and use the Spec " .. i .. " rules, cast slots and alt clicks.")
    specRow.btn[i] = b
  end
  function specRow:Sync()
    for i, b in ipairs(self.btn) do
      local on = WCK.char.activeSpec == i
      b.line:SetShown(on)
      b:GetFontString():SetTextColor(unpack(on and WCK.THEME.accent or WCK.THEME.text))
    end
  end
  table.insert(win.syncs, specRow)
  win.specRow = specRow
  ```
  The active button gets the same accent underline and text colour as the active tab (see the tab code at lines 231-236).
- After the `Build` function, add:
  ```lua
  function WCK.SyncSettings() if win then win:Sync() end end
  ```

### Verification
#### Automated
- [x] Add tests to `tests/run.lua`:
  ```lua
  -- dual spec: copy, pick, seed
  local src = { rules = { { spell = "Corruption", cond = "ready" } }, slots = { [2] = "Fear" }, alts = { Corruption = { right = "Fear" } } }
  local cp = WCK.CopySpec(src)
  eq(cp.rules[1].spell, "Corruption", "copy: rules"); eq(cp.slots[2], "Fear", "copy: sparse slot"); eq(cp.alts.Corruption.right, "Fear", "copy: alts")
  cp.rules[1].spell = "X"; cp.slots[2] = "Y"; cp.alts.Corruption.right = "Z"
  eq(src.rules[1].spell, "Corruption", "copy: rules deep"); eq(src.slots[2], "Fear", "copy: slots deep"); eq(src.alts.Corruption.right, "Fear", "copy: alts deep")
  eq(WCK.PickSpec(2), 2, "pick 2"); eq(WCK.PickSpec(1), 1, "pick 1"); eq(WCK.PickSpec(nil), 1, "pick nil"); eq(WCK.PickSpec(3), 1, "pick 3")
  local specs = { [1] = { rules = { { spell = "Corruption", cond = "ready" } }, slots = {}, alts = {} } }
  local s2 = WCK.SeedSpec(specs, 2, defs)
  eq(s2.rules[1].spell, "Corruption", "seed: set 2 copies set 1"); eq(specs[2], s2, "seed: stored")
  s2.rules[1].spell = "Fear"; eq(specs[1].rules[1].spell, "Corruption", "seed: no aliasing")
  eq(WCK.SeedSpec(specs, 2, defs).rules[1].spell, "Fear", "seed: existing set kept")
  local lone = {}; eq(WCK.SeedSpec(lone, 1, defs).rules[1].spell, "Shadow Bolt", "seed: empty specs fill defaults")
  ```
- [x] `lua WarlockCombatKit/tests/run.lua` prints `all tests passed`.
- [x] `luac -p WarlockCombatKit/*.lua` prints nothing.
- [x] Lint shows no new warnings.
- [x] Deploy with robocopy.

#### Manual
- [x] `/wck config` shows a `SPEC [Spec 1] [Spec 2]` row above the tabs. Spec 1 is underlined, and the tabs and pages are not clipped. Check that the Alt clicks page shows all its rows.
- [x] Click Spec 2. Its rules, slots and alts are identical to Spec 1.
- [x] Change a rule, a cast slot and an alt click in Spec 2. Click Spec 1: the originals are back, and the bar icons, the core suggestion and the slot macro casts swap too.
- [x] `/reload` with Spec 2 active: Spec 2 is still active, with its edits.
- [x] Start combat on a target dummy and flip specs. The chat says "spec change applies after combat", and the core suggestion changes at once. The bar buttons update after leaving combat.

---

## Phase 3: Copy from other spec

### Changes

#### 1. Copy function
**File**: `WarlockCombatKit/Core.lua`
**Action**: modify. Add below `WCK.SetSpec`:

```lua
-- overwrite the active set with a deep copy of the other one
function WCK.CopyFromOtherSpec()
  local c, a = WCK.char, WCK.char.activeSpec
  local other = WCK.SeedSpec(c.specs, 3 - a, WCK.DATA.defaultRules)
  c.specs[a] = WCK.CopySpec(other)
  WCK.SetSpec(a) -- re-points WCK.spec at the new table, refreshes, syncs
end
```

#### 2. Confirm dialog and button
**File**: `WarlockCombatKit/Settings.lua`
**Action**: modify.

- At file scope, near the top after `local ROW = 26`:
  ```lua
  StaticPopupDialogs.WCK_COPY_SPEC = {
    text = "Overwrite Spec %d with a copy of Spec %d?",
    button1 = YES, button2 = NO,
    OnAccept = function() WCK.CopyFromOtherSpec() end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
  }
  ```
- In the spec row block in `Build()`, after the loop over the two spec buttons:
  ```lua
  local copy = WCK.Button(win, "Copy other spec", 120, function()
    local a = WCK.char.activeSpec
    StaticPopup_Show("WCK_COPY_SPEC", a, 3 - a)
  end)
  copy:SetPoint("TOPRIGHT", -12, -28)
  WCK.Tip(copy, "Copy other spec", "Replace this spec's rules, cast slots and alt clicks with a copy of the other spec.")
  ```

### Verification
#### Automated
- [x] `lua WarlockCombatKit/tests/run.lua` prints `all tests passed`. `CopySpec` and `SeedSpec` are already covered.
- [x] `luac -p WarlockCombatKit/*.lua` prints nothing.
- [x] Lint shows no new warnings. Add `StaticPopupDialogs`, `StaticPopup_Show`, `YES` and `NO` to the command's `--globals` if luacheck flags them.
- [x] Deploy with robocopy.

#### Manual
- [x] Make Spec 1 and Spec 2 differ. On Spec 2, click "Copy other spec". The popup reads "Overwrite Spec 2 with a copy of Spec 1?" and appears in front of the settings window.
- [x] Cancel: nothing changes. Accept: Spec 2's tabs now match Spec 1.
- [x] Edit Spec 2 after copying, then flip to Spec 1: Spec 1 is unchanged.
- [x] `/reload`: both sets persist.

---

## Phase 4: Follow game spec

### Changes

#### 1. Game spec read and event
**File**: `WarlockCombatKit/Core.lua`
**Action**: modify.

- Add near `WCK.SetSpec`:
  ```lua
  -- game talent group, nil when the client lacks the API or hides the value
  function WCK.GameSpecGroup()
    local api = C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup
    if not api then return nil end
    local ok, g = pcall(api)
    if ok and not WCK.Secret(g) and type(g) == "number" then return g end
  end

  function WCK.SetFollowSpec(on)
    WCK.char.followSpec = on and true or false
    if on then WCK.SetSpec(WCK.GameSpecGroup()) else WCK.SyncSettings() end
  end

  WCK.On("ACTIVE_TALENT_GROUP_CHANGED", function(curr)
    if WCK.active and WCK.char.followSpec then WCK.SetSpec(curr) end
  end)
  ```
  `SetSpec` already passes its argument through `PickSpec`, so a nil or out-of-range group becomes 1.
- In the init, after the Phase 2 lines:
  ```lua
  if c.followSpec then
    c.activeSpec = WCK.PickSpec(WCK.GameSpecGroup())
    WCK.spec = WCK.SeedSpec(c.specs, c.activeSpec, WCK.DATA.defaultRules)
  end
  ```

#### 2. Follow checkbox
**File**: `WarlockCombatKit/Settings.lua`
**Action**: modify the spec row in `Build()`.

```lua
local follow = WCK.Check(win, "Follow game spec", -28,
  function() return WCK.char.followSpec end, WCK.SetFollowSpec,
  "Switch with your talent spec automatically. Greyed out if this client does not report one.")
follow:ClearAllPoints(); follow:SetPoint("TOPLEFT", 186, -26)
specRow.follow = follow
```

Replace `specRow:Sync()` with this version. It calls `SetEnabled` before the colour, so the colour wins if the button template resets it:

```lua
function specRow:Sync()
  local follow, api = WCK.char.followSpec, WCK.GameSpecGroup() ~= nil
  for i, b in ipairs(self.btn) do
    local on = WCK.char.activeSpec == i
    b:SetEnabled(not follow)
    b.line:SetShown(on)
    b:GetFontString():SetTextColor(unpack(on and WCK.THEME.accent or WCK.THEME.text))
  end
  self.follow:SetChecked(follow); self.follow:SetEnabled(api or follow) -- a ticked box can always be unticked
end
```

### Verification
#### Automated
- [x] `PickSpec` tests already exist from Phase 2.
- [x] `lua WarlockCombatKit/tests/run.lua` prints `all tests passed`.
- [x] `luac -p WarlockCombatKit/*.lua` prints nothing.
- [x] Lint shows no new warnings. Add `C_SpecializationInfo` to `--globals` if it is flagged.
- [x] Deploy with robocopy.

#### Manual
- [x] The spec row shows "Follow game spec" between the Spec buttons and "Copy other spec", with no overlap.
- [x] Tick it. The active spec jumps to the probed `specGroup` (likely Spec 1), and the Spec 1/2 buttons grey out.
- [x] Untick it. The buttons work again.
- [x] `/reload` with Follow ticked: it is still ticked, and the active spec matches the game group.
- [ ] (untested for now) If Forever offers a talent-group swap, swapping it switches the set. If not, note "untestable: no dual spec on Forever" in `probe-notes.md`.

---

## Phase 5: Docs and version

### Changes

#### 1. README
**File**: `WarlockCombatKit/README.md`
**Action**: modify.

- Add a `## Dual spec` section after `## Mouseover cast slots` (line 82). It should cover:
  - two sets, each holding the rules, cast slots and alt clicks;
  - the SPEC row in the settings window;
  - Spec 2 starting as a copy of Spec 1;
  - "Copy other spec";
  - "Follow game spec", which is off by default and depends on Forever reporting a spec group;
  - that display and alert settings are shared.
- Under `## Settings window` (line 97), mention the spec row.
- Under `## Slash commands`, note that `/wck probe` now prints `specGroup`.

#### 2. Changelog and version
**Files**: `WarlockCombatKit/CHANGELOG.md`, `WarlockCombatKit/WarlockCombatKit.toc`
**Action**: modify.

- Add a `## [0.5.0] — <date>` entry above 0.4.0. Under `### Added`, list dual spec sets, the Spec 1/2 switch, Copy other spec and Follow game spec. Under `### Changed`, note that saved rules, slots and alt clicks migrate into Spec 1 automatically.
- In the `.toc`, set `## Version: 0.5.0`.
- The root `README.md` line 9 and the `docs/index.html` addon list don't describe features, so no change there.

### Verification
#### Automated
- [x] `lua WarlockCombatKit/tests/run.lua` prints `all tests passed`.
- [x] Grep `## Version: 0.5.0` in `WarlockCombatKit/WarlockCombatKit.toc`: one match.
- [x] Deploy with robocopy.

#### Manual
- [ ] Read the README dual-spec section against the in-game UI. The labels must match ("Spec 1", "Spec 2", "Copy other spec", "Follow game spec").
- [ ] The addon list shows version 0.5.0 in game.
