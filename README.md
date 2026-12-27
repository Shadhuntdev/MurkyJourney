# MurkyJourney

<img src="Images/logo.png" alt="Murky's Journey logo" width="200">

A small winter arcade minigame for World of Warcraft. Guide Murky, a jumpy baby murloc, up a night sky full of floating targets, using only your mouse. It is inspired by the vertical bell-climbing genre of classic browser games, and all the art is original.

https://github.com/user-attachments/assets/a07a58bd-b947-46a3-bfb6-7c53999afadc

**[Download the trailer](Images/mockups/video-final/MurkysJourney-trailer-en.mp4?raw=true)** (MP4, 45 seconds, 24 MB)

![Simulated in-game frame](Images/gameplay_simulated.png)

*This frame was put together outside the game from the renderer's real positions and sizes (see `tests/addon_test.lua`). It is not a screenshot of the WoW client.*

## How to play

- Open the game with `/murkyjourney`. The **main menu** has the two modes, **Story** and **Arcade**, **Continue Game** (resumes a paused run, dimmed when there is none), **High Scores** and **Options**.
- **High Scores** has three tabs: **Personal** (your 10 best games, with the zone you reached), **Guild** and **Friends** (the best game of each guildmate or friend who also runs MurkyJourney, yours included). The sidebar beside the field shows the same lists; fold it away with the arrow in the title bar.
- **Options**: five skins (Alliance Blue, Horde Red, Arcane Violet, Classic and Black Dragon Scale, unlocked by finishing the story; your faction's until you pick one), the window size (50% to 150% in 10% steps), the minimap button and whether to share your best game with your guild and your friends.
- Move the **mouse** left and right: Murky follows the cursor smoothly and runs toward it (it turns around to face where it moves). You don't need to press any button.
- Touching a **target** (for now, a white circle) bounces Murky up. The n-th target is worth n × 10 points (10, 20, 30, …). Each bounce is just high enough to land on the second target above (so you can skip one) but never reaches the third, however close together they are, and long enough to cross the whole field when a target is on the other side.
- Catching a **whelp** (a baby dragon flying across the screen) doubles your points (×2) and bounces you up, like a target.
- **Pearls**: 1,000,000 points earn the first pearl and each one costs 250,000 more; the points left over count toward the next. A whelp doubles only those points, not the pearls. Scores rank by pearls, then points.
- Murky starts standing on the ground: **click** the play field to make the first jump. Before the first target you can land and jump again. After that, if it misses the targets and falls out of the screen, it falls all the way back to the start (faster and faster, through the zones it climbed) and the game ends when it lands.
- At the top of each jump Murky hangs in the air for a moment before it starts to fall.
- On the results screen Murky can still walk on the ground, following the mouse, and hops when you click.
- The higher you climb, the smaller the targets get, the farther apart they are and the more they sway.
- Every 50 targets you reach a new **zone**, following the classic leveling path of your character's faction: Elwynn Forest (Alliance) or Durotar (Horde) first, up to Winterspring, the Eastern Plaguelands and, from 450 targets on, Onyxia's Lair. The zone name appears on screen when you get there.

### Modes

- **Arcade**: climb without end for the best score. This is the mode of the record, the High Scores and the guild and friends lists.
- **Story**: Pepe, the little red bird who naps on Murky's head, fell asleep on the wrong head: a whelp's, who flew home to Onyxia. Climb the ten zones, one per chapter, to rescue him. A chapter ends at one of Pepe's feathers, 200 targets up (the last one, at his cage), and is a bit harder than Arcade. If you fall you repeat the chapter; each feather is a checkpoint: completed chapters are kept, you go on from the next one, and you can replay any from the map. The story does not count for the record or the lists. When you finish it, Pepe rides on Murky's head in Arcade and helps:
  - **He saves you once per run:** the first time you miss, he catches Murky, carries it over the second target above and flies off. The targets skipped give nothing. When you lose, he comes back to catch Murky just before the ground.
  - **His feathers:** every 200 targets you touch, one appears a bit further up. Picking it up bounces Murky, without points. The counter at the top right shows how many you have in this run.
  - **Extra jump:** a click in mid-air spends a feather on a jump like the first one.

Everyone starts from zero in the final version: 1.0.1 deletes, once, the scores and chapters made on the betas. After that, updating the addon keeps your scores, your chapters and your options.

Hiding the window (with the close button, `Escape` or `/murkyjourney hide`) or entering combat pauses the game.

### On a flight

When you take a flight the game opens by itself, just as you left it (a run in progress waits on the pause screen). A bar under the play field shows the route, a gryphon (Alliance) or a wind rider (Horde) flying along it, and the time left. WoW does not say how long a flight takes, so the first time you fly a route the bar shows "New route" and times it; from then on it knows. Next to the bar, **Share ETA** tells your party or raid when you arrive (approximately, on a route you have not flown before). If you ask to land at the next stop (the leave-vehicle button during the flight), the bar, the time left and the ETA switch to that stop. On landing the bar goes away and a running game pauses.

Turn this off in **Options → AddOns → Murky's Journey** ("Open the game when you take a flight") or with `/murkyjourney flight off`.

### Sound

Jumps, targets, whelps, Pepe, falls and results have their own sound effects, at the volume of the game's effects. Turn them off in **Options → AddOns → Murky's Journey** ("Sound effects").

## Installation

1. Download `MurkyJourney-x.y.z.zip` from `dist/`, or build it with `build.bat`.
2. Extract it into your client's AddOns folder, so that you get `...\Interface\AddOns\MurkyJourney\MurkyJourney.toc`:
   - Retail: `World of Warcraft\_retail_\Interface\AddOns\`
   - WoW Forever: the `Interface\AddOns\` folder of your Forever installation
3. Restart the game, or run `/reload` if it was already running.

To install from this repository without building, copy the whole folder. Only `MurkyJourney.toc`, the `.lua` files, `Assets/*.tga` and `Assets/*.ogg` are needed in game.

## Commands

| Command | Action |
|---|---|
| `/murkyjourney` (or `/murky`) | Open or close the game |
| `/murkyjourney show` / `hide` | Open / close |
| `/murkyjourney scale 0.8` | Window scale (0.5 – 1.5), useful at low resolutions |
| `/murkyjourney scores` | Show the High Scores |
| `/murkyjourney center` | Move the window back to the center |
| `/murkyjourney options` | Skin, window size and sharing options |
| `/murkyjourney minimap` | Show or hide the minimap button |
| `/murkyjourney skin classic` | Skin: `alliance`, `horde`, `violet`, `dragon` or `classic` |
| `/murkyjourney share guild off` | Stop (or `on`: start) sharing your best game with the guild (`guild`) or friends (`friends`) |
| `/murkyjourney flight off` | Don't open the game on takeoff (`on`: open it, the default) |
| `/murkyjourney changelog` | Show what's new in the last versions |
| `/murkyjourney resetrecord` | Delete your record and the High Scores |
| `/murkyjourney resetstory` | Start the story from the beginning (drops the game in progress; the record and High Scores stay) |

The logo button on the edge of the minimap opens and closes the game; drag it to move it around the minimap. In Retail the game is also in the AddOns menu on the minimap (addon compartment). You can drag the window by its title bar, its frame or the sidebar, and it keeps its position and scale between sessions.

## Saved data

`MurkyJourneyDB` (SavedVariables, per account) stores:
- the best score and the height, targets and whelps of that game,
- the highest height ever reached,
- the number of games played,
- the High Scores: the 10 best games (score, height, targets, whelps, zone reached, date),
- the story: chapters completed and the best score in each,
- the window position, scale and whether the sidebar is folded,
- the skin, if you picked one, and the sharing options,
- whether the sound effects are on,
- whether the game opens on a flight, and the time of each flight route you have flown,
- the best game of each guildmate and friend who shares it (their name, score, height, zone, class and date), and a random install id that joins your alts into one row for others.

### What is shared

Only your best game: score, height, zone, class and date, plus the install id and the addon version. It goes as hidden addon messages to your guild and to friends who also run MurkyJourney, while you are online. Turn either off in Options; nothing is then sent or kept for it.

## Project layout

```
MurkyJourney/
├── MurkyJourney.toc            manifest (Retail + Forever)
├── MurkyJourney.lua            entry point: SavedVariables, slash commands, the single OnUpdate
├── Locales.lua               English / Spanish strings
├── News.lua                  what the What's New window says of each version
├── Compatibility/
│   ├── ClientDetection.lua   detects the client flavor (retail, forever, classic…)
│   └── API.lua               wrappers for APIs that differ between clients
├── Core/                     game engine, pure Lua 5.1 with no WoW API
│   ├── Config.lua            all tuning constants
│   ├── Physics.lua           gravity, impulses, mouse following
│   ├── Collision.lua         AABB tests
│   ├── Camera.lua            vertical camera
│   ├── PlatformManager.lua   target generation (always reachable), sway, recycling
│   ├── WhelpManager.lua      whelps (x2)
│   ├── ScoreManager.lua      score, stats, record
│   ├── Leaderboard.lua       guild and friends records: checks, merges alts, ranking
│   ├── Story.lua             story mode progress: open chapters, best scores
│   ├── Engine.lua            state machine and fixed-step simulation
│   └── Flight.lua            learned flight route times, progress and time left
├── Social/
│   └── Social.lua            sharing best games with the guild and friends (addon messages)
├── UI/
│   ├── Skins.lua             the five skins (colors, textures) and the restyle registry
│   ├── Widgets.lua           the addon's own frames, panels, buttons, tabs, ribbon and badges
│   ├── FlightBar.lua         the flight bar under the field (mount, time left, Share ETA)
│   ├── MainWindow.lua        window, title band, HUD strip, clipped play field, sidebar slot
│   ├── HUD.lua               score bar
│   ├── Boards.lua            what each scoreboard tab lists (me, guild, friends)
│   ├── Sidebar.lua           the foldable sidebar: record, Me/Guild/Friends rows
│   ├── Zones.lua             zone scenery and names (the routes are in Core/Config.lua)
│   ├── GameRenderer.lua      texture pools, parallax, snow, zone cross-fade, animations
│   ├── Menu.lua              main menu, scoreboard tabs, options, pause and results screens
│   ├── StoryScreens.lua      story mode: introduction, map, chapter card, chapter done, ending
│   ├── NewsScreen.lua        the What's New window (News.lua)
│   ├── MinimapButton.lua     the logo button on the minimap edge
│   └── OptionsPanel.lua      the page in the game's Options → AddOns
├── Assets/                   original sprites (32-bit TGA) and sounds (OGG), see Assets/README.md
├── Images/                   logo, README pictures and design sheets (not packaged)
├── scripts/
│   ├── build-assets.py       generates every sprite (pure Python, no dependencies)
│   ├── murky-profile.py      Murky in profile: the in-game sprites
│   ├── murky-concepts.py     Murky design sheets and the logo bust
│   ├── zones.py              the scenery of each zone (and previews in Images/zones/)
│   ├── story.py              Pepe, his cage and his feather
│   ├── fall.py               Murky's jump poses, spinning, crashing and held by Pepe; dust, stars
│   ├── ui-skins.py           the frame art of each skin (window, panels, buttons, ribbon)
│   ├── mounts.py             the gryphon and wind rider of the flight bar
│   ├── build-sounds.py       exports the sound effects from the trailer's synthesizer (Chrome, ffmpeg)
│   ├── deploy.ps1            copies the addon into the Retail and Forever AddOns folders
│   ├── play.py / play.lua    plays the game in a desktop window, without WoW (pygame)
│   └── run-tests.py          runs tests/*.lua with an embedded Lua 5.1 (lupa)
├── tests/
│   ├── core_test.lua         engine tests (reachability, difficulty, FPS independence…)
│   ├── addon_test.lua        whole addon on a mocked WoW API
│   └── play_test.lua         the desktop player's Lua side, played by a bot
├── .github/workflows/release.yml  packages and uploads a release when a vX.Y.Z tag is pushed
├── build.bat / buildRelease.ps1   local zip build into dist/
├── CHANGELOG.md              changes (Keep a Changelog)
├── COMPATIBILITY.md          verified clients and known limitations
├── AGENTS.md                 rules for AI coding agents
└── LICENSE                   MIT
```

### Main design decisions

- **The engine does not depend on the client.** `Core/` uses no WoW API, so it runs the same on every client and can be tested outside the game. All client differences live in `Compatibility/`.
- **Frame-rate independent.** The game runs physics at a fixed 1/120 s step. Each frame's elapsed time is added to an accumulator, and a hitch counts as 0.25 s at most. The tests check that 30 FPS and 240 FPS give the same path.
- **One OnUpdate.** It sits on the game window, so it stops on its own when the window is hidden.
- **No objects created while playing.** Targets and whelps are reused tables, and the renderer uses fixed texture pools that it only moves and shows or hides. The addon builds its window the first time the game is opened.
- **Mouse and UI scale.** The cursor position is `GetCursorPosition() / field:GetEffectiveScale() - field:GetLeft()`, so it stays correct with any UI scale and any window scale.
- **Varied but always reachable.** Targets follow random patterns (scattered, zigzag, stairs, full-width jump, optional forks) that change every few targets. Each bounce aims two targets up (`Engine:BounceSpeed`). A target is never higher than the strongest bounce can reach twice in a row (`PlatformManager.MaxGap`), never farther sideways than Murky can travel during the lowest bounce toward it (`PlatformManager.HorizontalReach`), and never straight above the previous one.
- **Skins only re-paint.** Every skinned widget registers a restyle function with `UI/Skins.lua`; switching skins re-sets textures and colors on what exists, so nothing is created.
- **Sharing is checked, small and quiet.** Messages carry one record (six tab-separated fields), the addon version and the scoring rules; records counted with the old rules are converted. `Core/Leaderboard.lua` checks every field before anything is kept, and `Social/Social.lua` throttles sending and holds it during combat.
- **Camera on the last target.** The camera rests on the last target hit, so the targets ahead are visible and the one you fall back onto never leaves the screen.

## Development

```
python scripts/build-assets.py --preview   # regenerate Assets/*.tga (+ Images/assets_preview.png)
python scripts/build-sounds.py             # regenerate Assets/sound_*.ogg (needs Chrome and ffmpeg)
pip install lupa
python scripts/run-tests.py                # Lua 5.1 tests
pip install pygame
python scripts/play.py                     # play without WoW (buttons under the field change the mode; R reloads the .lua files)
build.bat                                  # dist/MurkyJourney-<version>.zip
powershell -ExecutionPolicy Bypass -File scripts\deploy.ps1   # copy to the Retail and Forever AddOns folders
```

`scripts/deploy.ps1` copies the files the game needs into `C:\Blizzard\World of Warcraft\_retail_\Interface\AddOns\MurkyJourney` and `..._forever_\...`, the same way TooltipExtraData is kept there: plain copies, no links. It also removes files that are no longer part of the addon. Use `-WowRoot` or `-Flavors` for other installs. After deploying, `/reload` is enough for `.lua`/`.tga` changes; restart the client if the TOC changed or files were added. `MurkyJourney.code-workspace` opens the repository and both installed copies.

### Test mode

The copies made by `scripts/deploy.ps1` have a **Test mode** check button in **Options → AddOns → Murky's Journey**, to see the whole game quickly: a new zone every 10 targets, story chapters of 10 targets (the ones you complete are saved, without a best score), a feather every 10 targets in Arcade, and a click in mid-air bounces (it spends your feathers first). Releases don't have it: it depends on `MJ.TESTING`, set between `--@debug@` and `--@end-debug@` in `MurkyJourney.lua`, and both the release workflow and `build.bat` comment that block out.

Change gameplay values in `Core/Config.lua`, then run the tests again (the core tests use a bot that must keep climbing on every seed).

## Releasing

The same as TooltipExtraData: `.github/workflows/release.yml` runs the BigWigs packager when you push a tag `vX.Y.Z`. The TOC already has the CurseForge project ID (`## X-Curse-Project-ID: 1885840`); uploads also need the `CF_API_KEY` secret in the GitHub repository. `.pkgmeta` leaves the development files out of the package.

The project logo is `Images/logo.png` (512×512 PNG): use it as the CurseForge project avatar. In the game, the addon list icon (`## IconTexture` in the TOC) is `Assets/logo_icon.tga` (128×128): the same badge with only Murky's face, because the text cannot be read at 16-20 px. Both come from `logo()` in `scripts/build-assets.py`; the lettering is drawn by the script, no font file is used. The character in the logo uses Murky's new design from `scripts/murky-concepts.py` (the game sprites use the side view in `scripts/murky-profile.py`).

## AI disclaimer

This addon was made with heavy use of AI (Claude). It wrote most of the code and the scripts that generate the art and sound effects, and it helped with the trailer and the documentation. The idea, the design decisions and the in-game testing are the author's. No art was taken from the game or from other games.

## Support

The addon is free. If you enjoy it, you can support it on [Ko-fi](https://ko-fi.com/shadhunt). The link is only on the project pages, never inside the game.

## License

[MIT](LICENSE). The code and all the art in this repository are original and covered by that license.

Murky, murlocs, whelps and World of Warcraft are trademarks of Blizzard Entertainment, Inc. This is a fan-made addon, not made, endorsed or supported by Blizzard.
