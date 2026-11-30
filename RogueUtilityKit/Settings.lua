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
  win:SetSize(340, 300); win:SetFrameStrata("DIALOG")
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
