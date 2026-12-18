# Penthouse: puzzle path

For Sam, Micah and Tanner. Branch `level/penthouse`. **The layout below is solved in the game's own rules:
149 turns.** The room isn't built yet: Sam paints it, then Claude places the pieces.

The jam ends Saturday 12/19, so there's no new power. The room uses each one in turn, then asks for them
together.

## The idea

The elevator opens on a party. Across the hall, behind glass, in plain view: the last record. A collector
stands in front of it and never moves. He isn't scared of ghosts, but he can't resist music.

The ghost came out of a gramophone in the first level. Here he puts his own record on one, and that ends
the game.

## For Sam: painting the room

Open `scenes/rooms/penthouse.tscn`. The layout is there as a picture (**LayoutGuide**) to paint over.

| Guide colour | Paint |
|---|---|
| Tan | Floor |
| Dark | Wall, on the **Walls** layer (already set to the hotel tiles) |
| Purple | The hotel's **vent** tile. The staff door at the top left needs it on both cells |
| Brown | Furniture that blocks: a bed or screen in the bedroom, a bar or plants at the right of the lounge |

Please keep walls, openings and furniture on the same cells, because the route depends on them. Looks are
up to you. Don't paint the people or objects; the yellow squares only mark the service lift and the finish.

```
              1         2
    01234567890123456789012
 0  #######################     E  elevator, where the ghost starts
 1  #######################     M  maid with the key     X  service lift
 2  ########..sRs..#.T...F#     F  fuse box (the alarm's power)
 3  ####A###..s=s..#..#.T.#     T  trunks to push
 4  #......#...C...#..#...#     A  alarm box
 5  #......#.......#..#...#     R  the record     =  glass front
 6  ####~######.#####.#####     C  the collector  s  his display stands
 7  ####~######.#####.#####     ~  vent (Phase)
 8  #.....................#     g  guests, in the lounge opening
 9  #........M...........X#     S  radio
10  #.....................#     G  gramophone
11  #####.######..#########     *  the spot in front of it: the finish
12  #####.######gg#########
13  #..E...#...........####
14  #......~.......S.*G####
15  #......#...........####
16  #######################
```

## The path

| # | Power | What the player does | Turns |
|---|---|---|---|
| 1 | **Scare + Rewind** | The maid has the alarm key and is heading for the service lift. Walking straight at her is 2 turns too slow, so rewind twice, scare her, and take the key she drops | 11 |
| 2 | **Poltergeist** *(the new step)* | The alarm box won't take the key while it has power. Push two trunks around the bedroom to reach the fuse box and cut it | 26 |
| 3 | **Phase** | Go through the staff door into the pantry and turn off the alarm: the glass opens. **Checkpoint** | 31 |
| 4 | **Phase + Possess** | Two guests block the lounge opening. Phase in from the foyer and play the gramophone: they go over to it | 26 |
| 5 | **Poltergeist** | Push the radio up through the opening they left, into the hall | 16 |
| 6 | **All together** | Play the radio. The collector walks out to it. Slip past and take the record before the song ends: 16 turns, about 4 to spare | 13 |
| 7 | **The twist** | Wait for the collector to pass, then carry the record to the gramophone. One of the guests from step 4 is standing on the finishing spot. Scare them off and step in | 26 |

These are the quickest turns a search found, step by step. A player will take longer.

**A shortcut we could close later:** a player could lure the guests with the radio instead of the gramophone.
It still solves the room, but skips the twist in step 7.

## Getting stuck

- A trunk or radio pushed into a corner can't be pulled out. Rewind covers a small mistake, and R goes back to the
  start or the checkpoint.
- If the maid reaches the lift with the key, the room is lost: rewind or reset.

## What's done

- [x] Layout solved, guide picture in the scene
- [x] Collector and maid walk sheets, made with the sprite tool. Drafts: save over them in `assets/art/characters/`
- [x] Alarm box, fuse box, glass front and key, in `assets/art/penthouse/`
- [x] Their game pieces, in `scenes/elements/penthouse/`, and the maid's script
- [x] Clearing the lobby offers **Ride the elevator up** or **Back to the street**. After that, the hotel's
  street door asks which floor

## Still to do

- [ ] **Sam:** paint the room
- [ ] **Claude:** place the pieces, add the solving test, the collector hint and the help text
- [ ] The ending: the last line at the gramophone, the guests dancing, credits
- [ ] **John:** a party song, and the song on the last record

## If time runs short, cut in this order

1. The bedroom: the alarm box only needs the key.
2. The maid: the alarm box only needs Phase to reach it.
3. The radio's timer: the collector stays at the radio.

The collector, the radio and the gramophone ending stay.

## Questions

Write the answers under each one. The suggestion is what I'll do if it's left blank.

**1. Does the path work for you? Is it too long, too short, or too much like an earlier level?**
Suggestion: build it as written, then cut if testing says so.

> I would like it a little longer, maybe one more step to do instead of making the rooms bigger. 

**2. Is ending at the gramophone right?** The other choice is to take the elevator back down with the record.
Suggestion: the gramophone, because the game starts with one.

> I think that is a good stop.

**3. Who is the collector?** You said you don't want a story about who took the records.
Suggestion: we never explain him. He's just someone who loves records, using a borrowed sprite for now.

> that is good. we can also try the new tool on it to generate the sprite sheet

**4. How hard should step 5 be?** The radio's length sets it.
Suggestion: long enough to have 3 or 4 spare turns.

> I think that is good to have. 

**5. How does the player get here?** You could ride straight up from the lobby, or go back to the street first.
Suggestion: straight up. After that, the hotel's street door lets you choose the lobby or the penthouse.

> yep streight from the lobby. in the lobby we can have the pop up say back to the street or ride the elevator.

**6. What does the ghost say?** Your earlier note was no opening cutscene, just the record in plain view.
Suggestion: no opening. One hint if he bumps into the collector 3 times ("He only moves for a good
record."), and one last line at the gramophone. I'll write placeholders and you reword them.

> that is good. we may need to add more if it too hard

**7. Does the penthouse need a B-side?**
Suggestion: no. The Collection has a slot for one, so we'd leave it empty or hide it.

> 

**8. Tanner: which of these do you want to draw?** Collector, maid, alarm box, key, glass case, penthouse
wall and floor.
Suggestion: the collector first, since he's the face of the level. Borrowed art covers the rest.

> sam: I want to try and use the pixel art tool to generate the sprite sheets, we can clean them up if needed.

**9. Who builds the room?** Only one person should have `penthouse.tscn` at a time.
Suggestion: I place the pieces and write the solving test, then someone paints the tiles.

> sam: I will paint out the room you can then put the puzzle peices in it. 
