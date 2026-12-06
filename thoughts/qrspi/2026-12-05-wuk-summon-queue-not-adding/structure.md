# Structure Outline

## Approach
First give `OnChat` the channel and a drop-reason diagnostic, so the in-game failure inside a group can be traced to one cause. Then fix that cause. Then add guild guests (a `guest` flag, the keep rule, `/invite` rows) on top of the same accept rule. Every phase ends with a deploy to `_forever_\Interface\AddOns` and an in-game check.

## Phase 1: Channel-aware accept + drop diagnostic
`OnChat` learns which channel each message came from. It routes the accept decision through a pure `Logic.lua` rule. With `/wuk debug` on, it prints why each keyword message was dropped. `/wuk probe` reports whether Ritual of Summoning is known. Acceptance doesn't change yet: members only, as today.

**Files**: `Logic.lua`, `Summon.lua`, `Core.lua`, `tests/run.lua`
**Key changes**:
- `WUK.SummonAccept(event: string, name: string, group: table|nil): "member"|nil, reason: string|nil`. This is new. It returns `"member"` when `group == nil or group[name]`, and otherwise `nil, "not in group"`. The guest branch comes in Phase 3.
- `OnChat(event, text, sender)`: now takes the event first. Each drop point calls `Drop(name, reason)`, with reasons `secret`, `self`, `not in group` and `queue full`.
- `Summon.lua:139-140` registration: each event is wrapped as `function(text, sender) OnChat(e, text, sender) end`.
- `WUK.debug: boolean`. It is session-only. `/wuk debug` toggles it in `Core.lua:251-271`, and the help string at `:271` is updated.
- `WUK.Probe()` prints `known.ritual`.

**Verify**: `lua tests/run.lua` passes, with new `SummonAccept` cases for member, unknown roster, non-member and the guild non-member, which is still `nil` in this phase. Deploy. In game, in a party, turn on `/wuk debug`. A member types `123` in party chat. Then either their row appears, or a drop reason prints. Write down the reason.

---

## Phase 2: Fix the group-member failure
Apply the fix that the Phase 1 reason points to (design decision 6). Afterwards, members who type in party or raid chat are queued and can be summoned.

**Files**: depend on the cause. Each cause's likely files and change:
- **`not in group` for a real member.** Files: `Core.lua:128-132` and `Summon.lua:87`. Change: normalise both names the same way.
- **`secret`.** Files: `Summon.lua:86` and `README.md`. Change: document the client limit.
- **No print, and rows hidden.** Files: `Core.lua:53`, `91-97` and `Summon.lua:58, 75`. Change: fix the `known.ritual` gate.

**Key changes**: if the fix is pure logic, it goes in a `Logic.lua` helper with a test, for example a name normaliser.

**Verify**: `lua tests/run.lua` passes. Deploy. In a party, a member types `123` or `summon` and a row appears. Left-click summons them, and a successful ritual removes the row.

*This phase can't be fully specified until Phase 1 runs in game. Stop here and wait for the user's report.*

---

## Phase 3: Guild guests with invite rows
A guild member outside the group who types a keyword in guild chat is queued as a guest. The row is tagged "invite" and left-click invites them. Once they join, the row becomes a summon row.

**Files**: `Logic.lua`, `Summon.lua`, `tests/run.lua`
**Key changes**:
- `WUK.SummonAccept` returns `"guest"` when `event == "CHAT_MSG_GUILD"` and the sender is not in the group.
- Queue entry `{ name, at, guest: boolean|nil }`. `OnChat` sets `guest = true` after `QueueAdd` when the accept result is `"guest"`.
- `WUK.QueueKeep(r, now, ttl, inGroup)` also keeps the entry `or r.guest == true`. The TTL still applies.
- `UpdateSummonRows`: a row counts as a member when `group == nil or group[r.name]`.
  - **Member row:** current macro.
  - **Guest row:** `macrotext1 = "/invite " .. r.name`, a grey "invite" tag, no failure text, and `row.guest = true`.
- Row `PreClick` skips `pendingSummon` when `self.guest` is set.

**Verify**: `lua tests/run.lua` passes, with new cases:
- `SummonAccept` guild guest returns `"guest"`.
- Say and whisper non-members stay `nil`.
- `QueueKeep` keeps a guest when the roster is known and the guest isn't in it.
- `QueueKeep` drops an expired guest.

Then deploy and check in game:
- A guildie outside the group types `summon` in guild chat. An invite row appears.
- Click it. They get an invite.
- They join. The row turns into a summon row on the roster update.
- Summon them. The row is removed.
- A /say message from a non-member is still dropped. `/wuk debug` shows `not in group`.

---

## Phase 4: Docs and version
Write down the behaviour change and bump the version.

**Files**: `WarlockUtilityKit.toc` (version 0.5.1), `CHANGELOG.md`, `README.md` (Summon queue section `:68-80`, slash table `:140`)
**Key changes**:
- CHANGELOG 0.5.1 entries:
  - The fix from Phase 2.
  - Guild guests and invite rows.
  - `/wuk debug`.
- README:
  - Which channels can queue non-members.
  - `/wuk debug` row in the slash table.

**Verify**: `lua tests/run.lua` passes. The TOC shows 0.5.1. Deploy, and the in-game AddOns list shows 0.5.1.

## Testing Checkpoints
- **After Phase 1:**
  - Tests pass.
  - `/wuk debug` prints a drop reason for each keyword message it drops.
  - `/wuk probe` shows `known.ritual`.
  - Queue behaviour is unchanged.
  - The user has reported the reason seen in a party.
- **After Phase 2:**
  - Party and raid members are queued from chat and can be summoned.
  - The root cause is written in the plan.
- **After Phase 3:**
  - Guild non-members are queued as invite rows that become summon rows when they join.
  - Say and whisper non-members are still dropped.
  - Guests survive roster pruning until the TTL ends.
- **After Phase 4:**
  - Version 0.5.1 is set, and CHANGELOG and README are updated.
