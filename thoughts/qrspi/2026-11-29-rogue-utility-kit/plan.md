# Implementation Plan

## Overview
This plan builds a new self-contained addon, `RogueUtilityKit/` (RUK), for WoW Forever.
- Phase 1 ships `/ruk probe` and stops for an in-game run.
- Phases 2–6 build the `ruk-v0.1.0` MVP:
  - a ring that stays hidden until it is needed;
  - coat watch and coat buttons per hand;
  - a kit-check badge;
  - Thistle Tea, Poisons-window and Flash Powder orbit buttons;
  - a Lockpicking line and a lockbox button;
  - Settings, key bindings and a release.

All paths are relative to `D:\Source\wow-addons`.

## Conventions (all phases)
- **Namespace.** Every `.lua` file starts with `local ADDON, RUK = ...`.
- **Test commands.** Use Lua 5.1-compatible syntax only: no `//`, `goto` or `<const>`.
  - Locally: `lua RogueUtilityKit/tests/run.lua` (the local interpreter is 5.4).
  - In CI: `lua5.1 RogueUtilityKit/tests/run.lua`.
- **Lint.** `bash "C:/Users/madac/.claude/plugins/cache/wow-forever-addon-marketplace/wow-forever-addon/1.0.0/skills/wow-forever-addon/scripts/lint.sh" RogueUtilityKit`
- **Deploy after each phase**, once tests pass and the phase is committed. Exit codes 0–7 mean success. Then ask the user to `/reload` and check.
  `robocopy "D:\Source\wow-addons\RogueUtilityKit" "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\RogueUtilityKit" /MIR /XD tests /NJH /NJS /NP /NDL`
- **Commits.** One per phase: `Phase N: <name>`. Work on a branch, not `main`.
- **Combat rule.** Secure-button attributes, `Show`/`Hide`/`SetPoint` of the ring and its children, and anything that changes a secure frame happen only `if not InCombatLockdown()`. `PLAYER_REGEN_ENABLED` triggers `RUK.Refresh()` to catch up.
- **Secret guard.** Wrap every enchant, skill, tooltip and unit read with `RUK.Secret(v)`. A secret value means "unknown", so keep the last state.

---

## Phase 1: Skeleton + probe (gate)

### Changes

#### 1. TOC
**File**: `RogueUtilityKit/RogueUtilityKit.toc`
**Action**: create

```
## Interface: 16001
## Title: Rogue Utility Kit
## Notes: Poison coats, kit check and lockpicking for WoW Forever rogues.
## Version: 0.0.1
## IconTexture: Interface\Icons\Ability_Rogue_DualWeild
## SavedVariables: RogueUtilityKitDB
## SavedVariablesPerCharacter: RogueUtilityKitCharDB

Data.lua
Logic.lua
Core.lua
Probe.lua
```

#### 2. Logic
**File**: `RogueUtilityKit/Logic.lua`
**Action**: create. Copy `MergeDefaults` verbatim from `TackleBox/Logic.lua:3-10`, renaming `TB` to `RUK`. Pure Lua only; nothing from the WoW API.

#### 3. Data
**File**: `RogueUtilityKit/Data.lua`
**Action**: create

```lua
local ADDON, RUK = ...
RUK.DATA = {}
-- probe-only: English name fragments for the R9 item-ID dump. Never used for detection.
RUK.DATA.probeNames = { "poison", "powder", "vial", "thieves", "thistle", "fadeleaf", "swiftthistle",
  "sharpening", "weightstone", "lockbox", "junkbox", "locked chest" }
-- set from probe-results.md at the Phase 1 checkpoint
RUK.CONST = {
  enchantAPI = "global",   -- "global" | "citem": whichever returned non-secret values in R1
  graceSec = 5,            -- R grace timing, rounded up to whole seconds
  pickForm = "macro",      -- "macro" = /cast Pick Lock + /use bag slot (R6 ok); "cast" = spell only, user clicks the box
  poisonsForm = "cast",    -- "cast" = /cast Poisons (R12 ok); "window" = OpenTradeSkill(poisonsSkillLine)
  poisonsSkillLine = 40,
  lockSkillLine = 633,
}
```

#### 4. Core
**File**: `RogueUtilityKit/Core.lua`
**Action**: create. Copy the skeleton from `TackleBox/Core.lua:1-29, 45-59`: `inits`/`refreshers`, `Secret`, `Print`, the `On` dispatcher, `ADDON_LOADED` with `MergeDefaults`, the debounced `Refresh` and `PLAYER_LOGIN`. Drop `TB.ReadSkill` from Refresh. Make these changes:

```lua
RUK.inits, RUK.refreshers = {}, {}
function RUK.Secret(v) return issecretvalue ~= nil and issecretvalue(v) end
function RUK.Print(msg) print("|cffffd100RUK|r " .. msg) end
-- On dispatcher: copy TackleBox/Core.lua:8-15

-- version 1. Bump + migrate here on schema change.
local DEFAULTS = { version = 1, locked = false, shown = true, frames = {}, lastProbe = {}, minimapAngle = 160 }
local CHAR_DEFAULTS = { enchants = {} }
-- ADDON_LOADED: RogueUtilityKitDB / RogueUtilityKitCharDB via RUK.MergeDefaults; RUK.db, RUK.char = ...

-- Refresh: copy TackleBox/Core.lua:45-53 (0.1s debounce), without the skill read.

RUK.On("PLAYER_LOGIN", function()
  if select(2, UnitClass("player")) ~= "ROGUE" then return end
  RUK.active = true
  for _, init in ipairs(RUK.inits) do init() end
  RUK.Refresh()
end)
RUK.On("PLAYER_ENTERING_WORLD", function() RUK.enteredAt = GetTime(); RUK.Refresh() end)
RUK.On("PLAYER_REGEN_ENABLED", RUK.Refresh)

SLASH_ROGUEUTILITYKIT1 = "/ruk"
SlashCmdList.ROGUEUTILITYKIT = function(msg)
  if not RUK.active then RUK.Print("rogues only"); return end
  local cmd = (msg or ""):lower():match("^%s*(%S*)")
  local rest = (msg or ""):lower():match("^%s*%S+%s+(.+)$")
  if cmd == "probe" then RUK.Probe(rest)
  else RUK.Print("/ruk probe [combat||coat mh||coat oh||pick||poisons||grace]") end -- || prints one pipe
end
```

Later phases add more `cmd` branches to this if-chain.

#### 5. Probe
**File**: `RogueUtilityKit/Probe.lua`
**Action**: create. The helpers follow `WarlockCombatKit/Core.lua:318-326`.

```lua
local ADDON, RUK = ...
local function S(v) if RUK.Secret(v) then return "SECRET" end return tostring(v) end
local function P(k, v) local line = k .. ": " .. tostring(v); RUK.Print(line); table.insert(RUK.db.lastProbe, line) end
local function Try(k, fn) local ok, err = pcall(fn); if not ok then P(k, "ERROR " .. tostring(err)) end end
local function All(...) local t = {} for i = 1, select("#", ...) do t[i] = S((select(i, ...))) end return table.concat(t, " ") end

local function Enchants(tag)
  Try(tag .. " global", function() P(tag .. " global", All(GetWeaponEnchantInfo())) end)
  Try(tag .. " C_Item", function() if C_Item.GetWeaponEnchantInfo then P(tag .. " C_Item", All(C_Item.GetWeaponEnchantInfo())) end end)
  Try(tag .. " paperdoll", function()
    local f = C_PaperDollInfo and C_PaperDollInfo.GetTemporaryEnchantmentInfo
    if f then for _, slot in ipairs({ 16, 17 }) do P(tag .. " paperdoll " .. slot, All(f(slot))) end end
  end)
  P(tag .. " items", S(GetInventoryItemID("player", 16)) .. " " .. S(GetInventoryItemID("player", 17)))
end

-- R1/R2/R3 base, R5, R7/R9, R8, R12 info
local function Base()
  local ver, build = GetBuildInfo()
  P("ctx", tostring(ver) .. " " .. tostring(build) .. " combat " .. tostring(InCombatLockdown()) .. " last used " .. tostring(RUK.lastUsed))
  Enchants("ench")
  Try("skill byID", function()
    local i = C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID and C_SkillInfo.GetSkillLineInfoByID(RUK.CONST.lockSkillLine)
    if type(i) == "table" then for k, v in pairs(i) do P("skill." .. k, S(v)) end else P("skill byID", S(i)) end
  end)
  Try("skill scan", function()
    local n = GetNumSkillLines and GetNumSkillLines() or 0
    for i = 1, n do local name, _, _, rank, _, _, max = GetSkillLineInfo(i)
      if name and not RUK.Secret(name) and name:lower():find("lockpick") then P("skill scan", name .. " " .. S(rank) .. "/" .. S(max)) end end
  end)
  Try("poisons line", function()
    local i = C_TradeSkillUI.GetProfessionInfoBySkillLineID and C_TradeSkillUI.GetProfessionInfoBySkillLineID(RUK.CONST.poisonsSkillLine)
    P("poisons line", i and (S(i.professionName) .. " " .. S(i.skillLevel) .. "/" .. S(i.maxSkillLevel)) or "nil")
  end)
  Try("bags", function() -- R9 IDs + R7 tooltip lines
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
      for slot = 1, C_Container.GetContainerNumSlots(bag) do
        local info = C_Container.GetContainerItemInfo(bag, slot)
        local name = info and (info.itemName or C_Item.GetItemInfo(info.itemID))
        if name and not RUK.Secret(name) then
          local low = name:lower()
          for _, frag in ipairs(RUK.DATA.probeNames) do
            if low:find(frag, 1, true) then
              P("item " .. info.itemID, name .. " x" .. tostring(info.stackCount) .. " @" .. bag .. "," .. slot)
              local tip = C_TooltipInfo and C_TooltipInfo.GetBagItem and C_TooltipInfo.GetBagItem(bag, slot)
              if tip and tip.lines then for i, l in ipairs(tip.lines) do if i > 1 then P("  tip", S(l.leftText)) end end end
              break
            end
          end
        end
      end
    end
  end)
  Try("softinteract", function() -- R8: target a footlocker first
    if UnitExists("softinteract") then
      P("softinteract", S(UnitName("softinteract")) .. " obj " .. S(UnitIsGameObject("softinteract")))
      for i = 1, 4 do local fs = _G["GameTooltipTextLeft" .. i]; if fs and fs:IsShown() then P("  tt" .. i, S(fs:GetText())) end end
    end
  end)
end
```

