local _, TB = ...

-- AceConfig get/set write the active profile (TB.db) directly; the /tb toggles write the same keys
local function Toggle(order, key, name, desc, after)
  return { type = "toggle", order = order, name = name, desc = desc,
    get = function() return TB.db[key] end, set = function(_, v) TB.db[key] = v; if after then after() end; TB.Refresh() end }
end
local function Pin(order, key, name)
  return { type = "toggle", order = order, name = name,
    get = function() return TB.db.pins[key] end, set = function(_, v) TB.db.pins[key] = v; TB.Pins.Refresh() end }
end
local function Section(order, name, args) return { type = "group", inline = true, order = order, name = name, args = args } end

-- two tabs: every setting in headed sections on one page, then profiles
function TB.OptionsTable()
  return { type = "group", name = "TackleBox", childGroups = "tab", args = {
    settings = { type = "group", order = 1, name = "Settings", args = {
      panel = Section(1, "Panel", {
        shown = Toggle(1, "shown", "Show panel"),
        expanded = Toggle(2, "expanded", "Expanded", "Tabs and list instead of the compact header"),
        locked = Toggle(3, "locked", "Lock position", "Stops shift-drag from moving the panel and bar"),
        reset = { type = "execute", order = 4, name = "Reset position", func = function() wipe(TB.db.frames); TB.PlaceDock() end },
      }),
      bobber = Section(2, "Bobber", {
        bobberMarker = Toggle(1, "bobberMarker", "Ring on my bobber", "A pulsing gold ring on your bobber while the line is out", TB.ApplyLeases),
        splashBoost = Toggle(2, "splashBoost", "Louder splash", "While you fish: sound effects up, music and ambience off. Your volumes come back 10 seconds after the last cast", TB.ApplyLeases),
      }),
      alerts = Section(3, "Alerts", {
        detect = Toggle(1, "detect", "Pool alerts", "Say when you hover or soft-target a fishing pool"),
        lureAlert = Toggle(2, "lureAlert", "Lure expired"),
        flash = Toggle(3, "flash", "Screen flash", "Flash the screen edge with pool and lure alerts"),
      }),
      pins = Section(4, "Learned pools", {
        map = Pin(1, "map", "World map"),
        minimap = Pin(2, "minimap", "Minimap"),
      }),
      lure = Section(5, "Lure button", {
        lureMode = { type = "select", order = 1, name = "", width = "double",
          values = { missing = "Only when no lure is on the pole", always = "Always (click reapplies)" },
          get = function() return TB.db.lureMode end, set = function(_, v) TB.db.lureMode = v; TB.Refresh() end },
      }),
      keybind = Section(6, "One-key cast", {
        hint = { type = "description", order = 1, fontSize = "small",
          name = "Casts Fishing; while the line is out the same key reels in. Needs Enable Interact Key in the game's options." },
        castKey = { type = "keybinding", order = 2, name = "",
          hidden = function() return not TB.HasBindAPI() end,
          disabled = function() return InCombatLockdown() end,
          get = function() return TB.db.castKey or "" end,
          set = function(_, v)
            if InCombatLockdown() then return TB.Print("can't change the cast key in combat") end
            TB.db.castKey = TB.NormalizeKey(v); TB.BindCast(); TB.ApplyLeases()
          end },
      }),
    } },
    profiles = TB.profileOptions,
  } }
end

-- the dialog lives in a TackleBox-skinned window (sea fill, rope edge, fishing portrait) instead of AceGUI's stock frame
local win
local function Window()
  if win then return win end
  local T = TB.THEME
  win = CreateFrame("Frame", "TBConfig", UIParent, "BackdropTemplate")
  win:SetSize(460, 600); win:SetPoint("CENTER"); win:SetFrameStrata("DIALOG"); win:SetToplevel(true)
  TB.Skin(win, 16)
  win:EnableMouse(true); win:SetMovable(true); win:SetClampedToScreen(true); win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", win.StartMoving); win:SetScript("OnDragStop", win.StopMovingOrSizing)
  table.insert(UISpecialFrames, "TBConfig") -- Esc closes it

  local band = win:CreateTexture(nil, "BACKGROUND", nil, 1)
  band:SetPoint("TOPLEFT", 4, -4); band:SetPoint("TOPRIGHT", -4, -4); band:SetHeight(52)
  band:SetColorTexture(1, 1, 1, 1)
  band:SetGradient("VERTICAL", CreateColor(T.shallows[1], T.shallows[2], T.shallows[3], 0), CreateColor(T.shallows[1], T.shallows[2], T.shallows[3], 0.35))

  local icon = win:CreateTexture(nil, "ARTWORK")
  icon:SetSize(32, 32); icon:SetPoint("TOPLEFT", 14, -12); icon:SetTexture("Interface\\Icons\\Trade_Fishing")
  local mask = win:CreateMaskTexture()
  mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
  mask:SetAllPoints(icon); icon:AddMaskTexture(mask)

  local title = win:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, 0); title:SetText("TackleBox")
  TB.TitleFont(title); title:SetTextColor(T.sand[1], T.sand[2], T.sand[3])
  local sub = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3); sub:SetText("Settings")
  sub:SetTextColor(T.foam[1], T.foam[2], T.foam[3], 0.7)

  local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -4, -4)
  win:SetScript("OnHide", function() if win.group then win.group.noAutoHeight = nil; win.group:Release(); win.group = nil end end)
  win:Hide()
  return win
end

function TB.OpenConfig()
  local w = Window()
  if w:IsShown() then w:Hide(); return end -- minimap right-click and /tb config toggle it
  local g = LibStub("AceGUI-3.0"):Create("SimpleGroup")
  g:SetLayout("Fill")
  g.noAutoHeight = true -- else SimpleGroup grows to its content and runs off the window bottom
  g.frame:SetParent(w); g.frame:SetFrameStrata("DIALOG")
  g:SetPoint("TOPLEFT", w, "TOPLEFT", 10, -60)
  g:SetWidth(w:GetWidth() - 20); g:SetHeight(w:GetHeight() - 70)
  g.frame:Show()
  w.group = g
  w:Show()
  LibStub("AceConfigDialog-3.0"):Open("TackleBox", g) -- custom container: AceConfigDialog re-renders it after each change
end

table.insert(TB.inits, function()
  TB.profileOptions = LibStub("AceDBOptions-3.0"):GetOptionsTable(TB.adb)
  TB.profileOptions.order = 2
  LibStub("AceConfig-3.0"):RegisterOptionsTable("TackleBox", TB.OptionsTable)
  local dialog = LibStub("AceConfigDialog-3.0")
  pcall(dialog.AddToBlizOptions, dialog, "TackleBox", "TackleBox") -- Forever Settings panel unverified
end)
