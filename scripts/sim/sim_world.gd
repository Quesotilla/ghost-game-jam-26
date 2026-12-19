class_name SimWorld
extends Node
## The game state for the current room. Autoloaded as `Sim`.
##
## How a room fills it:
##   1. Every SimObject in the room calls Sim.register(self) in its _ready().
##   2. The room's root (room.gd) runs its _ready() last and calls Sim.start_room(layers).
##      The Sim reads the painted tiles, asks each registered object for its starting data
##      (SimObject.to_sim()), and saves the room-start snapshot.
##   3. From then on only the Sim changes game state. After every turn, rewind or reset it emits
##      state_changed(id, state, duration) for each entity that changed, and the nodes draw it.
##
## State is plain Dictionaries, so a snapshot is a deep copy. Tests can skip scenes entirely with
## start_from_data().
##
## Items (kind "item", e.g. the record) are entities too, so they rewind with the world. Who holds
## an item is stored on the item (`holder`); `carrying` on the ghost and on NPCs is filled in from
## that by _sync_held() after every change, for the views.

signal state_changed(id: StringName, state: Dictionary, duration: float)
## The ghost tried to move into a wall (no turn passed). Good for a bump animation.
signal bumped(id: StringName, dir: Vector2i)
## The ghost walked into a person (whether or not they were already scared).
signal person_bumped(id: StringName)
signal turn_finished(turn: int)
signal rewound(charges_left: int)
signal room_reset
signal room_started
## The ghost left by a door with what it needed. Final: no more turns or rewinds.
signal room_won(door_id: StringName)
## An item the room needs is gone for good (see lost_item()). Only rewind or reset now.
signal room_lost(item_id: StringName)
## The ghost stepped onto a door that won't let him out yet: he lacks its item (`needs_item`, else
## &""), or someone in its `needs_awake` is still asleep.
signal door_locked(door_id: StringName, needs_item: StringName)
## The ghost picked up a power ("possess", "poltergeist", "phase").
signal ability_gained(ability: StringName)
## The ghost tried to use something that needs a power he doesn't have yet. No turn passed.
signal needs_ability(id: StringName, ability: StringName)
## The ghost tried a switch that won't work yet: he isn't carrying `item`, or (item = &"") another
## switch has to be on first. No turn passed.
signal switch_blocked(id: StringName, item: StringName)
## A reset now comes back to this moment instead of the room's start.
signal checkpoint_reached
## A gramophone or radio started or stopped (emitted by MusicView, for sound).
signal music_changed(id: StringName, playing: bool)

const GHOST_ID := &"ghost"
const STEP_TIME := 0.12
const REWIND_TIME := 0.08
const BALANCE_PATH := "res://data/balance.tres"
## Fallback cell size when no TileMapLayer is given (tests).
const DEFAULT_TILE := Vector2i(16, 16)
## Where an NPC goes when it walks out of the room.
const OFF_MAP := Vector2i(-99999, -99999)
## The `holder` of an item that has been used up (a ticket handed in). Nobody has this id.
const USED_UP := &"(used up)"

var balance: Balance
var grid := SimGrid.new()
## id -> state. Everything here is rewound.
var entities: Dictionary = {}
## The ghost's state. Never rewound; restored only by reset_room().
var ghost: Dictionary = {}
## Number of completed world turns in this room (part of the world state).
var turn := 0
## Entity ids in the fixed order they act each turn.
var order: Array[StringName] = []
## One world snapshot per completed turn; [0] is the room start.
var world_stack: Array[Dictionary] = []
## What a reset goes back to: the room's start, or the last checkpoint.
var room_start: Dictionary = {}
var started := false
## Waypoint name -> cell. Static for the room (not rewound).
var waypoints: Dictionary = {}
## What caused the last batch of state_changed signals: &"start", &"turn", &"rewind" or &"reset".
## Views use it to play an animation only when time moves forward (a thrown bag, wrapping).
var last_change: StringName = &""
## &"" while playing, &"won" or &"lost". Lost clears again if a rewind undoes it.
var result: StringName = &""

