@tool
class_name CurtainView
extends Node2D
## The stage curtains: drawn over the stage, closed until a switch opens them. They close again
## when the room is won (the curtain call), and the end screen waits for that.
## Only a picture: to block the stage, use gates. Its position is the top-left corner.

## The switch (node name) that opens them.
@export var opens_with: StringName
## How much they cover, in tiles.
@export var size_tiles := Vector2i(19, 4):
	set(v):
		size_tiles = v
		queue_redraw()
## Width left hanging at each side when open, in pixels.
@export var open_width := 16.0
@export var open_time := 1.2
@export var close_time := 1.2

const CLOTH := preload("res://assets/art/theater_curtains.png")
const HEM := 8   # px of the cloth's top and bottom edge; the part between repeats

## 0 = closed, 1 = open.
var openness := 0.0:
	set(v):
		openness = v
		queue_redraw()
var _open := false
var _tween: Tween


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	add_to_group(&"curtains")
	Sim.state_changed.connect(_on_state)
	Sim.room_won.connect(func(_d: StringName) -> void: _slide(0.0, close_time))
	Sim.room_reset.connect(_snap)
	Sim.room_started.connect(_snap)


func _on_state(id: StringName, state: Dictionary, duration: float) -> void:
	if id != opens_with or state.get("on", false) == _open:
		return
	_open = state.get("on", false)
	_slide(1.0 if _open else 0.0, open_time if duration > 0.0 else 0.0)


## After a reset or Play again: straight to what the switch says.
func _snap() -> void:
	_open = Sim.entities.get(opens_with, {}).get("on", false)
	_slide(1.0 if _open else 0.0, 0.0)


func _slide(to: float, time: float) -> void:
	if _tween:
		_tween.kill()
	if time <= 0.0:
		openness = to
		return
	_tween = create_tween()
	_tween.tween_property(self, "openness", to, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _draw() -> void:
	var full := Vector2(size_tiles) * 16.0
	var w := roundf(lerpf(full.x / 2.0, open_width, openness))
	_panel(0.0, w, full.y)
	_panel(full.x - w, w, full.y)


## One curtain, built from the cloth picture: top edge, repeated middle, bottom edge.
func _panel(x: float, w: float, h: float) -> void:
	var cloth := Vector2(CLOTH.get_size())
	var done := 0.0
	while done < w:
		var cw := minf(cloth.x, w - done)
		draw_texture_rect_region(CLOTH, Rect2(x + done, 0, cw, HEM), Rect2(0, 0, cw, HEM))
		var y := float(HEM)
		while y < h - HEM:
			var ch := minf(cloth.y - HEM * 2.0, h - HEM - y)
			draw_texture_rect_region(CLOTH, Rect2(x + done, y, cw, ch), Rect2(0, HEM, cw, ch))
			y += ch
		draw_texture_rect_region(CLOTH, Rect2(x + done, h - HEM, cw, HEM), Rect2(0, cloth.y - HEM, cw, HEM))
		done += cw
