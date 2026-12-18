@tool
class_name GateView
extends PropView
## A gate, shutter or locked inner door. Closed it blocks movement and sight; a SwitchView whose
## `targets` lists this node's name opens and closes it. It won't close on anyone standing in it.
##
## Art (optional): a Sprite2D child named "Sprite" with 2 frames in a row: closed, open.

@export var start_open := false
## The ghost opens it by carrying this item into it (its node name), and it's used up: the ticket.
@export var needs_item: StringName
## Other gates (node names) that open along with it, e.g. the other half of a double door.
@export var opens_with_it: Array[StringName] = []
## What to say when he walks into it while it's shut. Empty = nothing.
@export var blocked_note := ""


func _init() -> void:
	super()
	kind = &"gate"
	placeholder_letter = "="
	placeholder_color = Color(0.45, 0.45, 0.5)


func to_sim() -> Dictionary:
	var d := super()
	d.open = start_open
	d.needs_item = needs_item
	d.opens_with_it = opens_with_it.duplicate()
	d.blocked_note = blocked_note
	return d


func show_state(state: Dictionary, duration: float) -> void:
	super(state, duration)
	var open: bool = state.get("open", false)
	var sprite := get_node_or_null("Sprite") as Sprite2D
	if sprite and sprite.hframes >= 2:
		sprite.frame = 1 if open else 0
	else:
		modulate = Color(1, 1, 1, 0.3) if open else Color.WHITE
