# Research Findings

## Q1: Trace a CHAT_MSG_* event from registration in `Summon.lua` through `WUK.On` to `OnChat`. Argument order? Multiple handlers?

### Findings
- Dispatcher `Core.lua:10-17`: one frame, `handlers[event]` list; first `WUK.On` for an event calls `RegisterEvent` once (`Core.lua:12`), every call appends (`Core.lua:13`).
- OnEvent is `function(_, event, ...) for _, fn in ipairs(handlers[event]) do fn(...) end end` (`Core.lua:15-17`). Handlers get the payload only, with no self or event name. For CHAT_MSG_*, arg1 is text and arg2 is sender.
- `OnChat(text, sender)` (`Summon.lua:85`) matches that order.
- Registration lives inside an init: `Summon.lua:139-140` registers `CHAT_MSG_PARTY`, `_PARTY_LEADER`, `_RAID`, `_RAID_LEADER`, `_GUILD`, `_SAY` and `_WHISPER` to `OnChat`.
- Inits run only from PLAYER_LOGIN, and only for class WARLOCK (`Core.lua:151-158`): set `WUK.active`, `ScanSpells` (`:155`), run inits (`:156`), `Refresh` (`:157`).
- `CHAT_MSG_WHISPER` has two handlers: `OnChat` and `Trade.lua:27`, which uses the same `(text, sender)` signature and the same Secret/Ambiguate guard (`Trade.lua:28-29`). They run in init order, which follows the TOC load order: Logic, Core, UI, Prep, Summon, Trade, Comm, Board, Dock, Settings. Summon's handler runs first.
- The loop has no `pcall`. An error in one handler stops later handlers for that event (`Core.lua:16`).
- `Comm.lua:29` (`CHAT_MSG_ADDON`) uses `(prefix, text, _, sender)`, a different payload layout.

## Q2: What does `WUK.Secret` do, and when could it return true for normal chat?

### Findings
- `Core.lua:7`: `function WUK.Secret(v) return issecretvalue ~= nil and issecretvalue(v) end`.
- It returns `false` when the global `issecretvalue` doesn't exist. Otherwise it returns whatever `issecretvalue(v)` returns.
- It is true for chat text or sender only when the client marks that value secret. No addon code controls that. Chat messaging lockdown is only probed for diagnostics (`C_ChatInfo.InChatMessagingLockdown`, `Core.lua:185`), and no logic branches on it.
- Callers:
  - `Core.lua`: 108, 117, 130 (`UnitFull`), 166, 169, 180, 199, 204, 239.
  - `Summon.lua`: 44 and 86 (`OnChat`).
  - `Trade.lua`: 28 and 36.
  - `Comm.lua`: 30.

## Q3: How does `GroupNames()` build its names, how does it compare with `Ambiguate(sender, "none")`, how is each channel treated, and what happens to a guild sender outside the group?

### Findings
- `GroupNames` (`Summon.lua:9-18`) loops over `WUK.GroupUnits()` and keys `s[UnitFull(u)] = true`. It returns `nil` as soon as any unit name is nil or secret (`:14`). The comment at `:9` reads "membership unknown - don't drop anyone".
- `WUK.GroupUnits` (`Core.lua:121-126`):
  - In a raid: `raid1..GetNumGroupMembers()`. These include the player.
  - Otherwise: `party1..GetNumSubgroupMembers()`. These exclude the player.
  - Solo: an empty list.
- `WUK.UnitFull` (`Core.lua:128-132`): `UnitName(unit)` returns `n, realm`. It returns nil if the name is secret. Otherwise it returns `Ambiguate(n.."-"..realm or n, "none")`.
- `GroupNames` and `OnChat` (`Summon.lua:87`) both normalise names with `Ambiguate(..., "none")`.
- `GroupNames` results:
  - Solo: `{}`, an empty table, not nil.
  - Party: the party members only.
  - Raid: all members.
  - Any secret name in the roster: `nil`.
- `OnChat` (`Summon.lua:85-93`):
  - `:86` returns if text or sender is secret, or the text is not a request.
  - `:87` sets `name = Ambiguate(sender, "none")`.
  - `:88` skips the player's own name.
  - `:89-90` `group = GroupNames(); if group and not group[name] then return end`.
  - `:91` `QueueAdd`, then `at = time()`.
  - `:92` `UpdateSummonRows()`.
