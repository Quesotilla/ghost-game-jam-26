extends Label
## Debug lines under the top bar, toggled with F1: turn count, what the ghost holds, where each
## scripted NPC is in its script. (Charges and keys are in the TopBar.)

## Start with the debug lines showing.
@export var debug := false


func _ready() -> void:
	Sim.room_started.connect(_refresh)
	Sim.turn_finished.connect(_refresh.unbind(1))
	Sim.rewound.connect(_refresh.unbind(1))
	Sim.room_reset.connect(_refresh)
	Sim.ability_gained.connect(_refresh.unbind(1))
	_refresh()


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.keycode == KEY_F1:
		debug = not debug
		_refresh()
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	if Sim.ghost.is_empty():
		text = ""
		return
	if not debug:
		text = ""
		return
	var lines: Array[String] = []
	var held: StringName = Sim.ghost.get("carrying", &"")
	lines.append("Turn: %d%s" % [Sim.turn, "   Holding: %s" % held if held != &"" else ""])
	for id in Sim.order:
		var e: Dictionary = Sim.entities[id]
		if e.has("steps"):
			var mood := "" if e.mood == &"calm" else " (%s)" % e.mood
			lines.append("%s: %s%s" % [id, NpcScript.describe(e), mood])
	text = "\n".join(lines)
