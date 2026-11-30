local dir = ((arg and arg[0]) or ""):match("^(.*)[/\\]tests[/\\][^/\\]*$") or "."
local RUK = {}
assert(loadfile(dir .. "/Data.lua"))("RogueUtilityKit", RUK)
assert(loadfile(dir .. "/Logic.lua"))("RogueUtilityKit", RUK)

local function eq(got, want, label)
  if got ~= want then error(label .. ": expected " .. tostring(want) .. ", got " .. tostring(got), 2) end
end

-- Phase 1
local t = RUK.MergeDefaults(nil, { a = 1, f = { b = 2 } }); eq(t.a, 1, "defaults scalar"); eq(t.f.b, 2, "defaults nested")
t = RUK.MergeDefaults({ a = 5 }, { a = 1 }); eq(t.a, 5, "defaults keep saved")
eq(RUK.CONST.lockSkillLine, 633, "skill line const")

print("all tests passed")
