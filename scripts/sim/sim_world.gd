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

signal state_changed(id: StringName, state: Dictionary, duration: float)
## The ghost tried to move into a wall (no turn passed). Good for a bump animation.
signal bumped(id: StringName, dir: Vector2i)
signal turn_finished(turn: int)
signal rewound(charges_left: int)
signal room_reset
signal room_started

const GHOST_ID := &"ghost"
const STEP_TIME := 0.12
const REWIND_TIME := 0.08
const BALANCE_PATH := "res://data/balance.tres"
## Fallback cell size when no TileMapLayer is given (tests).
const DEFAULT_TILE := Vector2i(24, 24)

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
var room_start: Dictionary = {}
var started := false

var _pending: Array[Node] = []   # SimObjects (untyped here so this script compiles on its own)
var _layer: TileMapLayer
var _default_rules := EntityRules.new()
var _npc_rules := NpcRules.new()
var _rules: Dictionary = {
	&"npc": _npc_rules,
	&"guard": _npc_rules,
	&"prop": PropRules.new(),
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


## Called by the room root once all its objects have registered.
func start_room(layers: Array[TileMapLayer]) -> void:
	grid.build(layers)
	_layer = layers[0] if not layers.is_empty() else null
	var data := {}
	for obj in _pending:
		var d: Dictionary = obj.to_sim()
		d.kind = obj.kind
		data[obj.sim_id] = d
	_pending.clear()
	_begin(data)


## For tests: build a room from text (see SimGrid.build_from_strings) and plain data:
## {"ghost": {"kind": &"ghost", "cell": Vector2i(1, 1)}, "npc_a": {"kind": &"npc", "cell": ...}}
func start_from_data(lines: PackedStringArray, data: Dictionary) -> void:
	grid.build_from_strings(lines)
	_layer = null
	_pending.clear()
	_begin(data)


## Called when leaving a room (room.gd does it in _exit_tree).
func clear() -> void:
	_pending.clear()
	entities.clear()
	ghost.clear()
	order.clear()
	world_stack.clear()
	room_start.clear()
	turn = 0
	started = false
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
		ghost.charges = balance.max_charges
		ghost.recharge = 0
	# TODO: apply GameState flags here (e.g. band_awake) so they're part of the room start.
	order.assign(entities.keys())
	order.sort_custom(func(a: StringName, b: StringName) -> bool:
		var ta: int = entities[a].turn_order
		var tb: int = entities[b].turn_order
		return ta < tb if ta != tb else String(a) < String(b))
	turn = 0
	world_stack = [_snapshot_world()]
	room_start = {"ghost": ghost.duplicate(true), "world": _snapshot_world()}
	started = true
	_emit_all(0.0)
	room_started.emit()


# ---------------------------------------------------------------- player actions

## One player action that costs a turn: &"move_up/down/left/right", &"wait", &"interact".
## Returns false if no turn passed (bumped a wall, nothing to interact with...).
func do_turn(action: StringName) -> bool:
	if not started:
		return false
	var before := _snapshot_world()
	var ghost_before := ghost.duplicate(true)
	match action:
		&"wait":
			pass
		&"move_up", &"move_down", &"move_left", &"move_right":
			if not _ghost_move(_action_dir(action)):
				_emit_changes(before, ghost_before, STEP_TIME)
				return false
		_:
			return false   # interact: not built yet
	for id in order:
		var e: Dictionary = entities[id]
		rules_for(e).take_turn(self, id, e)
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
	world_stack.append(_snapshot_world())
	_emit_changes(before, ghost_before, STEP_TIME)
	turn_finished.emit(turn)
	return true


## Step the world back one turn; the ghost stays where he is. With no charges left it backfires
## and resets the room instead.
func rewind() -> void:
	if not started or ghost.is_empty():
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
		if entities[id].cell == ghost.cell and before.entities.has(id):
			entities[id].cell = before.entities[id].cell
	_emit_changes(before, ghost_before, REWIND_TIME)
	rewound.emit(ghost.charges)


## Back to how the room was when the ghost entered it, ghost included.
func reset_room() -> void:
	if not started:
		return
	var before := _snapshot_world()
	var ghost_before := ghost.duplicate(true)
	ghost = room_start.ghost.duplicate(true)
	_apply_world(room_start.world)
	world_stack = [_snapshot_world()]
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
		return true   # scaring is the ghost's action; he stays put
	if is_blocked(target):
		bumped.emit(GHOST_ID, dir)
		return false
	ghost.cell = target
	return true


static func _action_dir(action: StringName) -> Vector2i:
	match action:
		&"move_up": return Vector2i.UP
		&"move_down": return Vector2i.DOWN
		&"move_left": return Vector2i.LEFT
		_: return Vector2i.RIGHT


# ---------------------------------------------------------------- queries (used by rules)

func rules_for(e: Dictionary) -> EntityRules:
	return _rules.get(e.kind, _default_rules)


## First entity on that cell, in turn order, or &"".
func entity_at(cell: Vector2i) -> StringName:
	for id in order:
		if entities[id].cell == cell:
			return id
	return &""


func blocks(id: StringName) -> bool:
	return rules_for(entities[id]).blocks(entities[id])


func is_fragile(id: StringName) -> bool:
	var e: Dictionary = entities[id]
	return e.get("fragile", false) and not e.get("knocked", false)


func ghost_cell() -> Vector2i:
	return ghost.cell if not ghost.is_empty() else Vector2i(-99999, -99999)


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
