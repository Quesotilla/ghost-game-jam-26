class_name GateRules
extends EntityRules
## A gate, shutter or locked door inside a room. Closed: blocks movement and sight. Switches
## open and close it. If someone is standing in it when it should close, it waits until the
## tile is clear (no one gets squashed).
##
## State fields:
##   open           open right now
##   closing        should close as soon as the tile is clear


func setup(_sim: SimWorld, e: Dictionary) -> void:
	e.merge({"open": false, "closing": false}, false)
	e.blocks_sight = not e.open


func blocks(e: Dictionary) -> bool:
	return not e.open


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
