@tool
class_name DoorView
extends PropView
## A door out of the room. The Sim rules for exits aren't built yet; these settings are read
## into the Sim now so rooms can be set up ahead of time.

## Room scene this door leads to (e.g. res://scenes/rooms/street.tscn).
@export_file("*.tscn") var target_room := ""
## Waypoint name in the target room where the ghost appears.
@export var entry_waypoint: StringName
## The ghost can only leave while carrying this item (e.g. "record_a"). Empty = always open.
@export var needs_item: StringName


func _init() -> void:
	super()
	kind = &"exit"
	solid = false
	placeholder_letter = "D"
	placeholder_color = Color(0.3, 0.22, 0.16)


func to_sim() -> Dictionary:
	var d := super()
	d.merge({"target_room": target_room, "entry_waypoint": entry_waypoint, "needs_item": needs_item}, true)
	return d
