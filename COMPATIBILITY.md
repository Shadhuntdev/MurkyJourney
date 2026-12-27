# Compatibility and known limitations

## Clients

| Client | Interface | In the TOC | Status |
|---|---|---|---|
| Retail (Midnight 12.1.7) | 120107 | yes | Target. Not yet tested in the game client (see below). |
| Retail PTR 12.2.0 | 120200 | yes | Target. Not yet tested in the game client. |
| WoW Forever 1.60.x | 16001 | yes | Target. Not yet tested in the game client. |
| Classic Era 1.15.x | 115xx | **no** | Detected as `classic_era`. Not declared because it has not been tested. |
| Classic Progression (TBC–MoP Classic) | 20000–59999 | **no** | Detected as `classic_progression`. Not declared. |

The interface numbers are the ones TooltipExtraData 1.7.2 uses and loads with on Retail and Forever (December 2026).

If the addon is force-loaded on a client that is not declared ("Load out of date AddOns"), it still works and prints a one-time warning in the chat.

### Adding a Classic client

The code already avoids APIs that those clients might lack (see the table below). To add one, check that client's interface number in game with `/dump select(4, GetBuildInfo())`, add it to `## Interface:` (comma-separated, as in the TOC now), run through the "In-game checks" below on that client, and add the flavor to `Client.SUPPORTED` in `Compatibility/ClientDetection.lua`.

## WoW API used and fallbacks

