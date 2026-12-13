extends Label
## Placeholder HUD: rewind charges and turn count. Replace with Tanner's art later.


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
	text = "Rewinds: %s   Turn: %d\nArrows/WASD move  Space wait  Z rewind  R reset" % [
		"●".repeat(Sim.ghost.charges) + "○".repeat(Sim.balance.max_charges - Sim.ghost.charges),
		Sim.turn,
	]
