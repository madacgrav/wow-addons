local ADDON, RUK = ...
-- ring frame (core badge + text lines) and the plain coat alert; helpers copied from WarlockUtilityKit/UI.lua

local R, CORE, BTN = 58, 44, 36 -- ring radius, core size, orbit size
RUK.R, RUK.BTN = R, BTN

-- Shift+drag unless locked; free = dialog window (plain drag, ignores the lock, clamped on screen)
function RUK.MakeMovable(f, key, x, y, free)
  f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  if free then f:SetClampedToScreen(true) end
  f:SetScript("OnDragStart", function(self)
    if free or (IsShiftKeyDown() and not RUK.db.locked and not InCombatLockdown()) then self:StartMoving() end
  end)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, px, py = self:GetPoint()
    RUK.db.frames[key] = { p, rp, px, py }
  end)
  local pos = RUK.db.frames[key]
  f:ClearAllPoints()
  if pos then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else f:SetPoint("CENTER", UIParent, "CENTER", x, y) end
end

-- pulsing gold border on a button; textures only, so safe in combat
function RUK.AddGlow(b)
  local g = b:CreateTexture(nil, "OVERLAY")
  g:SetTexture("Interface\\Buttons\\UI-ActionButton-Border"); g:SetBlendMode("ADD")
  g:SetVertexColor(1, 0.82, 0); g:SetPoint("CENTER"); g:SetSize(b:GetWidth() * 1.8, b:GetHeight() * 1.8); g:Hide()
  local ag = g:CreateAnimationGroup(); ag:SetLooping("BOUNCE")
  local a = ag:CreateAnimation("Alpha"); a:SetFromAlpha(0.15); a:SetToAlpha(1); a:SetDuration(0.6)
  b.glow, b.pulse = g, ag
end

function RUK.SetAlert(b, on)
  on = on and true or false
  if b.alerting == on then return end
  b.alerting = on
  if on then b.glow:Show(); b.pulse:Play() else b.pulse:Stop(); b.glow:Hide() end
end

function RUK.AttachTooltip(b, fill)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); fill(self); GameTooltip:Show()
  end)
  b:SetScript("OnLeave", GameTooltip_Hide)
end

table.insert(RUK.inits, function()
  local size = 2 * (R + BTN / 2) + 8
  local f = CreateFrame("Frame", "RUKRing", UIParent)
  f:SetSize(size, size + 30)
  f.core = CreateFrame("Button", "RUKCore", f) -- plain button: tooltip and drag only
  f.core:SetSize(CORE, CORE); f.core:SetPoint("CENTER", 0, 15); f.core:SetFrameLevel(f:GetFrameLevel() + 3)
  f.core.icon = f.core:CreateTexture(nil, "ARTWORK"); f.core.icon:SetAllPoints()
  f.core.icon:SetTexture("Interface\\Icons\\Ability_Rogue_DualWeild")
  f.core.count = f.core:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge"); f.core.count:SetPoint("CENTER")
  RUK.AddGlow(f.core)
  -- dragging the core moves the ring (Shift+drag, out of combat)
  f.core:RegisterForDrag("LeftButton")
  f.core:SetScript("OnDragStart", function() f:GetScript("OnDragStart")(f) end)
  f.core:SetScript("OnDragStop", function() f:GetScript("OnDragStop")(f) end)
  f.line1 = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); f.line1:SetPoint("BOTTOM", 0, 18)
  f.line2 = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); f.line2:SetPoint("BOTTOM", 0, 4)
  f.icons = {}
  RUK.ring = f
  RUK.MakeMovable(f, "ring", 0, -200)
  RUK.AttachTooltip(f.core, function()
    GameTooltip:AddLine("Rogue Utility Kit")
    if f.line1:GetText() and f.line1:GetText() ~= "" then GameTooltip:AddLine(f.line1:GetText(), 1, 1, 1) end
    GameTooltip:AddLine("Shift-drag: move", 0.7, 0.7, 0.7)
  end)

  -- alert: plain frame on UIParent (not a ring child), so it can show and hide in combat
  local a = CreateFrame("Frame", "RUKAlert", UIParent)
  a:SetSize(220, 24); a:SetPoint("BOTTOM", f, "TOP", 0, 4)
  a.text = a:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"); a.text:SetPoint("CENTER")
  a.text:SetTextColor(1, 0.3, 0.2)
  a.pulse = a:CreateAnimationGroup(); a.pulse:SetLooping("BOUNCE")
  local an = a.pulse:CreateAnimation("Alpha"); an:SetFromAlpha(0.3); an:SetToAlpha(1); an:SetDuration(0.5)
  a:Hide(); RUK.alert = a
end)

function RUK.SetCoatAlert(text)
  local a = RUK.alert
  if not a then return end
  if text then
    a.text:SetText(text)
    if not a:IsShown() then
      a:Show(); a.pulse:Play()
      if RUK.db.sound then PlaySound(SOUNDKIT.RAID_WARNING or 8959, "Master") end
    end
  elseif a:IsShown() then a.pulse:Stop(); a:Hide() end
end
