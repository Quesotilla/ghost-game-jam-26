# Sprite list: the jazz club (A-side)

What needs drawing for the jazz club. Same conventions as the [shop list](sprite_list.md): 16 x 16
tiles, 16 x 32 walls, 16 x 24 character frames in 4 x 4 sheets (rows **up, left, down, right**),
`notes_for_ai/palette.hex` for the world and `notes_for_ai/palettes/npc.hex` for people. Anything
without art keeps working as a placeholder (a coloured square or circle with a letter), so these
can land in any order.

**Props in this level are 16 x 24 on a one-tile footprint** (they stand on one floor tile and stick
up 8 px, like the characters), so they look taller. Set the Sprite's position to (0, -4). Big pieces
keep their multi-tile size (the 2 x 2 piano). Layout reference: `art_wip/reference/jazz_club/ref_jazz_layout_e.png`.

## The puzzle, so the art supports it

1. The **stagehand** stands in front of the dressing-room door.
2. The ghost Possesses the **piano** on the stage. It plays for a few turns, and the stagehand
   walks over to it. Patrons near the stage wander over to listen too.
3. With the doorway clear, the ghost slips into the **dressing room**. The three band members are
   asleep there. Possessing each one's **instrument** wakes that player.
4. Awake, the band walks out through the club's front door (off to the theater), and then the
   ghost can leave too.
5. **Patrons** walk back and forth between their tables and the bar for drinks. They're the
   obstacles: bump into one, or let one walk into you, and they panic. The stagehand sees the
   commotion and **hurries back to his post**, even if the piano is still playing.

What each piece has to show:

| Thing | Must read at a glance |
|---|---|
| Stagehand | He's a guard, and which tile he's guarding |
| Piano | It's something the ghost can Possess (it glows teal while playing) |
| Sleeping musician | Asleep (a "z" for now), and which instrument is theirs |
| Instrument | Belongs to the sleeper right next to it |
| Patron | A normal person, which way they're walking (the footsteps already show this) |

## Tiles

- [ ] **Club floor**: dark slate tiles (the reference has blue-grey). 4–9 variants.
- [ ] **Dressing-room floor**: a different colour (the reference has sage green), so the two rooms
  read as separate spaces.
- [ ] **Club wall**: 16 x 32, dark wood panelling with Art Deco brass trim. 3 variants.
- [ ] **Dressing-room wall**: 16 x 32, plainer: painted plaster, maybe peeling.
- [ ] **Dividing wall** between the two rooms, seen from the front: a vertical wall run (top cap +
  side face), plus the **doorway tile** in it. One tile wide.
- [x] **Stage**: Sam's own 48 x 48 wood stage (`jazz_club_stage.png`), cut into a 3 x 3 set of
  16 x 16 tiles with plank-joint and grain variants (`art_wip/stage_tiles.py`), so it can be painted
  at any size. Just art: decide later whether the stage blocks movement anywhere (e.g. only the
  corners as steps) and whether it needs a curtain.
- [ ] **Front wall with the entrance**: double doors in the bottom wall (can reuse the shop's door
  sheet at first).

## Props (16 x 24 on one tile unless noted)

New jazz club props live in their own folders: art in `assets/art/jazz_club/`, scenes in
`scenes/elements/jazz_club/` (each is `prop.tscn` with a Sprite: solid, not fragile). Older props
(piano, instruments) stay where they are.

- [x] **Upright piano**: 32 x 32, `piano_upright_32x32.png` (keys facing down-left), with
  `piano_upright_32x32_alt.png` (facing down-right) as the alternative. rfab + palette-locked to the shop's wood and
  brass. In `piano.tscn` the node sits on the **bottom-left** tile of its 2 x 2 footprint and the
  sprite is shifted up-right to cover the rest. Paint **invisible walls** on the other 3 tiles.
  The ghost plays it facing that bottom-left tile. *Nice extra:* a 2-frame "keys moving by
  themselves" animation.
