local ADDON, WUK = ...

-- ponytail: enUS name matching; add a per-locale table when non-English clients matter
local STONES = {
  { "Soul Shard", "shard" }, { "Healthstone", "healthstone" }, { "Soulstone", "soulstone" },
  { "Spellstone", "spellstone" }, { "Firestone", "firestone" },
}

function WUK.ClassifyItem(name)
  if type(name) ~= "string" then return nil end
  for _, s in ipairs(STONES) do
    if name:find(s[1], 1, true) then return s[2] end
  end
end

function WUK.MergeDefaults(sv, defaults)
  if type(sv) ~= "table" then sv = {} end
  for k, v in pairs(defaults) do
    if type(v) == "table" then sv[k] = WUK.MergeDefaults(sv[k], v)
    elseif sv[k] == nil then sv[k] = v end
  end
  return sv
end

-- stone icon click: use the stone if held (soulstone on friendly target, else self), otherwise create one
function WUK.StoneMacro(kind, count, itemID, createSpell, ssTarget)
  if kind == "shard" then return nil end
  if count > 0 and itemID then
    if kind == "soulstone" then
      if ssTarget then return "/use [@" .. ssTarget .. "] item:" .. itemID end
      return "/use [help] item:" .. itemID .. "; [@player] item:" .. itemID
    end
    return "/use item:" .. itemID
  end
  return createSpell and ("/cast " .. createSpell) or nil
end

function WUK.FormatTime(sec)
  return string.format("%d:%02d", math.floor(sec / 60), math.floor(sec % 60))
end

local function HasWord(text, words)
  if type(text) ~= "string" then return false end
  for w in text:lower():gmatch("%w+") do if words[w] then return true end end
  return false
end
WUK.HasWord = HasWord

local SUMMON_WORDS = { ["123"] = true, sum = true, summon = true, port = true }
function WUK.IsSummonRequest(text) return HasWord(text, SUMMON_WORDS) end

local HS_WORDS = { hs = true, healthstone = true }
function WUK.IsHealthstoneRequest(text) return HasWord(text, HS_WORDS) end

