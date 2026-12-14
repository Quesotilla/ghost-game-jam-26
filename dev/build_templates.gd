extends SceneTree
## Writes the room template and the level element scenes:
##   godot --headless --path . -s dev/build_templates.gd             (skips files that exist)
##   godot --headless --path . -s dev/build_templates.gd -- --force  (overwrites them all!)
## After the first run these are normal scenes: edit them in the editor.
##
##   scenes/rooms/room_base.tscn       new rooms: Scene > New Inherited Scene from this
##   scenes/elements/ghost.tscn
##   scenes/elements/npc.tscn          base person (circle placeholder)
##   scenes/elements/npc_customer.tscn       inherits npc
##   scenes/elements/npc_shopkeeper.tscn     inherits npc (guard)
##   scenes/elements/prop.tscn         base prop (square placeholder)
##   scenes/elements/record_stack.tscn       inherits prop (fragile)
##   scenes/elements/door_exit.tscn
##   scenes/elements/waypoint.tscn

const E := "res://scenes/elements/"
var force := false


func _initialize() -> void:
	force = "--force" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(E)

	# --- elements -------------------------------------------------------------
	var ghost := _node("res://scripts/view/ghost_view.gd", "Ghost")
	var sheet := Sprite2D.new()
	sheet.name = "Sprite"
	sheet.texture = load("res://assets/art/ghost-Sheet.png")
	sheet.hframes = 4
	sheet.vframes = 4
	sheet.frame = 8   # facing down
	_own(ghost, sheet)
	_save(ghost, E + "ghost.tscn")

	_save(_node("res://scripts/view/npc_view.gd", "Npc"), E + "npc.tscn")
	_inherit(E + "npc.tscn", "Customer", E + "npc_customer.tscn", {
		"placeholder_color": Color(0.78, 0.33, 0.27)})
	_inherit(E + "npc.tscn", "Shopkeeper", E + "npc_shopkeeper.tscn", {
		"is_guard": true, "kind": &"guard", "placeholder_letter": "K", "placeholder_color": Color(0.25, 0.35, 0.6)})

	_save(_node("res://scripts/view/prop_view.gd", "Prop"), E + "prop.tscn")
	_inherit(E + "prop.tscn", "RecordStack", E + "record_stack.tscn", {
		"fragile": true, "placeholder_letter": "S", "placeholder_color": Color(0.85, 0.75, 0.55)})
	_save(_node("res://scripts/view/door_view.gd", "Door"), E + "door_exit.tscn")

	var wp := Marker2D.new()
	wp.name = "Waypoint"
	wp.set_script(load("res://scripts/view/waypoint.gd"))
	_save(wp, E + "waypoint.tscn")

	# --- room template --------------------------------------------------------
	var room := Node2D.new()
	room.name = "Room"
	room.set_script(load("res://scripts/room/room.gd"))
	var ts: TileSet = load("res://assets/tilesets/shop_tileset.tres")
	for layer_name in ["Floor", "Walls", "Furniture"]:
		var layer := TileMapLayer.new()
		layer.name = layer_name
		layer.tile_set = ts
		_own(room, layer)
	var grid := Node2D.new()
	grid.name = "TileGrid"
	grid.set_script(load("res://scripts/room/tile_grid.gd"))
	_own(room, grid)
	var ents := Node2D.new()
	ents.name = "Entities"
	ents.y_sort_enabled = true
	_own(room, ents)
	var wps := Node2D.new()
	wps.name = "Waypoints"
	_own(room, wps)
	var cam := Camera2D.new()
	cam.name = "Camera2D"
	_own(room, cam)
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	_own(room, hud)
	var label := Label.new()
	label.name = "DebugHud"
	label.set_script(load("res://scripts/room/debug_hud.gd"))
	label.position = Vector2(12, 8)
	_own(room, label, hud)
	_save(room, "res://scenes/rooms/room_base.tscn")
	quit()


func _node(script: String, n_name: String) -> Node2D:
	var n := Node2D.new()
	n.name = n_name
	n.set_script(load(script))
	return n


## Add `child` under `parent` (default: root) and make the scene root own it so it gets saved.
func _own(root: Node, child: Node, parent: Node = null) -> void:
	(parent if parent else root).add_child(child)
	child.owner = root


## An inherited scene (`base_path` + property overrides). Godot only writes the inheritance link
## when the editor creates the scene, so the (tiny) file is written as text.
func _inherit(base_path: String, n_name: String, path: String, props: Dictionary) -> void:
	if ResourceLoader.exists(path) and not force:
		print("skip (exists): ", path)
		return
	var text := '[gd_scene format=3]\n\n[ext_resource type="PackedScene" path="%s" id="1_base"]\n\n' % base_path
	text += '[node name="%s" instance=ExtResource("1_base")]\n' % n_name
	for k in props:
		text += "%s = %s\n" % [k, var_to_str(props[k])]
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()
	print(path, ": OK (inherits ", base_path.get_file(), ")")


func _save(root: Node, path: String) -> void:
	if ResourceLoader.exists(path) and not force:
		print("skip (exists): ", path)
		root.free()
		return
	var ps := PackedScene.new()
	ps.pack(root)
	print(path, ": ", error_string(ResourceSaver.save(ps, path)))
	root.free()
