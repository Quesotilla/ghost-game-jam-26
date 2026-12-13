class_name Room
extends Node2D
## Put this on the root of every room scene.
##
## Children are ready before their parent, so when this _ready() runs every SimObject in the
## room has already registered. Then it starts the Sim with all of the room's TileMapLayers
## (paint walls with tiles whose custom data "solid" is true).
##
## It also turns key presses into Sim actions, with a short lock while things animate and one
## buffered key so holding or tapping fast feels smooth.

const TURN_ACTIONS: Array[StringName] = [
	&"move_up", &"move_down", &"move_left", &"move_right", &"wait", &"interact",
]

var _locked_until := 0.0
var _buffered: StringName = &""


func _ready() -> void:
	var layers: Array[TileMapLayer] = []
	for n in find_children("*", "TileMapLayer", true, false):
		layers.append(n)
	Sim.start_room(layers)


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
