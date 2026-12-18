# Penthouse: puzzle path and open questions

For Sam, Micah and Tanner. **Nothing is built yet.** The branch is `level/penthouse`, which starts from
`level/theater-build` because it needs that level's checkpoint and switch pieces.

The jam ends Saturday 12/19, so this plan has **no new power and almost no new art**. It uses each power
once, in the order the player learned them, then asks for them together.

## The idea

The elevator opens on a party. Across the hall, in a glass case, in plain view: the last record. A
collector stands in front of it and never moves. He isn't scared of ghosts, but he can't resist music.

The ghost came out of a gramophone in the first level. Here he puts his own record on one, and that ends
the game.

## Sketch

Not to scale and not tested. Cells are (column, row), counted from 0 at the top left.

```
              1         2
    0123456789012345678901
 0  ######################      E  elevator, where the ghost starts
 1  #......##  ###  ######      M  maid with the key
 2  #..A...##  #R#  ######      X  service lift, her way out
 3  #......##  #=#  ######      b  staff door (thin wall: Phase)
 4  #......##...C...######      A  alarm box
 5  ####b#######D#########      R  the record     =  glass front
 6  #....................#      C  the collector  D  open doorway
 7  #.......M...........X#      t  thin wall (Phase)
 8  #....................#      g  guests, dancing in the opening
 9  ###.########gg########      S  radio on a trolley
10  #.....#..............#      G  gramophone
11  #.....#..............#      *  the spot in front of it: the finish
12  #.....t......S.....*G#
13  #..E..#..............#
14  ######################
     foyer      lounge
```

## The path

| # | Power | What the player does | Why it works |
|---|---|---|---|
| 1 | **Scare + Rewind** | The maid is carrying the alarm key to the service lift. Catch her and scare her: she drops it. Walk straight at her and you're a turn or two late, so rewind and gain ground | The shop's lesson. She reaches the lift just before he can |
| 2 | **Phase** | Go through the staff door into the pantry. Use the key on the alarm box: the glass opens. **Checkpoint** | The theater's lesson. Nobody else can get in there |
| 3 | **Phase + Possess** | Two guests block the lounge opening. Phase in from the foyer and play the gramophone: they go over to it | The jazz club's lesson |
| 4 | **Poltergeist** | Push the radio up through the opening they just left, into the hall | The hotel's lesson |
| 5 | **All together** | Play the radio in the hall. The collector walks out to it. Slip past him and take the record before the song ends | Scaring anyone he can see ruins it: he goes on alert and ignores music |
| 6 | **The twist** | Carry the record to the gramophone. The guests from step 3 are still crowded in front of it, one of them on the finishing spot. Scare them off and step in | His own earlier solution is the last thing in the way |

**Ending:** the record plays, the guests dance, the ghost gets a last line, then credits.

**Length:** my guess is 90 to 120 turns. The lobby takes 78 and the theater 213.

## Getting stuck

- A radio pushed into a corner can't be pulled out. Rewind covers a small mistake, and R goes back to the
  checkpoint. A wide hall should make it rare.
- Steps 1 and 2 can be done before or after 3 and 4. The checkpoint saves whatever is already done.

## What we have and what's missing

| Piece | Status |
|---|---|
| Maid who drops the key, alarm box that needs a key, glass that opens, checkpoint | The rules exist (shop buyer's script, theater switches and gates) |
| Collector who holds his post but follows music | Exists (the jazz club's stagehand) |
| Pushable radio, gramophone, guests | Exist (hotel lobby) |
| Finishing spot that needs the record | Exists (the theater's spotlight) |
| Radio that stops by itself | Exists (**Play Turns**) |
| **Way up from the lobby** | **Missing.** Clearing the lobby returns to the street today. It should lead here |
| **Ending scene and credits** | **Missing.** Needs a little code and some writing |
| **Art** | Collector, maid, alarm box, key, glass case. All can start as borrowed sprites |
| **Music** | A party song, and the song on the last record (John) |

## If time runs short, cut in this order

1. The maid and the key: the alarm box just needs Phase to reach it.
2. The radio's timer: the collector stays at the radio.
3. The guests in the opening: the radio starts in the hall.

The collector, the radio and the gramophone ending stay. That's still a finale.

## Questions

Write the answers under each one. The suggestion is what I'll do if it's left blank.

**1. Does the path work for you? Is it too long, too short, or too much like an earlier level?**
Suggestion: build it as written, then cut if testing says so.

>

**2. Is ending at the gramophone right?** The other choice is to take the elevator back down with the record.
Suggestion: the gramophone, because the game starts with one.

>

**3. Who is the collector?** You said you don't want a story about who took the records.
Suggestion: we never explain him. He's just someone who loves records, using a borrowed sprite for now.

>

**4. How hard should step 5 be?** The radio's length sets it.
Suggestion: long enough to have 3 or 4 spare turns.

>

**5. How does the player get here?** You could ride straight up from the lobby, or go back to the street first.
Suggestion: straight up. After that, the hotel's street door lets you choose the lobby or the penthouse.

>

**6. What does the ghost say?** Your earlier note was no opening cutscene, just the record in plain view.
Suggestion: no opening. One hint if he bumps into the collector 3 times ("He only moves for a good
record."), and one last line at the gramophone. I'll write placeholders and you reword them.

>

**7. Does the penthouse need a B-side?**
Suggestion: no. The Collection has a slot for one, so we'd leave it empty or hide it.

>

**8. Tanner: which of these do you want to draw?** Collector, maid, alarm box, key, glass case, penthouse
wall and floor.
Suggestion: the collector first, since he's the face of the level. Borrowed art covers the rest.

>

**9. Who builds the room?** Only one person should have `penthouse.tscn` at a time.
Suggestion: I place the pieces and write the solving test, then someone paints the tiles.

>
