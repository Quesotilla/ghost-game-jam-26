@tool
class_name SimObject
extends Node2D
## Base class for anything placed in a room that the Sim tracks (ghost, NPCs, props, doors...).
##
## Build rooms in the editor: drop a SimObject (or a subclass) under the room's Entities node.
## It snaps to the tile grid while you drag it. At runtime it registers itself with the Sim,
## and after that it only DRAWS the state the Sim sends it; it never changes game state.
##
## Subclasses:
##   - add @export settings and put them in to_sim() (starting data for the Sim)
##   - override show_state() to draw extra state (mood, knocked over, facing...)
##
## Placeholder art: until a Sprite2D/AnimatedSprite2D child is added, it draws a coloured
## square with a letter.

## Stable name the Sim uses. Left empty, the node name is used. Must be unique in the room.
@export var sim_id: StringName
## Which rules drive it: "npc", "guard", "prop", ... (see SimWorld._rules).
@export var kind: StringName = &"prop"
## Lower acts earlier in each world turn. Ties are broken by id.
@export var turn_order := 0
@export_group("Placeholder")
@export var placeholder_color := Color(0.55, 0.55, 0.55):
	set(v):
		placeholder_color = v
		queue_redraw()
@export var placeholder_letter := "?":
	set(v):
		placeholder_letter = v
		queue_redraw()
## Draw the placeholder as a circle instead of a square.
@export var placeholder_round := false:
	set(v):
		placeholder_round = v
		queue_redraw()

var _tween: Tween


func _ready() -> void:
	if Engine.is_editor_hint():
		set_notify_transform(true)
		return
	if sim_id == &"":
		sim_id = StringName(name)
	Sim.register(self)
	Sim.state_changed.connect(_on_state_changed)


## Starting data for the Sim. Called once, by Sim.start_room(). Add your exports here.
func to_sim() -> Dictionary:
	return {"cell": Sim.pos_to_cell(global_position), "turn_order": turn_order}


## Draw the Sim's state. duration 0 = snap. Call super() to keep the position tween.
func show_state(state: Dictionary, duration: float) -> void:
	var target := Sim.cell_to_pos(state.cell)
	if _tween:
		_tween.kill()
	if duration <= 0.0 or global_position == target:
		global_position = target
		return
	_tween = create_tween()
	_tween.tween_property(self, "global_position", target, duration)


func _on_state_changed(id: StringName, state: Dictionary, duration: float) -> void:
	if id == sim_id:
		show_state(state, duration)


# ---------------------------------------------------------------- editor helpers

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and Engine.is_editor_hint():
		_snap_to_grid()


func _snap_to_grid() -> void:
	var layer := _find_layer()
	if layer == null:
		return
	var snapped_pos := layer.to_global(layer.map_to_local(layer.local_to_map(layer.to_local(global_position))))
	if not global_position.is_equal_approx(snapped_pos):
		global_position = snapped_pos


## The room's first TileMapLayer, used for snapping and the placeholder size.
func _find_layer() -> TileMapLayer:
	if not is_inside_tree():
		return null
	var root: Node = get_tree().edited_scene_root if Engine.is_editor_hint() else owner
	if root == null:
		return null
	var found := root.find_children("*", "TileMapLayer", true, false)
	return found[0] if not found.is_empty() else null


func tile_size() -> Vector2:
	var layer := _find_layer()
	if layer and layer.tile_set:
		return Vector2(layer.tile_set.tile_size)
	return Vector2(SimWorld.DEFAULT_TILE)


func _has_sprite() -> bool:
	for c in get_children():
		if c is Sprite2D or c is AnimatedSprite2D:
			return true
	return false


func _draw() -> void:
	if _has_sprite():
		return
	var s := tile_size() * 0.8
	if placeholder_round:
		draw_circle(Vector2.ZERO, s.x / 2, placeholder_color)
		draw_circle(Vector2.ZERO, s.x / 2, Color(0.1, 0.08, 0.07), false, 1.0)
	else:
		draw_rect(Rect2(-s / 2, s), placeholder_color)
		draw_rect(Rect2(-s / 2, s), Color(0.1, 0.08, 0.07), false, 1.0)
	var font := ThemeDB.fallback_font
	var fs := int(s.y * 0.6)
	var w := font.get_string_size(placeholder_letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2(-w / 2, fs * 0.35), placeholder_letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.1, 0.08, 0.07))
