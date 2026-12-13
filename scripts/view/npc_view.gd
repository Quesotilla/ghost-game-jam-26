@tool
class_name NpcView
extends SimObject
## A person. Its route is its Marker2D children, in order (it loops). Put two markers on the
## same tile to make it wait there for a turn. The route is drawn as a line in the editor.

@export var is_guard := false:
	set(v):
		is_guard = v
		kind = &"guard" if v else &"npc"
@export var facing := Vector2i.DOWN

var _mood: StringName = &"calm"


func _init() -> void:
	kind = &"npc"
	placeholder_color = Color(0.75, 0.45, 0.35)
	placeholder_letter = ""
	placeholder_round = true


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		child_order_changed.connect(queue_redraw)
	else:
		for m in _markers():
			m.visible = false


func to_sim() -> Dictionary:
	var d := super()
	d.facing = facing
	d.route = _markers().map(func(m: Marker2D) -> Vector2i: return Sim.pos_to_cell(m.global_position))
	return d


func show_state(state: Dictionary, duration: float) -> void:
	super(state, duration)
	_mood = state.mood
	queue_redraw()


func _markers() -> Array:
	return get_children().filter(func(c: Node) -> bool: return c is Marker2D)


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()   # keep the route line following dragged markers


func _draw() -> void:
	super()
	if Engine.is_editor_hint():
		var pts: Array = _markers().map(func(m: Marker2D) -> Vector2: return m.position)
		if pts.size() >= 2:
			pts.append(pts[0])
			draw_polyline(PackedVector2Array(pts), Color(1, 0.85, 0.3, 0.8), 1.0)
		return
	var mark: String = {&"flee": "!", &"investigate": "?"}.get(_mood, "")
	if mark != "":
		var s := tile_size()
		draw_string(ThemeDB.fallback_font, Vector2(-3, -s.y * 0.45), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, int(s.y * 0.6), Color(1, 0.9, 0.3))
