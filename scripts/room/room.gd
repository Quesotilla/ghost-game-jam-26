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

## Screen pixels the top bar (TopBar) covers; framed rooms fit in the space under it.
const TOP_BAR_PX := 60.0

const TURN_ACTIONS: Array[StringName] = [
	&"move_up", &"move_down", &"move_left", &"move_right", &"wait", &"interact",
]

## Centre the Camera2D child on the painted tiles and zoom so the room fills the window, also when
## the window changes size. Snaps to whole screen pixels when that costs less than a tenth.
@export var auto_frame_camera := true
## Empty tiles to leave around the room when framing.
@export var frame_margin_tiles := 0.0

@export_group("Hub (the street)")
## The street: its doors lead straight into buildings (no "room cleared" screen), and it
## remembers where everyone was when the ghost comes back.
@export var is_hub := false
## Turns that pass here while the ghost clears a level (people move on). Hub only.
@export var turns_away := 10

@export_group("Follow camera")
## For rooms bigger than the screen: the camera follows the ghost instead of framing the room.
@export var follow_ghost := false
## Zoom so that at least this many pixels of the room fit on screen, top to bottom.
@export var follow_view_height := 300.0
## Where the camera may look, in pixels. Empty = all painted tiles.
@export var follow_bounds := Rect2()
## Keep the ghost this far below the middle of the screen (so you see more of the buildings).
@export var follow_offset := Vector2.ZERO

@export_group("Top bar")
## The goal line in the top bar, e.g. "Get your record back, then out the front door."
@export_multiline var goal := ""
## Show the goal line at all (switch it off if it gives too much away).
@export var show_goal := true

@export_group("Powers")
## A power the ghost gets just by coming in here (it's in his Start Abilities too), e.g.
## "poltergeist". Says so in a box after the opening cutscene, the first time.
@export var new_power: StringName

## A cutscene has the camera: following the ghost stops until it gives it back.
var camera_held := false

var _locked_until := 0.0
var _buffered: StringName = &""
var _ghost: Node2D
var _cam: Camera2D
var _layers: Array[TileMapLayer] = []
var _needs_reframe := false   # the window changed size


func _ready() -> void:
	# The HUD gets hidden in the editor while building (it covers the room); always show it in game.
	var hud := get_node_or_null("HUD") as CanvasLayer
	if hud:
		hud.visible = true
	var layers: Array[TileMapLayer] = []
	for n in find_children("*", "TileMapLayer", true, false):
		layers.append(n)
	_ghost = _find_ghost()
	_place_ghost_at_entry()
	Sim.start_room(layers)
	LevelManager.room_started(self)
	_layers = layers
	_reframe()
	get_viewport().size_changed.connect(func() -> void: _needs_reframe = true)
	var cutscenes := get_node_or_null("Cutscenes")
	if cutscenes:
		cutscenes.start(self)
	_announce_power(cutscenes)


func _announce_power(cutscenes: Node) -> void:
	if new_power == &"" or LevelManager.has_seen("hint_power_" + String(new_power)):
		return
	while cutscenes and cutscenes.is_running():
		await get_tree().process_frame
		if not is_inside_tree():
			return
	Sim.ability_gained.emit(new_power)


## The ghost's node (for cutscenes).
func ghost_node() -> Node2D:
	return _ghost


func camera() -> Camera2D:
	return get_node_or_null("Camera2D") as Camera2D


func _find_ghost() -> Node2D:
	for n in find_children("*", "", true, false):
		if n is GhostView:
			return n
	return null


## Coming in by a door that names a waypoint here: the ghost starts on it.
func _place_ghost_at_entry() -> void:
	var wp_name := LevelManager.take_entry_waypoint()
	if wp_name == &"" or _ghost == null:
		return
	var wp := find_child(String(wp_name), true, false) as Node2D
	if wp is Waypoint:
		_ghost.global_position = wp.global_position
	else:
		push_warning("Room: no waypoint named '%s' to put the ghost on" % wp_name)


func _reframe() -> void:
	_needs_reframe = false
	if follow_ghost:
		_setup_follow_camera(_layers)
	elif auto_frame_camera:
		_frame_camera(_layers)


