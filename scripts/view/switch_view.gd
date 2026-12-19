@tool
class_name SwitchView
extends PropView
## A lever or button. Face it and press E: it flips, and every gate named in `targets` opens or
## closes. No power needed.
##
## Art (optional): a Sprite2D child named "Sprite" with 2 frames in a row: off, on.

## Node names of the GateViews it opens and closes.
@export var targets: Array[StringName] = []
## Needs a power to use (e.g. "poltergeist" for a lever that's too stiff). Empty = anyone.
@export var needs_ability: StringName

## The ghost must carry this item (its node name) to use it, and it's used up: the cog, the ticket.
@export var needs_item: StringName
## Other switches (node names) that must be on first, e.g. the breaker box.
@export var needs_on: Array[StringName] = []
## Works once, then stays on.
@export var stays_on := false
## Using it is a checkpoint: from then on, R brings the ghost back to this moment.
@export var checkpoint := false
## What to say when it won't work yet. Empty: "Not without <item>." or "Nothing happens…"
@export var blocked_note := ""

var _on := false


func _init() -> void:
	super()
	kind = &"switch"
	placeholder_letter = "S"
	placeholder_color = Color(0.55, 0.5, 0.35)


func to_sim() -> Dictionary:
	var d := super()
	d.merge({"targets": targets.duplicate(), "needs_ability": needs_ability,
		"needs_item": needs_item, "needs_on": needs_on.duplicate(), "stays_on": stays_on,
		"checkpoint": checkpoint, "blocked_note": blocked_note}, true)
	return d


func show_state(state: Dictionary, duration: float) -> void:
	super(state, duration)
	_on = state.get("on", false)
	var sprite := get_node_or_null("Sprite") as Sprite2D
	if sprite and sprite.hframes >= 2:
		sprite.frame = 1 if _on else 0
	else:
		modulate = Color(1.4, 1.3, 0.6) if _on else Color.WHITE
