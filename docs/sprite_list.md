# Sprite list: the shop (A-side)

What still needs drawing for the shop level, grouped by type. Tick items off as they land in
`assets/art/`. Anything without art keeps working as a placeholder (coloured square or circle with
a letter), so these can land in any order.

## Conventions

- **Tiles:** 16 x 16 px. Walls are 16 x 32 (split into two tiles).
- **Characters:** 16 x 24 px frames. A sheet has 4 columns (walk frames) and 4 rows (facing),
  with the rows in the order **up, left, down, right**. That's the same layout as the ghost and
  the customer, so the code can swap sheets.
- **Palette:** `notes_for_ai/palette.hex` (people use `notes_for_ai/palettes/npc.hex`).
- **Files:** `name_WxH_tile_variant.png`, saved next to the `.aseprite` file in `assets/art/`.
- **Sheet layout:** a new sheet with more than one state (like the record) needs a note on
  which row or frame is which, so the code can be pointed at it.

## Already done

| Art | File |
|---|---|
| Floor, 9 variants | `wood_floor_16x_tile_9_var.png` |
| Wall, 3 variants | `wall_tiles_16wX32h_3_var.png` |
| Counter, both directions | `counter_16x_tile_3_var.png`, `left_to_right_counter_16x_tile_3_var.png` |
| Off-map dark tile | `off_map_dark_tile_16x.aseprite` |
| Ghost: 4 facings x 4 bob frames | `ghost-Sheet.png` |
| Ghost holding the record or bag (overlay) | `record_for_ghost_animated_tile_16x.png` |
| Record: on display, broken, wrapping, bag | `record_16x_tile_display_broken_wrapped.png` |
| Customer: walking, with record, with bag, panicked | `customer_4dir_16x24_tile_*.png` |
| Shadow | `shadow_16x_tile.png` |
| Main menu background, panel | `MainMenuBackground.png`, `panel.aseprite` |

## Menus and UI

- [ ] **Main menu:** title / logo, and buttons for New Game, Continue, Settings and Credits.
  Each button needs normal, hover, pressed and disabled states.
- [ ] **Game-over panel** ("The record is gone"): a frame, plus Rewind and Reset buttons. It shows
  over the room, so the room should still be readable behind it.
- [ ] **Level-complete panel** ("Record recovered!"): a frame, plus Play Again and Main Menu
  buttons.
- [ ] **Pause menu:** Resume, Reset Room, Settings and Main Menu. Can reuse the panel frame.
- [ ] **HUD:** rewind charge icons (full and empty, 3 shown), a small frame for the turn count,
  and a slot that shows what the ghost is holding.
- [ ] **Short message bubble**, for lines like "Not without the record." Optional; plain text
  works for now.

## Next-step indicators

These are drawn on the floor tile and show where each NPC is going.

- [x] **Blue footsteps:** the tile the NPC will step onto next turn. One per direction, or one
  that the code rotates. 16 x 16. A 2-frame pulse is a nice extra.
- [x] **Red footsteps:** the tile the NPC was on last turn. Same size and directions.
- [ ] **"Staying put" marker** (open question): for an NPC that won't move next turn, because it
  is waiting, taking or bagging. For example, feet together, or a small clock.
- [ ] **Mood bubbles** above heads: `!` for panicked, `?` for investigating. About 8 x 8 or
  16 x 16. These replace the text marks used now.

## Props (16 x 16 unless noted)

- [x] **Window display stand:** the record sits on top of it. It stands near the front door.
- [ ] **Display case behind the counter:** standing, knocked over, and a glowing version for the
  B-side teaser. Probably 16 x 32.
- [ ] **Cash register:** normal. A possessed version comes later, for the B-side.
- [ ] **Record bins:** the browsing rows. They make the hidden aisle.
- [x] **Record stack:** standing and knocked over (it's fragile; a fleeing NPC knocks it down).
- [x] **Gramophone:** the "M" placeholder in the corner.
- [ ] **Record B:** a recolour of the record sheet for the B-side record.

## Set pieces

- [ ] **Front wall with a one-tile doorway.** This is the biggest piece. It needs both the bottom
  wall and the doorway tile the ghost walks out through.
- [x] **Front door:** closed and open. It currently sits in the doorway as a "D" placeholder.
- [ ] **Shop front window**, in the front wall next to the window display.
- [ ] **Smaller back counter:** the shopkeeper's nook, with room for him, the register and the
  display case, and a one-tile gap.
- [ ] **Shelf and counter end caps:** the ends where a counter or shelf row stops in the middle
  of the floor.
- [x] **Doormat or rug** at the entrance. Optional; it helps show where the door is.

## Characters (also needed for the shop)

- [ ] **Shopkeeper:** a walk sheet, plus a startled sheet for when he investigates. Same layout as
  the customer.
- [ ] **Browser and other customers:** recolours of the customer sheets are fine.
