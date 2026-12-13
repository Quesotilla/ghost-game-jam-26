extends SceneTree
## Builds the starting point for level 1, the record shop, from Sam's 16 px tiles:
##   godot --headless --path . -s dev/build_shop_room.gd            (won't overwrite)
##   godot --headless --path . -s dev/build_shop_room.gd -- --force (overwrites both files!)
##
## Writes:
##   res://assets/tilesets/shop_tileset.tres  - paint with it in the editor
##   res://scenes/rooms/shop.tscn             - the room; from here on, edit it in the editor
##
## Tiles with the custom data "solid" = true block movement (walls, counters).

const T := 16
const TILESET_PATH := "res://assets/tilesets/shop_tileset.tres"
const SCENE_PATH := "res://scenes/rooms/shop.tscn"

# Atlas source ids in the TileSet.
const FLOOR := 0     # 3x3 wood floor variants
const WALL := 1      # 3 variants, each 2 tiles tall: (v, 0) top half, (v, 1) bottom half
const COUNTER_V := 2 # top-to-bottom counter: (0,0) top end, (0,1) middle, (0,2) bottom end
const COUNTER_H := 3 # left-to-right counter: (0,0) left end, (1,0) middle, (2,0) right end

# W = wall (2 rows), . = floor, - = left-to-right counter, | = top-to-bottom counter
const MAP := [
	"WWWWWWWWWWWWWWWWWWWW",
	"WWWWWWWWWWWWWWWWWWWW",
	"..............|.....",
	"..............|.....",
	"....------....|.....",
	"..............|.....",
	"...............----.",
	"....------..........",
	"....................",
	"....................",
	"....................",
	"....................",
]

var room_root: Node2D
var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	var force := "--force" in OS.get_cmdline_user_args()
	if not force and (ResourceLoader.exists(SCENE_PATH) or ResourceLoader.exists(TILESET_PATH)):
		printerr("shop.tscn or the tileset already exists; edit them in the editor, or pass -- --force")
		quit(1)
		return
	rng.seed = 26
	var ts := _make_tileset()
	DirAccess.make_dir_recursive_absolute("res://assets/tilesets")
	ResourceSaver.save(ts, TILESET_PATH)
	ts = load(TILESET_PATH)

	room_root = Node2D.new()
	room_root.name = "Shop"
	room_root.set_script(load("res://scripts/room/room.gd"))

	var floor_layer: TileMapLayer = _add(TileMapLayer.new(), "Floor", room_root)
	var walls: TileMapLayer = _add(TileMapLayer.new(), "Walls", room_root)
	var furniture: TileMapLayer = _add(TileMapLayer.new(), "Furniture", room_root)
	for layer in [floor_layer, walls, furniture]:
		layer.tile_set = ts
	_paint(floor_layer, walls, furniture)

	var tile_grid := _add(Node2D.new(), "TileGrid", room_root)
	tile_grid.set_script(load("res://scripts/room/tile_grid.gd"))

	var ents: Node2D = _add(Node2D.new(), "Entities", room_root)
	ents.y_sort_enabled = true

	var ghost := _obj("res://scripts/view/ghost_view.gd", "Ghost", Vector2i(2, 3), ents)
	var icon := _add(Sprite2D.new(), "Sprite", ghost) as Sprite2D
	icon.texture = load("res://icon.svg")
	icon.scale = Vector2.ONE * (T / 128.0)
	icon.modulate = Color(1, 1, 1, 0.75)

	# Customers walk loops around the record bins; one browses the aisle; one waits by the door.
	_npc("CustomerA", Color(0.78, 0.33, 0.27), [Vector2i(3, 3), Vector2i(10, 3), Vector2i(10, 8), Vector2i(3, 8)])
	_npc("CustomerB", Color(0.36, 0.55, 0.38), [Vector2i(5, 5), Vector2i(5, 5), Vector2i(9, 5), Vector2i(9, 5)])
	_npc("CustomerC", Color(0.55, 0.45, 0.72), [Vector2i(11, 10), Vector2i(11, 10), Vector2i(12, 10), Vector2i(12, 10)])
	var keeper := _npc("Shopkeeper", Color(0.25, 0.35, 0.6), [Vector2i(16, 3), Vector2i(18, 3)])
	keeper.is_guard = true
	keeper.placeholder_letter = "K"

	var gram := _obj("res://scripts/view/prop_view.gd", "Gramophone", Vector2i(0, 2), ents)
	gram.placeholder_letter = "M"
	gram.placeholder_color = Color(0.85, 0.7, 0.35)
	var stack := _obj("res://scripts/view/prop_view.gd", "RecordStack", Vector2i(12, 6), ents)
	stack.fragile = true
	stack.placeholder_letter = "S"
	stack.placeholder_color = Color(0.85, 0.75, 0.55)
	var door := _obj("res://scripts/view/prop_view.gd", "Door", Vector2i(9, 11), ents)
	door.solid = false
	door.kind = &"exit"
	door.placeholder_letter = "D"
	door.placeholder_color = Color(0.3, 0.22, 0.16)

	var cam: Camera2D = _add(Camera2D.new(), "Camera2D", room_root)
	cam.position = Vector2(MAP[0].length() * T, MAP.size() * T) / 2.0
	cam.zoom = Vector2(3, 3)

	var hud := _add(CanvasLayer.new(), "HUD", room_root)
	var label: Label = _add(Label.new(), "DebugHud", hud)
	label.set_script(load("res://scripts/room/debug_hud.gd"))
	label.position = Vector2(12, 8)

	var scene := PackedScene.new()
	scene.pack(room_root)
	print("saved shop.tscn: ", error_string(ResourceSaver.save(scene, SCENE_PATH)))
	room_root.free()
	quit()


