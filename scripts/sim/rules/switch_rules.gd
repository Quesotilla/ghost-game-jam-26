class_name SwitchRules
extends EntityRules
## A lever or button. Interact flips it, and every gate in `targets` toggles open/closed.
##
## State fields:
##   on        flipped or not (for the view)
##   targets   ids of the gates it toggles


func setup(_sim: SimWorld, e: Dictionary) -> void:
	e.merge({"solid": true, "on": false, "targets": []}, false)


func can_interact(_e: Dictionary) -> bool:
	return true


func on_interact(sim: SimWorld, _id: StringName, e: Dictionary) -> bool:
	e.on = not e.on
	for t in e.targets:
		var g: Dictionary = sim.entities.get(StringName(t), {})
		if g.get("kind") == &"gate":
			GateRules.toggle(sim, g)
	return true
