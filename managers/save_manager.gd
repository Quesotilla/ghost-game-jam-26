extends Node

const SAVE_PATH = "user://save.json"

func has_save_file() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func save_game() -> void:
	var save_data: Dictionary = {}
	var persisted_nodes_data: Dictionary = {}
	
	# Loop through ANY node in the "persist" group regardless of what it is
	var persist_nodes = get_tree().get_nodes_in_group("persist")
	for node in persist_nodes:
		if node.has_method("save"):
			# Use node.name as the dictionary key for its data
			persisted_nodes_data[node.name] = node.save()
			
	save_data["persisted_nodes"] = persisted_nodes_data
	
	# Write to disk
	var file = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		var json_string = JSON.stringify(save_data, "\t")
		file.store_string(json_string)
		print("Game saved successfully!")

func load_game() -> void:
	if not has_save_file():
		print("No save file found.")
		return
		
	var file = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not file:
		return
		
	var json = JSON.new()
	var error = json.parse(file.get_as_text())
	if error != OK:
		print("Error parsing save file JSON.")
		return
		
	var save_data = json.get_data()
	
	if save_data.has("persisted_nodes"):
		var persisted_nodes_data = save_data["persisted_nodes"]
		var persist_nodes = get_tree().get_nodes_in_group("persist")
		
		# Distribute data back to any matching persistent node
		for node in persist_nodes:
			if persisted_nodes_data.has(node.name) and node.has_method("load_data"):
				node.load_data(persisted_nodes_data[node.name])
				
	print("Game loaded successfully!")
