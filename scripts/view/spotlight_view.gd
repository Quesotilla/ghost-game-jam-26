@tool
class_name SpotlightView
extends DoorView
## The curtain call: the way out of the theater, drawn as a spotlight on the stage. Off until the
## ghost carries what the door needs; then it lights up the tile he has to step onto.
##
## Art: the lamp hangs on the wall above (child "Sprite", frame 0 = on, 1 = off). The light on the
## floor is drawn here.

const LIGHT := Color(0.96, 0.87, 0.55)

var _lit := false
var _time := 0.0


func _update_open() -> void:
	_lit = Sim.started and Sim.door_open(sim_id)
	var sprite := get_node_or_null("Sprite") as Sprite2D
	if sprite:
		sprite.frame = 0 if _lit else 1
	queue_redraw()


func _process(delta: float) -> void:
	if _lit:
		_time += delta
		queue_redraw()


func _draw() -> void:
	super()
	if not _lit:
		return
	var a := 0.30 + 0.06 * sin(_time * 3.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-4, -12), Vector2(4, -12), Vector2(11, 4), Vector2(-11, 4)]),
		Color(LIGHT, a * 0.6))
	draw_set_transform(Vector2(0, 4), 0.0, Vector2(1, 0.45))
	draw_circle(Vector2.ZERO, 11.0, Color(LIGHT, a + 0.15))
	draw_set_transform(Vector2.ZERO)
