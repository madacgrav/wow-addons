local ADDON, RUK = ...
-- settings window; every option routes through the /ruk handler so there is one code path (WarlockUtilityKit/Settings.lua shape)
local win

local function Run(cmd) SlashCmdList.ROGUEUTILITYKIT(cmd) end

RUK.FAMILY_LABEL = { instant = "Instant", deadly = "Deadly", wound = "Wound", crippling = "Crippling", mindnumbing = "Mind-numbing" }
RUK.STONE_LABEL = { sharpening = "Sharpening stone", weight = "Weightstone" }

local function Check(parent, label, x, y, get, onClick)
  local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  cb:SetPoint("TOPLEFT", x, y)
  local text = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  text:SetPoint("LEFT", cb, "RIGHT", 4, 0); text:SetText(label)
  text:SetTextColor(unpack(RUK.THEME.text))
  cb:SetScript("OnClick", function(self) onClick(self:GetChecked()); self:SetChecked(get()) end)
  cb.Sync = function(self) self:SetChecked(get()) end
  return cb
end

-- Mainline 11.0+ menu API; options = ordered keys, labels = key -> text
local function Dropdown(parent, x, y, width, options, labels, get, set)
  local dd = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
  dd:SetWidth(width); dd:SetPoint("TOPLEFT", x, y)
  dd:SetupMenu(function(_, root)
    for _, key in ipairs(options) do
      root:CreateRadio(labels[key] or key, function() return get() == key end, function() set(key) end)
    end
  end)
  return dd
end

