extends SceneTree
## Builds scenes/rooms/test_room.tscn: a placeholder shop to try the Sim in.
##   godot --headless --path . -s dev/build_test_room.gd
## After that, edit the scene in the editor like any other room (it overwrites on re-run).

const T := 24
const MAP := [
	"################",
	"#WWWWWWWWWWWWWW#",
	"#..............#",
	"#..............#",
	"#..............#",
	"#..............#",
	"#..............#",
	"#..............#",
	"#..............#",
	"################",
]

var room_root: Node2D


func _initialize() -> void:
	room_root = Node2D.new()
	room_root.name = "TestRoom"
	room_root.set_script(load("res://scripts/room/room.gd"))

	var ts: TileSet = load("res://assets/placeholder/placeholder_tileset.tres")
	var floor_layer := _add(TileMapLayer.new(), "Floor", room_root)
	var walls := _add(TileMapLayer.new(), "Walls", room_root)
	floor_layer.tile_set = ts
	walls.tile_set = ts
	for y in MAP.size():
		for x in MAP[y].length():
			var c := Vector2i(x, y)
			match MAP[y][x]:
				"#": walls.set_cell(c, 0, Vector2i(2, 0))
				"W": walls.set_cell(c, 0, Vector2i(1, 0))
				".": floor_layer.set_cell(c, 0, Vector2i(0, 0))

	var ents := _add(Node2D.new(), "Entities", room_root)
	_obj("res://scripts/view/ghost_view.gd", "Ghost", Vector2i(2, 7), ents)

	var a := _obj("res://scripts/view/npc_view.gd", "CustomerA", Vector2i(5, 3), ents)
	for c in [Vector2i(5, 3), Vector2i(10, 3), Vector2i(10, 5), Vector2i(5, 5)]:
		_marker(a, c)
	var b := _obj("res://scripts/view/npc_view.gd", "CustomerB", Vector2i(12, 7), ents)
	b.placeholder_color = Color(0.55, 0.45, 0.7)
	for c in [Vector2i(12, 7), Vector2i(12, 7), Vector2i(13, 7)]:
		_marker(b, c)
	var keeper := _obj("res://scripts/view/npc_view.gd", "Shopkeeper", Vector2i(13, 3), ents)
	keeper.is_guard = true
	keeper.placeholder_letter = "K"
	keeper.placeholder_color = Color(0.3, 0.4, 0.6)

	for c in [Vector2i(7, 4), Vector2i(8, 4)]:
		var bin := _obj("res://scripts/view/prop_view.gd", "Bin%d" % c.x, c, ents)
		bin.placeholder_letter = "B"
	var stack := _obj("res://scripts/view/prop_view.gd", "RecordStack", Vector2i(4, 6), ents)
	stack.fragile = true
	stack.placeholder_letter = "S"
	stack.placeholder_color = Color(0.8, 0.65, 0.3)

	var cam := _add(Camera2D.new(), "Camera2D", room_root)
	cam.position = Vector2(MAP[0].length() * T, MAP.size() * T) / 2.0
	cam.zoom = Vector2(2.5, 2.5)

	var hud := _add(CanvasLayer.new(), "HUD", room_root)
	var label := _add(Label.new(), "DebugHud", hud)
	label.set_script(load("res://scripts/room/debug_hud.gd"))
	label.position = Vector2(12, 8)

	var scene := PackedScene.new()
	scene.pack(room_root)
	var err := ResourceSaver.save(scene, "res://scenes/rooms/test_room.tscn")
	print("saved test_room.tscn: ", error_string(err))
	room_root.free()
	quit()


func _add(n: Node, n_name: String, parent: Node) -> Node:
	n.name = n_name
	parent.add_child(n)
	n.owner = room_root
	return n


func _obj(script: String, n_name: String, cell: Vector2i, parent: Node) -> Node2D:
	var n := Node2D.new()
	n.set_script(load(script))
	_add(n, n_name, parent)
	n.position = Vector2(cell * T) + Vector2(T, T) / 2.0
	return n


func _marker(npc: Node2D, cell: Vector2i) -> void:
	var m := _add(Marker2D.new(), "Route%d" % npc.get_child_count(), npc)
	m.position = Vector2(cell * T) + Vector2(T, T) / 2.0 - npc.position
