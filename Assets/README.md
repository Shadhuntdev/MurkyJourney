# Assets

Every sprite is original. `scripts/build-assets.py` draws them from vector shapes (no external images, nothing taken from the game or from other games). Run it again to regenerate them:

```
python scripts/build-assets.py --preview
```

Format: **TGA, 32-bit BGRA, uncompressed, bottom-left origin, power-of-two size**. Every WoW client loads this with `Texture:SetTexture("Interface\\AddOns\\MurkyJourney\\Assets\\<name>")`, with no extension. The color of transparent pixels is extended from their neighbors so bilinear filtering doesn't leave dark edges.

To replace a sprite with hand-made art, keep the **name, size and format**. The game draws them at the size given in `Core/Config.lua`.

| File | Size | Use | Drawn in game at |
|---|---|---|---|
| `murky_run1.tga` … `murky_run4.tga` | 128×128 | run cycle while moving sideways | 39×39 (`MURKY_SPRITE`) |
| `murky_rise.tga` | 128×128 | jump: going up | 39×39 |
| `murky_apex.tga` | 128×128 | jump: top of the arc (also the record screen) | 39×39 |
| `murky_fall.tga` | 128×128 | jump: falling, game over | 39×39 |
| `murky_idle1.tga`, `murky_idle2.tga` | 128×128 | standing on the snow: breathing loop | 39×39 |
| `murky_idle_blink.tga` | 128×128 | standing: blink | 39×39 |
| `murky_title.tga` | 256×256 | start screen illustration (apex pose) | 200×200 |
| `icon.tga` | 64×64 | window header | 30×30 |
| `logo_icon.tga` | 128×128 | the logo badge with only the face (no text): TOC `IconTexture` (addon list, addon compartment). The full logo with the name is `Images/logo.png` (512×512, CurseForge) | as the client draws it |
| `target.tga` | 64×64 | temporary target: white circle with a dark navy outline and a soft shadow, visible on any sky | 23 × scale (0.6–1.08) |
| `target_ring.tga` | 64×64 | impact flash (additive blend) | grows up to ~2.6× the target |
| `glow.tga` | 64×64 | soft halo: target glow, snowflakes | various |
| `whelp_fly1.tga` … `whelp_fly4.tga` | 64×64 | the whelp (original baby dragon, the x2 bonus): 4-frame wing flap, facing right (flipped with texcoords) | 40×40 |
| `mount_gryphon.tga`, `mount_windrider.tga` | 128×128 | the flight bar's mount (original art, `scripts/mounts.py`): a gryphon for the Alliance, a wind rider for the Horde, facing right | 46×46 |
| `bg_sky.tga` | 512×512 | old night winter scenery, now only the fallback for an unknown zone: night sky, moon, stars, faint aurora | cropped to the field's aspect ratio, 580×628 |
| `trees_far.tga` | 512×128 | far pines (parallax 0.3), wraps horizontally | 580×145 |
| `ground.tga` | 512×128 | snowy ground and near pines; its surface sits ~45 px above the bottom edge (`GROUND_Y`) | 580×145 |
| `winterspring_sky.tga`, `winterspring_far.tga`, `winterspring_ground.tga` | 512×512, 512×128, 512×128 | Winterspring by day: snow-covered mountains, frozen Lake Kel'Theril with broken columns, snowy pines / snowy pines / snow, frozen ponds; the blizzard is the game's wind-blown snow | as `bg_sky`, `trees_far`, `ground` |
| `elwynn_sky.tga`, `elwynn_far.tga`, `elwynn_ground.tga` | 512×512, 512×128, 512×128 | Elwynn Forest: blue day sky, castle on a hill, green hills with oaks / oaks / meadow, fence, flowers | as `bg_sky`, `trees_far`, `ground` |
| `westfall_sky.tga`, `westfall_far.tga`, `westfall_ground.tga` | 512×512, 512×128, 512×128 | Westfall: warm afternoon, farmhouse and windmills, golden fields / wheat, scarecrow, windmill / dirt, hay bale, pumpkins | as `bg_sky`, `trees_far`, `ground` |
| `duskwood_sky.tga`, `duskwood_far.tga`, `duskwood_ground.tga` | 512×512, 512×128, 512×128 | Duskwood: night, full moon, ruined tower, dead trees, fog / dead trees in the fog / dark grass, tombstones, lantern | as `bg_sky`, `trees_far`, `ground` |
| `durotar_sky.tga`, `durotar_far.tga`, `durotar_ground.tga` | 512×512, 512×128, 512×128 | Durotar: warm sky, mesas, rock spires, palisade and watchtower / rocks, palisade / red dirt, rocks, cacti | as `bg_sky`, `trees_far`, `ground` |
| `barrens_sky.tga`, `barrens_far.tga`, `barrens_ground.tga` | 512×512, 512×128, 512×128 | The Barrens: savanna, acacias, termite mounds / acacias, tall dry grass / dry earth, thorn bushes | as `bg_sky`, `trees_far`, `ground` |
| `thousandneedles_sky.tga`, `thousandneedles_far.tga`, `thousandneedles_ground.tga` | 512×512, 512×128, 512×128 | Thousand Needles: rock needles at three depths and a rope bridge / needle bases / canyon sand, rocks | as `bg_sky`, `trees_far`, `ground` |
| `stranglethorn_sky.tga`, `stranglethorn_far.tga`, `stranglethorn_ground.tga` | 512×512, 512×128, 512×128 | Stranglethorn Vale: humid sky, stepped troll ruin, jungle canopy and palms / palms, ferns / jungle floor, ruin stones, flowers | as `bg_sky`, `trees_far`, `ground` |
| `tanaris_sky.tga`, `tanaris_far.tga`, `tanaris_ground.tga` | 512×512, 512×128, 512×128 | Tanaris: big sun, dunes, obelisk and broken arch / dunes, oasis palms / rippled sand, skull | as `bg_sky`, `trees_far`, `ground` |
| `ungoro_sky.tga`, `ungoro_far.tga`, `ungoro_ground.tga` | 512×512, 512×128, 512×128 | Un'Goro Crater: crater walls, smoking volcano, tree ferns / tree ferns / lush grass, glowing crystals | as `bg_sky`, `trees_far`, `ground` |
| `burningsteppes_sky.tga`, `burningsteppes_far.tga`, `burningsteppes_ground.tga` | 512×512, 512×128, 512×128 | Burning Steppes: red sky, smoke, black jagged mountains, lava glow, embers / burnt rock spikes with a glowing rim / basalt with lava cracks | as `bg_sky`, `trees_far`, `ground` |
| `plaguelands_sky.tga`, `plaguelands_far.tga`, `plaguelands_ground.tga` | 512×512, 512×128, 512×128 | Eastern Plaguelands: sickly sky, ruined walls, dead trees, green fog / dead trees, ruin / grey earth, plague puddles, mushrooms | as `bg_sky`, `trees_far`, `ground` |
| `onyxia_sky.tga`, `onyxia_far.tga`, `onyxia_ground.tga` | 512×512, 512×128, 512×128 | Onyxia's Lair: cavern, lava falls, Onyxia with her wings open / rock spikes, eggs / basalt with lava cracks, eggs | as `bg_sky`, `trees_far`, `ground` |
| `pepe.tga`, `pepe_happy.tga` | 128×128 | Pepe, the little red bird (original art, `scripts/story.py`): sitting / free, on the ending | 18×18 on Murky's head, larger on the story's screens |
| `pepe_up.tga`, `pepe_down.tga` | 128×128 | Pepe flying, wing up / down, drawn at 72% of the texture so it can be turned | 27×27 |
| `murky_tumble1.tga`, `murky_tumble2.tga`, `murky_splat.tga`, `murky_push.tga`, `murky_dizzy.tga`, `murky_hang.tga` | 128×128 | losing (`scripts/fall.py`): spinning, flat on the ground, pushing up, dizzy, held by Pepe; drawn at 72% of the texture so they can be turned, always facing right | 54×54 |
| `murky_crouch.tga`, `murky_leap.tga`, `murky_tuck.tga` | 128×128 | the start of a jump (`scripts/fall.py`): squashed on the target, stretched, and curled up for the somersault; also at 72% of the texture | 54×54 |
| `puff.tga`, `clod.tga`, `star.tga` | 64×64, 32×32, 64×64 | the jump (`puff`) and the crash: dust and clods (white, tinted with the zone's `dust` color) and dizzy stars | 9–30, 5–10, 7–11 |
| `pepe_cage.tga` | 128×128 | Pepe in his cage: the goal of the last chapter | 64×64 |
| `feather.tga` | 64×64 | Pepe's feather: the goal of the other chapters | 34×34 |
| `pearl.tga` | 64×64 | the pearl earned by filling up points (`scripts/story.py`), inside texts | as tall as the text, 10–26 |

Murky is drawn in profile, facing right, by `scripts/murky-profile.py` (called from `build-assets.py`). The renderer turns every frame, and flips it when Murky moves left, with `SetTexCoord`; keep the outermost pixels transparent (`build-assets.py` clears them). To replace the art, keep the 10 Murky frames with the same names and poses: 4 run frames, rise/apex/fall, and 3 idle frames (2 breathing + blink).

**Zones.** Every zone has the same three layers as the winter scenery, with the same sizes and the ground surface at the same height, drawn by `scripts/zones.py` (`build-assets.py` calls it). The sky texture also holds the far landscape at its bottom, because it is the only layer seen during the whole climb. The columns above read sky / far / ground. Winterspring uses `bg_sky`, `trees_far` and `ground`. `python scripts/zones.py [zone…]` writes previews to `Images/zones/` (left: the start; right: the climb).

**Skins.** `scripts/ui-skins.py` (called by `build-assets.py`; `--only skin_` rebuilds only these) draws the frame art of each skin `<id>` (`alliance`, `horde`, `violet`, `dragon`, `classic`). The game turns and mirrors the corner and edge pieces with `SetTexCoord`, so each skin needs only one of each:

| File | Size | Use |
|---|---|---|
| `skin_<id>_win_corner.tga`, `skin_<id>_win_edge.tga` | 32×32, 8×32 | the window frame: top-left corner and top edge |
| `skin_<id>_pan_corner.tga`, `skin_<id>_pan_edge.tga` | 16×16, 4×16 | panels, slots, tabs, cards: corner and edge |
| `skin_<id>_ribbon.tga` | 256×64 | the title ribbon (not used by Classic, which has a band) |
| `skin_<id>_btn1_cap.tga`, `_btn1_mid.tga` (and `btn1h`, `btn2`, `btn2h`) | 32×64, 4×64 | pill buttons: left cap (mirrored for the right) and middle strip; `1` main, `2` secondary, `h` hover |
| `skin_pan_mask.tga` | 16×16 | white rounded corner, tinted to a panel's fill on the rounded skins |
| `skin_rock.tga` | 128×128 | the rock tile of the metal skins (repeats) |
| `skin_icon_close.tga`, `skin_icon_fold.tga` | 32×32 | the title bar's round buttons: close and fold the sidebar (mirrored while it is open); white with an outline, tinted with the skin's button text color |
| `skin_badge.tga` | 32×32 | white disc with an outline, tinted gold / silver / bronze for ranks |

`Images/assets_preview.png` is a contact sheet for review. It is not packaged.

**Sounds.** `sound_*.ogg` (mono OGG Vorbis) are original too: `scripts/build-sounds.py` synthesizes them with the trailer's own code (`Images/mockups/video-music.js`) in a windowless Chrome and converts them with ffmpeg. Lengths and levels are in that script.

| File | Plays when |
|---|---|
| `sound_jump.ogg` | Murky jumps from the ground, or Pepe lets it go after his save |
| `sound_target1.ogg` … `sound_target3.ogg` | a target is hit: three notes, in turn |
| `sound_whelp.ogg` | a whelp is caught |
| `sound_feather.ogg`, `sound_spend.ogg` | one of Pepe's feathers is picked up / spent on an extra jump |
| `sound_pepe.ogg` | Pepe comes for Murky |
| `sound_fall.ogg`, `sound_crash.ogg` | a miss / Murky hits the ground |
| `sound_gameover.ogg`, `sound_chapter.ogg` | the results of a lost run / a chapter's goal is reached |