var _first_start: Dictionary = {}   # the real start, for Play again after a win
var _checkpoint_due := false
var _pending_waypoints: Array[Node] = []
var _pending: Array[Node] = []   # SimObjects (untyped here so this script compiles on its own)
var _layer: TileMapLayer
var _default_rules := EntityRules.new()
var _npc_rules := NpcRules.new()
var _rules: Dictionary = {
	&"npc": _npc_rules,
	&"guard": _npc_rules,
	&"prop": PropRules.new(),
	&"item": ItemRules.new(),
	&"music": MusicRules.new(),
	&"switch": SwitchRules.new(),
	&"gate": GateRules.new(),
	&"ability": AbilityRules.new(),
}


func _init() -> void:
	balance = load(BALANCE_PATH) if ResourceLoader.exists(BALANCE_PATH) else Balance.new()


# ---------------------------------------------------------------- room setup

## Called by each SimObject in its _ready(). Only queues it: nothing is read until start_room().
func register(obj: Node) -> void:
	if started:
		push_error("Sim: '%s' registered after the room started; objects can't be added mid-room" % obj.sim_id)
		return
	for p in _pending:
		if p.sim_id == obj.sim_id:
			push_error("Sim: duplicate id '%s' (%s and %s)" % [obj.sim_id, p.get_path(), obj.get_path()])
			return
	_pending.append(obj)


## Called by a SimObject leaving the tree. Drops it from the queue if the room hasn't started,
## so a SimObject outside a room (the ghost on the main menu) doesn't linger once it's freed.
func unregister(obj: Node) -> void:
	if not started:
		_pending.erase(obj)


## Called by each Waypoint in its _ready(). Read in start_room().
func register_waypoint(wp: Node) -> void:
	for p in _pending_waypoints:
		if p.name == wp.name:
			push_error("Sim: duplicate waypoint '%s'" % wp.name)
			return
	_pending_waypoints.append(wp)


## Called by the room root once all its objects have registered.
func start_room(layers: Array[TileMapLayer]) -> void:
	grid.build(layers)
	_layer = layers[0] if not layers.is_empty() else null
	waypoints.clear()
	for wp in _pending_waypoints:
		waypoints[StringName(wp.name)] = pos_to_cell(wp.global_position)
	_pending_waypoints.clear()
	var data := {}
	for obj in _pending:
		var d: Dictionary = obj.to_sim()
		d.kind = obj.kind
		data[obj.sim_id] = d
	_pending.clear()
	_begin(data)


## For tests: build a room from text (see SimGrid.build_from_strings) and plain data:
## {"ghost": {"kind": &"ghost", "cell": Vector2i(1, 1)}, "npc_a": {"kind": &"npc", "cell": ...}}
func start_from_data(lines: PackedStringArray, data: Dictionary, waypoint_cells := {}) -> void:
	grid.build_from_strings(lines)
	_layer = null
	_pending.clear()
	waypoints.clear()
	for k in waypoint_cells:
		waypoints[StringName(k)] = waypoint_cells[k]
	_begin(data)


## Called when leaving a room (room.gd does it in _exit_tree).
func clear() -> void:
	_pending.clear()
	_pending_waypoints.clear()
	waypoints.clear()
	entities.clear()
	ghost.clear()
	order.clear()
	world_stack.clear()
	room_start = {}
	_first_start = {}
	_checkpoint_due = false
	turn = 0
	started = false
	result = &""
	_layer = null


func _begin(data: Dictionary) -> void:
	entities.clear()
	ghost.clear()
	for raw_id in data:
		var id := StringName(raw_id)
		var e: Dictionary = data[raw_id].duplicate(true)
		e.kind = StringName(e.get("kind", &"prop"))
		if e.kind == &"ghost":
			ghost = e
			continue
		e.merge({"turn_order": 0}, false)
		rules_for(e).setup(self, e)
		entities[id] = e
	if not ghost.is_empty():
		ghost.merge({"facing": Vector2i.DOWN, "abilities": []}, false)
		ghost.abilities = ghost.abilities.map(func(a: Variant) -> StringName: return StringName(a))
		ghost.charges = balance.max_charges
		ghost.recharge = 0
	# TODO: apply GameState flags here (e.g. band_awake) so they're part of the room start.
	order.assign(entities.keys())
	order.sort_custom(func(a: StringName, b: StringName) -> bool:
		var ta: int = entities[a].turn_order
		var tb: int = entities[b].turn_order
		return ta < tb if ta != tb else String(a) < String(b))
	for id in order:
		if entities[id].has("steps"):
			for problem in NpcScript.validate(self, entities[id]):
				push_error("Sim: %s's script: %s" % [id, problem])
		for key in ["wakes", "needs_awake", "appears_when_awake", "post_when_awake", "needs_on"]:
			for other in entities[id].get(key, []):
				if not entities.has(StringName(other)):
					push_error("Sim: %s's %s lists '%s', which isn't in the room" % [id, key, other])
	_sync_held()
	turn = 0
	world_stack = [_snapshot_world()]
	room_start = {"ghost": ghost.duplicate(true), "world": _snapshot_world()}
	_first_start = room_start
	_checkpoint_due = false
	started = true
	result = &""
	last_change = &"start"
	_emit_all(0.0)
	room_started.emit()