- There is no per-channel handling. All seven events call the same `OnChat`, and the channel or event name never reaches it (`Core.lua:16`, `Summon.lua:139-140`).
- A guild sender outside the group:
  - When the message arrives: dropped at `Summon.lua:90` whenever `group` is a table. That includes solo (`{}`), so a solo player queues nobody from any channel. Queued only when `group` is nil (some roster name is secret).
  - Later: `UpdateSummonRows` prunes with `QueueKeep(r, now, TTL, group)` (`Summon.lua:53-54`). `QueueKeep` (`Logic.lua:68-72`) keeps an entry only when `inGroup == nil or inGroup[r.name] == true`. A non-member is removed on the first update that sees a non-nil group. `OnChat` calls that update straight after adding (`:92`).
- Say and whisper senders outside the group follow the same path.

## Q4: How do `IsSummonRequest`, `HasWord` and `QueueAdd` behave? Test coverage? Do the tests pass?

### Findings
- `HasWord` (`Logic.lua:42-47`): returns false unless the text is a string. Otherwise it lowercases the text, splits it with `gmatch("%w+")`, and checks each whole token against a set.
- `SUMMON_WORDS` is `{ "123", sum, summon, port }` (`Logic.lua:49`). `IsSummonRequest` is at `Logic.lua:50`.
- Inputs that return true: `"summon"`, `"123"`, `"Summon pls"`, `"summon!"`, `"123?"`. Punctuation separates tokens.
- Inputs that return false: `"1234"`, `"summoner"`, `"portal"`, `"sumo"`.
- Link markup is tokenised raw. `|Hitem:6265...|h[Soul Shard]|h` returns false. A link token exactly equal to a keyword (for example item ID `123`) returns true.
- `QueueAdd` (`Logic.lua:55-60`) returns false when the name is already queued or `#list >= max`. Otherwise it appends `{name, at = os.time() or 0}`. It never refreshes `at` on a duplicate.
- Tests (`tests/run.lua`, loads only `Logic.lua`):
  - Summon words: yes and no cases (`:29-30`).
  - `QueueAdd`, `QueueRemove`, `QueuePrune` (`:31-35`).
  - `SummonFailure` (`:36-46`).
  - `QueueKeep`: member, non-member, expired and nil roster (`:127-130`).
  - `SummonTarget` (`:131-133`).
- Not covered by tests:
  - `"summon!"`, `"123?"` and link text.
  - `GroupNames`, `OnChat`, `UpdateSummonRows`, since `Summon.lua` and `Core.lua` are not loaded.
- Run on 2026-12-05 with `lua.exe tests/run.lua`: output `all tests passed`.

## Q5: How does a new entry reach the screen, and what removes or hides it right away?

### Findings
- Constants: `MAX, TTL = 10, 600` (`Summon.lua:2`).
- `at`: `QueueAdd` sets it with `os.time()`, then `OnChat` overwrites it with `time()` (`Summon.lua:91`). The prune compares against `now = time()` (`:53`), so both sides use the same clock.
- `UpdateSummonRows` (`Summon.lua:52-76`) runs in this order:
  1. `now, group = time(), GroupNames()`.
  2. Prune with `QueueKeep` (`:54`). This runs even in combat.
  3. `if InCombatLockdown() then return end` (`:55`), so rows and panel are left as they were.
  4. Each row shows only if `queue[i] and WUK.known.ritual` (`:57-71`).
  5. Title and height (`:73-74`).
  6. `:75` `if pinned or (queue[1] and WUK.known.ritual) then panel:Show() else panel:Hide() end`.
