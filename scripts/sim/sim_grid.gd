class_name SimGrid
extends RefCounted
## The room's static tiles: which cells exist (have any tile) and which are solid.
## Built once per room from the painted TileMapLayers, or from text in tests.

var floor_cells: Dictionary = {}   # Vector2i -> true: any layer has a tile here
var solid_cells: Dictionary = {}   # Vector2i -> true: a tile here has custom data solid = true
var thin_cells: Dictionary = {}    # Vector2i -> true: custom data thin = true (Phase walks through)


## Reads every painted cell. A cell is solid if a tile on ANY layer has the custom data
## layer "solid" set to true (add it to the TileSet: Custom Data Layers > "solid", bool).
## A solid tile that also has "thin" set is a thin wall: the ghost can Phase through it.
func build(layers: Array[TileMapLayer]) -> void:
	floor_cells.clear()
	solid_cells.clear()
	thin_cells.clear()
	for layer in layers:
		var ts := layer.tile_set
		var has_solid := ts != null and ts.get_custom_data_layer_by_name("solid") >= 0
		var has_thin := ts != null and ts.get_custom_data_layer_by_name("thin") >= 0
		for cell in layer.get_used_cells():
			floor_cells[cell] = true
			var data := layer.get_cell_tile_data(cell)
			if data == null:
				continue
			if has_solid and data.get_custom_data("solid"):
				solid_cells[cell] = true
			if has_thin and data.get_custom_data("thin"):
				thin_cells[cell] = true


## For tests: "#" = solid wall, "~" = thin wall, "." = floor, " " = nothing. Row 0 is y = 0.
func build_from_strings(lines: PackedStringArray) -> void:
	floor_cells.clear()
	solid_cells.clear()
	thin_cells.clear()
	for y in lines.size():
		for x in lines[y].length():
			var ch := lines[y][x]
			if ch == " ":
				continue
			floor_cells[Vector2i(x, y)] = true
			if ch == "#" or ch == "~":
				solid_cells[Vector2i(x, y)] = true
			if ch == "~":
				thin_cells[Vector2i(x, y)] = true


## Solid wall, or outside the painted room.
func is_solid(cell: Vector2i) -> bool:
	return solid_cells.has(cell) or not floor_cells.has(cell)


## A wall the ghost can Phase through.
func is_thin(cell: Vector2i) -> bool:
	return thin_cells.has(cell) and solid_cells.has(cell)
