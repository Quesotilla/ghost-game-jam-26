extends Control

@export var scroll_speed: float = 40.0
@export var start_delay: float = 1.0
@export var loop_credits: bool = false

@onready var credits: RichTextLabel = $Panel/MC/VB/Scrolling/CreditsLabel
@onready var back_button: Button = $Panel/MC/VB/Back

var _scroll_accum: float = 0.0
var _delay_timer: float = 0.0
var _is_scrolling: bool = false

const MENU_CLICK: AudioStream = preload("res://assets/art/SFX/option selected.wav")
const MENU_HOVER: AudioStream = preload("res://assets/art/SFX/option hover.wav")

func _ready() -> void:
	visibility_changed.connect(_on_visibility_changed)
	back_button.pressed.connect(_on_back_pressed)
	back_button.mouse_entered.connect(_on_back_mouse_entered)
	set_process(is_visible_in_tree())

func _on_back_mouse_entered() -> void:
	on_hover_sfx()

func on_hover_sfx() -> void:
	AudioManager.play_sfx.emit(MENU_HOVER)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return

	if not _is_scrolling:
		_delay_timer -= delta
		if _delay_timer <= 0.0:
			_is_scrolling = true
		return

	var v_bar: VScrollBar = credits.get_v_scroll_bar()
	if v_bar == null:
		return

	var max_scroll: float = v_bar.max_value - v_bar.page
	if max_scroll <= 0.0:
		return

	_scroll_accum += scroll_speed * delta
	var next_pos: float = minf(_scroll_accum, max_scroll)
	v_bar.value = next_pos

	if next_pos >= max_scroll:
		if loop_credits:
			_scroll_accum = 0.0
			v_bar.value = 0.0
			_delay_timer = start_delay
			_is_scrolling = false
		else:
			visible = false
			await _reset_to_top()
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
	_on_option_sfx_pressed()

func _on_option_sfx_pressed() -> void:
	AudioManager.play_sfx.emit(MENU_CLICK)

func _reset_to_top() -> void:
	_is_scrolling = false
	_delay_timer = 0.0
	_scroll_accum = 0.0
	await get_tree().process_frame
	var v_bar: VScrollBar = credits.get_v_scroll_bar()
	if v_bar != null:
		v_bar.value = 0.0
