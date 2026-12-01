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
    keybind = { type = "group", order = 5, name = "Keybind", hidden = function() return not TB.HasBindAPI() end, args = {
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
  TB.profileOptions.order = 6
  LibStub("AceConfig-3.0"):RegisterOptionsTable("TackleBox", TB.OptionsTable)
  local dialog = LibStub("AceConfigDialog-3.0")
  pcall(dialog.AddToBlizOptions, dialog, "TackleBox", "TackleBox") -- Forever Settings panel unverified
end)
