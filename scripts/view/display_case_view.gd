@tool
class_name DisplayCaseView
extends PropView
## A display case that holds something the ghost can't reach yet (the B-side teaser). Put a
## sealed ItemView on the same tile. The first time the ghost comes within `teaser_range` tiles,
## a line shows at the bottom of the screen. Possess / knock-over comes later (step 8).

## Shown once per visit when the ghost first gets close. Empty = no line.
@export var teaser_text := "Something's back there..."
## Tiles (up/down + left/right) from the case that count as close.
@export var teaser_range := 3
## Placeholder glow until there's art.
@export var glow_color := Color(0.62, 0.35, 0.95, 0.5)

var _teased := false
var _time := 0.0


func _init() -> void:
	super()
	placeholder_letter = "C"
	placeholder_color = Color(0.3, 0.2, 0.35)


func _ready() -> void:
	super()
	if not Engine.is_editor_hint():
		Sim.turn_finished.connect(_on_turn.unbind(1))


func _on_turn() -> void:
	if _teased or teaser_text == "" or Sim.ghost.is_empty():
		return
	var me: Vector2i = Sim.state_of(sim_id).get("cell", Vector2i.ZERO)
	var d: Vector2i = Sim.ghost.cell - me
	if absi(d.x) + absi(d.y) <= teaser_range:
		_teased = true
		get_tree().call_group(&"room_overlay", &"notify", "teaser_" + String(sim_id), teaser_text)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	super()
	if _has_sprite():
		return
	var s := tile_size() * 0.8
	var a := 0.6 + 0.4 * sin(_time * 3.0)
	draw_rect(Rect2(-s / 2, s), Color(glow_color, glow_color.a * a), false, 2.0)
