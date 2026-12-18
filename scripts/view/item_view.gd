@tool
class_name ItemView
extends SimObject
## Something that can be carried: the record. Walk onto it to pick it up, or face it and Interact
## when it sits on a counter or display. NPC scripts refer to it by its sim_id (the node name).
##
## Art: a Sprite2D child named "Sprite" with the record sheet
## (assets/art/record_16x_tile_display_broken_wrapped.png, 4x4 of 16 px):
##   row 0 = on display (shimmer loop), row 1 col 0 = broken, row 2 = wrapping, last frame = bag.
## While someone carries it, it hides: the carrier's own sprite shows it.

## Starts the room already wrapped.
@export var start_bagged := false
## Locked away (in a display case): visible, but it can't be taken. Something has to free it.
@export var sealed := false
## Hidden until all of these NPCs are awake; then it drops on the tile of whoever woke last
## (the band member who had the record).
@export var appears_when_awake: Array[StringName] = []
## For anything that isn't a record (a ticket, a cog): the picture the top bar shows while the ghost
## carries it. Empty = a record, which he visibly holds.
@export var icon: Texture2D
## What the game calls it ("the ticket"). Empty = the node name.
@export var label := ""
## A pulsing glow behind it (supernatural things only: the B-side).
@export var glow := false:
	set(v):
		glow = v
		queue_redraw()
@export var glow_color := Color(0.62, 0.35, 0.95, 0.55)
@export_group("Sheet")
@export var display_row := 0
@export var display_fps := 4.0
@export var broken_frame := Vector2i(0, 1)
@export var wrap_row := 2
@export var bag_frame := Vector2i(3, 2)
## How long the wrapping animation plays when it gets bagged (cosmetic, doesn't block input).
@export var wrap_time := 0.4
## Height of the arc when it's thrown (px).
@export var throw_arc := 10.0

var _state := {}
var _time := 0.0
var _wrap_left := 0.0


func _init() -> void:
	kind = &"item"
	placeholder_color = Color(0.1, 0.12, 0.2)
	placeholder_letter = "R"
	placeholder_round = true


func _ready() -> void:
	super()
	if not Engine.is_editor_hint():
		add_to_group(&"item_views")   # the top bar looks up the icon here


func to_sim() -> Dictionary:
	var d := super()
	d.bagged = start_bagged
	d.sealed = sealed
	d.label = label
	d.is_record = icon == null
	d.appears_when_awake = appears_when_awake.duplicate()
	return d


func show_state(state: Dictionary, duration: float) -> void:
	var was_bagged: bool = _state.get("bagged", start_bagged)
	_state = state.duplicate()
	visible = state.holder == &"" and not state.get("hidden", false)
	var thrown: bool = state.thrown_turn == Sim.turn and Sim.last_change == &"turn" and duration > 0.0
	if thrown:
		_throw_arc(Sim.cell_to_pos(state.thrown_from), Sim.cell_to_pos(state.cell), duration)
	else:
		super(state, duration)
	if state.bagged and not was_bagged and Sim.last_change == &"turn":
		_wrap_left = wrap_time
	_update_frame()


func _throw_arc(from: Vector2, to: Vector2, duration: float) -> void:
	if _tween:
		_tween.kill()
	global_position = from
	_tween = create_tween()
	_tween.tween_method(func(t: float) -> void:
		global_position = from.lerp(to, t) + Vector2(0, -throw_arc * 4.0 * t * (1.0 - t)), 0.0, 1.0, duration)


func _process(delta: float) -> void:
	_time += delta
	if glow:
		queue_redraw()
	if _wrap_left > 0.0:
		_wrap_left -= delta
	_update_frame()


func _draw() -> void:
	if glow:
		var pulse := 0.75 + 0.25 * sin(_time * 3.0)
		var c := glow_color
		draw_circle(Vector2.ZERO, tile_size().x * 0.75 * pulse, Color(c, c.a * 0.4))
		draw_circle(Vector2.ZERO, tile_size().x * 0.5 * pulse, Color(c, c.a))
	super()


func _update_frame() -> void:
	var sprite := get_node_or_null("Sprite") as Sprite2D
	if sprite == null or sprite.hframes < 2:
		return
	var f := Vector2i(int(_time * display_fps) % sprite.hframes, display_row)
	if _state.get("broken", false):
		f = broken_frame
	elif _wrap_left > 0.0:
		var n := sprite.hframes
		f = Vector2i(clampi(int((1.0 - _wrap_left / wrap_time) * n), 0, n - 1), wrap_row)
	elif _state.get("bagged", start_bagged):
		f = bag_frame
	sprite.frame_coords = f
