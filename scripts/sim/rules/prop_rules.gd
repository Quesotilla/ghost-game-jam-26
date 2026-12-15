class_name PropRules
extends EntityRules
## Furniture and objects. Fragile props get knocked over by fleeing NPCs (see NpcRules); light
## props can be pushed by a ghost with Poltergeist (see SimWorld._ghost_move);
## a knocked prop still blocks its tile.


func setup(_sim: SimWorld, e: Dictionary) -> void:
	e.merge({"solid": true, "fragile": false, "knocked": false, "light": false}, false)


func blocks(e: Dictionary) -> bool:
	return e.solid or e.knocked
