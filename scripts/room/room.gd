class_name Room
extends Node2D
## Put this on the root of every room scene.
##
## Children are ready before their parent, so when this _ready() runs every SimObject in the
## room has already registered. Then it starts the Sim with all of the room's TileMapLayers
## (paint walls with tiles whose custom data "solid" is true).
##
## It also turns key presses into Sim actions, with a short lock while things animate and one
## buffered key so holding or tapping fast feels smooth, and frames the camera on the room.
##
## New rooms: inherit scenes/rooms/room_base.tscn (Scene > New Inherited Scene) instead of
## building one from scratch.

const TURN_ACTIONS: Array[StringName] = [
	&"move_up", &"move_down", &"move_left", &"move_right", &"wait", &"interact",
]

## Centre the Camera2D child on the painted tiles and zoom (whole numbers, so pixels stay
## crisp) to fit the room in the window.
@export var auto_frame_camera := true
## Empty tiles to leave around the room when framing.
@export var frame_margin_tiles := 0.5

var _locked_until := 0.0
var _buffered: StringName = &""


func _ready() -> void:
	var layers: Array[TileMapLayer] = []
	for n in find_children("*", "TileMapLayer", true, false):
		layers.append(n)
	Sim.start_room(layers)
	if auto_frame_camera:
		_frame_camera(layers)


func _frame_camera(layers: Array[TileMapLayer]) -> void:
	var cams := find_children("*", "Camera2D", true, false)
	if cams.is_empty() or layers.is_empty() or layers[0].tile_set == null:
		return
	var cam: Camera2D = cams[0]
	var tile := Vector2(layers[0].tile_set.tile_size)
	var rect := Rect2()
	var first := true
	for layer in layers:
		var used := layer.get_used_rect()
		if used.size == Vector2i.ZERO:
			continue
		var r := Rect2(layer.to_global(layer.map_to_local(used.position) - tile / 2), Vector2(used.size) * tile)
		rect = r if first else rect.merge(r)
		first = false
	if first:
		return
	rect = rect.grow(frame_margin_tiles * tile.x)
	var view := get_viewport_rect().size
	cam.global_position = rect.get_center()
	var z := maxf(1.0, floorf(minf(view.x / rect.size.x, view.y / rect.size.y)))
	cam.zoom = Vector2(z, z)


func _exit_tree() -> void:
	Sim.clear()


func _unhandled_input(event: InputEvent) -> void:
	for action: StringName in TURN_ACTIONS + [&"rewind", &"reset"]:
		if event.is_action_pressed(action, true):
			get_viewport().set_input_as_handled()
			if _now() < _locked_until:
				_buffered = action
			else:
				_run(action)
			return


func _process(_delta: float) -> void:
	if _buffered != &"" and _now() >= _locked_until:
		var action := _buffered
		_buffered = &""
		_run(action)


func _run(action: StringName) -> void:
	match action:
		&"rewind":
			Sim.rewind()
			_locked_until = _now() + SimWorld.REWIND_TIME
		&"reset":
			Sim.reset_room()
			_locked_until = _now() + SimWorld.REWIND_TIME
		_:
			if Sim.do_turn(action):
				_locked_until = _now() + SimWorld.STEP_TIME


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
