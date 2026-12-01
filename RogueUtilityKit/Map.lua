local ADDON, RUK = ...
-- chest pins via HereBeDragons-Pins (map canvas, minimap zoom/rotation); same model as TackleBox/Map.lua
local Pins = LibStub("HereBeDragons-Pins-2.0")
local HBD = LibStub("HereBeDragons-2.0")
RUK.HBD = HBD
RUK.Pins = {}
local frames, used = {}, 0

function RUK.PlayerPos()
  local x, y, map = HBD:GetPlayerZonePosition()
  if not x or RUK.Secret(x) or not map then return end
  return x, y, map
end

function RUK.Waypoint(map, x, y)
  if not map then return RUK.Print("no waypoint for that spot") end
  if not C_Map.CanSetUserWaypointOnMap(map) then return RUK.Print("can't set a waypoint on that map") end
  C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(map, x, y))
  C_SuperTrack.SetSuperTrackedUserWaypoint(true)
end

local function Acquire()
  used = used + 1
  local f = frames[used]
  if not f then
    f = CreateFrame("Button", nil, UIParent); f:SetSize(12, 12); f:RegisterForClicks("LeftButtonUp")
    f.icon = f:CreateTexture(nil, "ARTWORK"); f.icon:SetAllPoints(); f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    f:SetScript("OnEnter", function(self)
      local p = self.pin
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(p.name)
      GameTooltip:AddLine("Requires Lockpicking " .. p.req, 1, 1, 1)
      GameTooltip:AddLine(self.confirmed and "Confirmed by you" or "Reported", 0.7, 0.7, 0.7)
      GameTooltip:AddLine("Click: waypoint", 0.4, 1, 0.4)
      GameTooltip:Show()
    end)
    f:SetScript("OnLeave", GameTooltip_Hide)
    f:SetScript("OnClick", function(self) RUK.Waypoint(self.pin.map, self.pin.x, self.pin.y) end)
    frames[used] = f
  end
  f:Show()
  return f
end

local function Fill(f, p, skill)
  f.pin, f.confirmed = p, RUK.db.chests[p.key] ~= nil
  local s = RUK.PinStyle(p.req, skill, RUK.db.greyOffset, f.confirmed)
  f.icon:SetTexture(s.icon); f.icon:SetDesaturated(s.desat); f.icon:SetVertexColor(s.r, s.g, s.b)
  return f
end

-- ponytail: full rebuild on every change (~150 pins); diff if it ever stutters
function RUK.Pins.Refresh()
  if not RUK.active then return end
  Pins:RemoveAllWorldMapIcons(RUK.Pins); Pins:RemoveAllMinimapIcons(RUK.Pins)
  for i = 1, used do frames[i]:Hide() end
  used = 0
  local _, _, cur = RUK.PlayerPos()
  local skill = RUK.skill and RUK.skill.level
  RUK.names = RUK.names or RUK.ChestNames(RUK.DATA.chests)
  RUK.pins = RUK.AllPins(RUK.DATA.chests, RUK.db.learned, RUK.names)
  for _, p in ipairs(RUK.pins) do
    if RUK.db.pins.map then
      Pins:AddWorldMapIconMap(RUK.Pins, Fill(Acquire(), p, skill), p.map, p.x, p.y, HBD_PINS_WORLDMAP_SHOW_PARENT)
    end
    if RUK.db.pins.minimap and p.map == cur then
      Pins:AddMinimapIconMap(RUK.Pins, Fill(Acquire(), p, skill), p.map, p.x, p.y, false, false)
    end
  end
end

table.insert(RUK.inits, function()
  HBD.RegisterCallback(RUK.Pins, "PlayerZoneChanged", RUK.Pins.Refresh)
  RUK.Pins.Refresh()
end)
-- tint follows skill: redraw when it changes (runs after Coats.lua's UpdateLock sets RUK.skill)
local lastSkill
table.insert(RUK.refreshers, function()
  local s = RUK.skill and RUK.skill.level
  if s ~= lastSkill then lastSkill = s; RUK.Pins.Refresh() end
end)
