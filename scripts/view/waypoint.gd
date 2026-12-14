@tool
class_name Waypoint
extends Marker2D
## A named spot in a room ("WindowDisplay", "CounterFront", "Door"...). NPC scripts and doors refer
## to waypoints by node NAME, so scripts never hold coordinates: move the waypoint in the editor
## and everything that uses it follows. Snaps to the grid; shows its name in the editor only.
## Keep them under the room's Waypoints node; names must be unique in the room.


func _ready() -> void:
	if Engine.is_editor_hint():
		set_notify_transform(true)
		return
	visible = false
	Sim.register_waypoint(self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and Engine.is_editor_hint():
		GridSnap.snap(self)
	if what == NOTIFICATION_PATH_RENAMED:
		queue_redraw()


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var s := GridSnap.tile_size(self) * 0.3
	var pts := PackedVector2Array([Vector2(0, -s.y), Vector2(s.x, 0), Vector2(0, s.y), Vector2(-s.x, 0), Vector2(0, -s.y)])
	draw_polyline(pts, Color(0.4, 1.0, 0.9), 1.0)
	draw_string(ThemeDB.fallback_font, Vector2(s.x + 1, -s.y), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 6, Color(0.4, 1.0, 0.9))
