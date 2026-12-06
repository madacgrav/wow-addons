# Implementation Plan

## Overview
Group members who type a summon keyword in party or raid chat are queued again. Guild members outside the group who type one in guild chat are queued as guests: their row invites them, and becomes a summon row once they join. `/wuk debug` shows why a request was dropped.

All paths are relative to `WarlockUtilityKit/`. Write Lua with the Edit or Write tools, not Bash heredocs, because heredocs collapse backslashes.

**Test command**, from the repo root:

```bash
"/c/Users/madac/AppData/Local/Programs/Lua/bin/lua.exe" WarlockUtilityKit/tests/run.lua
```

It prints `all tests passed`.

**Deploy command**, after each phase is committed. Run it from the PowerShell tool, not Bash. Exit codes 0-7 mean success:

```powershell
robocopy "D:\Source\wow-addons\WarlockUtilityKit" "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\WarlockUtilityKit" /MIR /XD tests /NJH /NJS /NP /NDL
```

When working from a worktree, the source is the worktree's `WarlockUtilityKit` folder.

## Phase 1: Channel-aware accept + drop diagnostic

### Changes

#### 1. Accept rule
**File**: `Logic.lua`
**Action**: modify. Add the function after `WUK.QueueKeep` (around line 72).

```lua
-- "member" when the sender is in the group or membership is unknown (nil roster); else nil + reason
function WUK.SummonAccept(event, name, group)
  if group == nil or group[name] then return "member" end
  return nil, "not in group"
end
```

#### 2. Channel-aware OnChat with drop reasons
**File**: `Summon.lua`
**Action**: modify. Replace `OnChat` at lines 85-93.

```lua
local function Drop(name, reason)
  if WUK.debug then WUK.Print("summon: dropped " .. name .. " (" .. reason .. ")") end
end

local function OnChat(event, text, sender)
  if WUK.Secret(text) or not WUK.IsSummonRequest(text) then
    if WUK.Secret(text) then Drop("?", "secret text") end
    return
  end
  if WUK.Secret(sender) then return Drop("?", "secret sender") end
  local name = Ambiguate(sender, "none")
  if name == UnitName("player") then return Drop(name, "self") end
  local kind, why = WUK.SummonAccept(event, name, GroupNames())
  if not kind then return Drop(name, why) end
  if WUK.QueueAdd(queue, name, MAX) then queue[#queue].at = time()
  else Drop(name, "already queued or full") end
  WUK.UpdateSummonRows() -- no-op in combat; PLAYER_REGEN_ENABLED -> Refresh applies it
end
```

Secret text can't be checked for a keyword. With debug on it is reported as `secret text`, because that is exactly the case the diagnostic needs to show. Never `tostring` a secret value. Use `"?"` instead.

Registration is at lines 139-140. Replace the `WUK.On(e, OnChat)` loop body with a closure that passes the event:

```lua
  for _, e in ipairs({ "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER",
                       "CHAT_MSG_GUILD", "CHAT_MSG_SAY", "CHAT_MSG_WHISPER" }) do
    WUK.On(e, function(text, sender) OnChat(e, text, sender) end)
  end
```

#### 3. `/wuk debug` and probe ritual line
**File**: `Core.lua`
**Action**: modify.

- In the slash handler, add a branch after `elseif cmd == "probe" then WUK.Probe()` at line 259:

  ```lua
  elseif cmd == "debug" then WUK.debug = not WUK.debug; WUK.Print("debug " .. (WUK.debug and "on" or "off"))
  ```

- In the help string at line 271, insert `| debug` after `probe`: `"... | reset | probe | debug | pet <"`.
- In `WUK.Probe`, add this line after the `chat lockdown` line at line 185:

  ```lua
  P("ritual", WUK.known.ritual or "not known")
  ```

`WUK.debug` is never declared anywhere. It starts as nil, which counts as off, and it is not saved.

#### 4. Tests
**File**: `tests/run.lua`
**Action**: modify. Add these lines before `print("all tests passed")`.

```lua
-- Summon accept (channel-aware)
eq(WUK.SummonAccept("CHAT_MSG_PARTY", "Ann", grp), "member", "party member")
eq(WUK.SummonAccept("CHAT_MSG_RAID", "Bob", nil), "member", "unknown roster accepts")
eq(select(2, WUK.SummonAccept("CHAT_MSG_SAY", "Bob", grp)), "not in group", "say non-member reason")
eq(WUK.SummonAccept("CHAT_MSG_PARTY", "Bob", {}), nil, "solo drops")
eq(WUK.IsSummonRequest("summon!"), true, "punctuation")
eq(WUK.IsSummonRequest("123?"), true, "123 punctuation")
```

`grp = { Ann = true }` is already defined at line 127. The guild non-member case is added in Phase 3.

### Verification
#### Automated
- [x] Test command prints `all tests passed`.
- [x] Commit: `WUK summon phase 1: channel-aware accept + /wuk debug`.
- [x] Deploy with robocopy (exit code 0-7).