# ---------------------------------------------------------------- player actions

## One player action that costs a turn: &"move_up/down/left/right", &"wait", &"interact".
## Returns false if no turn passed (bumped a wall, nothing to interact with...).
func do_turn(action: StringName) -> bool:
	if not started or result != &"":
		return false
	var before := _snapshot_world()
	var ghost_before := ghost.duplicate(true)
	match action:
		&"wait":
			pass
		&"move_up", &"move_down", &"move_left", &"move_right":
			if not _ghost_move(_action_dir(action)):
				last_change = &"turn"
				_emit_changes(before, ghost_before, STEP_TIME)
				return false
		&"interact":
			if not _ghost_interact():
				return false
		_:
			return false
	for id in order:
		var e: Dictionary = entities[id]
		rules_for(e).take_turn(self, id, e)
		_sync_held()   # anything carried moves with its holder before the next one acts
	_npc_rules.spread_panic(self)
	turn += 1
	if not ghost.is_empty():
		if ghost.charges < balance.max_charges:
			ghost.recharge += 1
			if ghost.recharge >= balance.recharge_turns:
				ghost.recharge = 0
				ghost.charges += 1
		else:
			ghost.recharge = 0
	_sync_held()
	world_stack.append(_snapshot_world())
	last_change = &"turn"
	if _checkpoint_due:
		_checkpoint_due = false
		room_start = {"ghost": ghost.duplicate(true), "world": _snapshot_world()}
		room_start.ghost.charges = balance.max_charges   # never stuck there without rewinds
		room_start.ghost.recharge = 0
	_emit_changes(before, ghost_before, STEP_TIME)
	turn_finished.emit(turn)
	_check_result()
	return true


## Called by rules during a turn: once it's over, a reset comes back to here.
func request_checkpoint() -> void:
	_checkpoint_due = true
	checkpoint_reached.emit()


## Put back how the world was when the ghost last left this room (the street remembers where
## everyone was). Entities the room no longer has are skipped. Becomes the new room start.
func restore_world(saved_entities: Dictionary) -> void:
	if not started:
		return
	for raw_id in saved_entities:
		var id := StringName(raw_id)
		if entities.has(id) and entities[id].kind == &"exit":
			continue   # a door may have unlocked since: keep what the scene says now
		if entities.has(id) and entities[id].kind == saved_entities[raw_id].get("kind"):
			entities[id] = saved_entities[raw_id].duplicate(true)
	_sync_held()
	_rebase()


## Let the world run by itself for `turns` turns while the ghost does nothing (time passing while
## he was inside a building). Then that becomes the room start: rewind and reset stop there.
func pass_time(turns: int) -> void:
	if not started or turns <= 0:
		return
	for i in turns:
		for id in order:
			rules_for(entities[id]).take_turn(self, id, entities[id])
			_sync_held()
		_npc_rules.spread_panic(self)
	_rebase()


## Make the current state the room start (turn 0, nothing to rewind) and redraw everything.
func _rebase() -> void:
	turn = 0
	result = &""
	world_stack = [_snapshot_world()]
	room_start = {"ghost": ghost.duplicate(true), "world": _snapshot_world()}
	_first_start = room_start
	last_change = &"start"
	_emit_all(0.0)
	room_started.emit()   # the footsteps redraw from where everyone is now