**R4, R6, R12 test button.** A visible secure button named `RUKProbeButton` with a label. It is created on first use, out of combat only.

```lua
local btn
local function TestButton(macro, label)
  if InCombatLockdown() then RUK.Print("not in combat"); return end
  if not btn then
    btn = CreateFrame("Button", "RUKProbeButton", UIParent, "SecureActionButtonTemplate, UIPanelButtonTemplate")
    btn:SetSize(200, 28); btn:SetPoint("CENTER", 0, 120); btn:RegisterForClicks("AnyUp", "AnyDown")
    btn:SetAttribute("type", "macro")
    btn:HookScript("OnClick", function(_, _, down) if not down then C_Timer.After(1.5, function() Enchants("after click"); btn:Hide() end) end end)
  end
  btn:SetAttribute("macrotext", macro); btn:SetText(label); btn:Show()
  P("test macro", macro:gsub("\n", " / "))
end
local function FirstBag(pred) -- returns bag, slot, id
  for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
    for slot = 1, C_Container.GetContainerNumSlots(bag) do
      local id = C_Container.GetContainerItemID(bag, slot)
      if id and pred(id, bag, slot) then return bag, slot, id end
    end
  end
end
```

**Modes**, inside `RUK.Probe(mode)`. Every mode first runs `RUK.db.lastProbe = {}`.

| Mode | What it does |
|---|---|
| `nil` | Runs `Base()`. |
| `"combat"` | Sets `RUK.probeCombat = true` and prints "armed: enter combat". |
| `"coat mh"` / `"coat oh"` | Finds the first bag item whose name contains "poison" (name match is allowed in the probe only). Then calls `TestButton("/use item:"..id.."\n/use "..(16 or 17), "Coat MH/OH: click")` and sets `RUK.lastUsed = id`. |
| `"pick"` | Finds the first bag item with "lockbox", "junkbox" or "locked chest" in its name. Then calls `TestButton("/cast Pick Lock\n/use "..bag.." "..slot, "Pick lock: click")`. |
| `"poisons"` | Calls `TestButton("/cast Poisons", "Open Poisons: click")`. |
| `"grace"` | Sets `RUK.db.probeGrace = true` and prints "now /reload". |

**Hooks**, registered at file load:
- Combat read:
  ```lua
  RUK.On("PLAYER_REGEN_DISABLED", function()
    if RUK.probeCombat then RUK.probeCombat = false; C_Timer.After(1, function() Enchants("combat") end) end
  end)
  ```
- Grace timing: on `PLAYER_ENTERING_WORLD`, if `RUK.db and RUK.db.probeGrace`:
  1. Clear the flag.
  2. Set `t0 = GetTime()`.
  3. Start a 0.5 s ticker, stopping after 30 iterations at most.
  4. When `GetWeaponEnchantInfo()`'s first return is non-nil and not secret, call `P("grace first read", format("%.1fs", GetTime()-t0))` and cancel the ticker.
  5. On timeout, print "grace: no read in 15s".

#### 6. Tests
**File**: `RogueUtilityKit/tests/run.lua`
**Action**: create. Copy the header from `TackleBox/tests/run.lua:1-8`. Load `Data.lua` and `Logic.lua` with `("RogueUtilityKit", RUK)`.

```lua
-- Phase 1
local t = RUK.MergeDefaults(nil, { a = 1, f = { b = 2 } }); eq(t.a, 1, "defaults scalar"); eq(t.f.b, 2, "defaults nested")
t = RUK.MergeDefaults({ a = 5 }, { a = 1 }); eq(t.a, 5, "defaults keep saved")
eq(RUK.CONST.lockSkillLine, 633, "skill line const")
print("all tests passed")
```

Keep `print("all tests passed")` as the last line in every phase.

#### 7. Lint config
**File**: `RogueUtilityKit/.luacheckrc`
**Action**: create. Same append pattern as `BusinessCard/.luacheckrc`.

```lua
globals = globals or {}
for _, g in ipairs({ "RogueUtilityKitDB", "RogueUtilityKitCharDB", "SLASH_ROGUEUTILITYKIT1" }) do globals[#globals + 1] = g end
read_globals = read_globals or {}
for _, g in ipairs({ "GameTooltipTextLeft1", "GameTooltipTextLeft2", "GameTooltipTextLeft3", "GameTooltipTextLeft4" }) do read_globals[#read_globals + 1] = g end
```

If lint flags other missing Forever globals that the code really uses, add them here with a comment. Do not silence real warnings.

### Verification
#### Automated
- [x] `lua RogueUtilityKit/tests/run.lua` prints `all tests passed`.
- [x] The lint script on `RogueUtilityKit` shows no errors. Warnings are allowed only for globals listed in `.luacheckrc`.
  - Deviation: the probe's skill scan uses `C_SkillInfo.GetNumSkillLines` / `GetSkillLineInfo` (Forever index), falling back to the classic globals. Phase 5's `RUK.ReadSkill` should do the same.
- [x] robocopy deploy exits with a code from 0 to 7. Run it from PowerShell: Git Bash rewrites `/MIR` into a path.

#### Manual (user, in game)
- [x] Non-rogue alt: `/ruk` prints "rogues only" and no Lua errors appear. (Shaman alt, with the Phase 2 build.)
- [x] Rogue, with both weapons poisoned: `/ruk probe` prints `ench global …`, `skill.*` or `skill scan`, and `item <id>` lines with tooltip lines.
- [x] `/ruk probe combat`, then attack a mob: the `ench combat …` line prints, showing `SECRET` or values. (Base probe run in combat: values readable.)
- [x] Apply a sharpening stone on top of a poison, then `/ruk probe` (R2). (One enchant per hand; the most recent coat is reported.)
- [x] `/ruk probe coat oh`, then click the button: the off hand is coated, and `after click` shows a new OH enchant ID (R3, R4). Note whether a replace dialog appeared. (Coated; no dialog reported.)
- [x] With a lockbox in bags, `/ruk probe pick`, then click: say whether the box was picked (R6). (Practice Lock 6712 picked.)
- [x] `/ruk probe poisons`, then click: say whether the Poisons window opened (R12). (Opened.)
- [x] `/ruk probe grace`, then `/reload`: the `grace first read` line prints. (3.2s.)
- [ ] Target a footlocker, then `/ruk probe` (R8), if one is nearby.
- [ ] `/reload`: `RogueUtilityKitDB.lastProbe` still holds the last run.

### Checkpoint (do not start Phase 2 until all done)
- [x] Copy the `lastProbe` lines from `WTF\Account\<acct>\SavedVariables\RogueUtilityKit.lua`, or have the user paste them. Write `thoughts/qrspi/2026-11-29-rogue-utility-kit/probe-results.md`, with one section per R item, each marked observed / secret / error.
- [x] Update `RUK.CONST` in `Data.lua`. Result: `enchantAPI = "global"` confirmed. `graceSec`, `pickForm` and `poisonsForm` keep their defaults until R6, R12 and grace run (needed before Phases 4–5).
  - `enchantAPI`: the first API whose returns 2–4 and 6–8 were non-secret out of combat.
  - `graceSec`: `ceil(first read) + 1`, minimum 3.
  - `pickForm`: `"macro"` if R6 picked the box, else `"cast"`.
  - `poisonsForm`: `"cast"` if R12 opened the window, else `"window"`.
