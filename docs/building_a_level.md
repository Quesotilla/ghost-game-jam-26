# Building a level

How to build a playable room in the Godot editor without touching code. You paint tiles, drag in
pieces, and set their options in the Inspector; the game rules take it from there.

To see every piece working before you start, open **`scenes/rooms/powers_sandbox.tscn`** and press
**F6**. For a finished room, look at **`scenes/rooms/shop.tscn`**.

---

## Quick start: a room in 10 steps

1. **Scene > New Inherited Scene…** and pick `scenes/rooms/room_base.tscn`.
   (Never start from an empty scene. The base room has the camera, the HUD and the rules hookup.)
2. Rename the root node (e.g. `JazzClub`) and save it as `scenes/rooms/jazz_club.tscn`.
3. Select the **Floor** layer and paint the floor with the *Wood floor* tiles.
4. Select **Walls** and paint the back wall along the top: two rows, the top half of the wall
   tile in the first row and the bottom half in the row under it.
5. Select **Furniture** and paint counters and shelves.
6. Drag `scenes/elements/ghost.tscn` from the FileSystem panel onto the **Entities** node. Move it
   to where the player starts. It snaps to the grid by itself.
7. Drag in `door_exit.tscn` (under **Entities**) where the player gets out.
8. Drag in a record (`item_record.tscn`), and on the door set **Needs Item** to the record's
   node name (e.g. `RecordA`). Now the room is won by walking out with the record.
