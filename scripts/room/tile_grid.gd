@tool
class_name TileGrid
extends Node2D
## Thin lines between walkable floor tiles so players can count moves.
##
## The width is in REAL screen pixels: it stays the same thickness however far the camera is
## zoomed or the window is stretched. Put it in a room above the tile layers and below Entities.
## It reads the room's TileMapLayers (sibling nodes) and skips solid tiles (walls, counters).

## Line thickness in screen pixels. 1 = Godot's hairline: always exactly one physical screen
## pixel, much thinner than an art pixel at any zoom.
@export_range(1.0, 6.0, 0.5) var line_px := 1.0:
	set(v):
		line_px = v
		queue_redraw()
@export var color := Color(1.0, 1.0, 1.0, 0.5):
	set(v):
		color = v
		queue_redraw()
## Also draw the outline where floor meets walls, counters or the room's edge.
@export var draw_border := false:
	set(v):
		draw_border = v
		_rebuild()
@export var show_in_editor := true:
	set(v):
		show_in_editor = v
		queue_redraw()

var _segments := PackedVector2Array()
var _last_scale := 0.0


func _ready() -> void:
	for layer in _layers():
		if not layer.changed.is_connected(_rebuild):
			layer.changed.connect(_rebuild)
	_rebuild()


func _process(_delta: float) -> void:
	var s := _screen_scale()
	if not is_equal_approx(s, _last_scale):
		_last_scale = s
		queue_redraw()


func _layers() -> Array[TileMapLayer]:
	var out: Array[TileMapLayer] = []
	if get_parent():
		for n in get_parent().find_children("*", "TileMapLayer", true, false):
			out.append(n)
	return out


func _rebuild() -> void:
	_segments.clear()
	var layers := _layers()
	if layers.is_empty() or layers[0].tile_set == null:
		queue_redraw()
		return
	var grid := SimGrid.new()
	grid.build(layers)
	var ref := layers[0]
	var half := Vector2(ref.tile_set.tile_size) / 2.0
	for cell: Vector2i in grid.floor_cells:
		if grid.is_solid(cell):
			continue
		var c := to_local(ref.to_global(ref.map_to_local(cell)))
		var tl := c - half
		var tr := c + Vector2(half.x, -half.y)
		var bl := c + Vector2(-half.x, half.y)
		var br := c + half
		# Each shared edge once: right and bottom. Borders: all four sides facing non-floor.
		if not grid.is_solid(cell + Vector2i.RIGHT) or draw_border:
			_segments.append_array([tr, br])
		if not grid.is_solid(cell + Vector2i.DOWN) or draw_border:
			_segments.append_array([bl, br])
		if draw_border and grid.is_solid(cell + Vector2i.LEFT):
			_segments.append_array([tl, bl])
		if draw_border and grid.is_solid(cell + Vector2i.UP):
			_segments.append_array([tl, tr])
	queue_redraw()


## Screen pixels per world unit: camera zoom times the window stretch.
func _screen_scale() -> float:
	if not is_inside_tree():
		return 1.0
	var s := get_global_transform_with_canvas().get_scale().x
	if not Engine.is_editor_hint():
		s *= get_viewport().get_final_transform().get_scale().x
	return maxf(s, 0.001)


func _draw() -> void:
	if _segments.is_empty() or (Engine.is_editor_hint() and not show_in_editor):
		return
	# Width -1 draws a hairline (one physical pixel, ignores zoom); otherwise scale to screen px.
	var width := -1.0 if line_px <= 1.0 else line_px / _screen_scale()
	draw_multiline(_segments, color, width)
