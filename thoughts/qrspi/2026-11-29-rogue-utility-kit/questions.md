# Research Questions

## Context
Focus on the existing addons in this repo:
- `WarlockUtilityKit/`: ring UI, secure buttons, Comm, Board, Trade, Settings.
- `TackleBox/`: weapon temporary-enchant reads, item counting, map data and HereBeDragons pins.
- `WarlockCombatKit/`: Bindings.xml and the Secret guard.

Also cover the shared conventions for toc files, SavedVariables, tests and release workflows under `.github/workflows/`, `docs/index.html` and the root `README.md`. Do not read `source-rogue-addon-review.md` or `task.md`.

## Questions
1. How is WarlockUtilityKit's ring UI built? Trace the core badge, orbit buttons, text lines and view switching from frame creation to redraw. Then cover the secure buttons:
   - When are the `SecureActionButtonTemplate` buttons created?
   - When and how are their type, macrotext and spell attributes set?
   - How does the code handle combat lockdown for showing, hiding and moving frames, and for updating attributes?
2. How does TackleBox read weapon temporary enchants? Trace `GetWeaponEnchantInfo` from the event that triggers it (`UNIT_INVENTORY_CHANGED`, `TB.refreshers`) to the redraw. Report:
   - which return values are used (expiration, charges, enchant ID) and how main hand versus off hand is treated;
   - what happens right after login or reload;
   - how events are filtered or throttled;
   - whether any code uses `C_Item.GetWeaponEnchantInfo` or `C_PaperDollInfo.GetTemporaryEnchantmentInfo` instead of the global, and what any probe output or `thoughts/` notes record about these values in game.
3. How do the addons count items in bags and bank by item ID? Cover `GetItemCount`, `C_Container` scans and `GetContainerItemID`, and how those counts drive button states. Also: how does a secure button use a specific bag item or cast on a slot (TackleBox Actions, WUK stone buttons), and how does WUK's `Trade.lua` detect and fill the trade window?
4. How does WarlockUtilityKit's `Comm.lua` work? Trace a message end to end:
   - prefix registration and version field;
   - the paced send queue;
   - which channels it uses (party, raid, guild, whisper) and how they are selected;
   - behaviour in combat;
   - how received data reaches `Board.lua`.

   Also, how is the Settings window structured, and how does it store and apply options?
5. How does TackleBox store and show location data? Cover:
   - the `pools[uiMapID]` structure in `Data.lua` and `Core.lua`;
   - coordinate format and any area-ID to uiMapID handling;
   - player position reads (`GetBestMapForUnit`, `GetPlayerMapPosition`);
   - `C_Map.SetUserWaypoint`;
   - how the embedded HereBeDragons pin libraries are loaded and used;
   - where third-party data and libraries are credited, and how their licences are recorded (README, file headers, licence files).
6. What skeleton conventions do the addons share? Cover:
   - toc fields and load order;
   - `DEFAULTS` / `CHAR_DEFAULTS` with `MergeDefaults`;
   - the one-line `Secret(v)` guard and where it is applied;
   - slash command parsing and the `probe` subcommand's output;
   - the `Data.lua` / `Logic.lua` / `Core.lua` split;
   - how `tests/run.lua` loads pure-Lua files under plain Lua 5.1;
   - how `Bindings.xml` binds secure buttons in WarlockCombatKit and BusinessCard.
7. How is a new addon released and listed? Trace `package-wuk.yml` from its path trigger, through deriving the version from the toc, to creating the `wuk-v*` tag and the release. Then cover the `ADDONS` entry shape in `docs/index.html` and the addon list format in the root `README.md`.
