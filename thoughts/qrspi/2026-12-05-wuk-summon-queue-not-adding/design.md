# Design Discussion

## Current State
- Seven chat events (party, party leader, raid, raid leader, guild, say, whisper) all go to one `OnChat(text, sender)` (`Summon.lua:139-140`). The dispatcher passes only the payload (`Core.lua:16`), so `OnChat` cannot tell which channel a message came from.
- `OnChat` (`Summon.lua:85-93`) drops a message when any of these is true:
  - The text or sender is secret (`:86`).
  - The text has no keyword (`:86`).
  - The sender is the player (`:88`).
  - The sender is not in `GroupNames()` (`:89-90`).
- `GroupNames()` (`Summon.lua:9-18`) returns:
  - `{}` when solo, so every sender is dropped.
  - Party members only, without the player, when in a party.
  - All raid members when in a raid.
  - `nil` when any roster name is secret, which means "unknown".
- Every `UpdateSummonRows` prunes with `QueueKeep` (`Logic.lua:68-72`, `Summon.lua:53-54`). It keeps an entry only when it is younger than the TTL and `inGroup == nil or inGroup[r.name]`.
- Rows and panel show only when `WUK.known.ritual` is set (`Summon.lua:58, 75`). Rows run `/target Name` then `/cast Ritual` (`:60`).
- Party and raid chat from group members also fail in-game (user, 2026-12-05). Two things fail:
  - **Guild senders outside the group are always dropped.** This is a 0.4.0 design choice (`e61c35f`), now reversed.
  - **Group members aren't queued either.** The cause is unknown. The repo only shows candidates:
    - Chat payload marked secret on Forever (`Core.lua:7`).
    - `Ambiguate` name mismatch between the chat sender and `UnitName` (`Summon.lua:87` vs `Core.lua:131`).
    - `WUK.known.ritual` is nil, so all rows are hidden even though the queue has entries (`Summon.lua:58, 75`; `Core.lua:53, 91-97`).
- Tests (`tests/run.lua`) cover only `Logic.lua` and they pass. None of `OnChat`, `GroupNames` or the rows is tested.

## Desired End State
- A group member who types "summon" or "123" in party or raid chat is queued, and their row lets you summon them.
- A guild member outside the group who types a keyword in guild chat is queued as a **guest**:
  - The row is tagged "invite".
  - Left-click runs `/invite Name`.
  - When they join, the next refresh turns the row into a normal summon row.
- Say and whisper behave as before: group members only.
- The player can see why a request was dropped, so the in-game failure in a group can be pinned to one cause and fixed.
- How to check:
  - `lua tests/run.lua` passes, with new cases for the accept decision and the guest keep rule.
  - In game, in a party:
    - A member types `123`. Their row appears and summons them.
    - A guild member outside the group types `summon` in guild chat. A guest row appears, and clicking it invites them.
    - After they join, the same row summons them.

## Patterns to Follow
- Pure decisions go in `Logic.lua` with offline tests. Examples: `IsSummonRequest` (`Logic.lua:49-50`), `QueueKeep` (`Logic.lua:68-72`) and `tests/run.lua:127-130`. The new accept/guest rule follows this.
- Use the guard order already shared by Summon, Trade and Comm: `Secret(text) or Secret(sender)`, then `Ambiguate(sender, "none")` (`Summon.lua:86-87`, `Trade.lua:28-29`, `Comm.lua:30`).
- Treat a `nil` roster as unknown, so nobody is dropped (`Summon.lua:9`, `Logic.lua:68`). Keep that meaning.
- Set row actions through secure macro attributes, and only out of combat (`Summon.lua:55, 60-61`). The guest row reuses `macrotext1` with `/invite`.
- Slash command branches go in `Core.lua:251-271`, and the help string at `:271` is updated with them.
- `ponytail:` comments mark known limits (`Summon.lua:21`).
- **Do not follow:** the `OnChat` signature, which throws away the channel. Each event's handler is wrapped in a small closure that passes the event name. Do not change `WUK.On` (`Core.lua:11-17`), because Trade, Comm and Board rely on the payload-only call.

## Design Decisions
1. **Channel-aware handler.** Register `function(text, sender) OnChat(e, text, sender) end` for each event. `WUK.On` stays as it is. This is the smallest change that gives `OnChat` the channel.
2. **Accept rule in Logic.lua.** `WUK.SummonAccept(event, name, group)` returns `"member"`, `"guest"`, or `nil` plus a reason:
   - Return `"member"` when `group == nil` or `group[name]`.
   - Otherwise return `"guest"` when the event is `CHAT_MSG_GUILD`.
   - Otherwise return `nil` with reason `"not in group"`.

   The function is pure and tested, and it matches the user's choice of guild only.
3. **Guest flag on the entry.** `QueueAdd` stays as it is. `OnChat` sets `r.guest = true` on the new entry when the result is `"guest"`. `QueueKeep` gains `or r.guest`, so a guest survives a roster prune and leaves only on TTL, a right-click or a successful summon. A member who leaves the group is still dropped right away. This matches the user's choice of TTL or summoned.
4. **Rows decide at render time.** In `UpdateSummonRows`, a row counts as a member when `group == nil or group[r.name]`, whatever the guest flag says:
   - **Member row:** current macro, `/target` then `/cast` the ritual.
   - **Guest row:** `macrotext1 = "/invite Name"`, a grey "invite" tag, no class icon and no failure text. `PreClick` doesn't set `pendingSummon` for a guest, so `row.guest` is checked.

   Once a guest joins, their row becomes a summon row on the next `GROUP_ROSTER_UPDATE`, because that event already calls `UpdateSummonRows` (`Summon.lua:141`).
5. **Drop-reason diagnostic.** `/wuk debug` toggles a session-only `WUK.debug` flag. When it is on, `OnChat` prints one line for each keyword message it drops: `summon: dropped <name> (<reason>)`. The reasons are `secret`, `self`, `not in group` and `queue full`. Messages without a keyword aren't printed, to avoid spam. `/wuk probe` also prints `known.ritual`. This is how the in-group failure gets found in-game. It is not a guess-fix.
6. **Fix the group failure after the diagnostic, in the same branch.** The implement phase ships 1–5, then asks for an in-game test with `/wuk debug` on. The reason it prints picks the fix:
   - `not in group` for a real member: fix the name normalisation.
   - `secret`: document the client limit and treat a secret roster or sender as unknown.
   - Nothing printed while rows stay hidden: check the `known.ritual` gate.

## What We're NOT Doing
- No new per-channel settings and no keyword customisation. Keywords stay hardcoded (`Logic.lua:49`).
- No guests from say or whisper.
- No change to `WUK.On`, Trade's healthstone queue or Comm.
- No automatic invites. The invite only happens when the player clicks the row.
- No saved debug flag. It is off at every login.
- No guessed fix for the in-group failure before the diagnostic shows its cause.

## Open Risks
- Forever may mark guild or party chat payloads as secret in some contexts. Then `OnChat` can't read them at all, and no addon change can queue them. The diagnostic will show `secret`.
- `/invite` in a secure macro is assumed to work on Forever, as it does on Classic Era. To verify in game.
- A guild member who joins a raid group your summon can't reach (another subgroup or zone) is a normal member row. Nothing changes there.
- Guests count toward `MAX = 10`, so guild chat could fill the queue. Accepted. The TTL clears it.
- Two release branches both used the 0.4.0 number. The next version bump should go to 0.5.1 in the TOC and CHANGELOG.
