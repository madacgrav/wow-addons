local _, TB = ...
-- a pulsing ring on your own bobber while the line is out. It is anchored to the bobber's nameplate, which the game
-- only makes while the bobber is the soft-interact target. Never measure the ring: GetCenter() etc. error on it.
local ring, ticker, changedAt
local state, marked = {}, false

table.insert(TB.inits, function()
  ring = CreateFrame("Frame", "TBBobberRing", UIParent) -- not a plate child: plate addons reparent those
  ring:SetSize(TB.DATA.ringSize, TB.DATA.ringSize); ring:SetFrameStrata("HIGH"); ring:EnableMouse(false); ring:Hide()
  local t = ring:CreateTexture(nil, "OVERLAY"); t:SetAllPoints()
  t:SetTexture("Interface\\AddOns\\TackleBox\\Media\\ring"); t:SetBlendMode("ADD"); t:SetVertexColor(1, 0.82, 0)
  ring.pulse = t:CreateAnimationGroup(); ring.pulse:SetLooping("BOUNCE")
  local a = ring.pulse:CreateAnimation("Alpha"); a:SetFromAlpha(0.35); a:SetToAlpha(1); a:SetDuration(0.6)
end)

-- the soft target's GUID if it is a bobber; nil when there is none or it is secret
local function ReadBobber()
  local ok, guid = pcall(UnitGUID, "softinteract")
  if not ok or TB.Secret(guid) or not guid then return end
  local okName, name = pcall(UnitName, "softinteract")
  if not okName or TB.Secret(name) then name = nil end
  if TB.IsBobber(guid, name, TB.DATA.bobberID) then return guid end
end

local function Mark(plate)
  marked = plate ~= nil
  if ring.plate == plate then return end
  ring.plate = plate
  ring:ClearAllPoints()
  if plate then
    ring:SetPoint("CENTER", plate, "CENTER", 0, TB.DATA.ringOffset); ring:Show(); ring.pulse:Play()
  else ring.pulse:Stop(); ring:Hide() end
end

local function Update()
  if not ticker then return end
  local guid, plate = ReadBobber(), nil
  if TB.db.bobberMarker and guid and TB.ClaimBobber(state, guid) then
    local ok, p = pcall(C_NamePlate.GetNamePlateForUnit, "softinteract")
    if ok and p and not p:IsForbidden() then plate = p end
  end
  Mark(plate)
end

function TB.BobberMarked() return marked end
function TB.BobberStart() -- before the settings change, so the pre-cast soft target is the real one
  if ticker then ticker:Cancel() end
  state = TB.NewBobberState(state.mine or state.last, ReadBobber(), changedAt and GetTime() - changedAt)
  ticker = C_Timer.NewTicker(0.2, Update)
end
function TB.BobberStop()
  if ticker then ticker:Cancel(); ticker = nil end
  Mark(nil)
end

TB.On("PLAYER_SOFT_INTERACT_CHANGED", function() changedAt = GetTime(); Update() end)
TB.On("NAME_PLATE_UNIT_ADDED", Update)
TB.On("NAME_PLATE_UNIT_REMOVED", Update)
