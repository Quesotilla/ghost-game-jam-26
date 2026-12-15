@tool
class_name AbilityPickupView
extends SimObject
## A power for the ghost to learn: he gets it by moving onto this tile. It doesn't block.
## A reset of the room takes the power away again (it was learned in this room).

@export_enum("possess", "poltergeist", "phase") var ability: String = "possess":
	set(v):
		ability = v
		placeholder_letter = {"possess": "Ps", "poltergeist": "Pg", "phase": "Ph"}.get(v, "?")

var _time := 0.0


func _init() -> void:
	kind = &"ability"
	placeholder_color = Color(0.62, 0.35, 0.95)
	placeholder_round = true
	placeholder_letter = "Ps"


func to_sim() -> Dictionary:
	var d := super()
	d.ability = StringName(ability)
	return d


func show_state(state: Dictionary, duration: float) -> void:
	super(state, duration)
	visible = not state.get("taken", false)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_time += delta
	var s := 1.0 + 0.08 * sin(_time * 4.0)
	scale = Vector2(s, s)
