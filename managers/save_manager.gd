extends Node
## One small JSON save file (autoloaded as SaveManager, before LevelManager and AudioManager).
##
## Any node in the "persist" group with save() -> Dictionary and load_data(data) is saved, under
## its node name. Autoloads read their part at startup with SaveManager.section(name).
##
## Web (itch.io): user:// is the browser's IndexedDB there. Godot copies a file to it when the
## file is closed, so save_game() closes the file straight away; a save is never left waiting.
## Save at fixed moments (a level cleared, settings closed), not every frame: there's no
## warning before a browser tab is closed. A browser that blocks site storage (some private
## modes) loses the save when the tab closes, and the game still runs.

const SAVE_PATH := "user://save.json"
const VERSION := 1

## Where it's written. The tests point this at a throwaway file so they never touch a real save.
var save_path := SAVE_PATH

var _data: Dictionary = {}


func _ready() -> void:
	_data = _read()


func has_save_file() -> bool:
	return FileAccess.file_exists(save_path)


## The saved data of one node (by name), or {} if there's none.
func section(node_name: String) -> Dictionary:
	var nodes: Variant = _data.get("persisted_nodes", {})
	if nodes is Dictionary and nodes.get(node_name) is Dictionary:
		return nodes[node_name]
	return {}


func save_game() -> void:
	var persisted_nodes_data: Dictionary = section_all()
	for node in get_tree().get_nodes_in_group("persist"):
		if node.has_method("save"):
			persisted_nodes_data[node.name] = node.save()
	_data = {"version": VERSION, "persisted_nodes": persisted_nodes_data}
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_warning("SaveManager: can't write %s (%s)" % [save_path, error_string(FileAccess.get_open_error())])
		return
	file.store_string(JSON.stringify(_data, "\t"))
	file.close()   # on the web this is what copies it into the browser's storage


## Read the file again and hand each "persist" node its part.
func load_game() -> void:
	_data = _read()
	for node in get_tree().get_nodes_in_group("persist"):
		if node.has_method("load_data"):
			var part := section(node.name)
			if not part.is_empty():
				node.load_data(part)


## Everything saved so far (so nodes that aren't loaded right now keep their data).
func section_all() -> Dictionary:
	var nodes: Variant = _data.get("persisted_nodes", {})
	return nodes.duplicate(true) if nodes is Dictionary else {}


func _read() -> Dictionary:
	if not has_save_file():
		return {}
	var text := FileAccess.get_file_as_string(save_path)
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		push_warning("SaveManager: %s isn't valid JSON; starting without it" % save_path)
		return {}
	return parsed
