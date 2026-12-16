extends Control

@export var scroll_speed: float = 40.0
@export var start_delay: float = 1.0
@export var loop_credits: bool = false

@onready var scrolling: ScrollContainer = $Panel/MC/VB/Scrolling
@onready var back_button: Button = $Panel/MC/VB/Back

var _scroll_accum: float = 0.0
var _delay_timer: float = 0.0
var _is_scrolling: bool = false


func _ready() -> void:
	visibility_changed.connect(_on_visibility_changed)
	back_button.pressed.connect(_on_back_pressed)
	set_process(is_visible_in_tree())


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return

	if not _is_scrolling:
		_delay_timer -= delta
		if _delay_timer <= 0.0:
			_is_scrolling = true
		return

	var v_bar: VScrollBar = scrolling.get_v_scroll_bar()
	var max_scroll: float = v_bar.max_value - v_bar.page
	if max_scroll <= 0.0:
		return

	_scroll_accum += scroll_speed * delta
	var next_pos: float = minf(_scroll_accum, max_scroll)
	scrolling.scroll_vertical = int(next_pos)

	if next_pos >= max_scroll:
		if loop_credits:
			_scroll_accum = 0.0
			scrolling.scroll_vertical = 0
			_delay_timer = start_delay
			_is_scrolling = false
		else:
			_is_scrolling = false


func _on_visibility_changed() -> void:
	var active: bool = is_visible_in_tree()
	set_process(active)

	if active:
		await _reset_to_top()
		_delay_timer = start_delay
		_is_scrolling = start_delay <= 0.0
	else:
		_is_scrolling = false


func _on_back_pressed() -> void:
	visible = false
	await _reset_to_top()


func _reset_to_top() -> void:
	_is_scrolling = false
	_delay_timer = 0.0
	_scroll_accum = 0.0
	await get_tree().process_frame
	scrolling.scroll_vertical = 0