## Where each NPC will be after the next turn if the ghost just waits: id -> cell. Runs the real
## rules on the current state, then puts everything back, without emitting signals.
## NPCs that have left the room are left out. For the footsteps preview.
func preview_next() -> Dictionary:
	var out := {}
	if not started or result != &"":
		return out
	var saved := _snapshot_world()
	var ghost_saved := ghost.duplicate(true)
	for id in order:
		rules_for(entities[id]).take_turn(self, id, entities[id])
		_sync_held()
	_npc_rules.spread_panic(self)
	for id in order:
		var e: Dictionary = entities[id]
		if e.has("mood") and not e.get("exited", false):
			out[id] = e.cell
	_apply_world(saved)
	ghost = ghost_saved
	_sync_held()
	return out


## Where each NPC was one turn ago (id -> cell), or {} at the start of the room.
func previous_cells() -> Dictionary:
	var out := {}
	if world_stack.size() < 2:
		return out
	var prev: Dictionary = world_stack[-2].entities
	for id in prev:
		if prev[id].has("mood") and not prev[id].get("exited", false):
			out[id] = prev[id].cell
	return out


## After a turn: did the ghost leave by a door, or is something lost for good?
func _check_result() -> void:
	if ghost.is_empty():
		return
	var door := _door_at(ghost.cell)
	if door != &"":
		if door_open(door):
			result = &"won"
			room_won.emit(door)
			return
		door_locked.emit(door, StringName(entities[door].get("needs_item", &"")))
	var lost := lost_item()
	if lost != &"":
		result = &"lost"
		room_lost.emit(lost)


## Called after a sleeping NPC woke up. Things waiting on a group of sleepers happen once the
## whole group is awake: a hidden item (`appears_when_awake`) drops on the tile of whoever woke
## last, and a guard with `post_when_awake` moves his post to the `new_post` waypoint.
func npc_woke(npc_id: StringName) -> void:
	for id in order:
		var e: Dictionary = entities[id]
		if e.kind == &"item" and e.get("hidden", false) and all_awake(e.appears_when_awake):
			e.hidden = false
			e.cell = entities[npc_id].cell
		var group: Array = e.get("post_when_awake", [])
		if not group.is_empty() and all_awake(group):
			e.post_when_awake = []
			var cell: Variant = waypoints.get(StringName(e.get("new_post", &"")))
			if cell != null:
				e.post = cell
				if e.get("mood") == &"investigate":
					e.mood = &"calm"


## True when none of these NPCs is still asleep.
func all_awake(npc_ids: Array) -> bool:
	for npc_id in npc_ids:
		if entities.get(StringName(npc_id), {}).get("asleep", false):
			return false
	return true


## Will this exit let the ghost out right now? It mustn't be `locked`, he must carry its
## `needs_item` (if any), and nobody listed in its `needs_awake` may still be asleep.
func door_open(id: StringName) -> bool:
	var d: Dictionary = entities.get(id, {})
	if d.get("locked", false):
		return false
	var needs := StringName(d.get("needs_item", &""))
	if needs != &"" and ghost.get("carrying", &"") != needs:
		return false
	return all_awake(d.get("needs_awake", []))


func _door_at(cell: Vector2i) -> StringName:
	for id in order:
		if entities[id].kind == &"exit" and entities[id].cell == cell:
			return id
	return &""


## Step the world back one turn; the ghost stays where he is. With no charges left it backfires
## and resets the room instead.
func rewind() -> void:
	if not started or ghost.is_empty() or result == &"won":
		return
	if ghost.charges <= 0:
		reset_room()
		return
	if world_stack.size() < 2:
		return   # nothing to rewind; no charge used
	var before := _snapshot_world()
	var ghost_before := ghost.duplicate(true)
	ghost.charges -= 1
	world_stack.pop_back()
	_apply_world(world_stack.back())
	# Nobody gets rewound onto the ghost's tile: they keep their current cell instead.
	for id in order:
		if entities[id].cell == ghost.cell and blocks(id) and before.entities.has(id):
			entities[id].cell = before.entities[id].cell
	_sync_held()
	last_change = &"rewind"
	result = &"lost" if lost_item() != &"" else &""
	_emit_changes(before, ghost_before, REWIND_TIME)
	rewound.emit(ghost.charges)


