@tool
class_name GhostView
extends SimObject
## The player. Always has sim_id "ghost". Place one per room where he enters
## (RoomLoader will move him to the right entry waypoint later).
##
## Art: a Sprite2D child with a sheet of rows = facing, columns = float-bob frames
## (assets/art/ghost-Sheet.png: 4x4 of 16 px; rows up, left, down, right).
## Carrying: a Sprite2D child named "Carry" with one frame per ghost frame in a single row, in
## the same order (assets/art/record_for_ghost_animated_tile_16x.png: 16 frames). It shows while
## he holds anything (the record or the bag) and stays in step with the bob.

## Sheet row for each facing.
@export var row_up := 0
@export var row_left := 1
@export var row_down := 2
@export var row_right := 3
## Float-bob animation speed (frames per second). 0 = no bob.
@export var bob_fps := 6.0
## Powers the ghost already has in this room: "possess", "poltergeist", "phase".
## For testing a room without its pickup (later: filled from what earlier rooms gave him).
@export var start_abilities: Array[StringName] = []

var _facing := Vector2i.DOWN
var _carrying := false
var _bob_time := 0.0


func _init() -> void:
	kind = &"ghost"
	placeholder_color = Color(0.37, 0.89, 0.85, 0.7)
	placeholder_letter = "G"


func _ready() -> void:
	sim_id = SimWorld.GHOST_ID
	super()
	_update_frame()
	if not Engine.is_editor_hint():
		Sim.bumped.connect(_on_bumped)


func to_sim() -> Dictionary:
	var d := super()
	d.abilities = start_abilities.duplicate()
	return d


func show_state(state: Dictionary, duration: float) -> void:
	super(state, duration)
	_facing = state.get("facing", _facing)
	_carrying = state.get("carrying", &"") != &""
	_update_frame()


func _process(delta: float) -> void:
	if bob_fps > 0.0:
		_bob_time += delta
		_update_frame()


func _sheet() -> Sprite2D:
	return get_node_or_null("Sprite") as Sprite2D


func _update_frame() -> void:
	var sprite := _sheet()
	if sprite == null:
		return
	var row := row_down
	match _facing:
		Vector2i.UP: row = row_up
		Vector2i.LEFT: row = row_left
		Vector2i.RIGHT: row = row_right
	var col := int(_bob_time * bob_fps) % sprite.hframes if bob_fps > 0.0 else 0
	row = mini(row, sprite.vframes - 1)
	sprite.frame_coords = Vector2i(col, row)
	var carry := get_node_or_null("Carry") as Sprite2D
	if carry:
		carry.visible = _carrying
		carry.frame = mini(row * sprite.hframes + col, carry.hframes * carry.vframes - 1)


func _on_bumped(id: StringName, dir: Vector2i) -> void:
	if id != sim_id:
		return
	if _tween:
		_tween.kill()
	var home := Sim.cell_to_pos(Sim.ghost.cell)
	_tween = create_tween()
	_tween.tween_property(self, "global_position", home + Vector2(dir) * 3.0, 0.05)
	_tween.tween_property(self, "global_position", home, 0.07)
