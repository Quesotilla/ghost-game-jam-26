@tool
class_name NpcView
extends SimObject
## A person. Its route is its Marker2D children, in order (it loops). Put two markers on the
## same tile to make it wait there for a turn. The route is drawn as a line in the editor.
##
## A scripted NPC (the Buyer) sets `script_file` instead: a JSON list of steps (see NpcScript).
##
## Art (optional; without it a coloured circle is drawn): a Sprite2D child named "Sprite", and one
## sheet per look, each 4 columns (walk frames) x 4 rows (facing: up, left, down, right, the same
## order as the ghost). The sheet is swapped by what the Sim says she's doing.

@export var is_guard := false:
	set(v):
		is_guard = v
		kind = &"guard" if v else &"npc"
@export var facing := Vector2i.DOWN
## Steps for a scripted NPC (data/npc_scripts/*.json). Empty = follow the Marker2D route.
@export_file("*.json") var script_file := ""
## Don't walk over to music (guards never do anyway, unless `lured_by_music` is on).
@export var ignores_music := false
## Guards: walk over to music like everyone else (the stagehand who goes to see who's at the piano).
@export var lured_by_music := false
## Guards: a commotion puts him on alert, but he never leaves his post for it. He hurries back to
## his first route marker (or his starting tile) and watches from there. While on alert he ignores music.
@export var holds_post := false
## How far he can see a panic, in tiles (straight lines only). 0 = the same as everyone (Balance).
@export var sight := 0
## Guards: how many turns he spends going to look at a commotion. 0 = the same as everyone (Balance).
@export var alert_turns := 0
## Starts asleep: doesn't move and can't be scared. A MusicView whose `wakes` lists this NPC wakes it
## (Possess the band member's own instrument). Awake, it follows its route or script as usual.
@export var asleep := false
## Guards with Holds Post: once all of these NPCs are awake, his post moves to the `new_post`
## waypoint (the stagehand goes back to the stage when the band is up).
@export var post_when_awake: Array[StringName] = []
@export var new_post: StringName = &""
## Pedestrians (the street): walks this way every turn, e.g. (1, 0) = to the right, instead of a
## route, and loops round to the far side when it walks off the edge of the map.
@export var walk_dir := Vector2i.ZERO

@export_group("Sprite sheets")
## Walking with empty hands.
@export var sheet_walk: Texture2D:
	set(v):
		sheet_walk = v
		_apply_sheet(v)
## Carrying an item that isn't bagged (the unpaid record).
@export var sheet_carry: Texture2D
## Carrying a bagged item.
@export var sheet_carry_bagged: Texture2D
## Fleeing.
@export var sheet_panic: Texture2D
## Asleep (same 4x4 layout, or a single frame: hframes/vframes 1).
@export var sheet_sleep: Texture2D
## Asleep: how far the sprite moves from its usual place, in pixels (a sitter sits higher: (0, -2)).
@export var sleep_offset := Vector2.ZERO
## Panic animation speed (frames per second). Walking moves one frame per tile instead.
@export var panic_fps := 8.0
@export var row_up := 0
@export var row_left := 1
@export var row_down := 2
@export var row_right := 3

var _mood: StringName = &"calm"
var _asleep := false
var _col := 0
var _time := 0.0
var _last_cell := Vector2i(-1, -1)


func _init() -> void:
	kind = &"npc"
	placeholder_color = Color(0.75, 0.45, 0.35)
	placeholder_letter = ""
	placeholder_round = true


func _ready() -> void:
	super()
	_apply_sheet(sheet_walk)
	_update_frame()
	if Engine.is_editor_hint():
		child_order_changed.connect(queue_redraw)
	else:
		for m in _markers():
			m.visible = false


func to_sim() -> Dictionary:
	var d := super()
	d.facing = facing
	d.route = _markers().map(func(m: Marker2D) -> Vector2i: return Sim.pos_to_cell(m.global_position))
	d.merge(NpcScript.load_file(script_file), true)
	if ignores_music:
		d.follows_music = false
	elif lured_by_music:
		d.follows_music = true
	d.holds_post = holds_post
	d.sight = sight
	d.alert_turns = alert_turns
	if walk_dir != Vector2i.ZERO:
		d.walk_dir = walk_dir
		d.facing = walk_dir
	d.asleep = asleep
	if not post_when_awake.is_empty():
		d.post_when_awake = post_when_awake.duplicate()
		d.new_post = new_post
	return d


func show_state(state: Dictionary, duration: float) -> void:
	if state.get("exited", false):
		visible = false
		return
	visible = true
	# Looping round the edge of the map: jump, don't slide across the whole street.
	if global_position.distance_to(Sim.cell_to_pos(state.cell)) > tile_size().x * 1.5:
		duration = 0.0
	super(state, duration)
	_mood = state.mood
	_asleep = state.get("asleep", false)
	facing = state.facing
	if state.cell != _last_cell and _last_cell != Vector2i(-1, -1):
		_col += 1
	_last_cell = state.cell
	var sheet := sheet_walk
	if _asleep and sheet_sleep:
		sheet = sheet_sleep
	elif _mood == &"flee" and sheet_panic:
		sheet = sheet_panic
	elif state.get("carrying", &"") != &"":
		var s := sheet_carry_bagged if state.get("carrying_bagged", false) else sheet_carry
		if s:
			sheet = s
	_apply_sheet(sheet)
	var sprite := _sprite()
	if sprite:
		sprite.offset = sleep_offset if sheet == sheet_sleep else Vector2.ZERO
	_update_frame()
	queue_redraw()


func _sprite() -> Sprite2D:
	return get_node_or_null("Sprite") as Sprite2D


func _apply_sheet(tex: Texture2D) -> void:
	if not is_inside_tree():
		return
	var sprite := _sprite()
	if sprite and tex and sprite.texture != tex:
		sprite.texture = tex


func _update_frame() -> void:
	var sprite := _sprite()
	if sprite == null or sprite.texture == null or sprite.hframes < 2:
		return
	var row := row_down
	match facing:
		Vector2i.UP: row = row_up
		Vector2i.LEFT: row = row_left
		Vector2i.RIGHT: row = row_right
	var col := _col
	if _mood == &"flee" and sheet_panic:
		col = int(_time * panic_fps)
	sprite.frame_coords = Vector2i(col % sprite.hframes, mini(row, sprite.vframes - 1))


func _markers() -> Array:
	return get_children().filter(func(c: Node) -> bool: return c is Marker2D)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()   # keep the route line following dragged markers
		return
	_time += delta
	if _mood == &"flee":
		_update_frame()


func _draw() -> void:
	super()
	if Engine.is_editor_hint():
		var pts: Array = _markers().map(func(m: Marker2D) -> Vector2: return m.position)
		if pts.size() >= 2:
			pts.append(pts[0])
			draw_polyline(PackedVector2Array(pts), Color(1, 0.85, 0.3, 0.8), 1.0)
		return
	var mark: String = "z" if _asleep else {&"flee": "!", &"investigate": "?"}.get(_mood, "")
	if mark != "":
		var s := tile_size()
		var top := -s.y * 0.45
		var sprite := _sprite()
		if sprite and sprite.texture:
			top = sprite.position.y - sprite.texture.get_height() / float(sprite.vframes) / 2.0 - 1.0
		draw_bubble(Vector2(0, top), mark, Color(0.69, 0.23, 0.28) if mark == "!" else BUBBLE_INK)
