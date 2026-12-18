class_name GateRules
extends EntityRules
## A gate, shutter or locked door inside a room. Closed: blocks movement and sight. Switches
## open and close it. If someone is standing in it when it should close, it waits until the
## tile is clear (no one gets squashed).
##
## State fields:
##   open           open right now
##   closing        should close as soon as the tile is clear
##   needs_item     id of the item that opens it (the ticket): walk into it or press E while
##                  carrying it. The item is used up
##   opens_with_it  other gates that open along with it (the rest of the double doors)


func setup(_sim: SimWorld, e: Dictionary) -> void:
	e.merge({"open": false, "closing": false, "needs_item": &"", "opens_with_it": []}, false)
	e.needs_item = StringName(e.needs_item)
	e.blocks_sight = not e.open


func blocks(e: Dictionary) -> bool:
	return not e.open


func can_interact(e: Dictionary) -> bool:
	return not e.open and e.needs_item != &""


func on_interact(sim: SimWorld, id: StringName, e: Dictionary) -> bool:
	if sim.carried_by(SimWorld.GHOST_ID) != e.needs_item:
		sim.switch_blocked.emit(id, e.needs_item)
		return false
	sim.use_up(e.needs_item)
	toggle(sim, e)
	for other in e.opens_with_it:
		var g: Dictionary = sim.entities.get(StringName(other), {})
		if g.get("kind") == &"gate" and not g.open:
			toggle(sim, g)
	return true


static func toggle(sim: SimWorld, g: Dictionary) -> void:
	if g.open and not g.closing:
		g.closing = true
		_try_close(sim, g)
	else:
		g.closing = false
		g.open = true
		g.blocks_sight = false


func take_turn(sim: SimWorld, _id: StringName, e: Dictionary) -> void:
	if e.closing:
		_try_close(sim, e)


static func _try_close(sim: SimWorld, g: Dictionary) -> void:
	var cell: Vector2i = g.cell
	if cell == sim.ghost_cell():
		return
	for id in sim.order:
		var o: Dictionary = sim.entities[id]
		if not is_same(o, g) and o.cell == cell and o.kind != &"item" and sim.blocks(id):
			return
	g.open = false
	g.closing = false
	g.blocks_sight = true