- [x] Replace or confirm the item IDs in Phase 2's `Data.lua` tables from the R9 dump. Any ID not seen stays, with the comment `-- Classic ID, unconfirmed`.
- [x] **Stop and ask the user** if any of these hold (none held: charges, time and ID are readable, and R4 coated the correct hand):
  - none of the enchant APIs return charges or time;
  - the enchant ID is secret out of combat;
  - R4 coated the wrong hand.

  These break Phases 2–3 as designed. Re-run `/qrspi-plan-toolkit:3-design`.

---

## Phase 2: Coat watch (read-only)

**Adjustments from probe-results.md** (applied during implementation):
- **Enchant seed table.** Add `RUK.DATA.enchantSeed = { [323] = 6947, [22] = 3775, [40] = 2862 }`. `CoatName` looks up learned enchants first, then the seed.
- **Stones are not poison.** A hand whose enchant maps to a stone item (`RUK.DATA.stoneItem[item]`) gets a new `CoatStatus` result, `"stone"`. It raises no warning and is not a kit failure. `CoatPart` renders it as `MH <stone name> 29m`.
- **Combat reads are readable** (R1). The alert uses live reads in combat, so no extrapolation is needed.
- **UI helpers.** Phase 2 copies only `MakeMovable`, `AddGlow`/`SetAlert` and `AttachTooltip`. `Skin` and its helpers are copied in Phase 3, when the Settings window first needs them.

### Changes

#### 1. Data tables
**File**: `RogueUtilityKit/Data.lua`
**Action**: modify. Provenance comment: "Classic item IDs, cross-checked against Roguetastiq's catalogue (not copied); confirmed by `/ruk probe` R9 where marked."

```lua
-- ranks low -> high
RUK.DATA.poisons = {
  instant = { { 6947, "Instant I" }, { 6949, "Instant II" }, { 6950, "Instant III" }, { 8926, "Instant IV" }, { 8927, "Instant V" }, { 8928, "Instant VI" } },
  deadly = { { 2892, "Deadly I" }, { 2893, "Deadly II" }, { 8984, "Deadly III" }, { 8985, "Deadly IV" } },
  wound = { { 10918, "Wound I" }, { 10920, "Wound II" }, { 10921, "Wound III" }, { 10922, "Wound IV" } },
  crippling = { { 3775, "Crippling I" }, { 3776, "Crippling II" } },
  mindnumbing = { { 5237, "Mind-numbing I" }, { 6951, "Mind-numbing II" }, { 9186, "Mind-numbing III" } },
}
RUK.DATA.families = { "instant", "deadly", "wound", "crippling", "mindnumbing" }
RUK.DATA.stones = {
  sharpening = { { 2862, "Rough Sharpening" }, { 2863, "Coarse Sharpening" }, { 2871, "Heavy Sharpening" }, { 7964, "Solid Sharpening" }, { 12404, "Dense Sharpening" } },
  weight = { { 3239, "Rough Weight" }, { 3240, "Coarse Weight" }, { 3241, "Heavy Weight" }, { 7965, "Solid Weight" }, { 12643, "Dense Weight" } },
}
-- itemID -> display name, built once
RUK.DATA.itemName = {}
for _, group in pairs({ RUK.DATA.poisons, RUK.DATA.stones }) do
  for _, ranks in pairs(group) do for _, r in ipairs(ranks) do RUK.DATA.itemName[r[1]] = r[2] end end
end
```

#### 2. Logic
**File**: `RogueUtilityKit/Logic.lua`
**Action**: modify. Add these pure functions:

```lua
-- coat = { has, msLeft, charges, enchantID, weapon }; opts = { warnMin, warnCharges, ignore }
function RUK.CoatStatus(coat, opts)
  if not coat or not coat.weapon or opts.ignore then return "skip" end
  if coat.has == nil then return "unknown" end
  if not coat.has then return "none" end
  if coat.msLeft and coat.msLeft < opts.warnMin * 60000 then return "low" end
  -- Crippling (and anything without a charge count) is judged on time only
  if coat.charges and coat.charges > 0 and coat.charges < opts.warnCharges then return "low" end
  return "ok"
end

function RUK.InGrace(now, enteredAt, graceSec) return enteredAt ~= nil and now - enteredAt < graceSec end

-- name for a coat: learned enchant -> item -> display name; else "Coated"
function RUK.CoatName(coat, enchants, itemName)
  local item = coat and coat.enchantID and enchants[coat.enchantID]
  return item and itemName[item] or "Coated"
end

-- hand: "MH"/"OH"; status from CoatStatus
function RUK.CoatPart(hand, coat, status, name)
  if status == "skip" then return nil end
  if status == "unknown" then return hand .. " ..." end
  if status == "none" then return hand .. " none" end
  local tail = (coat.charges and coat.charges > 0) and tostring(coat.charges) or (coat.msLeft and (math.floor(coat.msLeft / 60000) .. "m") or "")
  return hand .. " " .. name .. (tail ~= "" and (" " .. tail) or "")
end

function RUK.CoatText(parts) -- parts: list possibly with nils
  local out = {}
  for i = 1, 2 do if parts[i] then out[#out + 1] = parts[i] end end
  return table.concat(out, " · ")
end
```

#### 3. Coat reads + alert
**File**: `RogueUtilityKit/Coats.lua`
**Action**: create. The toc order from this phase on is `Data.lua, Logic.lua, Core.lua, UI.lua, Coats.lua, Probe.lua`. `UI.lua` must come before `Coats.lua` because inits run in insertion order and the ring has to exist before the coat buttons.

```lua
local ADDON, RUK = ...
local function api()
  if RUK.CONST.enchantAPI == "citem" and C_Item.GetWeaponEnchantInfo then return C_Item.GetWeaponEnchantInfo() end
  return GetWeaponEnchantInfo()
end
function RUK.IsWeapon(slot)
  local id = GetInventoryItemID("player", slot)
  if not id then return false end
  local _, _, _, _, _, classID = C_Item.GetItemInfoInstant(id)
  return classID == 2
end
local last = { mh = nil, oh = nil }
local function clean(v) if RUK.Secret(v) then return nil, true end return v end
-- returns { mh = Coat, oh = Coat }; any secret field keeps that hand's last state
function RUK.ReadCoats()
  local ok, a1, a2, a3, a4, b1, b2, b3, b4 = pcall(api)
  if not ok then return last end
  local function hand(key, slot, has, ms, ch, id)
    local h, s1 = clean(has); local m, s2 = clean(ms); local c, s3 = clean(ch); local e, s4 = clean(id)
    if s1 or s2 or s3 or s4 then return last[key] end
    return { has = h and true or false, msLeft = m, charges = c, enchantID = e, weapon = RUK.IsWeapon(slot) }
  end
  last.mh = hand("mh", 16, a1, a2, a3, a4)
  last.oh = hand("oh", 17, b1, b2, b3, b4)
  return last
end
```

**Refresher** (`table.insert(RUK.refreshers, RUK.UpdateCoats)`). `RUK.UpdateCoats()` does the following:
1. Call `RUK.ReadCoats()`.
2. Get `opts = { warnMin = RUK.db.warnMin, warnCharges = RUK.db.warnCharges, ignore = RUK.char.ignore[hand] }` for each hand.
3. If `RUK.InGrace(GetTime(), RUK.enteredAt, RUK.CONST.graceSec)`, treat both statuses as `"unknown"` and schedule `C_Timer.After(RUK.CONST.graceSec, RUK.Refresh)` once per PEW.
4. Store `RUK.coats = { mh = {coat, status}, oh = {coat, status} }`.
5. Set `RUK.ring.line1:SetText(RUK.CoatText({...}))`.
6. Call `RUK.SetCoatAlert(status == "low" or "none" on any hand)`. This is non-secure and fine in combat.

Add these keys to `DEFAULTS`: `warnMin = 5, warnCharges = 10, sound = false`. Add `ignore = { mh = false, oh = false }` to `CHAR_DEFAULTS`.