#### Manual
- [ ] `/reload`, then `/wuk debug` prints `debug on`.
- [ ] `/wuk probe` prints a `ritual:` line.
- [ ] In a party, a member types `123` in party chat. Record whether a row appears, and record any `summon: dropped ...` line.
- [ ] Solo: someone types `summon` in /say. `summon: dropped <name> (not in group)` prints.
- [ ] **Stop. Ask the user for the result. It decides Phase 2.**

---

## Phase 2: Fix the group-member failure
Apply only the branch that matches the Phase 1 result. Record the cause here before you code it.

**Cause observed (2026-12-05):** this is branch A, but the cause is not a realm.

What the user saw in game:
- `summon: dropped Echo Lalia (not in group)` printed while Echo Lalia was the party leader.
- `UnitName("party1")` returns `"Echo", "Lalia"`. On Forever, the second value is the surname.
- `UnitFull` built `"Echo-Lalia"`, but the chat sender is `"Echo Lalia"`. The names never matched.

What was done instead of `NormName`:
- Added `WUK.JoinName(first, second)` to `Logic.lua`. It joins the two values with a space and has tests.
- `UnitFull` now returns `JoinName(n, realm)`.
- Every `UnitName("player")` identity comparison now uses `UnitFull("player")`:
  - `Summon.lua` self check.
  - `Comm.lua:32`.
  - `Board.lua:175`.
  - `Core.lua` `GroupWarlocks`.
- `Trade.lua` `TRADE_SHOW` uses `UnitFull("NPC")`.

These are the same root cause in the board, comm and trade code, which is a deviation from the plan scope. `Prep.lua:49` was left as is, because it is only a display fallback.

### Changes, by observed result

#### A. `dropped <member> (not in group)` for someone who is in the party
The name from `Ambiguate(sender, "none")` doesn't match the name `UnitFull` builds.
- **File**: `Logic.lua`
- **Action**: add a pure normaliser and use it on both sides.

```lua
-- strip "-Realm" when it is the player's realm so chat senders and UnitName agree
function WUK.NormName(name, myRealm)
  local n, r = name:match("^([^-]+)-(.+)$")
  if n and (r == myRealm or r:gsub("%s", "") == (myRealm or ""):gsub("%s", "")) then return n end
  return name
end
```

- **`Summon.lua:87`**: change to `local name = WUK.NormName(Ambiguate(sender, "none"), GetNormalizedRealmName())`.
- **`Core.lua:131`**: wrap the return of `UnitFull` the same way.
- **Tests**:
  - `NormName("Ann-MyRealm", "MyRealm") == "Ann"`
  - `NormName("Ann-Other", "MyRealm") == "Ann-Other"`
  - `NormName("Ann", "MyRealm") == "Ann"`

#### B. `dropped ? (secret text)` or `(secret sender)`
The client hides the chat payload from addons. No addon change can read it.
- **File**: `README.md`, Summon queue section.
- **Action**: add a sentence saying that in instances or encounters where WoW Forever hides chat from addons, requests can't be queued, and you add players by hand. You can't add players by hand today, so phrase it as a known limit.
- No code change. Tell the user.

#### C. No `dropped` line, title shows `Summons (N)` with N > 0, rows hidden, `ritual: not known`
The spellbook name doesn't match `"Ritual of Summoning"` (`Core.lua:53`).
- **Action**: add the name the client shows to the `ritual` list at `Core.lua:53`. Get it from `/wuk probe` output or the spellbook.

#### D. No `dropped` line and `Summons (0)`
`OnChat` never ran. Check that the events are registered: put `WUK.Print` at the top of `OnChat`, but don't commit it. Report the result to the user before you change anything else.

### Verification
#### Automated
- [x] Test command prints `all tests passed`, including any new tests from branch A.
- [x] Commit: `WUK summon phase 2: fix Forever first+surname name matching`.
- [x] Deploy with robocopy.

#### Manual
- [x] In a party, a member types `123` or `summon` in party chat, and a row appears.
- [x] Left-click the row: it targets the member and casts Ritual of Summoning. After a successful ritual the row is removed.
- [ ] In a raid, the same check passes with raid chat.

---

## Phase 3: Guild guests with invite rows

### Changes

#### 1. Guest accept and keep rule
**File**: `Logic.lua`
**Action**: modify.

```lua
function WUK.SummonAccept(event, name, group)
  if group == nil or group[name] then return "member" end
  if event == "CHAT_MSG_GUILD" then return "guest" end
  return nil, "not in group"
end
```

```lua
-- guests (guild requests from outside the group) survive roster prunes; TTL still applies
function WUK.QueueKeep(r, now, ttl, inGroup)
  if now - (r.at or 0) >= ttl then return false end
  return inGroup == nil or inGroup[r.name] == true or r.guest == true
end
```

Update the comment above `QueueKeep` to mention guests.

#### 2. Mark guests on add
**File**: `Summon.lua`, in `OnChat`
**Action**: modify.

```lua
  if WUK.QueueAdd(queue, name, MAX) then
    local r = queue[#queue]; r.at = time(); r.guest = (kind == "guest") or nil
  else Drop(name, "already queued or full") end
```

