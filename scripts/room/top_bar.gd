class_name TopBar
extends PanelContainer
## The bar across the top of every room (lives in room_base's HUD): rewind charges, powers, the
## room's goal (Room.goal, hidden with Room.show_goal off) and the keys.
## Placeholder look in code: a dark strip. Swap the StyleBox for drawn art later.

const INK := Color(0.93, 0.89, 0.8)
const DIM := Color(0.93, 0.89, 0.8, 0.6)
const PIP := 18.0   # px from one rewind dot to the next
const CHARGE := Color(0.55, 0.85, 0.82)

var _rewinds: HBoxContainer
var _rewinds_before: Label
var _rewinds_after: Label
var _pips: Control
var _charges := 0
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
	# The charges are drawn, not typed: the game's font has no dots, and a web build can't borrow
	# them from the computer's fonts.
	_rewinds = HBoxContainer.new()
	_rewinds.add_theme_constant_override(&"separation", 6)
	top.add_child(_rewinds)
	_rewinds_before = _label(20, CHARGE)
	_rewinds.add_child(_rewinds_before)
	_pips = Control.new()
	_pips.draw.connect(_draw_pips)
	_rewinds.add_child(_pips)
	_rewinds_after = _label(20, CHARGE)
	_rewinds.add_child(_rewinds_after)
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
	_rewinds.visible = not Sim.ghost.is_empty()
	if Sim.ghost.is_empty():
		_powers.text = ""
		return
	_charges = Sim.ghost.charges
	var parts := Lines.text("top_bar.rewinds").split("{charges}")
	_rewinds_before.text = parts[0].strip_edges()
	_rewinds_after.text = parts[1].strip_edges() if parts.size() > 1 else ""
	_pips.custom_minimum_size = Vector2(maxi(_charges, Sim.balance.max_charges) * PIP, PIP)
	_pips.queue_redraw()
	var powers: Array = Sim.ghost.get("abilities", []).map(func(a: StringName) -> String: return String(a).capitalize())
	_powers.text = Lines.text("top_bar.powers", {"powers": ", ".join(powers)}) if not powers.is_empty() else ""


## Full = a rewind left, hollow = used up.
func _draw_pips() -> void:
	for i in maxi(_charges, Sim.balance.max_charges):
		var at := Vector2((i + 0.5) * PIP, _pips.size.y / 2.0)
		if i < _charges:
			_pips.draw_circle(at, 7.0, CHARGE)
		else:
			_pips.draw_circle(at, 6.0, CHARGE, false, 2.0)


## The ticket, the cog...: anything the ghost carries that isn't a record (he holds that himself).
func _refresh_held() -> void:
	var held: StringName = Sim.ghost.get("carrying", &"")
	_held.visible = false
	for view in get_tree().get_nodes_in_group(&"item_views"):
		if view.sim_id == held and view.icon:
			_held_icon.texture = view.icon
			_held_name.text = Sim.item_name(held).trim_prefix("the ").capitalize()
			_held.visible = true
