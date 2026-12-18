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
| `target.tga` | 64×64 | temporary target: white circle with a soft halo | 23 × scale (0.6–1.08) |
| `target_ring.tga` | 64×64 | impact flash (additive blend) | grows up to ~2.6× the target |
| `glow.tga` | 64×64 | soft halo: target glow, snowflakes | various |
| `whelp_fly1.tga` … `whelp_fly4.tga` | 64×64 | the whelp (original baby dragon, the x2 bonus): 4-frame wing flap, facing right (flipped with texcoords) | 40×40 |
| `bg_sky.tga` | 512×512 | night sky, moon, stars, faint aurora | cropped to the field's aspect ratio, 580×628 |
| `trees_far.tga` | 512×128 | far pines (parallax 0.3), wraps horizontally | 580×145 |
| `ground.tga` | 512×128 | snowy ground and near pines; its surface sits ~45 px above the bottom edge (`GROUND_Y`) | 580×145 |

Murky is drawn in profile, facing right, by `scripts/murky-profile.py` (called from `build-assets.py`). The renderer flips every frame horizontally with `SetTexCoord` when Murky moves left. To replace the art, keep the 10 Murky frames with the same names and poses: 4 run frames, rise/apex/fall, and 3 idle frames (2 breathing + blink).

`Images/assets_preview.png` is a contact sheet for review. It is not packaged.
