class_name SwitchRules
extends EntityRules
## A lever, button or machine. Interact flips it, and every gate in `targets` toggles open/closed.
##
## State fields:
##   on          flipped or not (for the view)
##   targets     ids of the gates it toggles
##   needs_item  id of the item the ghost must bring (the cog, the ticket). It's used up
##   needs_on    ids of switches that must be on first (the breaker before the lights)
##   stays_on    works once, then it's done (only a rewind or reset undoes it)
##   checkpoint  flipping it on makes this turn the place a reset goes back to


func setup(_sim: SimWorld, e: Dictionary) -> void:
	e.merge({"solid": true, "on": false, "targets": [], "needs_item": &"", "needs_on": [],
		"stays_on": false, "checkpoint": false}, false)
	e.needs_item = StringName(e.needs_item)


func can_interact(e: Dictionary) -> bool:
	return not (e.on and e.stays_on)


func on_interact(sim: SimWorld, id: StringName, e: Dictionary) -> bool:
	if not e.on:
		for other in e.needs_on:
			if not sim.entities.get(StringName(other), {}).get("on", false):
				sim.switch_blocked.emit(id, &"")
				return false
		if e.needs_item != &"":
			if sim.carried_by(SimWorld.GHOST_ID) != e.needs_item:
				sim.switch_blocked.emit(id, e.needs_item)
				return false
			sim.use_up(e.needs_item)
	e.on = not e.on
	for t in e.targets:
		var g: Dictionary = sim.entities.get(StringName(t), {})
		if g.get("kind") == &"gate":
			GateRules.toggle(sim, g)
	if e.on and e.checkpoint:
		sim.request_checkpoint()
	return true