**Events:**
```lua
RUK.On("UNIT_INVENTORY_CHANGED", function(u) if u == "player" then RUK.Refresh() end end)
RUK.On("WEAPON_ENCHANT_CHANGED", RUK.Refresh)
table.insert(RUK.inits, function()
  local sig
  C_Timer.NewTicker(5, function() -- one read; redraw only on change
    local c = RUK.ReadCoats(); local function k(x) return x and (tostring(x.has) .. (x.charges or "") .. math.floor((x.msLeft or 0) / 60000)) or "-" end
    local s = k(c.mh) .. k(c.oh)
    if s ~= sig then sig = s; RUK.Refresh() end
  end)
end)
```

#### 4. Ring frame + alert
**File**: `RogueUtilityKit/UI.lua`
**Action**: create.
- **Copy from `WarlockUtilityKit/UI.lua`:** `Gradient`, `Pulse`, `Skin` (`:22-98`), `MakeMovable` (`:133-147`), `AddGlow`/`SetAlert` (`:253-267`) and `AttachTooltip` (`:277-282`). Rename `WUK` to `RUK`.
- **Theme.** Rogue palette: `RUK.THEME = { bg={0.05,0.05,0.04,0.94}, edge={1,0.82,0,0.9}, bar={0.3,0.25,0.05,1}, barEnd={0.08,0.07,0.02,1}, accent={1,0.82,0}, text={0.92,0.9,0.8}, btn={0.15,0.13,0.05,0.95} }`.
- **Skin glow.** In `Skin`, change the glow vertex colour to `(1, 0.82, 0)` and the icon to `Interface\Icons\Ability_Rogue_DualWeild`.

```lua
local R, CORE, BTN = 58, 44, 36
table.insert(RUK.inits, function()
  local f = CreateFrame("Frame", "RUKRing", UIParent)
  f:SetSize(2 * (R + BTN / 2) + 8, 2 * (R + BTN / 2) + 8 + 30)
  f.core = CreateFrame("Button", "RUKCore", f) -- plain button: tooltip only
  f.core:SetSize(CORE, CORE); f.core:SetPoint("CENTER", 0, 15)
  f.core.icon = f.core:CreateTexture(nil, "ARTWORK"); f.core.icon:SetAllPoints()
  f.core.icon:SetTexture("Interface\\Icons\\Ability_Rogue_DualWeild")
  f.core.count = f.core:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge"); f.core.count:SetPoint("CENTER")
  RUK.AddGlow(f.core)
  f.line1 = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); f.line1:SetPoint("BOTTOM", 0, 18)
  f.line2 = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); f.line2:SetPoint("BOTTOM", 0, 4)
  f.icons = {}
  RUK.ring = f
  RUK.MakeMovable(f, "ring", 0, -200)
  -- alert: plain frame on UIParent (not a child of the ring) so it can show/hide in combat
  local a = CreateFrame("Frame", "RUKAlert", UIParent)
  a:SetSize(220, 24); a:SetPoint("BOTTOM", f, "TOP", 0, 4)
  a.text = a:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"); a.text:SetPoint("CENTER"); a.text:SetTextColor(1, 0.3, 0.2)
  a.pulse = a:CreateAnimationGroup(); a.pulse:SetLooping("BOUNCE")
  local an = a.pulse:CreateAnimation("Alpha"); an:SetFromAlpha(0.3); an:SetToAlpha(1); an:SetDuration(0.5)
  a:Hide(); RUK.alert = a
end)
function RUK.SetCoatAlert(on, text)
  local a = RUK.alert; if not a then return end
  if on and not a:IsShown() then
    a.text:SetText(text or "Poison low"); a:Show(); a.pulse:Play()
    if RUK.db.sound then PlaySound(SOUNDKIT.RAID_WARNING or 8959, "Master") end
  elseif not on and a:IsShown() then a.pulse:Stop(); a:Hide() end
end
```

- **Alert text.** The alert text is the first failing hand, for example "MH poison low" or "OH no poison".
- **Anchoring.** Anchoring `RUKAlert` to `RUKRing` is allowed. `RUKRing` is not secure itself, but it parents secure children from Phase 3, so its Show and SetPoint calls stay out of combat. The alert only reads the ring's position.

#### 5. Tests
**File**: `RogueUtilityKit/tests/run.lua`
**Action**: modify. Add a `-- Phase 2` block:

```lua
local o = { warnMin = 5, warnCharges = 10 }
eq(RUK.CoatStatus(nil, o), "skip", "no coat")
eq(RUK.CoatStatus({ weapon = false, has = true }, o), "skip", "shield")
eq(RUK.CoatStatus({ weapon = true, has = true }, { warnMin = 5, warnCharges = 10, ignore = true }), "skip", "ignored")
eq(RUK.CoatStatus({ weapon = true }, o), "unknown", "unread")
eq(RUK.CoatStatus({ weapon = true, has = false }, o), "none", "uncoated")
eq(RUK.CoatStatus({ weapon = true, has = true, msLeft = 200000, charges = 50 }, o), "low", "time low")
eq(RUK.CoatStatus({ weapon = true, has = true, msLeft = 1e6, charges = 4 }, o), "low", "charges low")
eq(RUK.CoatStatus({ weapon = true, has = true, msLeft = 1e6, charges = 0 }, o), "ok", "crippling: 0 charges = time only")
eq(RUK.CoatStatus({ weapon = true, has = true, msLeft = 1e6 }, o), "ok", "nil charges = time only")
eq(RUK.InGrace(10, 8, 5), true, "in grace"); eq(RUK.InGrace(20, 8, 5), false, "after grace"); eq(RUK.InGrace(1, nil, 5), false, "no PEW")
eq(RUK.CoatName({ enchantID = 7 }, { [7] = 8928 }, RUK.DATA.itemName), "Instant VI", "learned name")
eq(RUK.CoatName({ enchantID = 9 }, {}, RUK.DATA.itemName), "Coated", "unknown name")
eq(RUK.CoatPart("MH", { charges = 212 }, "ok", "Instant VI"), "MH Instant VI 212", "part charges")
eq(RUK.CoatPart("OH", { msLeft = 18 * 60000 }, "ok", "Crippling II"), "OH Crippling II 18m", "part time")
eq(RUK.CoatText({ "MH Instant VI 212", nil }), "MH Instant VI 212", "text skip nil")
eq(RUK.CoatText({ "MH a", "OH b" }), "MH a · OH b", "text join")
```

### Verification
#### Automated
- [x] `lua RogueUtilityKit/tests/run.lua` prints `all tests passed`.
- [x] The lint script on `RogueUtilityKit` shows no errors.
- [x] Deploy succeeds.

#### Manual
- [x] With both hands poisoned, the ring shows line 1, for example `MH Instant I 43 · OH Crippling I 25m`. The names come from the enchant seed; others stay "Coated" until Phase 3 learns them.
- [ ] `/reload`: line 1 shows `MH ...` for the grace seconds, then values, with no alert flash.
- [ ] Equip a shield or off-hand item: the OH part disappears.
- [x] Fight until a coat drops below 10 charges, or wait until under 5 minutes: the "MH poison low" alert pulses in combat, and there are no Lua errors. (Seen out of combat as "MH no poison" and "OH no poison" with an uncoated hand. The fishing-pole false alarm was fixed in 9979d34.)

---

## Phase 3: Coat buttons + preferences

### Changes

#### 1. Logic
**File**: `RogueUtilityKit/Logic.lua`
**Action**: modify.

```lua
-- highest owned rank of a family/stone list; ranks = { {id, name}, ... } low->high
function RUK.BestRank(ranks, counts)
  if not ranks then return nil end
  for i = #ranks, 1, -1 do local id = ranks[i][1]; if (counts[id] or 0) > 0 then return id end end
end
function RUK.CoatMacro(itemID, slot) if itemID then return "/use item:" .. itemID .. "\n/use " .. slot end end
-- learn-on-apply: record newID -> itemID if the hand's enchant changed within 3s of our click
function RUK.LearnEnchant(map, pending, newID, now)
  if pending and newID and newID ~= pending.prevID and now - pending.t <= 3 then map[newID] = pending.item end
  return map
end
```

#### 2. Coat buttons
**File**: `RogueUtilityKit/UI.lua`
**Action**: modify. Add a button factory modelled on `WarlockUtilityKit/UI.lua:314-331`.

```lua
function RUK.OrbitButton(key, secure)
  local f = RUK.ring
  local b = CreateFrame("Button", "RUK" .. key, f, secure and "SecureActionButtonTemplate" or nil)
  b:SetSize(BTN, BTN); b:SetFrameLevel(f:GetFrameLevel() + 1); RUK.AddGlow(b)
  if secure then b:RegisterForClicks("AnyUp", "AnyDown") end
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints()
  b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal"); b.count:SetPoint("BOTTOMRIGHT", -2, 2)
  b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  f.icons[key] = b
  return b
end
-- orbit order clockwise from 12; missing keys are skipped. Out of combat only.
RUK.ORBIT = { "Coat_mh", "Coat_oh", "Lockbox", "Tea", "Poisons", "Flash" }
function RUK.LayoutRing()
  if InCombatLockdown() then return end
  local keys = {}
  for _, k in ipairs(RUK.ORBIT) do if RUK.ring.icons[k] then keys[#keys + 1] = k end end
  for i, k in ipairs(keys) do
    local x, y = RUK.RingPoint(i, #keys, R, 0)
    local b = RUK.ring.icons[k]; b:ClearAllPoints(); b:SetPoint("CENTER", RUK.ring.core, "CENTER", x, y)
  end
end
```

