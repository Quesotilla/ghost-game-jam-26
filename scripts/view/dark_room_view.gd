class_name DarkRoomView
extends Polygon2D
## Darkness over part of a room until a switch is turned on (the theater's breaker). Its colour and
## see-through amount are the polygon's Color. Only a picture: nothing in the rules changes.
## To keep something bright in the dark, give it a higher Z Index than this.

## The switch (node name) that brings the lights up.
@export var lit_by: StringName
@export var fade_time := 1.2

var _lit := false
var _tween: Tween


func _ready() -> void:
	Sim.state_changed.connect(_on_state)


func _on_state(id: StringName, state: Dictionary, duration: float) -> void:
	if id != lit_by or state.get("on", false) == _lit:
		return
	_lit = state.get("on", false)
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0 if _lit else 1.0, fade_time if duration > 0.0 else 0.0)
