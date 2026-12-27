# Changelog

All notable changes to this project will be documented in this file.

The format is based on Keep a Changelog,
and this project follows Semantic Versioning.

## [Unreleased]

## [1.1.1] - 2026-12-27

### Added
- For development: `scripts/play.py` plays the game in a desktop window, without WoW.

### Fixed
- **Share ETA** stayed off in a group on a route flown for the first time, even with a time left on the bar. It now shares that estimate and says it is approximate ("Arriving at Auberdine in about 52 s.").

## [1.1.0] - 2026-12-25

### Added
- **Pearls.** Fill up your points and you earn a pearl, with its own sound; the points left over count toward the next one. The first pearl takes 1,000,000 points and each one costs 250,000 more. Lists rank by pearls first, then by points.
- **What's New window** after each update, with the changes of the last three versions in English and Spanish. Tick the box to hide it until the next update; open it again from Options or with `/murky changelog`.

### Changed
- **A whelp doubles the points toward your next pearl**, not your whole score, so scores no longer grow into numbers nobody can read. Every score shows its pearls and shortened points.
- High Scores, Options and the story map now fill the whole window, so every score fits on one line.
- Your records are kept: those above a million are converted to pearls, once, in the same order. The conversion is approximate. The original numbers stay in the saved data.
- Records from players on 1.0.0 to 1.0.2 are converted too. They will see yours as a plain number, lower than theirs, until they update.

### Fixed
- Records above 9.01Qa now reach the guild and friends lists.

## [1.0.2] - 2026-12-25

### Changed
- Every score is shortened (like 71.9B), wherever it is shown: the main menu, the results, the story map and finished chapters too. New suffixes for the biggest ones: Sx, Sp, Oc, No and Dc.

### Fixed
- Huge scores no longer run off the window in the results and under the Arcade button.
- The zone name no longer shows through the results title or behind Murky in the main menu: it is hidden while a menu is open.

## [1.0.1] - 2026-12-24

### Changed
- **Everyone starts from zero in the final version.** The scores, lists and story chapters made on the betas are deleted, once, the first time you log in with this version. Your options and flight times are kept. If you played a beta and then 1.0.0, what you did in 1.0.0 is deleted too. From now on, updates keep your progress.
- Your guild and friends lists only take games played on the final version.

### Fixed
- In the main menu, your place in the guild and friends lists no longer covers the small Murky.

## [1.0.0] - 2026-12-24

The first final version.

### Added
- **Sound effects** for jumps, targets, whelps, Pepe and his feathers, falls, crashes, results and finished chapters. All original, at the volume of the game's effects. Turn them off in Options → AddOns → Murky's Journey.
- Once you have rescued Pepe, he sits on Murky's head in the main menu too.
- `/murky resetstory` starts the story from the beginning. The record and the High Scores are kept.

### Changed
- **Updating no longer deletes your scores.** Your record, High Scores, lists and chapters from 0.7.0-beta are kept, and so will be those of later versions.
- Your lists show guildmates and friends with any version of the addon. Those still on a beta only see your scores once they update.

### Removed
- The test mode check button in Options → AddOns. If you had it on, it no longer applies.

### Fixed
- In High Scores, big scores are no longer cut off (they are shortened as in the sidebar, like 71.9B) and dates stay on one line.
- The X of the close button is centered, and the arrows that hide the sidebar are big enough to see and point the way it goes.

## [0.7.0-beta] - 2026-12-23

### Added
- **Pepe saves you once per Arcade run**, once you have rescued him: the first time you miss, he catches Murky at once, carries it over the second target above and flies off. The targets skipped give nothing.
- **Pepe's feathers**, in Arcade with him: every 200 targets you touch, one appears a bit further up. Picking it up bounces Murky like a target, without points. A counter at the top of the field shows how many you have; they last for that run.
- **An extra jump:** a click in mid-air spends a feather on a jump like the first one.
- A card explains all three on the first Arcade run with Pepe.
- After losing, a click makes Murky hop behind the results. Just for fun.

