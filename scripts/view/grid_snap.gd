class_name GridSnap
## Grid helpers shared by everything placed in a room (SimObjects, Waypoints).


## The room's first TileMapLayer: the edited scene's in the editor, the owner's at runtime.
static func find_layer(node: Node) -> TileMapLayer:
	if not node.is_inside_tree():
		return null
	var root: Node = node.get_tree().edited_scene_root if Engine.is_editor_hint() else node.owner
	if root == null:
		return null
	var found := root.find_children("*", "TileMapLayer", true, false)
	return found[0] if not found.is_empty() else null


## Move the node to the centre of the tile it's over. Safe to call every transform change.
static func snap(node: Node2D) -> void:
	var layer := find_layer(node)
	if layer == null:
		return
	var p := layer.to_global(layer.map_to_local(layer.local_to_map(layer.to_local(node.global_position))))
	if not node.global_position.is_equal_approx(p):
		node.global_position = p


static func tile_size(node: Node) -> Vector2:
	var layer := find_layer(node)
	if layer and layer.tile_set:
		return Vector2(layer.tile_set.tile_size)
	return Vector2(SimWorld.DEFAULT_TILE)