Copy `RingPoint` into `Logic.lua` verbatim from `WarlockUtilityKit/Logic.lua:183-186`.

In `Coats.lua`, add the coat-button init. It runs after the ring init because `UI.lua` loads before `Coats.lua` (toc order set in Phase 2).

```lua
table.insert(RUK.inits, function()
  for hand, slot in pairs({ mh = 16, oh = 17 }) do
    local b = RUK.OrbitButton("Coat_" .. hand, true)
    b:SetAttribute("type1", "macro"); b:SetAttribute("type2", "macro")
    b:HookScript("PreClick", function(_, button)
      if button == "LeftButton" and b.item then RUK.pending[hand] = { item = b.item, t = GetTime(), prevID = RUK.coats and RUK.coats[hand] and RUK.coats[hand][1] and RUK.coats[hand][1].enchantID } end
    end)
    RUK.AttachTooltip(b, function() RUK.CoatTooltip(hand) end)
  end
  RUK.LayoutRing()
end)
RUK.pending = {}
```

`RUK.CoatTooltip(hand)` shows, in order:
1. A header: "Main hand" or "Off hand".
2. The coat part text.
3. "Left-click: <BestRank name or 'no <family> poison'>".
4. "Right-click: <stone name>" when `stoneOn` is set.

**Refresher additions** in `UpdateCoats`. Run them after the reads, out of combat only for the attribute writes:

```lua
local counts = RUK.Counts(RUK.TrackedIDs()) -- C_Item.GetItemCount per ID, bags only
for hand, slot in pairs({ mh = 16, oh = 17 }) do
  local b, pref = RUK.ring.icons["Coat_" .. hand], RUK.char.pref[hand]
  local coat = RUK.coats[hand][1]
  -- learn
  if RUK.pending[hand] and coat then RUK.LearnEnchant(RUK.char.enchants, RUK.pending[hand], coat.enchantID, GetTime())
    if GetTime() - RUK.pending[hand].t > 3 or (coat.enchantID and coat.enchantID ~= RUK.pending[hand].prevID) then RUK.pending[hand] = nil end end
  b.item = RUK.BestRank(RUK.DATA.poisons[pref.family], counts)
  local stone = RUK.char.stoneOn and RUK.BestRank(RUK.DATA.stones[pref.stone], counts)
  local skip = RUK.coats[hand][2] == "skip"
  b.icon:SetTexture(b.item and C_Item.GetItemIconByID(b.item) or "Interface\\Icons\\Ability_Poisons")
  b.icon:SetDesaturated(skip or not b.item)
  b.count:SetText(b.item and counts[b.item] or "")
  RUK.SetAlert(b, not skip and (RUK.coats[hand][2] == "low" or RUK.coats[hand][2] == "none"))
  if not InCombatLockdown() then
    b:SetAttribute("macrotext1", (not skip) and RUK.CoatMacro(b.item, slot) or nil)
    b:SetAttribute("macrotext2", (not skip) and RUK.CoatMacro(stone, slot) or nil)
  end
end
```

**Helpers** in `Coats.lua`:
- `RUK.TrackedIDs()` returns every ID in `DATA.poisons` and `DATA.stones`. Later phases add Flash, Blinding, Fadeleaf, Thieves' Tools, Tea and the lockboxes. The list is built once and cached.
- `RUK.Counts(ids)` returns `{[id] = C_Item.GetItemCount(id)}`.

Add `BAG_UPDATE_DELAYED` triggering `RUK.Refresh`. Phase 4 narrows it.

**`CHAR_DEFAULTS` additions:**
```lua
pref = { mh = { family = "instant", stone = "sharpening" }, oh = { family = "deadly", stone = "sharpening" } },
stoneOn = false,
```

#### 3. Settings window
**File**: `RogueUtilityKit/Settings.lua`
**Action**: create, and add it to the toc after `Coats.lua`.
- **Copy** the `Run`/`Check`/`Build`/`ToggleSettings` structure from `WarlockUtilityKit/Settings.lua:1-83`, renaming `WUK` to `RUK`. `Run` calls `SlashCmdList.ROGUEUTILITYKIT`.
- **Window.** `RUKSettings`, 340×360, with `RUK.Skin(win, "Rogue Utility Kit", { close = true })`. Skip the `swirl` option.
- **Sections:**
  - **Main hand** and **Off hand:**
    - a family dropdown, `WowStyle1DropdownTemplate` with one radio per `RUK.DATA.families` entry, running `Run("family mh deadly")`;
    - a stone dropdown with sharpening or weight, running `Run("stone mh weight")`;
    - a "Don't warn (swap weapon)" check, running `Run("ignore mh")`.
  - **Stones:** "Right-click applies a stone", running `Run("stones")`.
- **Slash branches** in `Core.lua`:

```lua
elseif cmd == "config" then RUK.ToggleSettings()
elseif cmd == "family" or cmd == "stone" then
  local hand, val = (rest or ""):match("^(%a+)%s+(%a+)$")
  local list = cmd == "family" and RUK.DATA.poisons or RUK.DATA.stones
  if (hand == "mh" or hand == "oh") and list[val] then RUK.char.pref[hand][cmd] = val; RUK.Refresh()
  else RUK.Print("/ruk " .. cmd .. " mh||oh <name>") end
elseif cmd == "ignore" then if rest == "mh" or rest == "oh" then RUK.char.ignore[rest] = not RUK.char.ignore[rest]; RUK.Refresh() end
elseif cmd == "stones" then RUK.char.stoneOn = not RUK.char.stoneOn; RUK.Refresh()
```

Update the usage line to `/ruk config||probe||family||stone||ignore||stones`.

#### 4. Tests
**File**: `RogueUtilityKit/tests/run.lua`
**Action**: modify. Add a `-- Phase 3` block:

```lua
local P = RUK.DATA.poisons.instant
eq(RUK.BestRank(P, { [6947] = 3, [8928] = 1 }), 8928, "best rank top")
eq(RUK.BestRank(P, { [6947] = 3 }), 6947, "best rank low")
eq(RUK.BestRank(P, {}), nil, "best rank none")
eq(RUK.CoatMacro(8928, 17), "/use item:8928\n/use 17", "coat macro")
eq(RUK.CoatMacro(nil, 16), nil, "coat macro nil")
local m = RUK.LearnEnchant({}, { item = 8928, t = 10, prevID = 1 }, 2, 12); eq(m[2], 8928, "learn in window")
m = RUK.LearnEnchant({}, { item = 8928, t = 10, prevID = 1 }, 2, 14); eq(m[2], nil, "learn out of window")
m = RUK.LearnEnchant({}, { item = 8928, t = 10, prevID = 2 }, 2, 11); eq(m[2], nil, "learn unchanged id")
m = RUK.LearnEnchant({ [2] = 1 }, { item = 8928, t = 10, prevID = 1 }, 2, 11); eq(m[2], 8928, "learn overwrite")
local x, y = RUK.RingPoint(1, 4, 10, 0); eq(math.floor(y + 0.5), 10, "ring top")
```

### Verification
#### Automated
- [x] `lua RogueUtilityKit/tests/run.lua` prints `all tests passed`.
- [x] The lint script shows no errors.
- [x] Deploy succeeds.
- Implementation notes:
  - The default OH family is `crippling`, matching the user's setup; Deadly unlocks at 30.
  - Right-click (stone) clicks are also learned, so stone enchant IDs get classified as stones.
  - A bare `/ruk` opens Settings.

#### Manual
- [x] `/ruk config` opens the window. Escape closes it.
- [x] Set MH to Instant and OH to Deadly. Left-click the MH button: the main hand is coated with the highest Instant rank you hold. Line 1 then names it, for example `MH Instant VI 250`. (Instant/Crippling at level 27.)
- [x] Left-click OH: the off hand gets Deadly, and the name is learned.
- [x] Turn the stones option on, then right-click MH: a stone is applied to the main hand.
- [x] Click a coat button in combat: nothing breaks. Change the preference in combat: the button macro updates after combat.
- [x] Toggle "Don't warn" on OH: the OH alert stops.
  (User confirmed "all work", 2026-11-29.)