#### 3. Guest rows
**File**: `Summon.lua`, `UpdateSummonRows` loop at lines 56-71
**Action**: modify. `group` is already a local at line 53. Inside `if r and WUK.known.ritual then`, branch on membership:

```lua
    if r and WUK.known.ritual then
      if group == nil or group[r.name] then
        row.guest = nil
        -- existing member body, unchanged: Context, macrotext1 /target+/cast, ctrl-macrotext1, class colour/icon, text
      else
        row.guest = true
        row:SetAttribute("macrotext1", "/invite " .. r.name)
        row:SetAttribute("ctrl-macrotext1", "/invite " .. r.name)
        row.icon:Hide()
        row.text:SetText(r.name .. "  |cffaaaaaainvite|r")
      end
      row.name = r.name
      row:Show()
```

Keep `row.name = r.name` and `row:Show()` shared by both branches, and remove the duplicates from the member body. A row is a member row whenever the roster has the name, whatever the guest flag says. So a guest who joins becomes a summon row on the next `GROUP_ROSTER_UPDATE` (`Summon.lua:141`).

- **Row `PreClick`** (line 134): add `and not self.guest`:

  ```lua
  if button == "LeftButton" and not IsControlKeyDown() and self.name and not self.guest then pendingSummon = self.name end
  ```

- **Title tooltip** (around line 107): after the click line, add:

  ```lua
  GameTooltip:AddLine("Guild requests from outside the group: click to invite", 0.7, 0.7, 0.7)
  ```

#### 4. Tests
**File**: `tests/run.lua`
**Action**: modify. Add these lines after the Phase 1 accept tests.

```lua
eq(WUK.SummonAccept("CHAT_MSG_GUILD", "Bob", grp), "guest", "guild outsider is guest")
eq(WUK.SummonAccept("CHAT_MSG_GUILD", "Ann", grp), "member", "guild member in group")
eq(WUK.SummonAccept("CHAT_MSG_WHISPER", "Bob", grp), nil, "whisper outsider dropped")
eq(WUK.SummonAccept("CHAT_MSG_GUILD", "Bob", {}), "guest", "solo guild is guest")
eq(WUK.QueueKeep({ name = "Bob", at = 100, guest = true }, 150, 600, grp), true, "guest survives roster")
eq(WUK.QueueKeep({ name = "Bob", at = 100, guest = true }, 700, 600, grp), false, "guest expires")
```

### Verification
#### Automated
- [x] Test command prints `all tests passed`.
- [x] Commit: `WUK summon phase 3: guild guests with invite rows`.
- [x] Deploy with robocopy.

#### Manual
- [x] In a party, a guildie outside the group types `summon` in guild chat. A row appears with a grey `invite` tag and no class icon.
- [x] Left-click the row: the guildie gets a group invite. Confirms that `/invite` works from a secure macro on Forever.
- [ ] The guildie accepts. The row becomes a normal summon row, with class colour and failure text.
- [ ] Click the row and summon them. A successful ritual removes the row.
- [ ] A non-member types `123` in /say. No row appears, and with `/wuk debug` on, `(not in group)` prints.
- [ ] Right-click a guest row: it is removed.

---

## Phase 4: Docs and version

### Changes

#### 1. Version
**File**: `WarlockUtilityKit.toc`. Change `## Version: 0.5.0` to `## Version: 0.5.1`.

#### 2. Changelog
**File**: `CHANGELOG.md`. Add above `## [0.5.0]`:

```markdown
## [0.5.1] — 2026-12-05

### Fixed
- **Summon queue.** <one line describing the Phase 2 cause and fix>.

### Added
- **Guild summon requests.** Guild members outside your group who ask in guild chat join the queue with an `invite` tag. Click the row to invite them; once they join it becomes a normal summon row. They stay until the 10-minute expiry, a summon or a right-click.
- **`/wuk debug`.** Prints why a summon request was not queued (secret chat, not in group, queue full). Off at every login.
- `/wuk probe` shows whether Ritual of Summoning is known.
```

#### 3. README
**File**: `README.md`
- **Summon queue section, lines 70-71.** Replace the sentence "Requests from people outside your group are ignored." with: "Guild members outside your group who ask in guild chat are queued with an `invite` tag: click the row to invite them, and it becomes a summon row once they join. Requests from anyone else outside your group are ignored."
- **Bullet list.** Add: "**Click** an `invite` row to invite that player."
- **Slash table, after the `/wuk probe` row at line 149.** Add: "| `/wuk debug` | Toggle summon-queue diagnostics (why a request was not queued) |"
- If Phase 2 took branch B, the known-limit sentence is already there.

#### 4. Root docs
The addon list in `docs/index.html` and the root `README.md` are unchanged, because this is not a new addon.

### Verification
#### Automated
- [x] Test command prints `all tests passed`.
- [x] `grep -n "0.5.1" WarlockUtilityKit/WarlockUtilityKit.toc WarlockUtilityKit/CHANGELOG.md` shows both files.
- [x] Commit: `WUK summon phase 4: docs and version 0.5.1`.
- [x] Deploy with robocopy.

#### Manual
- [ ] The in-game AddOns list shows Warlock Utility Kit 0.5.1.