### Changed
- **When Murky falls you see the zones you climbed**, from the last to the first, with their names. Long falls take a bit longer (up to 5 seconds) so you can see them.
- The window can be dragged from its whole frame and the sidebar, not only from the title bar.
- Your name no longer has "(you)" after it in the lists; your row is still highlighted.

## [0.6.0-beta] - 2026-12-23

### Added
- **Murky's jump has its own animation:** it crouches on the target, which gives way under it with a puff of dust, springs up stretched and leans the way it goes. Whelps always give a **somersault**, and once in a while a target does too. It is only for show: jumps are as high and as long as before.
- **Every new beta version deletes all scores**, once, and says so in the chat: the record, the High Scores, the guild and friends lists and the best score of each story chapter. This can't be undone. Completed chapters, options and flight times are kept.
- **Losing has its own animation:** Murky spins out of control all the way down, crashes in a cloud of dust the color of the ground, and gets up dizzy before the results.
- **Pepe to the rescue:** once you have finished the story, in Arcade Pepe dives after Murky, catches it just above the ground and sets it down. It is only for show: the game ends and the score is the same.

### Changed
- **Alliance Blue is now royal blue and gold, and Horde Red blood red, iron and bone**, after each faction's crest.
- **Each character starts with its faction's skin** until you pick one in Options; what you pick is used by all of them, as before. If you had Alliance Blue, pick it again to keep it on your Horde characters.
- **Black Dragon Scale is now the prize for rescuing Pepe:** it is locked until you finish the story. If you were using it, it comes back when you do.
- Murky no longer runs in mid-air, only on the ground.
- Guildmates and friends need the same beta version as you to appear in your lists, so old scores don't come back. The first final version starts from zero too.
- Test mode keeps the story chapters you complete (each feather is a checkpoint), without a best score, and no longer opens them all: only the completed ones and the next can be picked.
- Pepe's cage has more and thinner bars, and its hoop no longer covers his eyes.

### Fixed
- Starting a new game while Murky is still falling or getting up no longer loses the score of the last one.
- A player who copied another's install id could delete them from your guild or friends list; now nothing is deleted.
- Turning sharing off also cancels what was waiting to be sent, and its help text now mentions the addon version and the random id that groups your characters.
- Completing a chapter again shows every feather you have found, not only those up to that chapter.

## [0.5.0-beta] - 2026-12-22

### Added
- **Story mode:** climb the ten zones, one per chapter, to rescue Murky's friend Pepe from Onyxia's Lair. A chapter ends at one of Pepe's feathers, 200 targets up; the last one, at his cage. It is a bit harder than Arcade. It has an introduction, a map of the chapters (replay any you have opened), your best score in each chapter and an ending. Falling only repeats the chapter. The story does not count for the record, the High Scores or the guild and friends lists.
- Finishing the story brings Pepe along: he rides on Murky's head in Arcade.
- The addon's version, beside the Main Menu button.
- **Onyxia's Lair**, the last zone of both routes, 450 targets up in Arcade.

### Changed
- The main menu has two buttons, **Story** and **Arcade** (the game as it was), instead of New Game, each with your progress under it.
- The test mode switch moved from the main menu to a check button in the game's own options (Options → AddOns → Murky's Journey).
- Test mode also applies to the story: chapters of 10 targets, all of them open, and no progress saved.

### Known issues
- Versions up to 0.4.4-beta don't know Onyxia's Lair: guildmates and friends who haven't updated won't see a best game that reached it.

## [0.4.4-beta] - 2026-12-21

### Fixed
- WoW Forever: guildmates' and friends' scores never showed up, because names with a surname ("Name Surname") were dropped as invalid. Every player needs this version to answer the others' requests.

### Changed
- The Share Score message tells the guild apart from the number of friends.

## [0.4.3-beta] - 2026-12-21

### Changed
- Winterspring is now drawn by day: snow-covered mountains, the frozen Lake Kel'Theril with broken columns, snowy pines and a blizzard (more snow, blown sideways by the wind). The old night scenery is kept only as the fallback for an unknown zone.

