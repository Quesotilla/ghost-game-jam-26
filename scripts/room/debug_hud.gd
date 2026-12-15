extends Label
## Placeholder HUD: rewind charges and the keys. Press F1 for the debug lines too (turn count,
## what the ghost holds, where each scripted NPC is in its script). Replace with Tanner's art later.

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
	var lines: Array[String] = []
	var powers: Array = Sim.ghost.get("abilities", []).map(func(a: StringName) -> String: return String(a).capitalize())
	lines.append("Rewinds: %s%s" % [
		"●".repeat(Sim.ghost.charges) + "○".repeat(Sim.balance.max_charges - Sim.ghost.charges),
		"   Powers: %s" % ", ".join(powers) if not powers.is_empty() else ""])
	if debug:
		var held: StringName = Sim.ghost.get("carrying", &"")
		lines.append("Turn: %d%s" % [Sim.turn, "   Holding: %s" % held if held != &"" else ""])
		for id in Sim.order:
			var e: Dictionary = Sim.entities[id]
			if e.has("steps"):
				var mood := "" if e.mood == &"calm" else " (%s)" % e.mood
				lines.append("%s: %s%s" % [id, NpcScript.describe(e), mood])
	lines.append("Arrows/WASD move  Space wait  E take/use  Z rewind  R reset  F1 debug")
	text = "\n".join(lines)