---

## Phase 4: Kit check + hidden-until-needed ring

### Changes

#### 1. Data
**File**: `RogueUtilityKit/Data.lua`
**Action**: modify.

```lua
-- Classic IDs; confirm with /ruk probe R9
RUK.DATA.kit = { flash = 5140, blinding = 5530, fadeleaf = 3818, tools = 5060, tea = 7676 }
```

#### 2. Logic
**File**: `RogueUtilityKit/Logic.lua`
**Action**: modify.

```lua
-- state = { status = {mh=, oh=}, counts, pref = {mh={family}, oh={family}}, teaSeen, skill = {level,max}|nil }
-- opts = { spare, flash, blinding, kit = DATA.kit, poisons = DATA.poisons }
-- returns list of { key, ok, text } and failCount
function RUK.KitCheck(s, o)
  local out, fails = {}, 0
  local function add(key, ok, text) out[#out + 1] = { key = key, ok = ok, text = text }; if not ok then fails = fails + 1 end end
  local function count(ranks) local n = 0; for _, r in ipairs(ranks or {}) do n = n + (s.counts[r[1]] or 0) end; return n end
  for _, h in ipairs({ "mh", "oh" }) do
    local st = s.status[h]
    if st ~= "skip" and st ~= "unknown" then
      add(h .. "coat", st == "ok", (h == "mh" and "Main" or "Off") .. " hand coat: " .. st)
      local n = count(o.poisons[s.pref[h].family])
      add(h .. "spare", n >= o.spare, "Spare " .. s.pref[h].family .. ": " .. n .. "/" .. o.spare)
    end
  end
  local c = s.counts
  add("flash", (c[o.kit.flash] or 0) >= o.flash, "Flash Powder: " .. (c[o.kit.flash] or 0))
  local bp = c[o.kit.blinding] or 0
  local hint = (bp < o.blinding and (c[o.kit.fadeleaf] or 0) > 0) and " (craft from Fadeleaf)" or ""
  add("blinding", bp >= o.blinding, "Blinding Powder: " .. bp .. hint)
  add("tools", (c[o.kit.tools] or 0) > 0, "Thieves' Tools")
  if s.teaSeen then add("tea", (c[o.kit.tea] or 0) > 0, "Thistle Tea: " .. (c[o.kit.tea] or 0)) end
  if s.skill then add("skill", true, "Lockpicking " .. s.skill.level .. "/" .. s.skill.max) end -- info only, never a failure
  return out, fails
end

-- in combat the ring keeps its current shown state (secure children)
function RUK.RingVisible(fails, peek, always, inCombat, wasShown)
  if inCombat then return wasShown end
  return always or peek or fails > 0
end
```

#### 3. Counts + narrowed bag events
**File**: `RogueUtilityKit/Coats.lua`
**Action**: modify.
- Add `DATA.kit` IDs to `RUK.TrackedIDs()`.
- Replace the plain `BAG_UPDATE_DELAYED` handler:

```lua
local lastSig
RUK.On("BAG_UPDATE_DELAYED", function()
  local c = RUK.Counts(RUK.TrackedIDs()); local t = {}
  for _, id in ipairs(RUK.TrackedIDs()) do t[#t + 1] = c[id] or 0 end
  local sig = table.concat(t, ",")
  if sig ~= lastSig then lastSig = sig; RUK.Refresh() end
end)
```

- In the refresher: `if (counts[DATA.kit.tea] or 0) > 0 then RUK.char.teaSeen = true end`. Add `teaSeen = false` to `CHAR_DEFAULTS`.

#### 4. Orbit buttons, core badge, visibility
**File**: `RogueUtilityKit/UI.lua`
**Action**: modify. Add an init after the ring init:

```lua
table.insert(RUK.inits, function()
  local tea = RUK.OrbitButton("Tea", true)
  tea:SetAttribute("type", "item"); tea:SetAttribute("item", "item:" .. RUK.DATA.kit.tea)
  tea.icon:SetTexture(C_Item.GetItemIconByID(RUK.DATA.kit.tea) or "Interface\\Icons\\INV_Drink_Milk_05")
  local p = RUK.OrbitButton("Poisons", true)
  p.icon:SetTexture("Interface\\Icons\\Trade_BrewPoison")
  if RUK.CONST.poisonsForm == "cast" then p:SetAttribute("type", "macro"); p:SetAttribute("macrotext", "/cast Poisons")
  else p:SetScript("PostClick", function() C_TradeSkillUI.OpenTradeSkill(RUK.CONST.poisonsSkillLine) end) end
  local fl = RUK.OrbitButton("Flash", false) -- count only
  fl.icon:SetTexture(C_Item.GetItemIconByID(RUK.DATA.kit.flash) or "Interface\\Icons\\INV_Misc_Powder_Purple")
  RUK.AttachTooltip(tea, function() GameTooltip:SetItemByID(RUK.DATA.kit.tea) end)
  RUK.AttachTooltip(p, function() GameTooltip:AddLine("Open Poisons") end)
  RUK.AttachTooltip(fl, function() GameTooltip:SetItemByID(RUK.DATA.kit.flash) end)
  RUK.AttachTooltip(RUK.ring.core, function() RUK.KitTooltip() end)
  RUK.LayoutRing()
  RUK.On("MODIFIER_STATE_CHANGED", RUK.ApplyVisibility)
  RUK.On("PLAYER_REGEN_DISABLED", function() RUK.ring.wasShown = RUK.ring:IsShown() end)
end)
```

**Kit refresher** (add after `UpdateCoats` in `refreshers`):
1. Build `state` from `RUK.coats` statuses, `counts`, `RUK.char.pref`, `RUK.char.teaSeen` and `RUK.skill` (nil until Phase 5).
2. Call `local list, fails = RUK.KitCheck(state, opts)`, where `opts = { spare = db.spare, flash = db.flash, blinding = db.blinding, kit = DATA.kit, poisons = DATA.poisons }`.
3. Store `RUK.kit = list`.
4. Core badge:
   - `fails == 0`: `core.count:SetText("")`, then `core.icon:SetVertexColor(0.4, 1, 0.4)`.
   - otherwise: `SetText(fails)`, then `SetVertexColor(1, 0.6, 0.2)`.
   - in grace: neutral, `SetVertexColor(1, 1, 1)` and text `""`.
5. `RUK.SetAlert(core, fails > 0)`.
6. Tea and Flash counts. Tea is desaturated at 0.
7. Call `RUK.ApplyVisibility()`.

```lua
local MODS = { alt = IsAltKeyDown, ctrl = IsControlKeyDown, shift = IsShiftKeyDown }
function RUK.ApplyVisibility()
  if not RUK.ring or InCombatLockdown() then return end
  local peekFn = MODS[RUK.db.peek]
  local want = RUK.RingVisible(RUK.kitFails or 0, peekFn and peekFn() or false, RUK.db.always, false, RUK.ring:IsShown())
  if want ~= RUK.ring:IsShown() then RUK.ring:SetShown(want) end
end
```

- **Hiding.** `ring:Hide()` hides every child button, so mouse input is off with it. There's no alpha trick.
- **Kit tooltip.** `RUK.KitTooltip()` prints each `RUK.kit` entry, green when ok and red when failing, then "Shift-drag: move" and "/ruk config".
- **DEFAULTS additions:** `spare = 2, flash = 2, blinding = 1, always = false, peek = "alt"`.

#### 5. Settings + slash
**Files**: `RogueUtilityKit/Settings.lua`, `RogueUtilityKit/Core.lua`
**Action**: modify. Add a **Warnings** section:
- Dropdowns with these radio values:
  - warn minutes: 3, 5, 10;
  - warn charges: 0 (off), 10, 20, 30;
  - spare poisons: 1, 2, 5;
  - Flash Powder: 1, 2, 5;
  - Blinding Powder: 1, 2, 5.
- A **Ring** section:
  - "Always show" check;
  - peek modifier dropdown: Alt, Ctrl, Shift, none;
  - "Lock frames" check;
  - "Sound on alert" check.

Slash branches:

```lua
elseif cmd == "set" then -- /ruk set <warnMin|warnCharges|spare|flash|blinding> <n>
  local k, n = (rest or ""):match("^(%a+)%s+(%d+)$")
  local OK = { warnmin = "warnMin", warncharges = "warnCharges", spare = "spare", flash = "flash", blinding = "blinding" }
  if OK[k] then RUK.db[OK[k]] = tonumber(n); RUK.Refresh() else RUK.Print("/ruk set warnmin||warncharges||spare||flash||blinding <n>") end
elseif cmd == "always" then RUK.db.always = not RUK.db.always; RUK.Refresh()
elseif cmd == "peek" then if rest == "alt" or rest == "ctrl" or rest == "shift" or rest == "none" then RUK.db.peek = rest end
elseif cmd == "lock" then RUK.db.locked = not RUK.db.locked
elseif cmd == "sound" then RUK.db.sound = not RUK.db.sound
elseif cmd == "reset" then if InCombatLockdown() then RUK.Print("not in combat") else RUK.db.frames = {}; RUK.MakeMovable(RUK.ring, "ring", 0, -200) end
```