### Fixed
- Big numbers no longer spill out of the score bar and the sidebar: from 100,000 up they are shortened to three digits and a suffix (331B). The high scores sheet still shows them in full.
- A value in the score bar that doesn't fit beside its label (the height, long Spanish labels) gets a smaller font instead of running into the label.
- The date in the high scores sheet fits on one line: the date column is wider and the zone and targets columns a little narrower.
- A `/reload` during a flight no longer leaves a full bar that says "In flight": the flight is saved (`flight.active`) and the bar picks it up where it was, with its route, fill and time left.

## [0.4.2-beta] - 2026-12-21

### Changed
- A route flown for the first time gets a better time left: after a few seconds it follows the speed you are actually flying, and once you have flown any route on a continent, a new route there shows "≈" from takeoff (the learned pace per map, `flight.pace`).
- Clients without `C_TaxiMap` (WoW Forever) build the route from the taxi map's hops, so the bar can fill there too. The first position checks that the route and the player are on the same map space; if not, the bar falls back to the pulsing one.

### Fixed
- Flying in combat on Retail (Midnight) could raise Lua errors every half second: a hidden (secret) position is now skipped, and every position call is protected.
- The "≈" time left no longer freezes when positions stop coming in; it keeps counting down.

## [0.4.1-beta] - 2026-12-21

### Changed
- The flight bar now fills on a route flown for the first time too: it follows where you are along the route on the map, with the gryphon or wind rider at the edge of the fill, and shows an approximate time left ("Arriving in ≈1:30"). Share ETA still waits for a known time. Clients without map positions (or in an instance) keep the old "New route" bar.
- Landing at the next stop on a new route picks the stop from where you are along the route.

## [0.4.0-beta] - 2026-12-20

### Added
- **Flight mode.** Taking a flight opens the game just as you left it (a run in progress waits on the pause screen). A bar under the play field shows the route, a gryphon (Alliance) or a wind rider (Horde) moving with the flight, and the time left. On landing the bar goes away and a running game pauses.
- Flight times are learned: the first flight on each route is timed and kept (`flight.routes`); until then the bar shows "New route" and the time in flight.
- **Share ETA** button next to the flight bar: tells your party, raid or instance group when you arrive ("Arriving at Ironforge in 1 min 16 s."). Off outside a group and on routes without a known time.
- A page in the game's options (**Options → AddOns → Murky's Journey**) with the switch "Open the game when you take a flight" (on by default), and `/murkyjourney flight on|off`.
- **Landing at the next stop** (the leave-vehicle button during a flight) is followed: the bar, the time left and Share ETA switch to the next stop of the route. Its time comes from an earlier flight that ended there, or from its share of the whole route's time by distance; with neither the bar says "next stop" without an ETA. The real time to the stop is then kept for next time.
- Original gryphon and wind rider sprites (`scripts/mounts.py`).

## [0.3.0-beta] - 2026-12-20

### Added
- **Test mode** switch in the top corner of the main menu: when on, a new zone starts every 10 targets instead of 50 (`TEST_ZONE_TARGETS`) and a click in mid-air bounces like a target (no points), from the next new game. Saved in `testMode`.
- The name of the current zone is always shown at the top of the play field, sized to span half its width.
- **Share Score** button in the main menu: sends your best game to your guild and to the friends online who run the addon right away, and says in the chat who got it. At most once every 30 seconds; held during combat like every message.

