# Task

WarlockUtilityKit (WUK) bug: the summon queue no longer adds people when they type "summon" or "123" in chat. Assumed to have worked before 0.5.0 (ring views, dual spec). Find the root cause in the chat-to-queue path and fix it so people who post a summon keyword are queued again.

Requirement: summon requests must work from party chat and guild chat.

Decision (user, 2026-12-05): queue guild-chat requests from people outside the group too, as a reminder to invite them. This changes the 0.4.0 rule that the queue only holds group members (the sender filter in `OnChat` and the prune in `QueueKeep`). Ritual of Summoning can only target party or raid members, so design must decide how a non-group entry looks and behaves (click to summon, pruning on roster change) until the person joins.