local function Build()
  win = CreateFrame("Frame", "RUKSettings", UIParent, "BackdropTemplate")
  win:SetSize(340, 570); win:SetFrameStrata("DIALOG")
  RUK.Skin(win, "Rogue Utility Kit", { close = true })
  RUK.MakeMovable(win, "settings", 280, 0, true)
  tinsert(UISpecialFrames, "RUKSettings") -- Escape closes it

  local checks, dds = {}, {}
  local y = -32
  for _, hand in ipairs({ "mh", "oh" }) do
    RUK.Header(win, hand == "mh" and "Main hand" or "Off hand", 16, y, 308)
    dds[#dds + 1] = Dropdown(win, 20, y - 20, 140, RUK.DATA.families, RUK.FAMILY_LABEL,
      function() return RUK.char.pref[hand].family end, function(v) Run("family " .. hand .. " " .. v) end)
    dds[#dds + 1] = Dropdown(win, 172, y - 20, 140, { "sharpening", "weight" }, RUK.STONE_LABEL,
      function() return RUK.char.pref[hand].stone end, function(v) Run("stone " .. hand .. " " .. v) end)
    checks[#checks + 1] = Check(win, "Don't warn (swap weapon)", 16, y - 48, function() return RUK.char.ignore[hand] end,
      function(on) if on ~= RUK.char.ignore[hand] then Run("ignore " .. hand) end end)
    y = y - 86
  end
  RUK.Header(win, "Stones", 16, y, 308)
  checks[#checks + 1] = Check(win, "Right-click applies a stone", 16, y - 14, function() return RUK.char.stoneOn end,
    function(on) if on ~= RUK.char.stoneOn then Run("stones") end end)
  y = y - 52

  -- warnings: preset values; /ruk set <key> <n> takes any number
  RUK.Header(win, "Warnings", 16, y, 308)
  local WARN = {
    { "warnmin", "warnMin", "Coat minutes", { 3, 5, 10 } },
    { "warncharges", "warnCharges", "Coat charges", { 0, 10, 20, 30 } },
    { "spare", "spare", "Spare poisons", { 1, 2, 5 } },
    { "flash", "flash", "Flash Powder", { 1, 2, 5 } },
    { "blinding", "blinding", "Blinding Powder", { 1, 2, 5 } },
  }
  -- label right-aligned against its dropdown, two columns, one row each
  local function Labeled(text, dd)
    local label = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("RIGHT", dd, "LEFT", -6, 0); label:SetText(text); label:SetTextColor(unpack(RUK.THEME.text))
    return label
  end
  for i, w in ipairs(WARN) do
    local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
    local labels = {}
    for _, n in ipairs(w[4]) do labels[n] = (n == 0 and "off") or tostring(n) end
    local dd = Dropdown(win, 104 + col * 156, y - 20 - row * 30, 60, w[4], labels,
      function() return RUK.db[w[2]] end, function(v) Run("set " .. w[1] .. " " .. v) end)
    Labeled(w[3], dd)
    dds[#dds + 1] = dd
  end
  y = y - 20 - 3 * 30 - 6

  RUK.Header(win, "Ring", 16, y, 308)
  checks[#checks + 1] = Check(win, "Always show", 16, y - 14, function() return RUK.db.always end,
    function(on) if on ~= RUK.db.always then Run("always") end end)
  checks[#checks + 1] = Check(win, "Sound on alert", 172, y - 14, function() return RUK.db.sound end,
    function(on) if on ~= RUK.db.sound then Run("sound") end end)
  checks[#checks + 1] = Check(win, "Lock frames", 16, y - 40, function() return RUK.db.locked end,
    function(on) if on ~= RUK.db.locked then Run("lock") end end)
  local peek = Dropdown(win, 260, y - 42, 70, { "alt", "ctrl", "shift", "none" },
    { alt = "Alt", ctrl = "Ctrl", shift = "Shift", none = "None" },
    function() return RUK.db.peek end, function(v) Run("peek " .. v) end)
  Labeled("Peek key", peek)
  dds[#dds + 1] = peek
  y = y - 72

  RUK.Header(win, "Lockpicking", 16, y, 308)
  checks[#checks + 1] = Check(win, "Map pins", 16, y - 14, function() return RUK.db.pins.map end,
    function(on) if on ~= RUK.db.pins.map then Run("pins map") end end)
  checks[#checks + 1] = Check(win, "Minimap pins", 172, y - 14, function() return RUK.db.pins.minimap end,
    function(on) if on ~= RUK.db.pins.minimap then Run("pins minimap") end end)
  local grey = Dropdown(win, 260, y - 42, 70, { 65, 80, 100 }, { [65] = "+65", [80] = "+80", [100] = "+100" },
    function() return RUK.db.greyOffset end, function(v) Run("set grey " .. v) end)
  Labeled("Pins grey at skill", grey)
  dds[#dds + 1] = grey

  RUK.Button(win, "Reset position", 130, function() Run("reset") end):SetPoint("BOTTOMLEFT", 16, 14)
  RUK.Button(win, "Lock window", 110, function() Run("picks") end):SetPoint("BOTTOMRIGHT", -16, 14)

  function win:Sync()
    for _, cb in ipairs(checks) do cb:Sync() end
    for _, dd in ipairs(dds) do dd:GenerateMenu() end
  end
  win:HookScript("OnShow", win.Sync) -- HookScript: keeps the skin's fade-in
  win:Hide()
end

function RUK.ToggleSettings()
  if not win then Build() end
  win:SetShown(not win:IsShown())
end

-- minimap button (copied from WarlockUtilityKit/Settings.lua): click opens settings, drag moves it around the minimap
table.insert(RUK.inits, function()
  local b = CreateFrame("Button", "RUKMinimapButton", Minimap)
  b:SetSize(31, 31); b:SetFrameStrata("MEDIUM"); b:SetFrameLevel(8)
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  local icon = b:CreateTexture(nil, "BACKGROUND")
  icon:SetSize(20, 20); icon:SetPoint("CENTER", 0, 1); icon:SetTexture("Interface\\Icons\\Ability_Rogue_DualWeild")
  local border = b:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53); border:SetPoint("TOPLEFT"); border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

  local function Place()
    local a, r = math.rad(RUK.db.minimapAngle), Minimap:GetWidth() / 2 + 8
    b:ClearAllPoints(); b:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
  end
  Place()

  b:RegisterForDrag("LeftButton")
  b:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local px, py = GetCursorPosition()
      local s = Minimap:GetEffectiveScale()
      RUK.db.minimapAngle = math.deg(math.atan2(py / s - my, px / s - mx))
      Place()
    end)
  end)
  b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnClick", function() RUK.ToggleSettings() end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("Rogue Utility Kit")
    GameTooltip:AddLine("Click: settings   Drag: move", 1, 1, 1)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", GameTooltip_Hide)
end)