func _make_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(T, T)
	ts.add_custom_data_layer()
	ts.set_custom_data_layer_name(0, "solid")
	ts.set_custom_data_layer_type(0, TYPE_BOOL)
	_source(ts, FLOOR, "Wood floor", "res://assets/art/wood_floor_16x_tile_9_var.png", Vector2i(3, 3), false)
	_source(ts, WALL, "Wall", "res://assets/art/wall_tiles_16wX32h_3_var.png", Vector2i(3, 2), true)
	_source(ts, COUNTER_V, "Counter (top to bottom)", "res://assets/art/counter_16x_tile_3_var.png", Vector2i(1, 3), true)
	_source(ts, COUNTER_H, "Counter (left to right)", "res://assets/art/left_to_right_counter_16x_tile_3_var.png", Vector2i(3, 1), true)
	return ts


func _source(ts: TileSet, id: int, src_name: String, png: String, grid: Vector2i, solid: bool) -> void:
	var src := TileSetAtlasSource.new()
	src.resource_name = src_name
	src.texture = load(png)
	src.texture_region_size = Vector2i(T, T)
	ts.add_source(src, id)
	for y in grid.y:
		for x in grid.x:
			src.create_tile(Vector2i(x, y))
			src.get_tile_data(Vector2i(x, y), 0).set_custom_data("solid", solid)


func _paint(floor_layer: TileMapLayer, walls: TileMapLayer, furniture: TileMapLayer) -> void:
	var width: int = MAP[0].length()
	for y in MAP.size():
		for x in width:
			var c := Vector2i(x, y)
			var ch: String = MAP[y][x] if x < MAP[y].length() else "."
			if ch == "W":
				continue
			floor_layer.set_cell(c, FLOOR, Vector2i(rng.randi_range(0, 2), rng.randi_range(0, 2)))
			if ch == "-":
				var left: bool = x == 0 or MAP[y][x - 1] != "-"
				var right: bool = x + 1 >= MAP[y].length() or MAP[y][x + 1] != "-"
				furniture.set_cell(c, COUNTER_H, Vector2i(0 if left else (2 if right else 1), 0))
			elif ch == "|":
				var top: bool = y == 0 or MAP[y - 1][x] != "|"
				var bottom: bool = y + 1 >= MAP.size() or MAP[y + 1][x] != "|"
				furniture.set_cell(c, COUNTER_V, Vector2i(0, 0 if top else (2 if bottom else 1)))
	# Walls: one random variant per column, top half on row 0, bottom half on row 1.
	for x in width:
		var v := rng.randi_range(0, 2)
		walls.set_cell(Vector2i(x, 0), WALL, Vector2i(v, 0))
		walls.set_cell(Vector2i(x, 1), WALL, Vector2i(v, 1))


func _add(n: Node, n_name: String, parent: Node) -> Node:
	n.name = n_name
	parent.add_child(n)
	n.owner = room_root
	return n


func _obj(script: String, n_name: String, cell: Vector2i, parent: Node) -> Node2D:
	var n := Node2D.new()
	n.set_script(load(script))
	_add(n, n_name, parent)
	n.position = _center(cell)
	return n


func _npc(n_name: String, color: Color, route: Array) -> Node2D:
	var n := _obj("res://scripts/view/npc_view.gd", n_name, route[0], room_root.get_node("Entities"))
	n.placeholder_color = color
	for i in route.size():
		var m := _add(Marker2D.new(), "Route%d" % i, n) as Marker2D
		m.position = _center(route[i]) - n.position
	return n


func _center(cell: Vector2i) -> Vector2:
	return Vector2(cell * T) + Vector2(T, T) / 2.0