Note that slash args are lowercased, so the `set` keys are matched in lowercase.

#### 6. Tests
**File**: `RogueUtilityKit/tests/run.lua`
**Action**: modify. Add a `-- Phase 4` block:

```lua
local K = RUK.DATA.kit
local function S(counts, extra) local s = { status = { mh = "ok", oh = "ok" }, counts = counts, pref = { mh = { family = "instant" }, oh = { family = "deadly" } }, teaSeen = false }
  for k, v in pairs(extra or {}) do s[k] = v end; return s end
local O = { spare = 2, flash = 2, blinding = 1, kit = K, poisons = RUK.DATA.poisons }
local full = { [8928] = 2, [8985] = 2, [K.flash] = 2, [K.blinding] = 1, [K.tools] = 1 }
local _, f = RUK.KitCheck(S(full), O); eq(f, 0, "kit full")
_, f = RUK.KitCheck(S({ [8985] = 2, [K.flash] = 2, [K.blinding] = 1, [K.tools] = 1 }), O); eq(f, 1, "kit missing mh spare")
local l = RUK.KitCheck(S({ [8928] = 2, [8985] = 2, [K.flash] = 2, [K.fadeleaf] = 3, [K.tools] = 1 }), O)
local hint; for _, e in ipairs(l) do if e.key == "blinding" then hint = e.text end end
eq(hint:find("Fadeleaf") ~= nil, true, "fadeleaf hint")
_, f = RUK.KitCheck(S(full, { teaSeen = true }), O); eq(f, 1, "tea nag after seen")
_, f = RUK.KitCheck(S(full, { status = { mh = "low", oh = "skip" } }), O); eq(f, 1, "low coat + skip oh")
_, f = RUK.KitCheck(S(full, { skill = { level = 100, max = 300 } }), O); eq(f, 0, "skill is info only")
eq(RUK.RingVisible(0, false, false, false, true), false, "hide when kitted")
eq(RUK.RingVisible(1, false, false, false, false), true, "show on fail")
eq(RUK.RingVisible(0, true, false, false, false), true, "peek")
eq(RUK.RingVisible(3, false, false, true, false), false, "combat keeps hidden")
eq(RUK.RingVisible(0, false, false, true, true), true, "combat keeps shown")
```

### Verification
#### Automated
- [x] `lua RogueUtilityKit/tests/run.lua` prints `all tests passed`.
- [x] The lint script shows no errors.
- [x] Deploy succeeds.
- Implementation notes:
  - **Kit lines are gated on the spell being known.** Flash Powder needs Vanish (1856/1857), Blinding Powder needs Blind (2094), Thieves' Tools needs Pick Lock (1804). The check uses `C_SpellBook.IsSpellKnown`, falling back to `IsPlayerSpell`. Without the gate, a level-27 rogue with no Blind would never see the ring hide.
  - **A "stone" coat status is not a kit failure**, matching the alert.
  - The `wasShown` combat handler was dropped: `ApplyVisibility` simply does nothing in combat.
  - Settings gained a "Reset position" button.

#### Manual
- [x] Fully kitted: the ring is hidden. Hold Alt: it appears. Release Alt: it hides.
- [x] Bank your Flash Powder until under 2: the ring appears, the core shows `1`, and the tooltip lists the failing line in red.
- [x] While hidden, click where a button would be: nothing happens.
- [x] Ring visible, enter combat: it stays put and visible. Ring hidden, enter combat: it stays hidden, and the coat alert still pulses if a coat drops.
- [x] Tea button uses Thistle Tea. Poisons button opens the Poisons window.
- [x] `/ruk always` keeps the ring visible.
  (User confirmed "Works", 2026-11-29.)

---

## Phase 5: Lockpicking line + lockbox button

### Changes

#### 1. Data
**File**: `RogueUtilityKit/Data.lua`
**Action**: modify.

```lua
-- third-party: GogoLoot lockbox table (MIT), cross-checked against ConquestCapped's Forever lockpicking guide.
-- These are Classic values; the Forever database shows placeholders. Check each against an in-game tooltip.
RUK.DATA.lockboxes = {
  [4632] = 1, [4633] = 25, [4634] = 70, [4636] = 125, [4637] = 175, [4638] = 225, [5758] = 225, [5759] = 225, [5760] = 225,
  [16882] = 1, [16883] = 70, [16884] = 175, [16885] = 250,
  [6354] = 1, [6355] = 70, [13875] = 175, [13918] = 250, [12033] = 275,
  [6712] = 1, -- Practice Lock: seen in game (probe R6)
}
```

#### 2. Logic
**File**: `RogueUtilityKit/Logic.lua`
**Action**: modify.

```lua
-- items = { {id, bag, slot}, ... }; returns pick (lowest req <= skill) or nil, and the lowest req above skill
function RUK.PickBox(items, boxes, skill)
  local pick, nextReq
  for _, it in ipairs(items) do
    local req = boxes[it.id]
    if req then
      if req <= skill then if not pick or req < boxes[pick.id] then pick = it end
      elseif not nextReq or req < nextReq then nextReq = req end
    end
  end
  return pick, nextReq
end
function RUK.LockText(skill, nextReq)
  if not skill then return "" end
  local s = "Lockpicking " .. skill.level .. "/" .. skill.max
  if nextReq then s = s .. " · next box needs " .. nextReq end
  return s
end
function RUK.PickMacro(form, item)
  if not item then return nil end
  if form == "macro" then return "/cast Pick Lock\n/use " .. item.bag .. " " .. item.slot end
  return "/cast Pick Lock"
end
```

#### 3. Skill read + lockbox button
**File**: `RogueUtilityKit/Coats.lua`
**Action**: modify. The read chain follows the order Lockbox Sparkles uses.

```lua
function RUK.ReadSkill()
  local ok, info = pcall(function() return C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID and C_SkillInfo.GetSkillLineInfoByID(RUK.CONST.lockSkillLine) end)
  if ok and type(info) == "table" then
    local lv, mx = info.skillLevel or info.skillRank, info.maxSkillLevel or info.skillMaxRank
    if lv and mx and not RUK.Secret(lv) then return { level = lv, max = mx } end
  end
  for i = 1, (GetNumSkillLines and GetNumSkillLines() or 0) do
    local name, _, _, rank, _, _, max = GetSkillLineInfo(i)
    if name and not RUK.Secret(name) and name:lower():find("lockpick") then return { level = rank, max = max } end
  end
end
function RUK.BagBoxes()
  local out = {}
  for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
    for slot = 1, C_Container.GetContainerNumSlots(bag) do
      local id = C_Container.GetContainerItemID(bag, slot)
      if id and RUK.DATA.lockboxes[id] then out[#out + 1] = { id = id, bag = bag, slot = slot } end
    end
  end
  return out
end
```

Use the real field names recorded in `probe-results.md` (R5) for `skillLevel` and `maxSkillLevel`, and keep the fallbacks.

- **Events and tracking.** `SKILL_LINES_CHANGED` triggers `RUK.Refresh`. Add the lockbox IDs to `TrackedIDs()` so bag changes refresh.
- **Refresher additions:**
  1. Set `RUK.skill = RUK.ReadSkill()`.
  2. Call `local pick, nextReq = RUK.PickBox(RUK.BagBoxes(), DATA.lockboxes, RUK.skill and RUK.skill.level or 0)`.
  3. `ring.line2:SetText(RUK.LockText(RUK.skill, nextReq))`.
  4. Lockbox button: `icon` is the box's icon, or `INV_Misc_Lockbox_1`. Desaturate it when there's no pick. If out of combat, `SetAttribute("macrotext", RUK.PickMacro(RUK.CONST.pickForm, pick))`.
  5. Pass `RUK.skill` into the `KitCheck` state.
- **Lockbox button**, in the init in `UI.lua` before `LayoutRing`:
  - `local lb = RUK.OrbitButton("Lockbox", true); lb:SetAttribute("type", "macro")`.
  - Tooltip, in order:
    1. the bag item via `GameTooltip:SetBagItem(bag, slot)` when there's a pick, else "No lockbox you can open";
    2. "Click: Pick Lock";
    3. when `pickForm == "cast"`, "then click the box in your bags".

#### 4. Tests
**File**: `RogueUtilityKit/tests/run.lua`
**Action**: modify. Add a `-- Phase 5` block:

