local _, TB = ...
-- TEMPORARY probe (deleted in Phase 3): /tb bobber test. Records what the client shows for the bobber; see /tb probe.
local CV = { SoftTargetInteract = "3", SoftTargetInteractRange = "60", SoftTargetInteractArc = "2", SoftTargetNameplateInteract = "1" }
local on, ring, last = false, nil, nil

local function Apply()
  if not on or InCombatLockdown() then return end
  local b = TB.global.cvarBackup or {}
  for k in pairs(CV) do if b[k] == nil then b[k] = C_CVar.GetCVar(k) end end
  TB.global.cvarBackup = b
  for k, v in pairs(CV) do if b[k] ~= nil then C_CVar.SetCVar(k, v) end end
end

local function Look()
  if not on then return end
  local function S(v) if TB.Secret(v) then return "SECRET" end return tostring(v) end
  local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, "softinteract")
  if not ok then plate = nil end
  local line = S(UnitGUID("softinteract")) .. " " .. S(UnitName("softinteract")) .. " plate " .. tostring(plate ~= nil)
  if line ~= last then last = line; TB.Trace("BOBBER", line); TB.Print(line) end
  ring:ClearAllPoints()
  if plate then ring:SetPoint("CENTER", plate, "CENTER"); ring:Show() else ring:Hide() end
end

function TB.BobberTest()
  on = not on; last = nil
  if not ring then
    ring = CreateFrame("Frame", nil, UIParent); ring:SetSize(64, 64); ring:SetFrameStrata("HIGH"); ring:EnableMouse(false)
    local t = ring:CreateTexture(nil, "OVERLAY"); t:SetAllPoints()
    t:SetTexture("Interface\\AddOns\\TackleBox\\Media\\ring"); t:SetBlendMode("ADD"); t:SetVertexColor(1, 0.82, 0)
    local ag = t:CreateAnimationGroup(); ag:SetLooping("BOUNCE")
    local a = ag:CreateAnimation("Alpha"); a:SetFromAlpha(0.35); a:SetToAlpha(1); a:SetDuration(0.6); ag:Play()
    C_Timer.NewTicker(0.2, Look)
  end
  if on then Apply() else ring:Hide(); TB.RestoreCVars() end
  TB.Print("bobber test " .. (on and "on: cast, then /tb probe" or "off"))
end

-- runs after Core's handlers: a bound cast key restores the CVars after every cast, so set them again
TB.On("UNIT_SPELLCAST_CHANNEL_START", function(unit) if unit == "player" then Apply() end end)
TB.On("NAME_PLATE_UNIT_ADDED", function(u) if on and UnitIsUnit(u, "softinteract") then TB.Trace("PLATE+", u) end end)
TB.On("NAME_PLATE_UNIT_REMOVED", function(u) if on and last and last:find("plate true", 1, true) then TB.Trace("PLATE-", u) end end)