| API | Use | If missing |
|---|---|---|
| `CreateFrame`, `CreateTexture`, `CreateFontString`, `SetScript("OnUpdate")` | everything | available in every client |
| `GetCursorPosition`, `GetEffectiveScale`, `GetLeft` | mouse control | available in every client |
| `Texture:SetColorTexture` | solid colors | `SetTexture(r, g, b, a)` |
| `Texture:SetGradient(orient, ColorMixin, ColorMixin)` (10.0+) | gradients | `SetGradientAlpha` (older clients) |
| `Frame:SetClipsChildren` | clip sprites to the field | the renderer hides Murky once it leaves the field; other sprites may stick out up to half their size at the edges |
| `Frame:SetDontSavePosition` | don't save the position in layout-local.txt | the client may also save the position (harmless) |
| `UISpecialFrames` | close with Escape | Escape does not close the window |
| `PlaySound(SOUNDKIT…)` | button click | silent (`pcall`) |
| `PlaySoundFile(path, "SFX")` | the game's own sound effects (`Assets/sound_*.ogg`) | silent |
| `Minimap`, `GetCenter`, `RegisterForDrag` | the minimap button | no `Minimap` frame: no button (`/murkyjourney` still opens the game) |
| `## AddonCompartmentFunc` | Retail minimap AddOns menu | ignored by other clients |
| `UnitFactionGroup("player")` | the zone route (Alliance or Horde) | the Alliance route; also for a character with no faction yet |
| `C_ChatInfo.RegisterAddonMessagePrefix` / `SendAddonMessage` | guild and friends scores | the global `RegisterAddonMessagePrefix` / `SendAddonMessage` (older clients); with neither, nothing is shared |
| `IsInGuild`, `GetGuildInfo` | the guild list, and clearing it when the guild changes | no guild list |
| `GetNumGuildMembers`, `GetGuildRosterInfo`, `C_GuildInfo.GuildRoster` / `GuildRoster` | hiding players who left the guild | everyone heard in the guild stays listed |
| `C_FriendList.GetNumFriends` / `GetFriendInfoByIndex` | asking online character friends | the global `GetNumFriends` / `GetFriendInfo`; with neither, no character friends |
| `BNGetNumFriends`, `C_BattleNet.GetFriendAccountInfo`, `C_BattleNet.SendGameData` / `BNSendGameData` | Battle.net friends in the same game | Battle.net friends are skipped |
| `Ambiguate`, `UnitName`, `UnitClass` | names (`Name-Realm` for other realms), our name and class | the realm is cut off by hand; no class color |
| `issecretvalue` (Midnight) | never reading a hidden (secret) value from an event | treated as plain values |
| `C_Timer.After` | delays (login announce, replies) | done at once; messages held in combat wait for the next one sent |
| `InCombatLockdown` | holding messages during combat | messages are sent at once |
| `RAID_CLASS_COLORS` | class colors in the lists | the skin's text color |
| `UnitOnTaxi`, `PLAYER_CONTROL_LOST` / `PLAYER_CONTROL_GAINED` | takeoff and landing | no `UnitOnTaxi`: flights are never seen; a missing event: `C_Timer` checks after picking a flight and the open window notice the change (a landing seen late keeps no time) |
| `hooksecurefunc("TakeTaxiNode")`, `TaxiNodeName`, `NumTaxiNodes`, `TaxiNodeGetType` | the route picked on the flight map | the bar shows "In flight" with no route, and no time is learned |
| `GetTaxiMapID`, `C_TaxiMap.GetAllTaxiNodes`, `C_Map.GetPlayerMapPosition` | where the player is along a route flown for the first time (the bar fills with an approximate time left) | without them, or with no position (instances), a new route shows a pulsing bar and the time in flight; a position that is a Midnight secret value (combat), not a number or (0,0) is skipped, and every call is in `pcall` |
| `TaxiGetSrcX/Y`, `TaxiGetDestX/Y`, `C_Map.GetBestMapForUnit`, `C_Map.GetMapInfo`, `Enum.UIMapType` | the route's line on clients without `C_TaxiMap` (Forever), on the taxi map or the player's continent | the first position is compared with the route: if it is far, the path is read with Y flipped, and if that is far too the path is dropped (learned pace or the pulsing bar) |
| `GetNumRoutes`, `TaxiGetNodeSlot`, `TaxiNodePosition` | the stops of the route and where they lie on it | without positions, a stop's time is only known from an earlier flight that ended there; without hops, landing early shows "next stop" without an ETA |
| `hooksecurefunc("TaxiRequestEarlyLanding")` | the player asks to land at the next stop (Blizzard's leave-vehicle button calls it in Retail and Classic; no event says so) | the bar keeps the first destination until landing |
| `IsInGroup`, `IsInRaid`, `LE_PARTY_CATEGORY_INSTANCE` | the Share ETA channel | `GetNumRaidMembers` / `GetNumPartyMembers` (older clients); with neither, the button stays off |
| `C_ChatInfo.SendChatMessage` (11.x) | sending the ETA | the global `SendChatMessage` |
| `Settings.RegisterCanvasLayoutCategory` / `RegisterAddOnCategory` | the page in Options → AddOns | `InterfaceOptions_AddCategory` (older clients); with neither, only `/murkyjourney flight on|off` |
| `C_AddOns.GetAddOnMetadata` | the version on the options page and for What's New | the global `GetAddOnMetadata`; else "?" |

The game does not use protected functions, does not modify Blizzard frames and does not act on the character. It only reads the cursor position. The exceptions, for flight mode: post-hooks (`hooksecurefunc`) on `TakeTaxiNode` (which flight was picked) and on `TaxiRequestEarlyLanding` (a landing at the next stop was asked for). They only read, after the client ran the function; they change nothing and cause no taint.

## What has been verified (outside the game)

Run with `python scripts/run-tests.py` (embedded Lua 5.1):

- **Engine (`tests/core_test.lua`, 279 checks with the leaderboard and flight times):** in 650+ bounces Murky never reaches the third target up (it stays 13+ px below touching it), and every bounce reaches the second one; the take-off ramps up smoothly; the run waits on the snow until a click, and before the first target you can land and jump again; the jump curve used by the generator matches the simulation; generated targets are always within reach (30 seeds, a bot climbs 120+ targets in 240 s without falling); one bounce can skip a target (a bot skipping on purpose did it 755 times) and cross the full field width; placement uses all four patterns, spreads targets over the field and always needs some sideways movement; optional fork targets appear; targets get smaller with height (0.97 → 0.65); whelps can be caught and double the score; a jump goes crouch, leap, (somersault,) rise, apex and fall with no running in the air, every whelp gives a somersault and few targets do (it changes nothing in the jump); missing the targets starts a fall that keeps speeding up, lands back at the start within the time limits, crashes and gets up (or Pepe catches it 120 px above the ground and sets it down, with the same score) and then ends the game; afterwards Murky walks on the snow with the idle animation; the same path at 30 and 240 FPS; a 5 s hitch simulates at most 0.25 s; pausing freezes the simulation; record logic; the zone index changes every 50 targets and stops at the end of the route; the High Scores list stays sorted, puts ties below the older game and keeps only the top 10; targets are only recycled where the camera can no longer go back; the camera keeps Murky on screen (26–86% of the field height while climbing).
- **Story mode (both test files):** the path of a chapter ends at its only goal and nothing is spawned after it; every chapter starts harder than its zone in Arcade; a bot completes the first and the last chapter; test mode has 10 targets per chapter, opens only the completed ones and the next, and keeps the completed ones without a best score; the introduction, map, chapter card, falling, chapter done and ending follow each other; the story touches no record; no objects created.
- **Leaderboard (`tests/core_test.lua`):** records are read and checked (bad, huge or non-numeric values, unknown zones, stand-in names are refused), encode/decode round trip, a lower score never replaces a best, ties fill in details, alts merge by install id and a copied id takes no row and deletes none, a reset record is replaced by the next best, big scores keep every digit, our own alts are left out, ranking with our own row and ties by date.
- **Skins, sidebar and sharing (`tests/addon_test.lua`):** the sidebar folds and unfolds (window width, saved); with none picked each character gets its faction's skin; the dragon's is locked until the story is finished; every skin applies, its textures exist on disk and switching creates no objects; the guild tab outside a guild, the friends tab with only you; joining a guild sends a request and our best; guildmates' records are kept, bad records / other prefixes / hidden names are dropped, alts merge, a copied install id takes no row, namesakes on other realms are kept apart, former guildmates are hidden (an incomplete roster hides nobody), the Share Score button sends to the guild and friends and cannot be spammed, our own alts are left out; requests are answered at most once a minute; nothing is sent in combat and it goes out afterwards, unless sharing was turned off meanwhile; changing guild clears its records; online friends are asked and answered, strangers ignored; sharing off sends and keeps nothing and the tab says so; the Options buttons switch skin and sharing.
- **Whole addon on a mocked API (`tests/addon_test.lua`, 464 checks, flight mode included (landing at the next stop too): opening on takeoff as it was left, the bar and its mount per faction, learned route times, Share ETA to the party, the options page on both options APIs, no objects created while flying):** loads in TOC order on Retail (120107), Forever (16001) and as "unsupported" Classic Era (11507); SavedVariables are created; `/murkyjourney` opens the window; every texture path exists; the start screen; Murky follows the cursor with a 0.8 effective UI scale; the field is clipped; the Escape registration; the Restart button; no automatic jump at the start, the click-to-jump hint, a click on the field jumps (no double jump in the air); after a miss Murky falls back to the start before the results, and walks on the snow on the results screen; hiding the window pauses, no simulation while hidden, the pause screen appears when shown again; combat pauses; game over shows results and saves the record; the record is kept after a simulated `/reload`; slash commands; zones: the Alliance route starts in Elwynn and the Horde one in Durotar, 50 targets fade the sky into the next zone and show its name, snow only in Winterspring, the last zone stays, every zone has a localized name and its textures on disk; main menu: Continue is dimmed with no paused run and does nothing, opening the menu during a run pauses it and Continue resumes it, High Scores shows the list or the empty message, a finished game enters the list with its zone and the results show its rank, the list is kept after `/reload`, `resetrecord` and `/murkyjourney scores`; the progress made on a beta is deleted once, with a message, keeping the options and flight times, and later versions delete nothing; records made on a beta are dropped, those of any final version count; a new game while Murky falls or gets up keeps the lost run's score; a jump is drawn mirrored to both sides, with the target giving way under Murky; **no frames, textures or font strings are created during a game**.
- **Visual composition:** `Images/gameplay_simulated.png` is built from the renderer's real draw data.
- **Lua 5.1 syntax:** every file is loaded by a real Lua 5.1.

## Needs the real client (still to do)

These can't be checked outside WoW, so they haven't been tested yet, except the ones marked as tested:

1. The addon appears in the AddOns list and loads with no Lua errors (use BugSack/BugGrabber or `/console scriptErrors 1`) on Retail and on Forever.
2. The TGA textures show with transparency and no edges (they are 32-bit, power-of-two sizes, uncompressed, bottom-left origin).
3. Fonts and outlines (`STANDARD_TEXT_FONT`, `OUTLINE` / `THICKOUTLINE`) look right, including Spanish characters (á, é, ñ, ¡).
4. Real mouse control at several UI scales (`/console uiScale`) and with `/murkyjourney scale 0.7`.
5. `SetClipsChildren`: targets and whelps are cut cleanly at the field edges.
6. Escape closes the window and the game pauses; showing it again shows the pause screen.
7. Entering combat with the game open pauses it.
8. The record is still there after `/reload` and after logging out.
9. Performance: `/fps` with the game open and closed. It should make no difference with the window closed (no OnUpdate runs).
10. Retail: the addon compartment entry opens the game.
11. Zones: a Horde character starts in Durotar and an Alliance one in Elwynn; at 50 targets the sky fades into the next zone and its name shows; snow only falls in Winterspring. The targets are easy to see on every sky.
12. Main menu: the two modes side by side and the four buttons under them fit on the field in English and Spanish, Continue Game looks dimmed when there is no run, and the scoreboard columns (long Spanish zone names, player names, dates) do not overlap.
13. Skins: each of the five looks right (frame corners and edges meet, the rounded panel corners match their fill, the ribbon sits on the top edge, the Classic band and gold title); switching skins in Options redraws everything open; the sidebar fold arrow narrows and widens the window.
14. **Guild scores showing up on Forever: tested in the game client (2026-12-22, 0.4.4-beta); the rest is still to do.** Guild sharing between two accounts in the same guild (on Forever too, with characters that have a surname; both on this version): both see each other in the Guild tab after login (about 15 s); a new record shows up for the other one; leaving or changing guild clears the list; nothing is sent in combat.
15. Friends sharing: a character friend and a Battle.net friend in the same game (Retail, and Forever if Battle.net game data works there) appear in the Friends tab; turning sharing off stops it.
16. Midnight: no errors from secret values in the addon message events.
17. Minimap button on Retail and Forever: it sits on the minimap edge, click opens and closes the game, dragging moves it around and the place is kept after `/reload`; Options and `/murkyjourney minimap` hide and show it.
18. Flight mode on Retail and Forever: picking a flight opens the game (as it was left) with the bar and the right mount; the route names are short (no ", Zone"); landing removes the bar and pauses; the second flight on the route shows the time left and it ends near 0:00; the window grows down without covering the sidebar.
19. Share ETA in a party, a raid and an instance group (Retail): the message goes to the right channel, also in Midnight (no restriction on chat messages from a click during a flight); off when alone. On a route flown for the first time it turns on with the approximate time, and the message says "about".
20. Options → AddOns → Murky's Journey shows the page on Retail and on Forever, and the switch is kept after `/reload`.
21. `PLAYER_CONTROL_LOST` / `PLAYER_CONTROL_GAINED` fire on taxi takeoff and landing in both clients (otherwise the fallback checks take over and landings with the window closed are not timed).
22. Landing at the next stop (leave-vehicle button on a flight with stops, Retail and Forever): the bar switches to the stop with "(landing early)", the time left matches, Share ETA names the stop, and the time to the stop is kept after landing. Also from the gamepad and possess bars, which call the same function.
23. A route flown for the first time (Retail and Forever): the bar starts empty and fills as the flight goes on, the mount at the edge of the fill, never moving back; the "≈" time left is close to the real one and ends near 0:00. Check that `C_Map.GetPlayerMapPosition` on the flight map's id gives positions during the flight; on Forever, check whether these APIs exist at all (without them the old pulsing bar shows). On Forever also check the `TaxiGetSrcX`/`TaxiGetDestX` path: the bar must move forward, not freeze at the start (a path in another space is dropped; see whether `flipY` was needed). After one new route is flown, a second new route on the same continent shows "≈" from takeoff (learned pace). In combat during a flight on Retail, no Lua errors and the "≈" keeps counting down.
24. **Tested in the game client (2026-12-21).** `/reload` in the middle of a flight (Retail and Forever, a known route and a new one): the bar comes back with the route, the fill where it was (not full) and the right time left; the new route keeps filling by position. After landing, the route's time is still right. Logging in on the ground drops the saved flight.
25. **Tested in the game client (2026-12-21).** Winterspring by day (reach it in test mode): the sky fades in with mountains, the frozen lake and pines; the snow blows sideways and the white targets are still easy to see against the light sky; no drop in frame rate with the 64 flakes.
26. **Story mode tried in the game client (2026-12-22): works well; the rest of this list is still to do.** Story mode (use test mode to go through it quickly): the introduction, map, chapter card and ending look right in English and Spanish and in the five skins, with no text over another; a click on the chapter card makes Murky jump; the feather and the cage (with its chain) are easy to see and to reach; progress is still there after `/reload`.
27. Onyxia's Lair in Arcade and in chapter 10: the white targets are easy to see over Onyxia and the lava.
28. Pepe on Murky's head in Arcade after the story: he sits on the head in every pose and turns with Murky.
29. Story difficulty with a real player: 200 targets per chapter take a bot about 6 minutes; check that they are neither too long nor too hard.
30. **Tested in the game client (2026-12-22).** The version beside the Main Menu button doesn't touch the title ribbon with the sidebar folded, in the five skins; the Test mode check button in Options → AddOns works and is kept after `/reload`.
31. After updating to 1.0.1 from 0.7.0-beta or 1.0.0 (Retail and Forever): the scores, the lists and the chapters start from zero with one message in the chat, the options stay, and after a `/reload` new progress is still there and the message doesn't come back. Two players with 1.0.1 see each other's scores. The sharing help in Options doesn't touch the Back button, in English and Spanish.
32. A story chapter completed in test mode is still there after `/reload`, and the map goes on from the next one.
33. Pepe's new cage (chapter 10 and the introduction): thin bars, easy to see over the lair, with his face visible.
34. Losing (Retail and Forever): Murky spins smoothly around its center with no cut corners, and looks the right way (left and right) once it is up; the dust has the color of the ground; the results come when Murky can move again; closing the window or `/reload` in the middle leaves nothing on screen.
35. Losing in Arcade with the story finished (after his save): Pepe dives, catches Murky just above the ground and ends on its head.
36. Jumping (Retail and Forever): Murky crouches on the target, springs up and leans the way it goes, to both sides, with no cut corners or streaks at the edge of the sprite; a whelp gives a full somersault and Pepe hops over it.
37. Skins (Retail and Forever): a new Alliance character gets the blue and gold skin and a Horde one the red and iron skin, from the first time the window (or the flight bar) opens; the dragon's skin is dimmed in Options with Pepe's cage beside it, and can be picked after the ending.
38. Pepe's save (Arcade, story finished): on the first miss he catches Murky, carries it up in view and flies off; the run goes on and the second miss ends it.
39. Pepe's feathers (test mode gives one every 10 targets): the feather is easy to see, bounces Murky and flies to the counter; a click in mid-air spends it. The counter doesn't touch the zone's name, on every skin, and shows "×".
40. The card on the first Arcade run with Pepe: the texts fit in English and Spanish, it doesn't cover "Click to jump!", and it is gone after the first click, also after `/reload`.
41. A long fall shows each zone climbed with its name, with no black or stuck sky between them; a new game starts in the first zone.
42. A click on the results screen, away from the buttons, makes Murky hop; the buttons work as before.
43. The window is dragged from its border, the score bar and the sidebar, not from the field, and stays where it was left after `/reload`.
44. **Heard in the game client (2026-12-24): they sound right; the rest is still to do.** Sound effects (Retail and Forever; restart the client after installing, new files are not seen by `/reload`): each one plays, none is too loud or tiresome over a long run, they follow the effects volume, and the "Sound effects" check button in Options → AddOns turns them off and is kept after `/reload`.
45. **Seen in the game client (2026-12-25): looks right; the rest is still to do.** Pearls (Retail and Forever; restart the client after installing, there are new files): the pearl shows inside the texts, at the height of the letters, in the score bar, results, lists, sidebar, main menu and story map, and nothing overlaps or is cut with 23 pearls or more; earning one shows "+1" with its sound; old records are converted once, with a message in the chat; a record from 1.0.2 shows up converted in the guild and friends lists; the five lines of help fit above the buttons of the main menu.
46. **Seen in the game client (2026-12-25): looks right; the rest is still to do.** High Scores, Options and the story map fill the window under the title band, on every skin, with the sidebar open and folded and during a flight (the flight bar stays visible): nothing of the field, the score bar or the sidebar shows through, folding with one open adjusts it, and the window still drags from the title band.
47. **Seen in the game client (2026-12-25): looks right; the rest is still to do.** What's New (Retail and Forever; restart the client after installing, there are new files): it opens a few seconds after the login, not in combat or on a flight, fits on every skin in English and Spanish with the sidebar open and folded, the wheel scrolls it if it doesn't fit, Escape and Close close it, it stops opening once ticked, and the Options button and `/murky changelog` open it.

## Known limitations

- **The window is not resizable.** Use `/murkyjourney scale`.
- **The record is per account** (SavedVariables), not per character.
- On a client without `SetClipsChildren` (none of the target clients), sprites can stick out a little at the field edges.
- The game pauses when combat starts but does not hide the window. Close it with Escape if you need the space.
- **Flight times are learned per route**, by flying it once; the last time flown is kept, so a flight cut short (a disconnect) can leave a wrong time until the next full flight. A `/reload` (or a relog) during a flight resumes it from the SavedVariables (`flight.active`): route, time left and fill go on where they were, to the second.
