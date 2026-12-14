extends Label
## Placeholder HUD: rewind charges, turn count, what the ghost holds, where each scripted NPC is
## in its script, and a stand-in game-over line. Replace with Tanner's art later.


func _ready() -> void:
	Sim.room_started.connect(_refresh)
	Sim.turn_finished.connect(_refresh.unbind(1))
	Sim.rewound.connect(_refresh.unbind(1))
	Sim.room_reset.connect(_refresh)
	_refresh()


func _refresh() -> void:
	if Sim.ghost.is_empty():
		text = ""
		return
	var lines: Array[String] = []
	var held: StringName = Sim.ghost.get("carrying", &"")
	lines.append("Rewinds: %s   Turn: %d%s" % [
		"●".repeat(Sim.ghost.charges) + "○".repeat(Sim.balance.max_charges - Sim.ghost.charges),
		Sim.turn,
		"   Holding: %s" % held if held != &"" else "",
	])
	for id in Sim.order:
		var e: Dictionary = Sim.entities[id]
		if e.has("steps"):
			var mood := "" if e.mood == &"calm" else " (%s)" % e.mood
			lines.append("%s: %s%s" % [id, NpcScript.describe(e), mood])
	var lost := Sim.lost_item()
	if lost != &"":
		lines.append("GAME OVER: %s is gone. Z rewind, R reset" % lost)
	lines.append("Arrows/WASD move  Space wait  E take  Z rewind  R reset")
	text = "\n".join(lines)