## Step the world back one turn without using a charge (a cutscene showing time running backwards).
## The ghost stays put. Returns false at the room start.
func rewind_free() -> bool:
	if not started or world_stack.size() < 2:
		return false
	var before := _snapshot_world()
	var ghost_before := ghost.duplicate(true)
	world_stack.pop_back()
	_apply_world(world_stack.back())
	_sync_held()
	last_change = &"rewind"
	result = &"lost" if lost_item() != &"" else &""
	_emit_changes(before, ghost_before, REWIND_TIME)
	return true


## Is there a checkpoint to go back to (instead of the room's start)?
func has_checkpoint() -> bool:
	return started and not is_same(room_start, _first_start)


## Forget the checkpoint and go back to the very start of the room.
func restart_room() -> void:
	room_start = _first_start
	reset_room()


## Back to how the room was when the ghost entered it (or at the last checkpoint), ghost included.
## A second reset without a turn in between drops the checkpoint and goes to the room's start, and
## so does one after a win: that's Play again.
func reset_room() -> void:
	if not started:
		return
	if result == &"won" or (last_change == &"reset" and world_stack.size() == 1):
		room_start = _first_start
	var before := _snapshot_world()
	var ghost_before := ghost.duplicate(true)
	ghost = room_start.ghost.duplicate(true)
	_apply_world(room_start.world)
	_sync_held()
	world_stack = [_snapshot_world()]
	last_change = &"reset"
	result = &""
	_emit_changes(before, ghost_before, REWIND_TIME)
	room_reset.emit()


func _ghost_move(dir: Vector2i) -> bool:
	if ghost.is_empty():
		return false
	ghost.facing = dir
	var target: Vector2i = ghost.cell + dir
	var id := entity_at(target)
	if id != &"" and rules_for(entities[id]).can_be_scared(entities[id]):
		rules_for(entities[id]).on_scared(self, id, entities[id], ghost.cell)
		person_bumped.emit(id)
		return true   # scaring is the ghost's action; he stays put
	if id != &"" and _is_pushable(id):
		if _push(id, dir):
			if balance.ghost_follows_push:
				_ghost_enter(target)
			return true
		bumped.emit(GHOST_ID, dir)
		return false
	if is_blocked(target) and not _can_phase(target):
		# A door that takes what he's carrying (the ticket): walking into it is enough.
		var door := _shut_gate_at(target)
		if door != &"" and entities[door].needs_item != &"" \
				and entities[door].needs_item == carried_by(GHOST_ID):
			return rules_for(entities[door]).on_interact(self, door, entities[door])
		if door != &"" and entities[door].get("blocked_note", "") != "":
			switch_blocked.emit(door, entities[door].needs_item)
		bumped.emit(GHOST_ID, dir)
		return false
	_ghost_enter(target)
	return true


func _shut_gate_at(cell: Vector2i) -> StringName:
	for id in order:
		if entities[id].cell == cell and entities[id].kind == &"gate" and not entities[id].open:
			return id
	return &""


func _ghost_enter(cell: Vector2i) -> void:
	ghost.cell = cell
	# Walking onto a loose item picks it up (one at a time).
	var item := item_at(cell)
	if item != &"" and carried_by(GHOST_ID) == &"":
		give_item(item, GHOST_ID)
	# Walking onto a power pickup learns it.
	for id in order:
		var e: Dictionary = entities[id]
		if e.kind == &"ability" and not e.taken and e.cell == cell:
			e.taken = true
			if not has_ability(e.ability):
				ghost.abilities.append(e.ability)
				ability_gained.emit(e.ability)


## Phase: a thin wall with nothing solid standing in it.
func _can_phase(cell: Vector2i) -> bool:
	if not has_ability(&"phase") or not grid.is_thin(cell):
		return false
	for id in order:
		if entities[id].cell == cell and blocks(id):
			return false
	return true


## Poltergeist: a light prop that isn't knocked over.
func _is_pushable(id: StringName) -> bool:
	var e: Dictionary = entities[id]
	return has_ability(&"poltergeist") and e.get("light", false) and not e.get("knocked", false)


## Slide a light prop one tile. Into a fragile prop: that one gets knocked over and the pushed
## prop stays. Into a wall, a person or the ghost: nothing happens.
func _push(id: StringName, dir: Vector2i) -> bool:
	var e: Dictionary = entities[id]
	var dest: Vector2i = e.cell + dir
	var hit := entity_at(dest)
	if hit != &"" and is_fragile(hit):
		entities[hit].knocked = true
		return true
	if is_blocked(dest) or dest == ghost.cell:
		return false
	e.cell = dest
	return true