```lua
local B = RUK.DATA.lockboxes
local items = { { id = 4638, bag = 0, slot = 1 }, { id = 4634, bag = 1, slot = 2 }, { id = 16885, bag = 2, slot = 3 } }
local pk, nx = RUK.PickBox(items, B, 200); eq(pk.id, 4634, "pick lowest openable"); eq(nx, 225, "next req")
pk, nx = RUK.PickBox(items, B, 10); eq(pk, nil, "none openable"); eq(nx, 70, "next req low")
pk, nx = RUK.PickBox({}, B, 300); eq(pk, nil, "empty bags"); eq(nx, nil, "no next")
eq(RUK.LockText({ level = 212, max = 250 }, 225), "Lockpicking 212/250 · next box needs 225", "lock text")
eq(RUK.LockText(nil), "", "lock text no skill")
eq(RUK.PickMacro("macro", { bag = 1, slot = 2 }), "/cast Pick Lock\n/use 1 2", "pick macro")
eq(RUK.PickMacro("cast", { bag = 1, slot = 2 }), "/cast Pick Lock", "pick cast")
eq(RUK.PickMacro("macro", nil), nil, "pick none")
```

### Verification
#### Automated
- [x] `lua RogueUtilityKit/tests/run.lua` prints `all tests passed`.
- [x] The lint script shows no errors.
- [x] Deploy succeeds.
- Implementation notes:
  - **`ReadSkill`** uses the probe-confirmed `rank` / `maxRank` fields from `C_SkillInfo` (`GetSkillLineInfoByID(633)`, then a scan matching `skillID == 633`), not the classic globals.
  - **`BagBoxes`** only counts boxes whose tooltip still has the `LOCKED` line (probe R7), so boxes that are already picked are skipped.
  - **Rescan after casts.** A picked box doesn't change bag counts, so `UNIT_SPELLCAST_SUCCEEDED` (player, out of combat) triggers a refresh.
  - **Practice Lock 6712** is added at skill 1.

#### Manual
- [x] Line 2 shows `Lockpicking N/M`.
- [x] With a box in bags at or below your skill, the Lockbox button lights up. Clicking it picks the box, or with `pickForm = "cast"`, casts Pick Lock and you click the box.
- [ ] After a skill-up, line 2 updates. (Not testable at 135/135 cap.)
- [x] The core tooltip shows the Lockpicking info line, and the ring stays hidden because skill is never a failure.
  (User confirmed "Works", 2026-11-29.)

---

## Phase 6: Bindings, docs, release `ruk-v0.1.0`

### Changes

#### 1. Bindings
**File**: `RogueUtilityKit/Bindings.xml`
**Action**: create. It loads by folder convention and is not listed in the toc, the same as `WarlockCombatKit/Bindings.xml`.

```xml
<Bindings>
  <Binding name="CLICK RUKCoat_mh:LeftButton" header="RUK" category="ADDONS"/>
  <Binding name="CLICK RUKCoat_oh:LeftButton" category="ADDONS"/>
  <Binding name="CLICK RUKLockbox:LeftButton" category="ADDONS"/>
  <Binding name="CLICK RUKTea:LeftButton" category="ADDONS"/>
  <Binding name="CLICK RUKPoisons:LeftButton" category="ADDONS"/>
</Bindings>
```

In `UI.lua`, at file top, as in `WarlockCombatKit/Actions.lua:3-4`:

```lua
BINDING_HEADER_RUK = "Rogue Utility Kit"
_G["BINDING_NAME_CLICK RUKCoat_mh:LeftButton"] = "Coat main hand"
_G["BINDING_NAME_CLICK RUKCoat_oh:LeftButton"] = "Coat off hand"
_G["BINDING_NAME_CLICK RUKLockbox:LeftButton"] = "Pick lockbox"
_G["BINDING_NAME_CLICK RUKTea:LeftButton"] = "Thistle Tea"
_G["BINDING_NAME_CLICK RUKPoisons:LeftButton"] = "Open Poisons"
```

Add `BINDING_HEADER_RUK` to `.luacheckrc` globals.

#### 2. Minimap button
**File**: `RogueUtilityKit/Settings.lua`
**Action**: modify. Copy the init from `WarlockUtilityKit/Settings.lua:85-122`, with these changes:
- name `RUKMinimapButton`;
- icon `Interface\Icons\Ability_Rogue_DualWeild`;
- `RUK.db.minimapAngle`;
- left and right click both run `RUK.ToggleSettings()`;
- tooltip "Rogue Utility Kit", then "Click: settings   Drag: move".

#### 3. TOC version
**File**: `RogueUtilityKit/RogueUtilityKit.toc`
**Action**: modify. Set `## Version: 0.1.0`. The final file list is `Data.lua, Logic.lua, Core.lua, UI.lua, Coats.lua, Settings.lua, Probe.lua`.

#### 4. Workflow
**File**: `.github/workflows/package-ruk.yml`
**Action**: create. Copy `.github/workflows/package-wuk.yml` and replace:
- `Warlock Utility Kit` with `Rogue Utility Kit`;
- `WarlockUtilityKit` with `RogueUtilityKit`, in paths, tests, toc, zip and the `-x` exclude;
- `package-wuk.yml` with `package-ruk.yml`;
- `wuk-v` with `ruk-v`.

#### 5. Docs site + root README
**Files**: `docs/index.html`, `README.md`
**Action**: modify.
- `docs/index.html:88-94`: add `{ dir: "RogueUtilityKit", prefix: "ruk" },` on its own line in `ADDONS`.
- `README.md:7-11`: add `- [Rogue Utility Kit](RogueUtilityKit/) — poison coats per hand, kit check, Thistle Tea and lockbox buttons for rogues (`ruk-v` releases).`

#### 6. Addon README + CHANGELOG
**File**: `RogueUtilityKit/README.md`
**Action**: create. Use the TackleBox section order: Install, The ring, Kit check, Coat buttons, Lockpicking, Slash commands, Probe, Notes, Data and credits, Development.
- **Install:** copy the folder to `World of Warcraft\_forever_\Interface\AddOns\`. Spell out the full path.
- **Slash commands:** list every `/ruk` subcommand from Phases 1–5.
- **Notes:**
  - poisons are bind-on-pickup since the 25 Nov 2026 hotfix, so the kit counts only your own stock;
  - poison names are learned the first time you apply each one through RUK;
  - lockbox skill values are Classic values until confirmed by tooltip.
- **Data and credits:**
  - GogoLoot lockbox skill table (MIT);
  - the skill-read approach from Lockbox Sparkles by jghost7 (MIT);
  - poison item IDs cross-checked against public databases.

**File**: `RogueUtilityKit/CHANGELOG.md`
**Action**: create, in the `TackleBox/CHANGELOG.md:1-12` format.

```markdown
# Changelog — Rogue Utility Kit
Versions match `## Version` in `RogueUtilityKit.toc`; each version is published as a `ruk-vX.Y.Z` GitHub release.

## [0.1.0] — <date of release>
### Added
- **Kit ring** hidden until something is missing (Alt to peek); kit badge lists every check.
- **Coat buttons** per hand: left-click best rank of your chosen poison, right-click your stone.
- **Coat watch** with time and charge thresholds, login grace and an in-combat alert.
- **Thistle Tea, Poisons window, Flash Powder** orbit buttons; **Lockpicking** line and **lockbox** button.
- `/ruk probe` diagnostics; key bindings; settings window and minimap button.
```

### Verification
#### Automated
- [x] `lua RogueUtilityKit/tests/run.lua` prints `all tests passed`.
- [x] The lint script shows no errors. (Its PERF hint flags the minimap button's drag-only OnUpdate, the same as WUK.)
- [x] `grep -n "RogueUtilityKit" docs/index.html README.md .github/workflows/package-ruk.yml` shows all three.
- [x] `sed -n 's/^## Version: *\([^[:space:]]*\).*/\1/p' RogueUtilityKit/RogueUtilityKit.toc` prints `0.1.0`.
- [x] Deploy succeeds.

#### Manual
- [x] Esc > Options > Keybindings > AddOns shows the "Rogue Utility Kit" header with 5 bindings. Bind the MH coat to a key, press it, and the main hand is coated.
- [x] The minimap button opens settings and can be dragged.
  (User confirmed "all work", 2026-11-29. Follow-up request: a poison-themed disc behind the ring, added as green rim + dark disc + turning poison swirl, with an orange rim while a kit check fails.)
- [ ] After the PR merges to `main`, the GitHub Actions "Package Rogue Utility Kit" job is green and release `ruk-v0.1.0` has the zip.
- [ ] The docs site lists Rogue Utility Kit with version 0.1.0.
