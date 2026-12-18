# Sprite list: the hotel lobby (A-side)

Same conventions as the [shop list](sprite_list.md). The room is playable now with borrowed tiles.

## Tiles (to do)

Everything here is painted on the tile layers of `scenes/rooms/hotel_lobby.tscn`.

- [x] **Floor**: the shop's wood floor.
- [x] **Red carpet**: the plain tiles of `theater_tileset.png`, on the **Carpet** layer. It marks
  exactly what the clerk can see, so use red carpet nowhere else in the lobby. Edge and end tiles
  for a one-tile-wide runner would help.
- [x] **Lobby wall**, 3 variants: `assets/art/hotel_lobby/wall_tiles.png`. The Walls layer uses
  `assets/tilesets/hotel_tileset.tres`.
- [ ] **Dividing wall**, seen from the front, one tile wide (borrowed: the jazz club's).
- [ ] **Staff-only thin wall** (borrowed: the purple placeholder). Must look like something the ghost
  can slip through, the same way in every level. Tick *solid* and *thin* on the tile.

## Props (done: rfab drafts, clean up as you like)

Art in `assets/art/hotel_lobby/`, scenes in `scenes/elements/hotel_lobby/`. Save over the same file
name and size, and the game picks it up.

- [x] **Luggage cart**, `luggage_cart_16x32.png`. Pushable.
- [x] **Radio**, `radio_16x24.png`. Pushable, and the ghost can Possess it.
- [x] **Elevator**, `elevator_48x48_closed_open.png`. Two frames: closed, open.
- [x] **Front desk**, `front_desk_48x24.png`.
- [x] **Key rack**, `key_rack_32x32.png`. Hangs on the wall.
- [x] **Suitcases**, `suitcases_16x24.png`.
- [x] **Armchair**, `armchair_32x32.png`. Bigger than a tile so a guest can doze in it.
- [x] **Floor lamp**, `floor_lamp_16x32.png`.

Reused from the jazz club: potted palm, sofa, steamer trunk.

## Characters

- [ ] **Desk clerk** and **janitor**: walk frames (each row is one frame repeated for now).
- [ ] Optional: a **sleeping** frame for the three guests (they stand with a "z" for now).