## Interact (E) with the tile the ghost faces: take a free item off a counter or display, or use
## an object (a gramophone, a switch). Costs a turn only if something happened.
func _ghost_interact() -> bool:
	if ghost.is_empty():
		return false
	var cell: Vector2i = ghost.cell + ghost.facing
	var item := item_at(cell)
	if item != &"" and carried_by(GHOST_ID) == &"":
		give_item(item, GHOST_ID)
		return true
	var id := entity_at(cell)
	if id == &"":
		return false
	var e: Dictionary = entities[id]
	var r := rules_for(e)
	if not r.can_interact(e):
		return false
	var needs: StringName = StringName(e.get("needs_ability", &""))
	if needs != &"" and not has_ability(needs):
		needs_ability.emit(id, needs)
		return false
	return r.on_interact(self, id, e)


## Would Interact do something on this cell right now? (Take a free item, or use a gramophone,
## instrument, switch... that the ghost has the power for.) For the "press E" prompt.
func can_interact_at(cell: Vector2i) -> bool:
	if ghost.is_empty():
		return false
	if item_at(cell) != &"" and carried_by(GHOST_ID) == &"":
		return true
	var id := entity_at(cell)
	if id == &"" or not rules_for(entities[id]).can_interact(entities[id]):
		return false
	var needs: StringName = StringName(entities[id].get("needs_ability", &""))
	return needs == &"" or has_ability(needs)


func has_ability(ability: StringName) -> bool:
	return not ghost.is_empty() and ghost.abilities.has(ability)


static func _action_dir(action: StringName) -> Vector2i:
	match action:
		&"move_up": return Vector2i.UP
		&"move_down": return Vector2i.DOWN
		&"move_left": return Vector2i.LEFT
		_: return Vector2i.RIGHT


# ---------------------------------------------------------------- queries (used by rules)

func rules_for(e: Dictionary) -> EntityRules:
	return _rules.get(e.kind, _default_rules)


## First entity on that cell, in turn order, or &"". Items are left out: see item_at().
func entity_at(cell: Vector2i) -> StringName:
	for id in order:
		if entities[id].cell == cell and entities[id].kind != &"item":
			return id
	return &""


# ---------------------------------------------------------------- items

## A free item on that cell (nobody holds it, not broken, not sealed away), or &"".
func item_at(cell: Vector2i) -> StringName:
	for id in order:
		if item_free(id) and entities[id].cell == cell:
			return id
	return &""


func item_free(id: StringName) -> bool:
	var e: Dictionary = entities.get(id, {})
	return e.get("kind") == &"item" and e.holder == &"" and not e.broken and not e.sealed \
		and not e.get("hidden", false)


## The item `holder_id` (an NPC id or GHOST_ID) is carrying, or &"".
func carried_by(holder_id: StringName) -> StringName:
	for id in order:
		if entities[id].kind == &"item" and entities[id].holder == holder_id:
			return id
	return &""


func give_item(item: StringName, holder_id: StringName) -> void:
	entities[item].holder = holder_id
	_sync_held()


## Put an item down on a cell (a floor tile, or a counter: items may sit on solid tiles).
func release_item(item: StringName, cell: Vector2i) -> void:
	entities[item].holder = &""
	entities[item].cell = cell
	_sync_held()


## What to call an item in a message: its label ("the ticket"), else its id.
func item_name(item: StringName) -> String:
	var text: String = entities.get(item, {}).get("label", "")
	return text if text != "" else String(item)


## Take an item out of play (a ticket handed in, a cog fitted). A rewind gives it back.
func use_up(item: StringName) -> void:
	entities[item].holder = USED_UP
	_sync_held()


## The item that has been lost for good, or &"": an NPC walked out holding it, or broke it and
## then walked out. This is the room's fail state (the game-over screen reads it).
func lost_item() -> StringName:
	for id in order:
		var e: Dictionary = entities[id]
		if e.kind != &"item":
			continue
		if e.holder != &"" and e.holder != GHOST_ID and _has_left(e.holder):
			return id
		if e.broken and _has_left(e.broken_by):
			return id
	return &""


func _has_left(npc_id: StringName) -> bool:
	return entities.has(npc_id) and entities[npc_id].get("exited", false)


