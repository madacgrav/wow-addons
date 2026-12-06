# Research Questions

## Context
Focus on the WarlockUtilityKit addon (`WarlockUtilityKit/`), mainly `Summon.lua`, `Logic.lua`, `Core.lua` and `tests/run.lua`, plus the WoW Forever (Interface 16001) API facts that apply to chat events, group rosters and "secret" values. Use git history (`git log -p` on these files) to see how this code changed over time.

## Questions
1. Trace a `CHAT_MSG_PARTY` / `CHAT_MSG_RAID` / `CHAT_MSG_SAY` / `CHAT_MSG_WHISPER` event from registration in `Summon.lua` through `WUK.On` in `Core.lua` to `OnChat`. What arguments does the dispatcher pass to the handler, in what order, and does that match the parameters `OnChat(text, sender)` expects? How does the dispatcher handle several handlers for the same event (for example `Trade.lua` also listening to `CHAT_MSG_WHISPER`)?
2. What does `WUK.Secret` do, where is it defined, and on the Forever client which chat event payloads (message text, sender name) or unit names can be secret values? Under what conditions would it return true for normal chat?
3. How does `GroupNames()` in `Summon.lua` build its set of names (which APIs, realm handling, solo / party / raid cases, secret names), and how does that compare to the name `Ambiguate(sender, "none")` gives back for the same player? How is each registered chat channel treated (party, raid, guild, say, whisper), and what happens to a sender who posts in `CHAT_MSG_GUILD` but is not in the player's group, both when the message arrives and later during pruning?
4. How do `WUK.IsSummonRequest`, `HasWord` and `WUK.QueueAdd` in `Logic.lua` behave on inputs like "summon", "123", "Summon pls" and messages with punctuation or chat links? What do `tests/run.lua` cover here, and do the tests pass today?
5. After `QueueAdd`, how does a new entry reach the screen: `WUK.UpdateSummonRows`, the pin/`pinned` state, `WUK.QueuePrune` with `WUK.QueueKeep` (TTL, `at` timestamps from `time()` vs `os.time`), combat deferral and the `WUK.refreshers` / `GROUP_ROSTER_UPDATE` paths? Under what conditions would a queued entry be removed or hidden right away?
6. What changed in `Summon.lua`, `Logic.lua`, `Core.lua` and the init/event wiring (`WUK.inits`, load order in `WarlockUtilityKit.toc`) between the 0.4.0 release and the current 0.5.0 code, including the ring-view and dual-spec work?