### Changed
- The window title (and the minimap button's tooltip) reads "Murky's Journey".
- A new zone no longer flashes its name in the middle of the field: the name at the top changes instead (`ZONE_BANNER_TIME` is gone).

## [0.2.0-beta] - 2026-12-20

### Added
- **Guild and friends scores.** The scoreboard has three tabs:
  - **Personal**: your 10 best games (rank, score, height, zone, targets, date).
  - **Guild**: the best game of each guildmate who runs MurkyJourney, yours included, ranked.
  - **Friends**: the same for your character friends and your Battle.net friends in the same game.
  - Only your best game is shared (score, height, zone, class, date), as hidden addon messages (prefix `MurkyJ`): on the guild channel, by whisper to character friends, and through Battle.net game data to Battle.net friends. A player's alts are one row (an install id in `MurkyJourneyDB.installId`); every incoming field is checked (`Core/Leaderboard.lua`, pure Lua), names the client hides are dropped, nothing is sent in combat and sending is throttled (`Social/Social.lua`).
  - Changing guild clears the old guild's scores. Each kind of sharing can be turned off in **Options** or with `/murkyjourney share guild|friends on|off`; then nothing is sent or kept.
  - The main menu shows your place in each list ("Guild #4 of 9").
- **Sidebar** beside the play field: your record on a plaque, a Me / Guild / Friends selector with the top 15 (your own row pinned to the bottom when you rank lower) and a button to the full scoreboard. The arrow in the title band folds it away (the window becomes as narrow as before) and the fold is saved.
- **Skins**: Alliance Blue (the default, the former look), Horde Red, Arcane Violet, Black Dragon Scale and Classic (dark metal, rock and bronze, in the style of the classic WoW frames). Choose one in **Options** or with `/murkyjourney skin <alliance|horde|violet|dragon|classic>`; switching only re-colors and re-textures what exists. All frame art is original, drawn by the new `scripts/ui-skins.py` (`Assets/skin_*.tga`); `build-assets.py --only skin_` rebuilds only those.
- **Options** screen (main menu button, `/murkyjourney options`): skin, window size (50% to 150% in 10% steps), minimap button and sharing.
- **Minimap button** (the logo) on every client: click opens or closes the game, drag moves it around the minimap edge. Hide it in Options or with `/murkyjourney minimap` (`minimap.hide`, `minimap.angle` in the SavedVariables).

### Changed
- New window layout: a thick skinned frame with the title on a ribbon (a gold title on the Classic band), Main Menu / Restart / fold / close buttons in the title band, the HUD values in five slots, and dialogs as cards with ribbons, pill buttons and medal badges for the top three.
- The window is 858 px wide with the sidebar open (628 px folded). SavedVariables go to `dbVersion` 4 (`skin`, `share`, `guild`, `friends`, `sideScope`, `window.folded`).
- Ko-fi link for donations (`https://ko-fi.com/shadhunt`): `.github/FUNDING.yml` (Sponsor button on GitHub), README and the CurseForge texts. Nothing in the game asks for donations.
- Players from another realm are kept and shown as `Name-Realm`, so namesakes on connected realms are two rows (and a namesake of yours is no longer ignored).
- The release workflow runs the tests before packaging.

### Fixed
- A copied install id can no longer take over another player's row: alts with the same id keep only their better row, under its own name.
- Guildmates who left the guild are no longer shown (read from the guild roster; a roster that lists only the members online hides nobody).
- Scores above 10^12 are no longer dropped by other players, and big scores are written in full (no `1e+15`) in the HUD, the lists and the messages.
- After `/murkyjourney resetrecord`, your next best replaces the old one in your guildmates' and friends' lists.
- Messages from players who are not friends no longer re-read the friends lists each time (one re-read, two seconds later).
- On a client without `C_Timer`, messages held during combat wait for the next one sent instead of retrying without end.

## [0.1.0-beta] - 2026-12-19

First public version (CurseForge beta). Not yet tested in the game client: see `COMPATIBILITY.md`.

### Added
- **Main menu** (replaces the start screen) with three buttons:
  - **New Game** starts a new run.
  - **Continue Game** resumes the paused run. It is dimmed when there is no run to continue. Opening the main menu during a run pauses it.
  - **High Scores** shows the 10 best games: rank, score, height, zone reached and date. The best one is gold and the last game is highlighted.
  - The pause screen and the results screen have a **Main Menu** button. On the results screen it replaces Close: the window still closes with the X in the header.
- The results screen says when a game enters the High Scores ("#3 in the High Scores!").
- `/murkyjourney scores` opens the High Scores.
- High Scores are saved in `MurkyJourneyDB.scores` (`HIGH_SCORES_MAX = 10`, `ScoreManager.AddHighScore`). SavedVariables go to `dbVersion` 3: an existing record becomes the first High Score. `resetrecord` also deletes the High Scores.
- **Zones:** the scenery changes as you climb, every 50 targets (`ZONE_TARGETS`), following the WoW Classic leveling zones. The route depends on the character's faction (`UnitFactionGroup`):
  - Alliance: Elwynn Forest → Westfall → Duskwood → Stranglethorn Vale → Tanaris → Un'Goro Crater → Burning Steppes → Winterspring → Eastern Plaguelands.
  - Horde: Durotar → The Barrens → Thousand Needles → Stranglethorn Vale → Tanaris → Un'Goro Crater → Burning Steppes → Winterspring → Eastern Plaguelands.
  - A character with no faction yet uses the Alliance route. The last zone stays until the end of the run, and each new run starts again in the first one.
  - The sky cross-fades into the next zone in 1.6 s (`ZONE_FADE_TIME`) and the zone name is shown for 3 s (`ZONE_BANNER_TIME`), in English or Spanish.
  - Snow only falls in Winterspring (it fades in and out with the zone). Winterspring uses the original winter scenery.
  - Every zone has original art drawn by the new `scripts/zones.py`: a sky with its far landscape (`<zone>_sky.tga`), a parallax layer (`<zone>_far.tga`) and the starting ground (`<zone>_ground.tga`). Previews are in `Images/zones/`.
  - New files: `UI/Zones.lua` (zone id → textures and name), `Engine:GetZoneIndex()`, `API.PlayerFaction()`.
- `CURSEFORGE.md`: the texts and steps to create the CurseForge project and connect automatic releases (not packaged).
- MIT license (`LICENSE`), a License section in the README with a note that this is a fan-made addon, `.gitattributes` (LF line endings, CRLF for `.bat`/`.ps1`, binary images), and `X-License` / `X-Website` in the TOC.
- Project logo: the Murloc's face on a winter-night badge with "Murky's Journey" on a ribbon (`Images/logo.png` 512×512, for CurseForge). In the game the addon list icon is the same badge with only the face (`Assets/logo_icon.tga`, 128×128), since the text cannot be read at that size. Both show Murky's new cartoon design (green-to-blue gradients, simpler face), drawn by `scripts/murky-concepts.py`. The lettering is drawn by the asset script, so no font is needed.

### Changed
- The TOC has the CurseForge project ID (`## X-Curse-Project-ID: 1885840`), so tagged releases are uploaded to CurseForge. Its description (Notes) now talks about the zones instead of a winter night.
- The subtitle on the main menu talks about the zones instead of a winter night.
- Targets have a dark navy outline and a soft shadow, so they stand out on every sky, bright or dark.
- The TOC description now says "targets" instead of "bells".
- Murky has a new cartoon design, seen in profile as in the game: a wide frog head with a big bulging eye, orange lips and a buck tooth, orange head and neck fins, green skin that turns blue on the hands and feet, and a cream belly. Every sprite was redrawn (4 run frames, rise, apex, fall, idle breathing and blink, the title art and the window icon) with the same names, sizes and framing. The drawing lives in `scripts/murky-profile.py`, and `scripts/build-assets.py` uses it.
- The character is now called **Murky** in the texts, the docs and the code: `MURKY_*` settings, `engine.murky`, `Engine:GetMurkyAnim()`, and the `murky_*.tga` textures (were `murloc_*`).
- The project was renamed from **MurlokJump** to **MurkyJourney**: addon folder and TOC, window title, `MurkyJourneyDB` SavedVariables, `MurkyJourneyFrame`, `MurkyJourney_OnAddonCompartmentClick`. Slash commands are now `/murkyjourney` and `/murky`. WoW keeps saved data per addon name, so a record saved by MurlokJump is not read by MurkyJourney.
- New Murloc: an original baby murloc (big head, huge eyes, small chubby body), drawn from the side so it can face where it moves.
- The Murloc is animated: a 4-frame run cycle while it moves sideways (flipped by direction, faster when it moves faster) and a jump animation (rise, apex, fall). The old static poses were removed.
- Bells were replaced by plain white circles ("targets") until the final target is decided. Texts say "targets" / "objetivos".
- Smoother, slower movement: the Murloc follows the mouse more gently (max 420 px/s instead of 1000) and the jump arcs are slower (0.89 s to the top instead of 0.57 s) with the same height. The camera follows more smoothly.
- Targets are placed with random patterns that change every few targets: scattered anywhere, zigzag, stairs drifting to one side, and sometimes a low target on the far side that needs a full-width arc. Now and then an optional extra target appears beside the main one. Every target needs some sideways movement (at least 60-110 px).
- Targets are half as far apart vertically (58-123 px instead of 115-245).
- The height of every bounce now depends on the targets above: it is just enough to land on the second target up (skipping one), and always stops short of the third, however close together the targets are. Whelps follow the same rule. A full-width arc is still possible: after a low "wide" target the next gap is large, so the bounce toward it is tall and long.
- Softer take-off: a bounce no longer sets the full vertical speed at once. It starts at 30% and ramps up over 0.18 s, and the top speed is lower (540 px/s instead of 720), so the Murloc no longer feels shot upward.
- Slower sideways movement: a third slower (max 347 px/s instead of 520, gentler follow rate).
- The Murloc and the targets are smaller (Murloc 39 px, targets 23 px; whelps stay at 40 px), leaving more room to move.
- Idle animation while standing on the snow (breathing and blinking), also on the title screen.
- After the run the Murloc can still walk on the snow after the mouse on the results screen; the results panel leaves the snow uncovered.
- A run starts with the Murloc standing on the snow: the first jump happens when you click the play field (a "Click to jump!" hint is shown). Until the first target you can run around on the snow and jump again after landing.
- Missing the targets no longer ends the run at the bottom of the screen: the Murloc falls, faster and faster, all the way back to the start (0.9 to 3.2 s, depending on the height), and the results appear when it lands.
- The Murloc hangs in the air a little longer at the top of each jump (weaker gravity while |vertical speed| < 110 px/s: ~0.55 s around the apex instead of ~0.34 s).
- The run cycle starts slow and speeds up gradually with the Murloc's speed (3 to 9 frames per second), and slows down gradually too.
- The camera rests on the last target hit (near the bottom of the screen), so the targets ahead are always visible and the target you fall back onto never leaves the screen.
- The bird was replaced by a **whelp**: an original baby dragon (red-orange scales, cream belly, bat wings, small horns) with a 4-frame wing-flap animation (9 frames per second, faster when caught). Texts say "Whelps" / "Dragoncitos". The code uses the same name everywhere: `Core/WhelpManager.lua` (was `BirdManager.lua`), `WHELP_*` settings, the "whelp" engine event. An old record saved with "birds" is migrated to "whelps".

### Fixed
- The sky texture is cropped correctly when the field is wider than it is tall.
- A target the Murloc was falling onto could disappear: targets were recycled closer below the view than the camera could still drop back.

## [0.1.0-alpha] - 2026-12-16

Development demo, not published.

### Added
- First playable demo: a mouse-controlled vertical climbing minigame with a Murloc, bells and birds, in a winter night setting.
- Fixed-step physics (1/120 s) that does not depend on the frame rate: gravity, automatic bounce on bells, mouse following.
- Bells generated as you climb, always within reach. They get smaller, farther apart and sway more as you go higher.
- Birds that cross the screen and double the score (x2).
- Score (the n-th bell is worth n x 10), height, bells and birds, and a personal record saved in `MurkyJourneyDB`.
- Vertical camera with parallax scenery and falling snow.
- Start, pause and results screens. The game pauses when the window is hidden or combat starts.
- Movable window with a saved position, `/murkyjourney scale`, Escape to close, and an entry in the Retail addon compartment.
- `/murkyjourney` (`/murky`) with `show`, `hide`, `scale`, `center` and `resetrecord`.
- English and Spanish (esES/esMX) text.
- Original sprites generated by `scripts/build-assets.py`.
- Headless Lua tests (`scripts/run-tests.py`).