- `WUK.known.ritual` is set by `WUK.ScanSpells` (`Core.lua:91-97`). That function looks for spellbook names in `SPELLS.ritual = { "Ritual of Summoning" }` (`Core.lua:53`). It runs at login (`:155`) and on `SPELLS_CHANGED` through Refresh.
- `pinned` starts false (`Summon.lua:7`). `WUK.ToggleSummon` (`:79-83`, `/wuk summon`) flips it, but not in combat.
- What triggers an update:
  - `OnChat` (`:92`).
  - `GROUP_ROSTER_UPDATE` (`:141`).
  - Right-click removal (`:131`).
  - Ritual success (`:149`).
  - `WUK.refreshers` (`:155`), which run through `WUK.Refresh` (`Core.lua:145-149`) on `PLAYER_REGEN_ENABLED`, `BAG_UPDATE_DELAYED`, `SPELLS_CHANGED`, and player `UNIT_AURA` / `UNIT_PET`. Refresh returns early when `WUK.active` is false.
- What removes or hides an entry right away:
  - Prune drops anyone not in a known roster, which includes everyone when solo, and anyone expired (`Logic.lua:70-71`).
  - Rows and panel are hidden when `WUK.known.ritual` is falsy (`Summon.lua:58, 75`). The panel stays visible only if pinned, and even then its rows are hidden.
  - Entries added in combat are not drawn until the next update after combat. Entries pruned in combat keep their rows on screen until combat ends.

## Q6: What changed between 0.4.0 and 0.5.0 (HEAD)?

### Findings
- There are two "release 0.4.0" commits on parallel branches:
  - `8c59f42` on the ring-views line.
  - `02a5bcb` on the settings/summon line.
- Merge `9f647b5` brought them together as 0.5.0. All Summon/Logic/Core changes since `8c59f42` come from the settings/summon line. The ring-views line made no `Summon.lua` change. There are no git tags.
- The WCK dual-spec commits (PR #51) are in WarlockCombatKit only. Nothing in WarlockUtilityKit changed after `d48bc42` (docs).
- Commits that touched the summon path:
  - `e61c35f` "Phase 1: summon queue group-only + clicked-target removal":
    - Added `GroupNames` (`Summon.lua:9-18`).
    - Added the `OnChat` group filter (`:89-90`).
    - Added `QueueKeep` (`Logic.lua:68-72`).
    - Moved the prune before the combat return (`:53-55`). Before, the code was `if InCombatLockdown() then return end` and then a TTL-only prune.
    - Added `pendingSummon` / `SummonTarget` and the `UNIT_SPELLCAST_SUCCEEDED/FAILED/INTERRUPTED` handlers (`:142-152`).
  - `894edee` "Settings button and /wuk summon":
    - Added `pinned`, `ToggleSummon` and `Core.lua:261`.
    - Changed the panel visibility line to `pinned or (queue[1] and WUK.known.ritual)` (`:75`). Before, the panel showed whenever the queue was non-empty.
  - `3b14d97` and `7e83f8f`: restyle and polish only (skin, row visuals).
- Unchanged since 0.4.0:
  - Event registration lines (`Summon.lua:139-141`).
  - `WUK.On`, `WUK.Secret` and the inits wiring (last touched in `21d6b72`, 2026-10-19).
  - TOC load order. Only the version line changed in the TOC.

## Cross-Cutting Observations
- One `OnChat` serves all seven channels. Only two arguments reach it, so it cannot tell channels apart.
- Group membership is enforced in two places with the same set:
  - When the message arrives (`Summon.lua:90`).
  - On every update through prune (`Summon.lua:54` with `Logic.lua:71`).
- A `nil` roster means "unknown, don't filter". An empty table `{}` (solo) means "nobody is a member".
- The party set excludes the player. The raid set includes the player. `OnChat` skips the player's own name separately (`:88`).
- Summon, Trade and Comm share one guard pattern: `Secret(text) or Secret(sender)`, then `Ambiguate(sender, "none")`.
- Pure logic lives in `Logic.lua` and is tested offline. Code that uses WoW APIs (`Summon.lua`, `Core.lua`) has no automated test.

## Open Areas
- Which CHAT_MSG payloads the Forever client marks secret, and when (for example in instances or combat). Not answerable from the repo. Needs an in-game `/wuk probe` or a Blizzard API doc check.
- Whether Forever's `Ambiguate(name, "none")` strips the realm the same way for the chat `sender` (always `Name-Realm`) and for `UnitName` (realm nil on the same realm). Assumed from retail behaviour, not verified in the repo.
- Whether `WUK.known.ritual` is set on the test character, which depends on level and the spellbook name matching "Ritual of Summoning". The repo cannot answer this.
