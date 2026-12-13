extends SceneTree
## One-off project setup, safe to re-run:
##   godot --headless --path . -s dev/setup_project.gd
## Adds the Sim autoload and the input map, and creates data/balance.tres and the
## placeholder TileSet if they're missing.


func _initialize() -> void:
	ProjectSettings.set_setting("autoload/Sim", "*res://scripts/sim/sim_world.gd")
	_action("move_up", [KEY_W, KEY_UP])
	_action("move_down", [KEY_S, KEY_DOWN])
	_action("move_left", [KEY_A, KEY_LEFT])
	_action("move_right", [KEY_D, KEY_RIGHT])
	_action("wait", [KEY_SPACE])
	_action("rewind", [KEY_Z, KEY_Q])
	_action("reset", [KEY_R])
	_action("interact", [KEY_E])
	ProjectSettings.save()

	if not ResourceLoader.exists("res://data/balance.tres"):
		ResourceSaver.save(Balance.new(), "res://data/balance.tres")

	if not ResourceLoader.exists("res://assets/placeholder/placeholder_tileset.tres"):
		var ts := TileSet.new()
		ts.tile_size = Vector2i(24, 24)
		ts.add_custom_data_layer()
		ts.set_custom_data_layer_name(0, "solid")
		ts.set_custom_data_layer_type(0, TYPE_BOOL)
		var src := TileSetAtlasSource.new()
		src.texture = load("res://assets/placeholder/placeholder_tiles.png")
		src.texture_region_size = Vector2i(24, 24)
		ts.add_source(src, 0)
		for x in 3:
			src.create_tile(Vector2i(x, 0))
		src.get_tile_data(Vector2i(1, 0), 0).set_custom_data("solid", true)   # wall front
		src.get_tile_data(Vector2i(2, 0), 0).set_custom_data("solid", true)   # wall top
		ResourceSaver.save(ts, "res://assets/placeholder/placeholder_tileset.tres")
	print("setup done")
	quit()


func _action(name: String, keys: Array) -> void:
	var events := []
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.device = -1   # all devices, as the editor does
		events.append(e)
	ProjectSettings.set_setting("input/" + name, {"deadzone": 0.2, "events": events})
