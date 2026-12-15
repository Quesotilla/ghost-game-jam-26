class_name AbilityRules
extends EntityRules
## A pickup that teaches the ghost a power when he moves onto it ("possess", "poltergeist",
## "phase"). Never blocks. Once taken it's gone (until a rewind brings it back, which is harmless:
## the ghost keeps the power, and taking it again does nothing).
##
## State fields:
##   ability   the power's name
##   taken     picked up


func setup(_sim: SimWorld, e: Dictionary) -> void:
	e.merge({"ability": &"", "taken": false}, false)
	e.ability = StringName(e.ability)


func blocks(_e: Dictionary) -> bool:
	return false
