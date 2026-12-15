@tool
class_name GateView
extends PropView
## A gate, shutter or locked inner door. Closed it blocks movement and sight; a SwitchView whose
## `targets` lists this node's name opens and closes it. It won't close on anyone standing in it.
##
## Art (optional): a Sprite2D child named "Sprite" with 2 frames in a row: closed, open.

@export var start_open := false


func _init() -> void:
	super()
	kind = &"gate"
	placeholder_letter = "="
	placeholder_color = Color(0.45, 0.45, 0.5)


func to_sim() -> Dictionary:
	var d := super()
	d.open = start_open
	return d


func show_state(state: Dictionary, duration: float) -> void:
	super(state, duration)
	var open: bool = state.get("open", false)
	var sprite := get_node_or_null("Sprite") as Sprite2D
	if sprite and sprite.hframes >= 2:
		sprite.frame = 1 if open else 0
	else:
		modulate = Color(1, 1, 1, 0.3) if open else Color.WHITE
