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

var _on := false


func _init() -> void:
	super()
	kind = &"switch"
	placeholder_letter = "S"
	placeholder_color = Color(0.55, 0.5, 0.35)


func to_sim() -> Dictionary:
	var d := super()
	d.merge({"targets": targets.duplicate(), "needs_ability": needs_ability}, true)
	return d


func show_state(state: Dictionary, duration: float) -> void:
	super(state, duration)
	_on = state.get("on", false)
	var sprite := get_node_or_null("Sprite") as Sprite2D
	if sprite and sprite.hframes >= 2:
		sprite.frame = 1 if _on else 0
	else:
		modulate = Color(1.4, 1.3, 0.6) if _on else Color.WHITE
