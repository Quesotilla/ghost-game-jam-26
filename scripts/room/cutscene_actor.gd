class_name CutsceneActor
extends Node2D
## A figure that only exists in a cutscene (the band walking into the theater). Not part of the
## Sim: nobody can bump into it. Made by Cutscenes from a "walk" step's actor settings:
##   {"sheet": "res://assets/art/x_4dir_16x24_tile.png"}   a 4x4 sheet (rows up, left, down, right)
##   {"color": "#33395a", "letter": "B"}                   a placeholder circle until there's art

var _sprite: Sprite2D
var _color := Color(0.2, 0.22, 0.35)
var _letter := ""
var _steps := 0


func setup(data: Dictionary) -> void:
	if data.has("color"):
		_color = Color.from_string(String(data.color), _color)
	_letter = String(data.get("letter", ""))
	var path := String(data.get("sheet", ""))
	if path != "" and ResourceLoader.exists(path):
		_sprite = Sprite2D.new()
		_sprite.texture = load(path)
		_sprite.hframes = 4
		_sprite.vframes = 4
		_sprite.position = Vector2(0, -4)
		_sprite.frame = 8
		add_child(_sprite)


## Turn to walk this way (picks the sheet row).
func face(dir: Vector2) -> void:
	if _sprite == null:
		return
	var row := 2
	if absf(dir.x) > absf(dir.y):
		row = 3 if dir.x > 0 else 1
	elif dir.y < 0:
		row = 0
	_sprite.frame_coords = Vector2i(_sprite.frame_coords.x, row)


func _process(_delta: float) -> void:
	if _sprite:
		_sprite.frame_coords.x = int(Time.get_ticks_msec() / 150) % 4


func _draw() -> void:
	if _sprite:
		return
	draw_circle(Vector2.ZERO, 6.0, _color)
	draw_circle(Vector2.ZERO, 6.0, Color(0.1, 0.08, 0.07), false, 1.0)
	if _letter != "":
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(-3, 3), _letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.9, 0.88, 0.8))
