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
- Shadow: a flat oval under the object, in the outline colour at about 35% opacity.
- The hero can be drawn opaque and made see-through in Godot with `modulate.a`.

## Palettes (draft, 2026-12-12)

Two palettes Tanner found, plus ramps of our own where they fall short. Files are in
[palettes/](palettes/). The colour groups are listed in [palettes/groups.txt](palettes/groups.txt). For Aseprite, use
[palettes/ghost-jam.gpl](palettes/ghost-jam.gpl): all 67 colours in ramp order, each with a name.

| Source | File | Colours | For |
|---|---|---|---|
| Japanese Woodblock (Lospec) | `japanese-woodblock.hex` | 12 | Buildings, objects, base of everything |
| Soapy 10 (Lospec) | `soapy-10.hex` | 10 | Ghosts and supernatural things only |
| Ours | `deco-ramps.hex` | 14 | Brass, gold, chrome, polished wood, paper highlight |
| Ours | `npc-ramps.hex` | 14 | Three skin ramps, navy uniform, bellhop red, green/charcoal |
| Ours | `jazz-ramps.hex` | 16 | Velvet red, plant green, bright brass, stage wood grain (added for the jazz club) |

**Credit both Lospec palettes' authors** in the game credits (look them up on lospec.com).

Working sets: which colours to use for which kind of sprite (each is also a `.hex` file in `palettes/`):

| Name | = | Use it for |
|---|---|---|
| `world` | woodblock + deco ramps (26) | Props, furniture, buildings, machines |
| `npc` | woodblock without `e0c872` + chrome/wood/paper + NPC ramps (32) | Living people. Brass, gold and woodblock yellow are left out because they pull skin yellow. Buttons and badges go orange; that's fine. |
| `spirit` | soapy + ink + glow `d8fff2` (12), navy outline | The hero and other ghosts |
| `jazz` | world + jazz ramps (42) | Jazz club props: velvet seats, palms, brass lamps. Keep the velvet red off plain wood, or mahogany turns red. |
| `haunted` | world + soapy + glow (37) | Mixed objects: spirit barrier in a brass frame, haunted furniture |

The rule that makes it read: **soapy colours appear only on supernatural things.** Woodblock is
muted, so anything bright teal, magenta or violet is obviously a ghost thing. `palette.hex` is all
51 colours together.
The earlier concept palette (Resurrect 64 subset + brass) is kept as `resurrect-concept-47.hex`.
