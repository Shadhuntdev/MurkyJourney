# Changelog

All notable changes to this project will be documented in this file.

The format is based on Keep a Changelog,
and this project follows Semantic Versioning.

## [Unreleased]

### Added
- MIT license (`LICENSE`), a License section in the README with a note that this is a fan-made addon, `.gitattributes` (LF line endings, CRLF for `.bat`/`.ps1`, binary images), and `X-License` / `X-Website` in the TOC.
- Project logo: the Murloc's face on a winter-night badge with "Murky's Journey" on a ribbon (`Images/logo.png` 512×512, for CurseForge). In the game the addon list icon is the same badge with only the face (`Assets/logo_icon.tga`, 128×128), since the text cannot be read at that size. Both show Murky's new cartoon design (green-to-blue gradients, simpler face), drawn by `scripts/murky-concepts.py`. The lettering is drawn by the asset script, so no font is needed.

### Changed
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

## [0.1.0] - 2026-12-16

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
