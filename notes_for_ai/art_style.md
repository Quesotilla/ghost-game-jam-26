# Art style guide (concept draft, 2026-12-11)

Top-down ¾ pixel art for the ghost record-collector puzzle game. Setting: 1920s–1940s America,
Art Deco jazz clubs, theaters, hotels and recording studios. Spooky but approachable; the humour
comes from details and NPC behaviour.

## Grid

| | Native | In game (3×) |
|---|---|---|
| Tile | 16 × 16 | 48 × 48 |
| Character frame | 16 × 24 (concept also tried at 24 × 32) | 48 × 72 |
| Small prop | 16 × 16 | 48 × 48 |
| Tall prop (jukebox, door) | 16 × 32 / 32 × 32 | 48 × 96 / 96 × 96 |

- 1 px outer outline in woodblock ink `#2b2821` (soapy navy `#0d2147` for spirits), flat 2–3 tone
  shading, light from the top-left, no dithering.
- Shadow: flat oval in the outline colour at alpha 90 (added by `pixelize.py`).
- The hero can be drawn opaque and made see-through in Godot with `modulate.a`.

## Palettes (draft, 2026-12-12)

Two palettes Tanner found, plus ramps of our own where they fall short. Files are in
[palettes/](palettes/); the swatch is `art_wip/concepts/palette_swatch.png` (groups: [palettes/groups.txt](palettes/groups.txt)).

| Source | File | Colours | For |
|---|---|---|---|
| Japanese Woodblock (Lospec) | `japanese-woodblock.hex` | 12 | Buildings, objects, base of everything |
| Soapy 10 (Lospec) | `soapy-10.hex` | 10 | Ghosts and supernatural things only |
| Ours | `deco-ramps.hex` | 14 | Brass, gold, chrome, polished wood, paper highlight |
| Ours | `npc-ramps.hex` | 14 | Three skin ramps, navy uniform, bellhop red, green/charcoal |

**Credit both Lospec palettes' authors** in the game credits (look them up on lospec.com).

Working sets, by name in [pixel_art.json](../pixel_art.json) (`pixelize.py --palette NAME`):

| Name | = | Use it for |
|---|---|---|
| `world` | woodblock + deco ramps (26) | Props, furniture, buildings, machines |
| `npc` | woodblock without `e0c872` + chrome/wood/paper + NPC ramps (32) | Living people. Brass, gold and woodblock yellow are left out because they pull skin yellow. Buttons and badges go orange; that's fine. |
| `spirit` | soapy + ink + glow `d8fff2` (12), navy outline | The hero and other ghosts |
| `haunted` | world + soapy + glow (37) | Mixed objects: spirit barrier in a brass frame, haunted furniture |

The rule that makes it read: **soapy colours appear only on supernatural things.** Woodblock is
muted, so anything bright teal, magenta or violet is obviously a ghost thing. `palette.hex` is all
51 colours together (the default when no `--palette` is given).
The earlier concept palette (Resurrect 64 subset + brass) is kept as `resurrect-concept-47.hex`.

## Pipeline

The generic versions of these scripts are the `pixel-art-pipeline` Claude skill
(`~/.claude/skills/pixel-art-pipeline/`); this project's settings for it are in [pixel_art.json](../pixel_art.json).
The copies in `tools/` are kept so teammates without the skill can run them.

1. `python3 -I tools/rfab_gen.py NAME "subject" --cutout [--size 1024x1536]`: gpt-image-2 on white plus a
   cut-out, saved to `art_wip/raw/` (git-ignored); cost and prompt are logged in `art_wip/sources.tsv`.
   Key: `~/.config/rfab/.env`. Guide: `~/.claude/rfab-api.md`.
2. `~/myenv/bin/python -I tools/pixelize.py art_wip/raw/NAME_cut.png NAME --canvas 16x24 --colors 10`
   snaps to the palette, shrinks to native size, redraws the outline and adds the shadow:
   `art_wip/concepts/NAME_1x.png` and `NAME_3x.png`.

### Prompt style paragraph

> Pixel art game sprite for a cozy-spooky puzzle game set in 1920s to 1940s America: Art Deco jazz clubs, old theaters, grand hotels and recording studios. Chunky toy-like chibi proportions (characters with large round heads and short bodies, stout furniture), top-down three-quarter view seen from above and slightly in front, facing the camera straight-on and symmetrical, never from a corner. Crisp 1-pixel very dark warm ink-black outline, flat colour shading in 2 to 3 tones per material, light from the top-left, no gradients, no dithering, no anti-aliasing, no text. Palette: muted Japanese-woodblock print tones (warm ink black, paper cream, indigo, slate blue-grey, brick red, ochre, sage green), polished mahogany wood, Art Deco brass, gold and chrome accents; only supernatural things glow, in bright teal, magenta and violet. Drawn as if shown only 48 pixels wide: few, big, readable details and smooth surfaces with one shadow band and one highlight strip, no textures or patterns. Single object centred on a plain white background with margin around it, no ground, no cast shadow, no scenery.
