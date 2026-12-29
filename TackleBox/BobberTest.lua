local _, TB = ...
-- TEMPORARY probe (deleted in Phase 3): /tb bobber test. Records what the client shows for the bobber; see /tb probe.
local CV = { SoftTargetInteract = "3", SoftTargetInteractRange = "60", SoftTargetInteractArc = "2", SoftTargetNameplateInteract = "1",
  SoftTargetIconGameObject = "1", SoftTargetIconInteract = "1" } -- run 1 had no plate without the icon pair
local on, ring, last = false, nil, nil
local offset = -57 -- measured from the run 2 screenshot; /tb bobber test <number> changes it live

local function Apply()
  if not on or InCombatLockdown() then return end
  local b = TB.global.cvarBackup or {}
  for k in pairs(CV) do if b[k] == nil then b[k] = C_CVar.GetCVar(k) end end
  TB.global.cvarBackup = b
  for k, v in pairs(CV) do if b[k] ~= nil then C_CVar.SetCVar(k, v) end end
end

local function S(v) if TB.Secret(v) then return "SECRET" end return tostring(v) end
-- direct lookup first, then every visible plate by GUID (Obvious Fishing's order). Returns plate, how, plates seen
local function FindPlate(guid)
  local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, "softinteract")
  if ok and plate then return plate, "direct", 1 end
  local plates = C_NamePlate.GetNamePlates() or {}
  if guid == nil or TB.Secret(guid) then return nil, "false", #plates end
  for _, p in ipairs(plates) do
    local unit = p.namePlateUnitToken or (p.UnitFrame and p.UnitFrame.unit)
    local id = unit and UnitGUID(unit)
    if id and not TB.Secret(id) and id == guid then return p, "scan", #plates end
  end
  return nil, "false", #plates
end

local function Look()
  if not on then return end
  local guid = UnitGUID("softinteract")
  local plate, how, seen = FindPlate(guid)
  local line = S(guid) .. " " .. S(UnitName("softinteract")) .. " plate " .. how .. " of " .. seen
  if line ~= last then last = line; TB.Trace("BOBBER", line); TB.Print(line) end
  ring:ClearAllPoints()
  if plate then ring:SetPoint("CENTER", plate, "CENTER", 0, offset); ring:Show() else ring:Hide() end
end

function TB.BobberTest(n)
  if n then offset = n; TB.Print("ring offset " .. n); if on then return end end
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
  for _, k in ipairs({ "nameplateShowAll", "nameplateShowFriends", "nameplateShowEnemies", "nameplateShowFriendlyNPCs", "SoftTargetNameplateSize" }) do
    if on then TB.Print(k .. " " .. tostring(C_CVar.GetCVar(k))) end
  end
  TB.Print("bobber test " .. (on and "on: cast, then /tb probe" or "off"))
end

-- runs after Core's handlers: a bound cast key restores the CVars after every cast, so set them again
TB.On("UNIT_SPELLCAST_CHANNEL_START", function(unit) if unit == "player" then Apply() end end)
TB.On("NAME_PLATE_UNIT_ADDED", function(u)
  local id = on and UnitGUID(u)
  if id and (TB.Secret(id) or id:find("^GameObject")) then TB.Trace("PLATE+", u .. " " .. S(id)); TB.Print("plate added " .. u .. " " .. S(id)) end
end)
