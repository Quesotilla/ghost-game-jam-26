class_name FootstepsOverlay
extends Node2D
## Shows where every NPC is going: blue footsteps on the tile they'll step onto next turn (if the
## ghost just waits), red footsteps on the tile they came from. Lives in room_base.tscn, between
## the tile layers and Entities, so it draws on the floor under everyone.
##
## Sheets: one row of frames (a pulse), footsteps pointing the way `art_facing` says; they're
## rotated to the direction of the step. An NPC that stays put gets no footsteps.

@export var next_sheet: Texture2D = preload("res://assets/art/Blue_Footsteps-Sheet.png")
@export var last_sheet: Texture2D = preload("res://assets/art/Red_Footsteps-Sheet.png")
@export var frames := 4
@export var fps := 4.0
## Which way the footsteps point in the art. If they show backwards in the game, flip this.
@export var art_facing := Vector2i.RIGHT
## Show the red "last step" marks too.
@export var show_last := true

## Each mark: [cell, direction, sheet]
var _marks: Array = []
var _time := 0.0


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	Sim.room_started.connect(_refresh)
	Sim.turn_finished.connect(_refresh.unbind(1))
	Sim.rewound.connect(_refresh.unbind(1))
	Sim.room_reset.connect(_refresh)
	Sim.room_won.connect(_clear.unbind(1))
	Sim.room_lost.connect(_clear.unbind(1))


func _clear() -> void:
	_marks.clear()
	queue_redraw()


func _refresh() -> void:
	_marks.clear()
	var next := Sim.preview_next()
	var last := Sim.previous_cells() if show_last else {}
	for id in Sim.order:
		var e: Dictionary = Sim.entities[id]
		if not e.has("mood") or e.get("exited", false):
			continue
		var here: Vector2i = e.cell
		if next.has(id) and next[id] != here:
			_marks.append([next[id], next[id] - here, next_sheet])
		if last.has(id) and last[id] != here:
			_marks.append([last[id], here - last[id], last_sheet])
	queue_redraw()


func _process(delta: float) -> void:
	if _marks.is_empty():
		return
	_time += delta
	queue_redraw()


func _draw() -> void:
	var frame := int(_time * fps) % maxi(frames, 1)
	for m in _marks:
		var sheet: Texture2D = m[2]
		if sheet == null:
			continue
		var fw := sheet.get_width() / float(frames)
		var fh := float(sheet.get_height())
		var pos := to_local(Sim.cell_to_pos(m[0]))
		draw_set_transform(pos, _angle(m[1]) - _angle(art_facing))
		draw_texture_rect_region(sheet, Rect2(-fw / 2, -fh / 2, fw, fh), Rect2(fw * frame, 0, fw, fh))
	draw_set_transform(Vector2.ZERO)


## Angle of a direction, 0 = up, clockwise. A step of more than one tile (rare) uses its main
## direction.
static func _angle(dir: Vector2i) -> float:
	if absi(dir.x) > absi(dir.y):
		return PI / 2 if dir.x > 0 else -PI / 2
	return PI if dir.y > 0 else 0.0
