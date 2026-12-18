@tool
class_name GhostView
extends SimObject
## The player. Always has sim_id "ghost". Place one per room where he enters. Coming in by a
## door that names an entry waypoint, he's moved onto it (Room._place_ghost_at_entry).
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
## For testing a room without its pickup. Powers from cleared rooms (LevelManager) are added.
@export var start_abilities: Array[StringName] = []
## The "press E" bubble over his head: bright when he faces something he can use, faded when
## something usable is next to him but he isn't facing it.
@export var show_interact_hint := true
## How big the "E" bubble is drawn (whole numbers).
@export_range(1, 3) var hint_scale := 2

var _facing := Vector2i.DOWN
var _carrying := false
var _bob_time := 0.0
var _hint := 0   # 0 = none, 1 = something usable next to him, 2 = facing it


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
		Sim.bumped.connect(init_error_sfx)
		Sim.state_changed.connect(func(_id: StringName, _s: Dictionary, _d: float) -> void: _update_hint())

func init_error_sfx(_id, _dir) -> void:
	AudioManager.play_sfx.emit(preload("res://assets/art/SFX/error.wav"),1,false)

func to_sim() -> Dictionary:
	var d := super()
	var powers: Array[StringName] = start_abilities.duplicate()
	for a in LevelManager.abilities:
		if not powers.has(a):
			powers.append(a)
	d.abilities = powers
	return d


func show_state(state: Dictionary, duration: float) -> void:
	super(state, duration)
	_facing = state.get("facing", _facing)
	var held: StringName = state.get("carrying", &"")
	# The Carry sprite is a record; anything else shows in the top bar.
	_carrying = held != &"" and Sim.entities.get(held, {}).get("is_record", true)
	_update_frame()
	_update_hint()


func _update_hint() -> void:
	var hint := 0
	if show_interact_hint and Sim.started and Sim.result == &"" and not Sim.ghost.is_empty():
		var cell: Vector2i = Sim.ghost.cell
		if Sim.can_interact_at(cell + Sim.ghost.facing):
			hint = 2
		else:
			for dir in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				if Sim.can_interact_at(cell + dir):
					hint = 1
					break
	if hint != _hint:
		_hint = hint
		queue_redraw()


func _draw() -> void:
	super()
	if _hint == 0 or Engine.is_editor_hint():
		return
	# The bubble with "E" in it above his head; it bobs gently while he faces the thing.
	var s := tile_size()
	var top := -s.y * 0.5
	var sprite := _sheet()
	if sprite and sprite.texture:
		top = sprite.position.y - sprite.texture.get_height() / float(sprite.vframes) / 2.0
	var bob := roundf(sin(_bob_time * 4.0)) if _hint == 2 else 0.0
	draw_bubble(Vector2(0, top - 1 + bob), "E", BUBBLE_INK, 1.0 if _hint == 2 else 0.5, hint_scale)


func _process(delta: float) -> void:
	if bob_fps > 0.0:
		_bob_time += delta
		_update_frame()
	if _hint == 2:
		queue_redraw()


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
