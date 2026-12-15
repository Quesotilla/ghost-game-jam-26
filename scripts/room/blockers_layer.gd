class_name BlockersLayer
extends TileMapLayer
## Invisible walls. Paint the red tiles (or the purple ones, which Phase can pass) over anything
## that should block but has no wall tiles of its own: building sprites, the road's edge, a big
## static prop. They show in the editor, drawn over everything, and disappear when the game runs.
## The rules still treat them as solid.
##
## Uses its own tileset (assets/tilesets/blockers_tileset.tres), so it works with any room's art.


func _ready() -> void:
	visible = false