func _setup_follow_camera(layers: Array[TileMapLayer]) -> void:
	var cams := find_children("*", "Camera2D", true, false)
	if cams.is_empty():
		return
	_cam = cams[0]
	var bounds := follow_bounds
	if not bounds.has_area():
		for layer in layers:
			var used := layer.get_used_rect()
			if used.size == Vector2i.ZERO or layer.tile_set == null:
				continue
			var tile := Vector2(layer.tile_set.tile_size)
			var r := Rect2(layer.to_global(layer.map_to_local(used.position) - tile / 2), Vector2(used.size) * tile)
			bounds = r if not bounds.has_area() else bounds.merge(r)
	_cam.limit_left = int(bounds.position.x)
	_cam.limit_top = int(bounds.position.y)
	_cam.limit_right = int(bounds.end.x)
	_cam.limit_bottom = int(bounds.end.y)
	var z := maxf(1.0, floorf(get_viewport_rect().size.y / follow_view_height))
	_cam.zoom = Vector2(z, z)
	_cam.offset = -follow_offset
	_follow()
	_cam.reset_smoothing()


func _follow() -> void:
	if _cam and _ghost and not camera_held:
		_cam.global_position = _ghost.global_position.round()


## The painted tiles, without the black "off the map" ones around them.
func _room_rect(layer: TileMapLayer) -> Rect2i:
	var out := Rect2i()
	for cell in layer.get_used_cells():
		var source := layer.tile_set.get_source(layer.get_cell_source_id(cell)) as TileSetAtlasSource
		if source and source.texture and source.texture.resource_path.get_file().begins_with("off_map"):
			continue
		var one := Rect2i(cell, Vector2i.ONE)
		out = one if out.size == Vector2i.ZERO else out.merge(one)
	return out


func _frame_camera(layers: Array[TileMapLayer]) -> void:
	var cams := find_children("*", "Camera2D", true, false)
	if cams.is_empty() or layers.is_empty() or layers[0].tile_set == null:
		return
	var cam: Camera2D = cams[0]
	var tile := Vector2(layers[0].tile_set.tile_size)
	var rect := Rect2()
	var first := true
	for layer in layers:
		var used := _room_rect(layer)
		if used.size == Vector2i.ZERO:
			continue
		var r := Rect2(layer.to_global(layer.map_to_local(used.position) - tile / 2), Vector2(used.size) * tile)
		rect = r if first else rect.merge(r)
		first = false
	if first:
		return
	rect = rect.grow(frame_margin_tiles * tile.x)
	var view := get_viewport_rect().size
	view.y -= TOP_BAR_PX   # keep the room clear of the top bar
	cam.global_position = rect.get_center()
	var fit := minf(view.x / rect.size.x, view.y / rect.size.y)
	var window_scale := get_viewport().get_stretch_transform().get_scale().x
	var z := crisp_zoom(fit, window_scale)
	cam.zoom = Vector2(z, z)
	cam.offset = Vector2(0, -TOP_BAR_PX / 2.0 / z)


## `fit` fills the window. If a whole number of screen pixels per art pixel is nearly as big
## (within a tenth), use that: every pixel comes out the same size.
static func crisp_zoom(fit: float, window_scale: float) -> float:
	var whole := floorf(fit * window_scale + 0.001)
	return whole / window_scale if whole >= 1.0 and fit * window_scale / whole < 1.1 else fit


func _exit_tree() -> void:
	Sim.clear()


func _unhandled_input(event: InputEvent) -> void:
	if Dialog.is_busy():
		_buffered = &""
		return   # a text box, cutscene or menu has the keys
	for action: StringName in TURN_ACTIONS + [&"rewind", &"reset"]:
		# Holding a key repeats it, except R: twice in a row means something else (see Sim.reset_room).
		if event.is_action_pressed(action, action != &"reset"):
			get_viewport().set_input_as_handled()
			if _now() < _locked_until:
				_buffered = action
			else:
				_run(action)
			return


func _process(_delta: float) -> void:
	if _needs_reframe and not camera_held:
		_reframe()
	_follow()
	if _buffered != &"" and _now() >= _locked_until and not Dialog.is_busy():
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
