local ADDON, WUK = ...

WUK.inits, WUK.refreshers = {}, {}
WUK.counts = { shard = 0, healthstone = 0, soulstone = 0, spellstone = 0, firestone = 0, ids = {}, slots = {} }
WUK.known = {}

function WUK.Secret(v) return issecretvalue ~= nil and issecretvalue(v) end
function WUK.Print(msg) print("|cff9482c9WUK|r " .. msg) end

local events, handlers = CreateFrame("Frame"), {}
function WUK.On(event, fn)
  if not handlers[event] then handlers[event] = {}; events:RegisterEvent(event) end
  table.insert(handlers[event], fn)
end
events:SetScript("OnEvent", function(_, event, ...)
  for _, fn in ipairs(handlers[event]) do fn(...) end
end)

local DEFAULTS = { locked = false, shown = true, frames = {}, icons = {}, minimapAngle = 220, dockViewers = false, spin = true, collapse = true }
local CHAR_DEFAULTS = { pet = "imp" }

WUK.On("ADDON_LOADED", function(name)
  if name ~= ADDON then return end
  -- nil-safe: the Forever beta loader bug can leave these nil every session
  WarlockUtilityKitDB = WUK.MergeDefaults(WarlockUtilityKitDB, DEFAULTS)
  WarlockUtilityKitCharDB = WUK.MergeDefaults(WarlockUtilityKitCharDB, CHAR_DEFAULTS)
  WUK.db, WUK.char = WarlockUtilityKitDB, WarlockUtilityKitCharDB
end)

function WUK.ScanBags()
  local c = { shard = 0, healthstone = 0, soulstone = 0, spellstone = 0, firestone = 0, ids = {}, slots = {} }
  for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do -- 5 = extra slot (soul bag on Forever)
    for slot = 1, C_Container.GetContainerNumSlots(bag) do
      local info = C_Container.GetContainerItemInfo(bag, slot)
      local kind = info and WUK.ClassifyItem(info.itemName or C_Item.GetItemInfo(info.itemID))
      if kind then
        c[kind] = c[kind] + (info.stackCount or 1)
        c.ids[kind] = c.ids[kind] or info.itemID
        c.slots[kind] = c.slots[kind] or { bag, slot }
      end
    end
  end
  return c
end

-- Classic-era ranked stone spells have distinct names: highest rank first, first known wins.
-- Same-name ranked spells (Demon Armor) cast their highest rank via /cast Name.
local SPELLS = {
  armor = { "Demon Armor", "Demon Skin" },
  detect = { "Detect Greater Invisibility", "Detect Invisibility", "Detect Lesser Invisibility" },
  imp = { "Summon Imp" }, voidwalker = { "Summon Voidwalker" },
  succubus = { "Summon Succubus" }, incubus = { "Summon Incubus" }, felhunter = { "Summon Felhunter" },
  soullink = { "Soul Link" }, ritual = { "Ritual of Summoning" },
  healthstone = { "Create Healthstone (Major)", "Create Healthstone (Greater)", "Create Healthstone",
                  "Create Healthstone (Lesser)", "Create Healthstone (Minor)" },
  soulstone = { "Create Soulstone (Major)", "Create Soulstone (Greater)", "Create Soulstone",
                "Create Soulstone (Lesser)", "Create Soulstone (Minor)" },
  spellstone = { "Create Spellstone (Major)", "Create Spellstone (Greater)", "Create Spellstone" },
  firestone = { "Create Firestone (Major)", "Create Firestone (Greater)", "Create Firestone",
                "Create Firestone (Lesser)" },
  curseshadow = { "Curse of Shadow" },
  shadowward = { "Shadow Ward" }, unending = { "Unending Breath" },
  eye = { "Eye of Kilrogg" }, sense = { "Sense Demons" },
  banish = { "Banish" }, howl = { "Howl of Terror" },
  felguard = { "Summon Felguard" }, inferno = { "Inferno" }, doom = { "Ritual of Doom" }, feldom = { "Fel Domination" },
}

local function SpellbookNames()
  local names = {}
  if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines then
    local bank = Enum.SpellBookSpellBank.Player
    for i = 1, C_SpellBook.GetNumSpellBookSkillLines() do
      local line = C_SpellBook.GetSpellBookSkillLineInfo(i)
      for j = line.itemIndexOffset + 1, line.itemIndexOffset + line.numSpellBookItems do
        local n = C_SpellBook.GetSpellBookItemName(j, bank)
        if n then names[n] = true end
      end
    end
  else -- Classic-style spellbook, in case Forever kept it
    for t = 1, GetNumSpellTabs() do
      local _, _, offset, num = GetSpellTabInfo(t)
      for j = offset + 1, offset + num do
        local n = GetSpellBookItemName(j, "spell")
        if n then names[n] = true end
      end
    end
  end
  return names
end

function WUK.ScanSpells()
  local names, known = SpellbookNames(), {}
  for key, list in pairs(SPELLS) do
    for _, n in ipairs(list) do if names[n] then known[key] = n; break end end
  end
  WUK.known = known
end

