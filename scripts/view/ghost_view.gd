@tool
class_name GhostView
extends SimObject
## The player. Always has sim_id "ghost". Place one per room where he enters
## (RoomLoader will move him to the right entry marker later).


func _init() -> void:
	kind = &"ghost"
	placeholder_color = Color(0.37, 0.89, 0.85, 0.7)
	placeholder_letter = "G"


func _ready() -> void:
	sim_id = SimWorld.GHOST_ID
	super()
	if not Engine.is_editor_hint():
		Sim.bumped.connect(_on_bumped)


func _on_bumped(id: StringName, dir: Vector2i) -> void:
	if id != sim_id:
		return
	if _tween:
		_tween.kill()
	var home := Sim.cell_to_pos(Sim.ghost.cell)
	_tween = create_tween()
	_tween.tween_property(self, "global_position", home + Vector2(dir) * 4.0, 0.05)
	_tween.tween_property(self, "global_position", home, 0.07)
