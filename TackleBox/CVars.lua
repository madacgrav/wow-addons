local _, TB = ...
-- one owner for the game settings TackleBox changes while you fish. Values live in TB.DATA.cvars[group];
-- originals live in TB.global.cvarBackup, so a crash mid-cast is undone at the next login.
local queued, epoch = {}, {} -- release waiting for combat to end; bumping epoch cancels a delayed release

local function Current(want)
  local c = {}
  for k in pairs(want) do c[k] = C_CVar.GetCVar(k) end -- nil = this client has no such CVar
  return c
end

local function ReleaseNow(group)
  queued[group] = nil
  if not TB.global.cvarBackup then return end
  local want = TB.DATA.cvars[group]
  local b, restore = TB.ReleasePlan(TB.global.cvarBackup, want, Current(want))
  for k, v in pairs(restore) do
    pcall(C_CVar.SetCVar, k, v)
    if TB.SameCVar(C_CVar.GetCVar(k), want[k]) then b = b or {}; b[k] = v end -- refused: keep it for the next try
  end
  TB.global.cvarBackup = b
end

function TB.Lease(group)
  epoch[group] = (epoch[group] or 0) + 1
  queued[group] = nil
  if InCombatLockdown() then return end
  local want = TB.DATA.cvars[group]
  local b, set = TB.LeasePlan(TB.global.cvarBackup, want, Current(want))
  TB.global.cvarBackup = next(b) and b or nil -- saved before anything changes
  for k, v in pairs(set) do pcall(C_CVar.SetCVar, k, v) end
end

function TB.Release(group, delay)
  epoch[group] = (epoch[group] or 0) + 1
  if delay then
    local e = epoch[group]
    return C_Timer.After(delay, function() if epoch[group] == e then TB.Release(group) end end)
  end
  if InCombatLockdown() then queued[group] = true else ReleaseNow(group) end
end

TB.On("PLAYER_REGEN_ENABLED", function() for group in pairs(TB.DATA.cvars) do if queued[group] then ReleaseNow(group) end end end)

-- logout: no later chance, so try even in combat
function TB.RestoreCVars() for group in pairs(TB.DATA.cvars) do ReleaseNow(group) end end

TB.fishing = false
local wanted = {
  target = function() return TB.db.bobberMarker or (TB.db.castKey ~= nil and TB.HasBindAPI()) end,
  -- respect muting: with all sound or sound effects off there is no splash to boost
  sound = function()
    return TB.db.splashBoost and C_CVar.GetCVar("Sound_EnableAllSound") ~= "0" and C_CVar.GetCVar("Sound_EnableSFX") ~= "0"
  end,
}
-- cast start, and any option, key or profile change
function TB.ApplyLeases()
  for group, want in pairs(wanted) do
    if TB.fishing and want() then TB.Lease(group) else TB.Release(group) end
  end
end
function TB.FishingStart() TB.fishing = true; TB.ApplyLeases() end
-- sound waits 10s so music doesn't cut in and out between casts
function TB.FishingStop() TB.fishing = false; TB.Release("target"); TB.Release("sound", 10) end

-- a backup left by a crash or disconnect mid-cast (waits if you log in or reload in combat)
table.insert(TB.inits, function() for group in pairs(TB.DATA.cvars) do TB.Release(group) end end)
