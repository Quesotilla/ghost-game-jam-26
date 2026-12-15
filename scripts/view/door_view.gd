@tool
class_name DoorView
extends PropView
## A door out of the room. The ghost leaves by stepping onto it, if he carries `needs_item`.
##
## Art (optional): a Sprite2D child named "Sprite" with 2 frames in a row: closed, open.
## It shows open while the ghost is allowed through (he holds the item, or none is needed).

## Room scene this door leads to (e.g. res://scenes/rooms/street.tscn).
@export_file("*.tscn") var target_room := ""
## Waypoint name in the target room where the ghost appears.
@export var entry_waypoint: StringName
## The ghost can only leave while carrying this item (e.g. "RecordA"). Empty = always open.
@export var needs_item: StringName


func _init() -> void:
	super()
	kind = &"exit"
	solid = false
	placeholder_letter = "D"
	placeholder_color = Color(0.3, 0.22, 0.16)


func _ready() -> void:
	super()
	if not Engine.is_editor_hint():
		Sim.state_changed.connect(_on_any_state)
		Sim.room_started.connect(_update_open)


func to_sim() -> Dictionary:
	var d := super()
	d.merge({"target_room": target_room, "entry_waypoint": entry_waypoint, "needs_item": needs_item}, true)
	return d


func show_state(state: Dictionary, duration: float) -> void:
	super(state, duration)
	_update_open()


func _on_any_state(id: StringName, _state: Dictionary, _duration: float) -> void:
	if id == SimWorld.GHOST_ID:
		_update_open()


func _update_open() -> void:
	var sprite := get_node_or_null("Sprite") as Sprite2D
	if sprite == null or sprite.hframes < 2:
		return
	var open: bool = needs_item == &"" or Sim.ghost.get("carrying", &"") == needs_item
	sprite.frame = 1 if open else 0
