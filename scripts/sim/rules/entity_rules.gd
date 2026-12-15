class_name EntityRules
extends RefCounted
## Turn logic for one kind of entity. The Sim keeps one instance per kind and calls these
## with the entity's state Dictionary `e`, which they change in place.
## Rules never touch nodes: everything they need is in `sim` and `e`.


## Fill in default fields for a freshly registered entity.
func setup(_sim: SimWorld, _e: Dictionary) -> void:
	pass


## Does this entity stop others moving into its cell?
func blocks(e: Dictionary) -> bool:
	return e.get("solid", true)


## Can the ghost scare it by moving into it?
func can_be_scared(_e: Dictionary) -> bool:
	return false


func on_scared(_sim: SimWorld, _id: StringName, _e: Dictionary, _from_cell: Vector2i) -> void:
	pass


## Can the ghost use it with Interact (E) while facing it? The Sim checks the entity's
## `needs_ability` first, so rules don't have to.
func can_interact(_e: Dictionary) -> bool:
	return false


## The ghost used it. Return false if nothing happened (then no turn passes).
func on_interact(_sim: SimWorld, _id: StringName, _e: Dictionary) -> bool:
	return false


## One world turn. Called in a fixed order (turn_order, then id).
func take_turn(_sim: SimWorld, _id: StringName, _e: Dictionary) -> void:
	pass
