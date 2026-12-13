class_name PropRules
extends EntityRules
## Furniture and objects. Fragile props get knocked over by fleeing NPCs (see NpcRules);
## a knocked prop still blocks its tile.


func setup(_sim: SimWorld, e: Dictionary) -> void:
	e.merge({"solid": true, "fragile": false, "knocked": false}, false)


func blocks(e: Dictionary) -> bool:
	return e.solid or e.knocked
