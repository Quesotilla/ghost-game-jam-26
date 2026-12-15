@tool
class_name PropView
extends SimObject
## Furniture and objects. A fragile prop is knocked over by a fleeing NPC that runs into it.
## Give it a `knocked` look by overriding show_state() or by swapping a sprite frame.

@export var solid := true
@export var fragile := false
@export var blocks_sight := false
## A ghost with Poltergeist can push it one tile by moving into it.
@export var light := false

var _knocked := false


func _init() -> void:
	kind = &"prop"
	placeholder_color = Color(0.48, 0.32, 0.22)
	placeholder_letter = "P"


func to_sim() -> Dictionary:
	var d := super()
	d.merge({"solid": solid, "fragile": fragile, "blocks_sight": blocks_sight, "light": light})
	return d


func show_state(state: Dictionary, duration: float) -> void:
	super(state, duration)
	_knocked = state.get("knocked", false)
	rotation = PI / 2 if _knocked else 0.0
	modulate = Color(0.6, 0.6, 0.6) if _knocked else Color.WHITE