9. Add a person: drag `npc_customer.tscn` under **Entities**, then give it a walking route (see
   [People](#people)).
10. Press **F6** to play the room. Press **F1** in the game for the debug lines.

That's a complete room. Everything below is about the pieces you can add.

---

## How the room works (the one thing to know)

The room is a grid of 16 × 16 px tiles. Every key press is one **turn**: the ghost does one thing,
then every person and object takes one step. The player can **rewind** (Z) the world one turn,
or **reset** (R) the room.

You place things in the editor; when the room starts, each piece tells the game where it is and
what its Inspector settings are. **After that, only the game rules move things.** So:

- **Put every piece directly under `Entities`.** Not inside another piece, not elsewhere in the tree.
- **The node name is the piece's ID.** Doors, switches and NPC scripts refer to other pieces by
  name. Names must be unique in the room (Godot already enforces that under one parent).
- **Positions snap to the tile grid.** If something looks off-grid, drag it a little and it snaps.

---

## Tiles

| Layer | What goes on it |
|---|---|
| **Floor** | Floor tiles. Anywhere without any tile on any layer counts as a wall, so you don't need walls around the sides. |
| **Walls** | The back wall (two rows tall) and **thin walls** (see Phase, below). |
| **Furniture** | Counters and shelves. |
| **Blockers** | Invisible walls: shown in the editor, hidden in the game (see below). |

A tile blocks movement if it's marked **solid**: in the TileSet editor, *Custom Data > solid*. The
wall, counter and thin-wall tiles are already solid; floor tiles aren't. If you add a new tile to
the TileSet, tick *solid* on it if it should block.

### Invisible walls (for rooms drawn with big sprites)

When part of a room is a big static sprite (a building front on the street, a stage, a bar)
instead of wall tiles, close it off with the **Blockers** layer:

1. Select the **Blockers** layer (it's in every room, from `room_base`).
2. Paint the red hatched **Invisible wall** tile over everything that should block.
   The purple **Invisible thin wall (Phase)** tile blocks too, but a ghost with Phase can pass.
3. Play: the red tiles are gone, but nobody can walk there.

In the editor the Blockers layer draws on top of everything, so you can see what's blocked. To
see the sprites underneath, hide the layer with the eye icon in the Scene tree. It's only hidden
in the editor; the walls still work in the game.

**Invisible floor.** A room drawn as one big picture (like the street) has no floor tiles, and a
cell with no tile is outside the room. Put the picture in as a `Sprite2D` (Centered off, Z Index
-10) and paint the green **Invisible floor** tile on the Blockers layer wherever people can walk.

**Thin walls** are the purple *Thin wall (Phase)* tile on the Walls layer. They're solid, plus the
*thin* custom data, which lets a ghost with **Phase** walk through. Everyone else is blocked.

---

## The pieces (`scenes/elements/`)

Placeholder art: anything without a sprite draws as a coloured square or circle with a letter, so
you can build a room before its art exists. Add a `Sprite2D` child named `Sprite` to give it art.

| Scene | Letter | What it is | Inspector settings that matter |
|---|---|---|---|
| `ghost.tscn` | G | The player. One per room. | **Start Abilities**: powers he already has here (for testing) |
| `npc_customer.tscn` | ● | A person who walks a route and panics when scared | Route markers (see below), **Ignores Music** |
| `npc_businessman.tscn`, `npc_old_lady.tscn`, `npc_bellhop.tscn`, `npc_newsboy.tscn`, `npc_janitor.tscn`, `npc_usher.tscn` | (art) | `npc_customer.tscn` with its own sprite | as customer. To change anyone's look, set **Sheet Walk** |
| `npc_shopkeeper.tscn` | K | A **guard**: walks toward trouble instead of fleeing | **Is Guard** (already on) |
| `npc_desk_clerk.tscn` | (art) | A guard who sees further and stays away longer | **Sight** (tiles), **Alert Turns** (both work on anyone; 0 = normal) |
| `npc_buyer.tscn` | ● | A person who follows a script (the shop's buyer) | **Script File** |
| `prop.tscn` | P | Any furniture or object | **Solid**, **Fragile**, **Blocks Sight**, **Light** |
| `record_stack.tscn` | S | A fragile prop: a fleeing person knocks it over, then it blocks its tile | |
| `light_prop.tscn` | L | A prop the ghost can push with **Poltergeist** | |
| `window_display.tscn` | W | Display stand; put a record on the same tile | |
| `item_record.tscn` | R | A record. Walk onto it to pick it up, or face it and press E | **Sealed** (can't be taken), **Glow**, **Appears When Awake** |
| `hotel_lobby/luggage_cart.tscn` | (art) | A light prop: push it with **Poltergeist**; people can't get past it | |
| `hotel_lobby/radio.tscn` | (art) | Music the ghost can also push. Guests follow it, but keep back so the ghost has room to push | **Radius**, **Listen Distance**, **Wakes**, **Light** |
| `hotel_lobby/elevator.tscn` | (art) | `door_exit.tscn` drawn as an elevator (3 tiles wide, the middle one is the door) | as door |
| `display_case.tscn` | C | Holds a sealed record (the B-side teaser) and shows a line when the ghost gets close | **Teaser Text**, **Teaser Range** |
| `door_exit.tscn` | D | The way out. Walking onto it with the needed item wins the room | **Needs Item**, **Needs Awake** (sleepers that must be woken first), **Locked** / **Needs Cleared** (street doors), **Locked Note**, **Target Room** (empty = back to the street) |
| `gramophone.tscn` | M | Music. The ghost plays it with **Possess** | **Radius**, **Play Turns**, **Needs Ability**, **Wakes** |
| `piano.tscn` | P | Music that plays for a few turns (the jazz club's lure) | as gramophone |
| `instrument.tscn` | I | A sleeper's own instrument. Possess it to wake them | **Wakes** (the sleepers' names). Radius 0: it pulls nobody over |
| `npc_musician.tscn` | B | A band member, **asleep**. Awake, walks out by `band_leaves.json` | **Asleep**, **Script File** |
| `npc_musician_bass.tscn`, `npc_musician_trumpet.tscn`, `npc_musician_sax.tscn` | (art) | The band: `npc_musician.tscn` with each player's sprite | as musician |
| `npc_stagehand.tscn` | (art) | A guard who goes to music, and **holds his post** on a commotion | **Lured By Music**, **Holds Post**, **Post When Awake** + **New Post** |
| `npc_patron.tscn` | ● | A club patron; give them a table → bar route | Route markers |
| `switch.tscn` | S | A lever. Press E facing it to open/close gates | **Targets** (gate node names), **Needs Ability** |
| `gate.tscn` | = | A gate inside the room. Closed: blocks walking and sight | **Start Open** |
| `theater/ticket.tscn`, `theater/cog.tscn` | (art) | Things to carry that aren't records. The top bar shows them | **Icon**, **Label** ("the cog") |
| `theater/breaker_box.tscn`, `theater/ropework.tscn`, `theater/light_board.tscn` | (art) | `switch.tscn` with theater art. See [Switches that need something](#switches-that-need-something) | as switch |
| `theater/door_left.tscn`, `theater/door_right.tscn` | (art) | `gate.tscn` drawn as a theater door (handle on that side). Put floor under both of its tiles, not a wall | as gate, plus **Needs Item** (walk into it carrying the ticket), **Opens With It**, **Blocked Note** |
| `theater/padlock_gate.tscn`, `theater/stage_door.tscn` | (art) | Gates too. The padlock can sit on a thin-wall door, so even Phase won't open it until the switch does | as gate |
| `theater/first_disk.tscn` | (art) | `ability_pickup.tscn` as a record that teaches Phase | as ability pickup |
| `theater/spotlight.tscn` | (art) | `door_exit.tscn` as a spot on the stage: it lights up once he carries what it needs | as door |
| `theater/prop_door.tscn` | (art) | A stage-set door he can push with **Poltergeist** | as light prop |
| `theater/curtains.tscn` | (art) | Stage curtains: only a picture, so block the stage with gates. Place it directly under the room's root, at the stage's top-left corner. They close again when the room is won | **Opens With** (a switch), **Size Tiles** |
| `ability_pickup.tscn` | Ps/Pg/Ph | Teaches the ghost a power when he moves onto it | **Ability** |
| `waypoint.tscn` | ◇ | A named spot for NPC scripts (goes under **Waypoints**, not Entities) | its name |

Common to everything under Entities: **Turn Order** (lower acts first each turn; only matters when
two people want the same tile) and **Sim Id** (leave empty; the node name is used).

---

## People

**Walking route.** Add `Marker2D` children to the NPC (right-click it > Add Child Node > Marker2D)
and drag them onto tiles. The NPC walks to each marker in order and loops back to the first. The
route is drawn as a yellow line in the editor.
- Two markers on the same tile = the NPC waits there one turn.
- No markers = the NPC stands still.
- People find their own way around walls and furniture between markers.

**Pedestrians** (`scenes/elements/street/npc_pedestrian.tscn`). Set **Walk Dir** to `(1, 0)` (walks
right) or `(-1, 0)` (walks left) instead of a route. Every turn they take a step that way. When they
walk off the edge of the map, they come back in on the far side of the same row. A scare still
sends them running, then they carry on walking.

**Scared.** When the ghost walks into a person, they run away from him for a few turns, then go
back to their route. Anyone who can see a running person (same row or column, within 4 tiles,
nothing in between) panics too. Guards walk over to see what's going on instead. A running person
who bumps into a fragile prop knocks it over.

**Music.** While a gramophone plays, calm people within its radius walk over and stand next to it.
Guards don't (unless **Lured By Music** is ticked), and neither does anyone with **Ignores Music**
ticked. When it stops, they go back to what they were doing. Fear beats music.

**Holds Post** (guards). A commotion puts him on alert ("?"), but he doesn't walk over to it. He
hurries back to his post (his first route marker, or where he starts) and watches from there.
While on alert he ignores music, so scaring someone undoes a music lure for a few turns.

**Asleep.** A sleeper doesn't move, can't be scared and blocks their tile ("z" over their head). An
instrument (any music piece) whose **Wakes** lists them wakes them when the ghost plays it. Awake,
they follow their route or script. A rewind puts them back to sleep. **Sheet Sleep** is how they
look asleep (the businessman, old lady and patron have one, sitting), and **Sleep Offset** nudges it into the chair. A door's **Needs Awake** keeps
the room going until they're all up.

**When the whole band is up.** Two settings wait for a group of sleepers:
- A record's **Appears When Awake**: it's hidden until everyone listed is awake, then it drops on
  the tile of whoever woke *last* (that band member had it). They walk off and leave it lying there.
- A guard's **Post When Awake** + **New Post** (a waypoint name): once everyone listed is awake, his
  post moves there. The stagehand heads back to the stage, which clears the dressing-room door.

**Next move.** In the game, blue footsteps show where each person steps next turn, red footsteps
where they came from. That's how the player plans, so test that your room is readable with them.

### Scripted people (like the shop's buyer)

For someone who does a sequence of things instead of looping, set **Script File** to a JSON file
in `data/npc_scripts/`. Copy `shop_buyer.json` and change it:

```json
{
  "exit_waypoint": "FrontDoor",
  "steps": [
	{"do": "walk", "to": "AtDisplay"},
	{"do": "take", "item": "RecordA"},
	{"do": "walk", "to": "CounterFront"},
	{"do": "put",  "item": "RecordA", "on": "Counter"},
	{"do": "wait", "turns": 3},
	{"do": "bag",  "item": "RecordA"},
	{"do": "take", "item": "RecordA"},
	{"do": "walk", "to": "FrontDoor"},
	{"do": "exit"}
  ],
  "when_scared": [
	{"if": "carrying_unbagged", "then": "break_item_and_leave"},
	{"if": "carrying_bagged",   "then": "throw_item"},
	{"else": "resume"}
  ]
}
```

- **Steps:** `walk` (to a waypoint), `take` (an item on or next to her tile), `put` (an item on a
  waypoint, which can be a counter tile), `wait` (some turns), `bag` (wrap the item), `exit`
  (leave the room with whatever she holds).
- **`when_scared`**: the first rule that matches wins. Conditions: `carrying`,
  `carrying_unbagged`, `carrying_bagged`. Actions: `resume`, `leave`, `break_item_and_leave`,
  `drop_item`, `throw_item`.
- `"to"`, `"on"` and `exit_waypoint` are **waypoint names**: add `waypoint.tscn` under the room's
  **Waypoints** node and name it. `"item"` is an item's node name.
- If an NPC walks out with the record, or breaks it and leaves, the room is lost (the player
  can still rewind).

---

## The ghost's powers

The ghost starts with **move, wait, scare, take (E), rewind (Z), reset (R)**. Powers are learned
from an `ability_pickup.tscn` in the room. To test a room as if he already had one, add it to the
ghost's **Start Abilities** (`possess`, `poltergeist` or `phase`).

| Power | What it does | What you build for it |
|---|---|---|
| **Possess** | Face a gramophone, press E: it plays (or stops) | `gramophone.tscn` with people nearby |
| **Poltergeist** | Walk into a light prop: it slides one tile. Pushed into a fragile prop, it knocks that over | `light_prop.tscn`, or **Light** on any prop |
| **Phase** | Walk through thin walls | the *Thin wall (Phase)* tile |

Without the power, trying it shows a short hint at the bottom of the screen. A **rewind** keeps a
power the ghost has learned; a **reset** takes away powers learned in this room.

---

## Switches and gates

1. Put a `gate.tscn` in a doorway or gap.
2. Put a `switch.tscn` somewhere, and add the gate's node name to its **Targets**.
3. In the game, face the switch and press E: every target gate opens or closes. A gate won't close
   on someone standing in it; it waits until the tile is clear.

One switch can work several gates, and several switches can work one gate.

### Switches that need something

- **Needs Item**: the ghost must be carrying this item, and using the switch uses it up (the cog).
- **Needs On**: other switches that must be on first (the breaker box).
- **Stays On**: works once, then it's done. A rewind still undoes it.
- **Checkpoint**: from then on, a reset (R) comes back to this moment. R twice in a row, "Restart
  level" in the Escape menu, and "Play again" all start from the beginning. Put it where no guard is about to catch him.
- **Blocked Note**: what to say when it won't work yet. Empty = a standard line.

---

## Connecting your room to the street

The street (`scenes/rooms/street.tscn`) is the level select: a door in front of each building.

1. **Add your room to the list** in `managers/level_manager.gd`, `LEVELS`. The id is the scene's
   file name: `"theater": {"num": 3, "scene": "res://scenes/rooms/theater.tscn", "street_spot": &"FromTheater", "record": 4}`.
   `street_spot` is the waypoint on the street where the ghost comes out; `record` is the slot in
   the Collection menu its record lights up (a B-side is the slot after it).
2. **Your exit door needs nothing more.** Leave **Target Room** empty: when the room is cleared,
   "Back to the street" puts the ghost on the street outside your building, and the street moves on
   10 turns (the street root's **Turns Away**) to show time has passed.
3. **Open the street door.** In `street.tscn`, select your building's door (`TheaterDoor`,
   `HotelDoor`/`HotelDoor2`) and untick **Locked**. **Needs Cleared** keeps it shut until another
   level is cleared (the hotel waits for `jazz_club`).
4. The ghost starts where he is in your scene. A door's **Entry Waypoint** can put him on a named
   waypoint instead (for a room with two ways in).

Clearing a room saves the game: the level, its record and any power the ghost picked up. Powers
carry over to every later room.

## Cutscenes, hints and the goal line

**Goal line.** Select your room's root node: **Goal** is the line in the top bar ("Find my record
in the club, then out the front door."). Untick **Show Goal** to hide it.

**Cutscenes** are the ghost's thought boxes, plus the camera moving and the world playing on by
itself. Make `data/cutscenes/<your scene's file name>.json` (copy `jazz_club.json`; the full list of
steps is at the top of `scripts/room/cutscenes.gd`):

```json
{"cutscenes": [
  {"id": "intro", "on": "enter", "show": "until_cleared", "steps": [
	{"camera_to": "Stagehand"},
	{"say": "I think it's in there."},
	{"camera_back": true}
  ]},
  {"id": "guard_hint", "on": "scared", "npc": "Stagehand", "count": 3, "steps": [
	{"say": "I wonder if something loud will get him."}
  ]}
]}
```

- **on**: `enter`, `pickup` (with `"item"`), `scared` (with `"npc"` and `"count"`), `bumped`
  (the same, but every walk into them counts, even while they're still scared), `switched` (with
  `"switch"`: when the ghost turns it on).
- **show**: `until_cleared` (the default), `once` (ever, saved) or `always`.
- **Steps**: `say`, `camera_to`, `camera_back`, `wait`, `turns`, `turns_until`, `rewind_to_start`,
  `ghost_from`, `walk` (figures walk a path of waypoints and go in a door), `reveal`.
- Names in steps are node names: people, props, waypoints, or any node in the room.
- The tests check every cutscene file, so a typo shows up as a failed check.

**Show something once a level is cleared** (the lit theater sign): add a Node2D with
`scripts/room/progress_switch.gd`, set **Level**, and put the art under it. Set **Reveal Cutscene**
to a `once` cutscene that has a `{"reveal": "<node name>"}` step, so it fades in the first time.

**Hints** (pick up with E, rewind after a loss or a break) and the first time of each note (a
locked door, a new power) show once per save as thought boxes.

**All the other text** (hints, notes, the end screens, the top bar) is in `data/lines.json`. Reword
freely, but keep the `{words}` in braces: the game fills them in. Per-room text stays on the room:
the goal line (root node), a door's **Locked Note**, a display case's teaser.

**Help (Escape menu).** Each level's nudge and answer are in `data/help.json`.

## Sound

Every room has a **RoomAudio** node (from `room_base`). Select it in your room and set:
- **Music**: the room's song (empty = silence).
- **Band** + **Band Music**: once all the listed sleepers are awake, this plays instead (the jazz
  club's band).
- A gramophone or radio's own **Track** plays while it's on.
- **Sound effects**: scare voices, knock-over, push, rewind, reset, door, new power. Swap any of them.

The music follows the room's state, so a rewind that undoes something undoes its music too.

## Tuning numbers

`data/balance.tres` (open it in the Inspector): rewind charges and recharge, how long people flee,
how far they see, how long guards investigate, how far a bag is thrown, and whether the ghost
follows a prop he pushes. These are global for the whole game, so mention it to the team if you
change one.

---

## Trying out your room

- Hide the **HUD** node (eye icon) while you build if it's in the way: the game shows it again by itself.
- **F6** plays the scene you have open. **F1** in the game shows turn count and NPC script progress.
- If something's wrong, look at the **Output** panel for lines starting with **`Sim:`**:

| Message | Meaning |
|---|---|
| `duplicate id 'X'` | Two pieces share a name or Sim Id. Rename one. |
| `'X' registered after the room started` | A piece was added while the game runs. Place everything in the editor. |
| `X's script: step N: no waypoint named 'Y'` | The JSON names a waypoint that isn't under Waypoints (check spelling). |
| `X's script: step N: no item named 'Y'` | The JSON names an item that isn't in the room. |
| `duplicate waypoint 'X'` | Two waypoints share a name. |

- Play it like a player: can you see what each person will do next? Is there a moment where a
  rewind is the clever move? Then hand it to someone who hasn't seen it.

## Team rules

- **One person per room scene at a time.** `.tscn` files merge badly. Say in chat which room
  you're working on.
- Work on a branch per room, and merge to `main` when it plays.
- **Don't edit `room_base.tscn` or the files in `scenes/elements/`** without a heads-up: every
  room uses them. To change one piece in your room, change it in your room (the Inspector).

## Design tips

- One new idea per room. The shop teaches scare + rewind; the next room adds one thing.
- Make the next move readable: routes that are easy to follow beat clever ones.
- Give rewind a reason: a moment where the player's first try goes wrong in an interesting way.
- Keep rooms small. 12 × 10 tiles is plenty.