function WUK.QueueAdd(list, name, max)
  for _, r in ipairs(list) do if r.name == name then return false end end
  if #list >= max then return false end
  list[#list + 1] = { name = name, at = os and os.time and os.time() or 0 }
  return true
end
function WUK.QueueRemove(list, name)
  for i = #list, 1, -1 do if list[i].name == name then table.remove(list, i) end end
end
function WUK.QueuePrune(list, keep)
  for i = #list, 1, -1 do if not keep(list[i]) then table.remove(list, i) end end
end

-- inGroup: set of group member names, or nil when membership is unknown (secret names) - then only TTL applies
-- guests (guild requests from outside the group) survive roster prunes; TTL still applies
function WUK.QueueKeep(r, now, ttl, inGroup)
  if now - (r.at or 0) >= ttl then return false end
  return inGroup == nil or inGroup[r.name] == true or r.guest == true
end

-- Forever names are "First Last": UnitName returns the surname where retail returns a realm.
-- Chat senders arrive as "First Last", so join with a space.
-- ponytail: assumes no cross-realm names on Forever; add realm detection if "Name-Realm" senders ever show up
function WUK.JoinName(first, second)
  if second and second ~= "" then return first .. " " .. second end
  return first
end

-- "member" when the sender is in the group or membership is unknown (nil roster);
-- "guest" for guild chat from outside the group; else nil + reason
function WUK.SummonAccept(event, name, group)
  if group == nil or group[name] then return "member" end
  if event == "CHAT_MSG_GUILD" then return "guest" end
  return nil, "not in group"
end

-- the row the player clicked wins; a manual /cast falls back to the last spell target
function WUK.SummonTarget(pending, lastCast) return pending or lastCast end

-- ctx = { inGroup, connected, dead, here: bool?, shards: number, helpers: number? }; nil = unknown, not a failure
function WUK.SummonFailure(ctx)
  if not ctx.inGroup then return "not in group" end
  if ctx.connected == false then return "offline" end
  if ctx.dead then return "dead" end
  if ctx.here then return "already here" end
  if (ctx.shards or 0) < 1 then return "no shard" end
  if ctx.helpers and ctx.helpers < 2 then return "need 2 helpers" end
  return nil
end

function WUK.SoulstoneRemaining(rec, now)
  if type(rec) ~= "table" or not rec.expires then return nil end
  local r = rec.expires - now
  if r <= 0 then return nil end
  return r
end

-- preferred-pet keys, in dropdown order; each is also a SPELLS key (Core.lua) and the lower-cased UnitCreatureFamily
WUK.PETS = { "imp", "voidwalker", "succubus", "incubus", "felhunter" }
function WUK.IsPet(key)
  for _, p in ipairs(WUK.PETS) do if p == key then return true end end
  return false
end
-- Forever's Incubus may report creature family "Succubus" (same Sayaad pet); accept either for the incubus choice
function WUK.PetIsOut(choice, family)
  return family ~= nil and (family == choice or (choice == "incubus" and family == "succubus"))
end

WUK.CURSES = {
  { key = "elements", name = "Curse of the Elements", short = "Elements" },
  { key = "recklessness", name = "Curse of Recklessness", short = "Recklessness" },
  { key = "tongues", name = "Curse of Tongues", short = "Tongues" },
  { key = "weakness", name = "Curse of Weakness", short = "Weakness" },
  { key = "exhaustion", name = "Curse of Exhaustion", short = "Exhaustion" },
  { key = "shadow", name = "Curse of Shadow", short = "Shadow" }, -- may not exist on Forever; board lists it only if known
}
local CURSE_BY_KEY = {}
for _, c in ipairs(WUK.CURSES) do CURSE_BY_KEY[c.key] = c end
function WUK.CurseInfo(key) return CURSE_BY_KEY[key] end

function WUK.MarkToken(mark)
  if type(mark) == "number" and mark >= 1 and mark <= 8 then return "{rt" .. mark .. "}" end
  return ""
end

-- markFmt: MarkToken for chat, a texture-escape function for FontStrings
function WUK.AssignmentText(row, markFmt)
  if not row then return "No assignment" end
  markFmt = markFmt or WUK.MarkToken
  local parts = {}
  if row.curse then local c = CURSE_BY_KEY[row.curse]; parts[#parts + 1] = c and c.short or row.curse end
  if (row.mark or 0) > 0 then parts[#parts + 1] = "Banish " .. markFmt(row.mark) end
  if row.ss then parts[#parts + 1] = "SS: " .. row.ss end
  if #parts == 0 then return "No assignment" end
  return table.concat(parts, "  ")
end

function WUK.NextRev(rev, now) return math.max(now, (rev or 0) + 1) end

local PROTO = "1"
local function enc(v) if v == nil or v == "" then return "-" end return tostring(v) end
local function dec(s) if s == "-" then return nil end return s end

-- 1|L|rev  1|A|rev|warlock|curse|mark|ss  1|R  1|E|rev ; "-" = nil
function WUK.Encode(kind, ...)
  local parts = { PROTO, kind }
  for i = 1, select("#", ...) do parts[#parts + 1] = enc((select(i, ...))) end
  return table.concat(parts, "|")
end

function WUK.Decode(msg)
  if type(msg) ~= "string" then return nil end
  local f = {}
  for p in (msg .. "|"):gmatch("(.-)|") do f[#f + 1] = p end
  if f[1] ~= PROTO then return nil end
  local kind = f[2]
  if kind == "R" and #f == 2 then return { kind = "R" } end
  if (kind == "L" or kind == "E") and #f == 3 and tonumber(f[3]) then return { kind = kind, rev = tonumber(f[3]) } end
  if kind == "A" and #f == 7 and tonumber(f[3]) and tonumber(f[6]) and dec(f[4]) then
    return { kind = "A", rev = tonumber(f[3]), warlock = f[4], curse = dec(f[5]), mark = tonumber(f[6]), ss = dec(f[7]) }
  end
  return nil
end

function WUK.AcceptLead(board, rev) return rev > (board.rev or 0) end
function WUK.AcceptRow(board, sender, rev) return sender == board.lead and rev >= (board.rev or 0) end

function WUK.AnnounceLines(board)
  local names = {}
  for n, r in pairs(board.rows) do
    if r.curse or (r.mark or 0) > 0 or r.ss then names[#names + 1] = n end
  end
  table.sort(names)
  local out = {}
  for _, n in ipairs(names) do
    local r, parts = board.rows[n], { "WUK: " .. n }
    if r.curse then local c = CURSE_BY_KEY[r.curse]; parts[#parts + 1] = c and c.name or r.curse end
    if (r.mark or 0) > 0 then parts[#parts + 1] = "Banish " .. WUK.MarkToken(r.mark) end
    if r.ss then parts[#parts + 1] = "SS: " .. r.ss end
    out[#out + 1] = table.concat(parts, " - ")
  end
  return out
end

-- slot i of n on a circle, clockwise from 12 o'clock, rotated by offsetDeg; returns CENTER offsets
function WUK.RingPoint(i, n, radius, offsetDeg)
  local a = math.rad(offsetDeg + (i - 1) * 360 / n)
  return radius * math.sin(a), radius * math.cos(a)
end

-- ring views: orbit keys clockwise from 12; party = the default ring
WUK.VIEWS = {
  party = { "healthstone", "soulstone", "banish", "howl", "armor", "pet" },
  buff = { "spellstone", "firestone", "armor", "detect", "shadowward", "soullink", "unending", "eye", "sense" },
  demon = { "imp", "voidwalker", "succubus", "incubus", "felhunter", "felguard", "inferno", "doom", "feldom" },
}
WUK.VIEW_ORDER = { "party", "buff", "demon" }

function WUK.NextView(view)
  local o = WUK.VIEW_ORDER
  for i, v in ipairs(o) do if v == view then return o[i % #o + 1] end end
  return o[1]
end

-- always drawn (they grey out / glow on their own); every other key needs its spell known
local ALWAYS = { healthstone = true, soulstone = true, armor = true, pet = true }
-- keys to draw: the button must exist (has[k]) and be always-on or known
function WUK.ViewKeys(view, known, has)
  local out = {}
  for _, k in ipairs(WUK.VIEWS[view] or WUK.VIEWS.party) do
    if has[k] and (ALWAYS[k] or known[k]) then out[#out + 1] = k end
  end
  return out
end