- [x] **Piano stool**.
- [x] **Music stands**: 2 on the stage.
- [x] **Round club table** with a small brass lamp (the lamp is mush at 16 px; placeholder). Plus **chairs** (one front-facing chair for now).
- [x] **Bar**: uses the shop counter tiles. **Drinks** go on top as tiles: `drinks_16x16.png`
  (3 x 3: martini, whiskey, champagne / wine bottle, shaker, two cocktails / bottle + glass,
  ashtray, tray), painted on the room's **Decor** layer so they sit over the counter.
- [x] **Bar stools**.
- [x] **Potted palm**: 16 x 32.
- [ ] **Wall sconce**: the Art Deco brass lamp. Decoration only. (rfab try broke in the cut-out; redo.)

### Dressing room

- [x] **Sofa**: 32 x 24, red velvet. The node sits on the left tile; paint an invisible wall on the right one. A musician sleeps on it.
- [x] **Dressing table with the bulb mirror**: 16 x 32.
- [ ] **Chair**: a musician sleeps in it.
- [x] **Steamer trunk**.
- [ ] **Coat rack** with jackets and a hat. (rfab try was too thin at 16 px; redo.)
- [x] **Empty instrument case** (decoration).

### The instruments (the band members' own)

Each sits on a tile right next to its sleeping player. The code makes it glow teal and "play"
for 2 turns when the ghost Possesses it.

All three are done, each on a stand: `instrument_{trumpet,bass,sax}_16x24.png`, used by
`scenes/elements/instrument_{trumpet,bass,sax}.tscn`. (The 16 x 16 versions are kept, but unused.)

- [x] **Trumpet** on a stand.
- [x] **Double bass** on a stand, with its bow.
- [x] **Saxophone** on a stand. (The brief had a pianist; the piano is already the stage lure.)

## Characters (16 x 24, 4 x 4 sheets)

- [ ] **Stagehand** (the guard): cap, rolled sleeves, arms crossed. Walk sheet. *Nice extra:* an
  alert pose for when he's spotted a commotion (the "?" shows for now).
- [ ] **Band member 1, trumpeter**: walk sheet, plus a **sleeping** sheet (one frame is fine: slumped,
  eyes closed). Use `sheet_sleep` on the NPC.
- [ ] **Band member 2, bassist**: walk sheet + sleeping.
- [ ] **Band member 3, saxophonist** (or your pick): walk sheet + sleeping.
- [ ] **Patrons**, 3–4 of them: `patron_4dir_16x24_tile.png` on the `art/random-npcs` branch (not
  on main yet) is one. The businessman and old lady from the same branch can be patrons too,
  or use recolours.
- [ ] **Patron panicked** sheet: the shop customer's panicked sheet recoloured is fine.
- [ ] **Bartender** (optional; scenery behind the bar, he doesn't need to move).

## Effects and UI

- [ ] **"z" sleep bubble** over sleeping NPCs, 8 x 8 or 16 x 16, maybe 2 frames. Text "z" for now.
- [ ] **"?" alert bubble**: already on the shop list ("Mood bubbles"); the stagehand uses it.
- [ ] **Music notes** floating from a playing instrument or the piano (optional; the glow works).
- [ ] **Possession glow** in soapy teal to lay over the piano and instruments (in the brief's art
  list; the code fakes it with a colour pulse for now).

## Where these go in the room

| Scene | For | Settings |
|---|---|---|
| `scenes/elements/piano.tscn` | The stage piano | radius 6, plays 6 turns |
| `scenes/elements/instrument.tscn` | Trumpet, bass, sax | radius 0, plays 2 turns. Set **Wakes** to the sleeper's name |
| `scenes/elements/npc_musician.tscn` | Band members | asleep; walks out by `band_leaves.json` |
| `scenes/elements/npc_stagehand.tscn` | The stagehand | guard, **Lured By Music**, **Holds Post** |
| `scenes/elements/npc_patron.tscn` | Patrons | give each a route: table → bar → table |
| `scenes/elements/door_exit.tscn` | The front door | **Needs Awake**: the 3 musicians' names; **Locked Note**: "Not without the band." |

A `FrontDoor` waypoint goes on the front door tile, because the band walks out there.