## Carried items follow their holder; `carrying` on the ghost and NPCs mirrors the items.
func _sync_held() -> void:
	if not ghost.is_empty():
		ghost.carrying = &""
	for id in order:
		if entities[id].has("mood"):
			entities[id].carrying = &""
			entities[id].carrying_bagged = false
	for id in order:
		var it: Dictionary = entities[id]
		if it.kind != &"item" or it.holder == &"":
			continue
		if it.holder == GHOST_ID and not ghost.is_empty():
			it.cell = ghost.cell
			ghost.carrying = id
		elif entities.has(it.holder):
			var h: Dictionary = entities[it.holder]
			it.cell = h.cell
			h.carrying = id
			h.carrying_bagged = it.bagged


func blocks(id: StringName) -> bool:
	return rules_for(entities[id]).blocks(entities[id])


func is_fragile(id: StringName) -> bool:
	var e: Dictionary = entities[id]
	return e.get("fragile", false) and not e.get("knocked", false)


func ghost_cell() -> Vector2i:
	return ghost.cell if not ghost.is_empty() else OFF_MAP


## Wall, outside the room, or a blocking entity. The ghost's cell is NOT counted here:
## rules decide what walking into the ghost means.
func is_blocked(cell: Vector2i) -> bool:
	if grid.is_solid(cell):
		return true
	for id in order:
		if entities[id].cell == cell and blocks(id):
			return true
	return false


## Straight lines only (same row or column), within `reach` tiles, nothing solid in between.
func can_see(from: Vector2i, to: Vector2i, reach: int) -> bool:
	if from == to:
		return true
	if from.x != to.x and from.y != to.y:
		return false
	var d := to - from
	if absi(d.x) + absi(d.y) > reach:
		return false
	var step := Vector2i(signi(d.x), signi(d.y))
	var c := from + step
	while c != to:
		if grid.is_solid(c):
			return false
		var id := entity_at(c)
		if id != &"" and entities[id].get("blocks_sight", false):
			return false
		c += step
	return true


## First step of a shortest path (breadth-first, 4 directions) around walls and blocking
## entities; the target itself may be occupied. NPCs can't see the ghost, so paths go straight
## through his cell (walking into him is handled by the rules). Vector2i.ZERO if there's no way.
func step_toward(from: Vector2i, to: Vector2i) -> Vector2i:
	if from == to:
		return Vector2i.ZERO
	var came_from := {from: from}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for dir in NpcRules.DIRS:
			var n := c + dir
			if came_from.has(n):
				continue
			if n != to and is_blocked(n):
				continue
			if n == to and grid.is_solid(n):
				continue
			came_from[n] = c
			if n == to:
				while came_from[n] != from:
					n = came_from[n]
				return n - from
			queue.append(n)
	return Vector2i.ZERO


# ---------------------------------------------------------------- cell <-> position (for views)

func pos_to_cell(global_pos: Vector2) -> Vector2i:
	if _layer:
		return _layer.local_to_map(_layer.to_local(global_pos))
	return Vector2i((global_pos / Vector2(DEFAULT_TILE)).floor())


func cell_to_pos(cell: Vector2i) -> Vector2:
	if _layer:
		return _layer.to_global(_layer.map_to_local(cell))
	return (Vector2(cell) + Vector2(0.5, 0.5)) * Vector2(DEFAULT_TILE)


func state_of(id: StringName) -> Dictionary:
	if id == GHOST_ID:
		return ghost
	return entities.get(id, {})


# ---------------------------------------------------------------- snapshots

func _snapshot_world() -> Dictionary:
	return {"turn": turn, "entities": entities.duplicate(true)}


func _apply_world(w: Dictionary) -> void:
	turn = w.turn
	entities = w.entities.duplicate(true)


func _emit_changes(before: Dictionary, ghost_before: Dictionary, duration: float) -> void:
	for id in order:
		if before.entities.get(id) != entities[id]:
			state_changed.emit(id, entities[id], duration)
	if ghost != ghost_before:
		state_changed.emit(GHOST_ID, ghost, duration)


func _emit_all(duration: float) -> void:
	for id in order:
		state_changed.emit(id, entities[id], duration)
	if not ghost.is_empty():
		state_changed.emit(GHOST_ID, ghost, duration)
