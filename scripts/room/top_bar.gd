class_name TopBar
extends PanelContainer
## The bar across the top of every room (lives in room_base's HUD): rewind charges, powers, the
## room's goal (Room.goal, hidden with Room.show_goal off) and the keys.
## Placeholder look in code: a dark strip. Swap the StyleBox for drawn art later.

const INK := Color(0.93, 0.89, 0.8)
const DIM := Color(0.93, 0.89, 0.8, 0.6)
const CHARGE := Color(0.55, 0.85, 0.82)

var _rewinds: Label
var _powers: Label
var _goal: Label
var _held: HBoxContainer
var _held_icon: TextureRect
var _held_name: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.09, 0.12, 0.9)
	style.border_color = Color(0.55, 0.85, 0.82, 0.5)
	style.border_width_bottom = 2
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	add_theme_stylebox_override(&"panel", style)

	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 2)
	add_child(rows)
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 24)
	rows.add_child(top)
	_rewinds = _label(20, CHARGE)
	top.add_child(_rewinds)
	_held = HBoxContainer.new()
	_held.add_theme_constant_override(&"separation", 8)
	_held.visible = false
	top.add_child(_held)
	_held_icon = TextureRect.new()
	_held_icon.custom_minimum_size = Vector2(32, 0)
	_held_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_held_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_held_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_held.add_child(_held_icon)
	_held_name = _label(18, INK)
	_held.add_child(_held_name)
	_goal = _label(20, INK)
	_goal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_goal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_goal.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(_goal)
	_powers = _label(18, DIM)
	top.add_child(_powers)
	var keys := _label(15, DIM)
	keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keys.text = Lines.text("top_bar.keys")
	rows.add_child(keys)

	Sim.room_started.connect(_refresh)
	Sim.turn_finished.connect(_refresh.unbind(1))
	Sim.rewound.connect(_refresh.unbind(1))
	Sim.room_reset.connect(_refresh)
	Sim.ability_gained.connect(_refresh.unbind(1))
	_refresh()


func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	return l


func _refresh() -> void:
	var room := get_tree().current_scene as Room
	if room == null:
		room = owner as Room
	_goal.text = room.goal if room and room.show_goal else ""
	_refresh_held()
	if Sim.ghost.is_empty():
		_rewinds.text = ""
		_powers.text = ""
		return
	var n: int = Sim.ghost.charges
	_rewinds.text = Lines.text("top_bar.rewinds",
		{"charges": "●".repeat(n) + "○".repeat(maxi(0, Sim.balance.max_charges - n))})
	var powers: Array = Sim.ghost.get("abilities", []).map(func(a: StringName) -> String: return String(a).capitalize())
	_powers.text = Lines.text("top_bar.powers", {"powers": ", ".join(powers)}) if not powers.is_empty() else ""


## The ticket, the cog...: anything the ghost carries that isn't a record (he holds that himself).
func _refresh_held() -> void:
	var held: StringName = Sim.ghost.get("carrying", &"")
	_held.visible = false
	for view in get_tree().get_nodes_in_group(&"item_views"):
		if view.sim_id == held and view.icon:
			_held_icon.texture = view.icon
			_held_name.text = Sim.item_name(held).trim_prefix("the ").capitalize()
			_held.visible = true
