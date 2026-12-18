# Theater: plan and open questions

For Sam, Micah and Tanner. Based on Micah's layout and game plan, changed to cut the walking back and
forth. **Built on the branch `level/theater-build`.**

The level teaches **Phase**. It's meant to be the longest level: the route in the tests takes 213 turns,
guards included, against 78 for the hotel lobby.

## The route

Cells are (column, row), counted from 0 at the top left.

| # | Where | What happens | Piece |
|---|---|---|---|
| 1 | Will-call, bottom left (4, 35) | Pick up the ticket | `ticket` |
| 2 | Main doors, row 25 | Walk into one with the ticket; all four open | `door_left`, `door_right` |
| 3 | End of a seat row (25, 17) | The first disk teaches Phase | `first_disk` |
| 4 | Vent in the right-hand wall (26, 17) | Phase through, into the staff corridor | thin wall tile |
| 5 | Wide part of the corridor (25, 24) | Turn on the breaker; the camera shows the stage powering up | `breaker_box` |
| 6 | Same spot (30, 28) | Pick up the cog | `cog` |
| 7 | Stage right (28, 7) | Fit the cog in the ropework. The curtains open, the backstage door unlocks. **Checkpoint** | `ropework`, `curtains`, `padlock_gate` |
| 8 | Green room, just inside (4, 12) | Light board: the stage door unlocks | `light_board`, `stage_door` |
| 9 | Center stage (17, 9) | Take the final disk | `item_record` |
| 10 | Spotlight (18, 8) | Curtain call: the curtains close and the level is won | `spotlight` |

**Moved from Micah's version:** the breaker and cog (from the bottom-right room to the corridor above
it), the first disk (next to the vent), and the light board (nearer the green room door). The
bottom-right room is now off the route.

## The guards

Nobody catches the ghost; they only stand in the way.

- **Stagehand (29, 8):** blocks the backstage door. Scare the corridor usher where the stagehand can see
  it, and he walks over to look. Slip past while he's away.
- **Backstage usher (3, 10):** blocks the green room door, both ways. Scare him off.
- **Green room usher (4, 13):** blocks the light board and never leaves for a scare. Play the gramophone.
  It moved from the green room's left wall to below the table, so he has somewhere to walk to.

## Still to do

- Playtest, then final wording for the lines in `data/cutscenes/theater.json`.
- Help text (nudge and answer) in `data/help.json`.
- Music for the room and the gramophone (none is set yet).
- The B-side in the bottom-right room. The stage-set door in front of it needs Poltergeist.
- The band: pictures sitting in the green room for now.

## Questions

Write the answers under each one. The suggestion is what I'll do if it's left blank.

**1. Micah: can Claude place the pieces in `theater.tscn` now, or are you still working in it?**
No default: scene files merge badly, so only one person should have it at a time.

> yes you are good to go, make a new branch to keep clutter off main while we work.

**2. Guards: how many, and where?**
Suggestion: a stagehand in the right corridor (steps 6 to 7), an usher backstage and an usher by the
green room (step 8). Nobody dangerous in the auditorium, so Phase is learned in peace.

> that is ok

**3. Should the jazz club's Possess be needed here?** There's already a gramophone in the green room.
Suggestion: yes, once. Playing it lures the green room usher away from the light board.

> that sounds good. we can use it the same way as the radio in the hotel so we dont body block the ghost

**4. What does the ghost say?** The opening, when the breaker comes on, when the curtains open, and the
curtain call.
Suggestion: Claude writes short placeholder lines and Sam rewrites them.

> micah said this:  
    - So maybe something like "I'd love to watch their performance" when he walks in the front door
    - And if you try the auditorium door without a ticket, it can say "I should get a ticket"
    - When you pick up the record, it should probably let you know that you can phase through walls now. Something like "I feel lighter, like nothing can stop me!"

**5. Is the jazz band in this level?** The street cutscene says they're off to the theater, and their
instruments are on the stage.
Suggestion: not during the puzzle. If there's time, they appear on stage for the curtain call.

> we can have them in the green room just sitting, then with time we can script them to do more

**6. What goes in the bottom-right room?**
Suggestion: leave it empty for now. It could hold a B-side record later.

> lets have it be the b-side puzzle, we can have it be a door that the ghost can push when they get with the hotel lobby

**7. Tanner: is there a finished version of `theater_spotlight`?** There's an `.aseprite` file but no
`.png`. It would mark the curtain-call spot.
Suggestion: export the one that's there.

> I think it is done, it is a overhead above the stage light. we can be creative where we put it. frame one it it on, frame 2 is it off.

**8. After the checkpoint, how does a player restart the whole level?**
Suggestion: add "Restart level" to the Escape menu. R only goes back to the checkpoint.

> that can be fine for a temp fix. I think also doing a R to the checkpoint then another R to revert the checkpoint would be better. and in the help menu we can put how to do that.

