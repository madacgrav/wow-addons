local ADDON, RUK = ...

RUK.inits, RUK.refreshers = {}, {}

function RUK.Secret(v) return issecretvalue ~= nil and issecretvalue(v) end
function RUK.Print(msg) print("|cffffd100RUK|r " .. msg) end

local events, handlers = CreateFrame("Frame"), {}
function RUK.On(event, fn)
  if not handlers[event] then handlers[event] = {}; events:RegisterEvent(event) end
  table.insert(handlers[event], fn)
end
events:SetScript("OnEvent", function(_, event, ...)
  for _, fn in ipairs(handlers[event]) do fn(...) end
end)

-- version 1. Bump + migrate here on schema change.
local DEFAULTS = { version = 1, locked = false, shown = true, frames = {}, lastProbe = {}, minimapAngle = 160,
  warnMin = 5, warnCharges = 10, sound = false }
local CHAR_DEFAULTS = { enchants = {}, ignore = { mh = false, oh = false }, stoneOn = false,
  pref = { mh = { family = "instant", stone = "sharpening" }, oh = { family = "crippling", stone = "sharpening" } } }

RUK.On("ADDON_LOADED", function(name)
  if name ~= ADDON then return end
  -- nil-safe: the Forever beta loader bug can leave these nil every session
  RogueUtilityKitDB = RUK.MergeDefaults(RogueUtilityKitDB, DEFAULTS)
  RogueUtilityKitCharDB = RUK.MergeDefaults(RogueUtilityKitCharDB, CHAR_DEFAULTS)
  RUK.db, RUK.char = RogueUtilityKitDB, RogueUtilityKitCharDB
end)

local pending = false
function RUK.Refresh()
  if not RUK.active or pending then return end
  pending = true
  C_Timer.After(0.1, function()
    pending = false
    for _, fn in ipairs(RUK.refreshers) do fn() end
  end)
end

RUK.On("PLAYER_LOGIN", function()
  if select(2, UnitClass("player")) ~= "ROGUE" then return end
  RUK.active = true
  for _, init in ipairs(RUK.inits) do init() end
  RUK.Refresh()
end)
RUK.On("PLAYER_ENTERING_WORLD", function() RUK.enteredAt = GetTime(); RUK.Refresh() end)
RUK.On("PLAYER_REGEN_ENABLED", RUK.Refresh)

SLASH_ROGUEUTILITYKIT1 = "/ruk"
SlashCmdList.ROGUEUTILITYKIT = function(msg)
  if not RUK.active then RUK.Print("rogues only"); return end
  local cmd = (msg or ""):lower():match("^%s*(%S*)")
  local rest = (msg or ""):lower():match("^%s*%S+%s+(.-)%s*$")
  if cmd == "probe" then RUK.Probe(rest)
  elseif cmd == "config" or cmd == "" then RUK.ToggleSettings()
  elseif cmd == "family" or cmd == "stone" then
    local hand, val = (rest or ""):match("^(%a+)%s+(%a+)$")
    local list = cmd == "family" and RUK.DATA.poisons or RUK.DATA.stones
    if (hand == "mh" or hand == "oh") and list[val] then RUK.char.pref[hand][cmd] = val; RUK.Refresh()
    else RUK.Print("/ruk " .. cmd .. " mh||oh <name>") end
  elseif cmd == "ignore" then
    if rest == "mh" or rest == "oh" then RUK.char.ignore[rest] = not RUK.char.ignore[rest]; RUK.Refresh() end
  elseif cmd == "stones" then RUK.char.stoneOn = not RUK.char.stoneOn; RUK.Refresh()
  else RUK.Print("/ruk config||family||stone||ignore||stones||probe") end -- || prints one pipe
end