WUK.buffCache = {}
function WUK.ReadPlayerBuffs()
  if InCombatLockdown() then return WUK.buffCache end -- player aura reads error in combat on Forever; PLAYER_REGEN_ENABLED re-reads
  local set = {}
  for i = 1, 40 do
    local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
    if not ok then return WUK.buffCache end
    if not a then break end
    local n = a.name
    if n and not WUK.Secret(n) then set[n] = true end
  end
  WUK.buffCache = set
  return set
end

function WUK.PetFamily()
  if not UnitExists("pet") then return nil end
  local fam = UnitCreatureFamily("pet")
  if not fam or WUK.Secret(fam) then return nil end
  return fam:lower()
end

function WUK.GroupUnits()
  local u = {}
  if IsInRaid() then for i = 1, GetNumGroupMembers() do u[#u + 1] = "raid" .. i end
  else for i = 1, GetNumSubgroupMembers() do u[#u + 1] = "party" .. i end end
  return u
end

function WUK.UnitFull(unit)
  local n, realm = UnitName(unit)
  if not n or WUK.Secret(n) then return nil end
  return Ambiguate((realm and realm ~= "") and (n .. "-" .. realm) or n, "none")
end

function WUK.GroupWarlocks()
  local me = UnitName("player")
  local list = { me }
  for _, u in ipairs(WUK.GroupUnits()) do
    local n, class = WUK.UnitFull(u), select(2, UnitClass(u)) -- classFilename is never secret
    if n and n ~= me and class == "WARLOCK" then list[#list + 1] = n end
  end
  table.sort(list)
  return list
end

function WUK.Refresh()
  if not WUK.active then return end
  WUK.counts = WUK.ScanBags()
  for _, fn in ipairs(WUK.refreshers) do fn() end
end

WUK.On("PLAYER_LOGIN", function()
  local _, class = UnitClass("player")
  if class ~= "WARLOCK" then return end
  WUK.active = true
  WUK.ScanSpells()
  for _, init in ipairs(WUK.inits) do init() end
  WUK.Refresh()
end)
WUK.On("BAG_UPDATE_DELAYED", WUK.Refresh)
WUK.On("PLAYER_REGEN_ENABLED", WUK.Refresh)
WUK.On("SPELLS_CHANGED", function() if WUK.active then WUK.ScanSpells(); WUK.Refresh() end end)
WUK.On("UNIT_AURA", function(u) if u == "player" then WUK.Refresh() end end)
WUK.On("UNIT_PET", function(u) if u == "player" then WUK.Refresh() end end)

WUK.On("UNIT_SPELLCAST_SENT", function(unit, target)
  if unit == "player" then WUK.lastCastTarget = (target and not WUK.Secret(target) and target ~= "") and target or nil end
end)
function WUK.SpellName(spellID)
  if not spellID or WUK.Secret(spellID) then return nil end
  local info = C_Spell.GetSpellInfo(spellID)
  return info and info.name
end

local PROBE_SPELLS = { "Curse of Agony", "Curse of Doom", "Bane of Agony", "Bane of Doom", "Corruption", "Immolate",
  "Curse of the Elements", "Curse of Recklessness", "Curse of Shadow", "Banish" }

-- prints in-game facts about secrets/lockdown; output gets pasted back for v3 timer planning
function WUK.Probe()
  local function P(k, v) WUK.Print(k .. ": " .. tostring(v)) end
  local function S(v) if WUK.Secret(v) then return "SECRET" end return tostring(v) end
  local inInst, kind = IsInInstance()
  P("instance", tostring(inInst) .. " " .. tostring(kind))
  P("pet family", UnitExists("pet") and S(UnitCreatureFamily("pet")) or "none")
  P("combat", InCombatLockdown())
  P("chat lockdown", C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() or "n/a")
  P("ritual", WUK.known.ritual or "not known")
  for _, n in ipairs(PROBE_SPELLS) do
    local ok, lvl = pcall(function() return C_Secrets.GetSpellAuraSecrecy(n) end) -- C_Secrets may be absent
    P("secrecy " .. n, ok and S(lvl) or "n/a")
  end
  -- Blizzard Cooldown Manager ("Essential Cooldowns"): can addons reach it?
  local CV = C_CooldownViewer
  P("C_CooldownViewer", CV ~= nil)
  P("cooldownViewerEnabled", C_CVar and C_CVar.GetCVar("cooldownViewerEnabled") or "n/a")
  if CV then
    local okA, avail = pcall(CV.IsCooldownViewerAvailable)
    P("viewer available", okA and S(avail) or "n/a")
    for cat, label in pairs({ [0] = "Essential", [1] = "Utility", [2] = "TrackedBuff", [3] = "TrackedBar" }) do
      local okS, ids = pcall(CV.GetCooldownViewerCategorySet, cat)
      if okS and ids and not WUK.Secret(ids) then
        local names = {}
        for _, id in ipairs(ids) do
          local okI, info = pcall(CV.GetCooldownViewerCooldownInfo, id)
          local sid = okI and info and info.spellID
          names[#names + 1] = (sid and not WUK.Secret(sid)) and (WUK.SpellName(sid) or tostring(sid)) or "?"
        end
        P("  " .. label, #ids .. ": " .. table.concat(names, ", "))
      else
        P("  " .. label, okS and "SECRET/nil" or ("error: " .. tostring(ids)))
      end
    end
  end
  for _, f in ipairs({ "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer", "BuffBarCooldownViewer" }) do
    local frame = _G[f]
    P("frame " .. f, frame and ("shown=" .. S(frame:IsShown()) .. " children=" .. S(select("#", frame:GetChildren()))) or "missing")
  end
  -- bags: what the client returns per bag/slot (soul shard bag debugging)
  P("NUM_BAG_SLOTS", NUM_BAG_SLOTS)
  P("NUM_TOTAL_EQUIPPED_BAG_SLOTS", NUM_TOTAL_EQUIPPED_BAG_SLOTS)
  P("Enum.BagIndex.ReagentBag", Enum.BagIndex and Enum.BagIndex.ReagentBag)
  P("GetItemCount(6265)", C_Item.GetItemCount(6265))
  for bag = -3, 12 do -- wide on purpose: find where the soul bag lives
    local n = C_Container.GetContainerNumSlots(bag) or 0
    local free, family = C_Container.GetContainerNumFreeSlots(bag)
    if n > 0 then P("bag " .. bag, "slots=" .. n .. " free=" .. tostring(free) .. " family=" .. tostring(family)) end
    for slot = 1, n do
      local info = C_Container.GetContainerItemInfo(bag, slot)
      if info and (info.itemID == 6265 or info.itemName == nil) then
        P("  " .. bag .. "/" .. slot, "id=" .. tostring(info.itemID) .. " name=" .. tostring(info.itemName)
          .. " getinfo=" .. tostring(info.itemID and C_Item.GetItemInfo(info.itemID)) .. " stack=" .. tostring(info.stackCount))
      end
    end
  end
  P("counts.shard", WUK.counts.shard)
  if not UnitExists("target") then return P("target", "none") end
  P("target hostile", UnitCanAttack("player", "target"))
  P("raid mark", S(GetRaidTargetIndex("target")))
  local ok, auras = pcall(C_UnitAuras.GetUnitAuras, "target", "HARMFUL|PLAYER")
  if not ok then return P("GetUnitAuras error", auras) end
  if not auras or WUK.Secret(auras) then return P("my debuffs", auras and "SECRET table" or "nil") end
  P("my debuffs", #auras)
  for _, a in ipairs(auras) do
    local okD, dur = pcall(C_UnitAuras.GetAuraDuration, "target", a.auraInstanceID)
    P("  aura", S(a.name) .. " id=" .. S(a.spellId) .. " exp=" .. S(a.expirationTime)
      .. " durationObj=" .. tostring(okD and dur ~= nil))
  end
end

SLASH_WARLOCKUTILITYKIT1 = "/wuk"
SlashCmdList.WARLOCKUTILITYKIT = function(msg)
  if not WUK.active then return WUK.Print("warlocks only") end
  local cmd, arg = (msg or ""):lower():match("^(%S*)%s*(.-)$")
  if InCombatLockdown() and (cmd == "show" or cmd == "hide") then return WUK.Print("not in combat") end
  if cmd == "show" or cmd == "hide" then WUK.db.shown = (cmd == "show"); WUK.ApplyShown()
  elseif cmd == "lock" then WUK.db.locked = not WUK.db.locked; WUK.Print(WUK.db.locked and "locked" or "unlocked")
  elseif cmd == "reset" then wipe(WUK.db.frames); WUK.Print("positions reset - /reload to apply")
  elseif cmd == "pet" and WUK.IsPet(arg) then
    WUK.char.pet = arg; WUK.Print("preferred pet: " .. arg); WUK.Refresh()
  elseif cmd == "config" then WUK.ToggleSettings()
  elseif cmd == "probe" then WUK.Probe()
  elseif cmd == "debug" then WUK.debug = not WUK.debug; WUK.Print("debug " .. (WUK.debug and "on" or "off"))
  elseif cmd == "board" then WUK.ToggleBoard()
  elseif cmd == "summon" then WUK.ToggleSummon()
  elseif cmd == "lead" then WUK.ClaimLead()
  elseif cmd == "dock" then
    if InCombatLockdown() then return WUK.Print("not in combat") end
    WUK.db.dockViewers = not WUK.db.dockViewers
    if WUK.db.dockViewers then WUK.ApplyDock(); WUK.Print("cooldown viewers docked under strip")
    else WUK.Print("undocked - /reload to restore the Edit Mode position") end
  elseif cmd == "spin" or cmd == "collapse" then
    if InCombatLockdown() then return WUK.Print("not in combat") end
    WUK.db[cmd] = not WUK.db[cmd]; WUK.Print("ring " .. cmd .. " " .. (WUK.db[cmd] and "on" or "off")); WUK.Refresh()
  else WUK.Print("/wuk config | board | summon | lead | dock | spin | collapse | show | hide | lock | reset | probe | debug | pet <" .. table.concat(WUK.PETS, "|") .. ">") end
end
