class_name Balance
extends Resource
## Tuning numbers for the Sim. Edit res://data/balance.tres in the Inspector to playtest.

@export_group("Rewind")
## Rewind charges the ghost has on entering a room.
@export var max_charges := 3
## Normal turns needed to get one charge back.
@export var recharge_turns := 5

@export_group("NPCs")
## How many turns a scared NPC runs away before going back to its route.
@export var flee_turns := 3
## How far (in tiles, straight lines only) an NPC can see a panicking NPC.
@export var sight_range := 4
## How many turns a guard walks toward a commotion before giving up.
@export var investigate_turns := 4
## An NPC that walks into the ghost's tile gets scared (the ghost works like a trap).
@export var scared_walking_into_ghost := true

@export_group("Powers")
## Poltergeist: after pushing a prop, the ghost moves into the tile it left (like pushing a box).
## Off: he stays put, as when he scares someone.
@export var ghost_follows_push := false

@export_group("Items")
## How far (tiles) a scared NPC throws a bag, in the direction she runs. Stops at walls,
## counters, people and the ghost.
@export var throw_distance := 4
