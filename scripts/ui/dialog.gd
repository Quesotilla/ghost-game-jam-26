extends CanvasLayer
## Game Boy-style thought boxes at the bottom of the screen (autoloaded as Dialog).
##
##   await Dialog.say(["What the heck!", "My records!"])   # one box per line
##   await Dialog.hint("take_item", "Face it and press E to grab it.")   # once per save
##
## The text types out; E (or Enter) shows it all, then goes to the next box. Holding E skips
## quickly through every box. While a box is open, keys don't reach the room.
## Cutscenes and menus also call lock()/unlock() so the room ignores keys in between boxes.
##
## Placeholder look, drawn in code: a dark panel with a light border. To use drawn art later, swap
## the StyleBox in _build() for a StyleBoxTexture of the same size.

signal closed

const CHARS_PER_SEC := 45.0
## Hold E this long to start skipping.
const HOLD_TO_SKIP := 0.35
## Seconds per box while skipping.
const SKIP_STEP := 0.08

const TYPE_SOUND := preload("res://assets/art/SFX/typewriter.mp3")
const CONFIRM_SOUND := preload("res://assets/art/SFX/text box confirm.wav")
## How far the typewriter's pitch can shift up or down, picked again for every box.
## 0.04 = up to 4 % either way. Set to 0.0 to turn the shift off.
const TYPE_PITCH_SHIFT := 0.04

const INK := Color(0.93, 0.89, 0.8)
const PAPER := Color(0.1, 0.09, 0.12, 0.94)
const EDGE := Color(0.55, 0.85, 0.82)

## Tests: finish every box at once without waiting for keys.
var auto_advance := false

var _locks := 0
var _box: PanelContainer
var _label: Label
var _key: Label
var _lines: Array[String] = []
var _open := false
var _typing := false
var _held := 0.0
var _released := true
var _skip_timer := 0.0
var _time := 0.0
var _type_player: AudioStreamPlayer


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_type_player = AudioStreamPlayer.new()
	_type_player.stream = TYPE_SOUND
	_type_player.bus = &"SFX"
	add_child(_type_player)


## True while a box is open, or a cutscene or menu holds a lock: the room ignores keys.
func is_busy() -> bool:
	return _open or _locks > 0


func lock() -> void:
	_locks += 1


func unlock() -> void:
	_locks = maxi(0, _locks - 1)


## Show these lines, one box each, and wait until the player has gone through them all.
func say(lines: Variant) -> void:
	var list: Array[String] = []
	if lines is Array:
		for l in lines:
			list.append(str(l))
	else:
		list.append(str(lines))
	if list.is_empty():
		return
	if _open:
		await closed   # one conversation at a time
	_lines = list
	_open = true
	_released = not Input.is_action_pressed(&"interact")
	_held = 0.0
	_box.visible = true
	_next_line()
	if auto_advance:
		_close()
		return
	await closed


## A one-time hint: shown the first time only (remembered in the save). Returns false if it had
## already been seen.
func hint(key: String, lines: Variant) -> bool:
	if LevelManager.has_seen("hint_" + key):
		return false
	LevelManager.mark_seen("hint_" + key)
	await say(lines)
	return true


func _next_line() -> void:
	if _lines.is_empty():
		_close()
		return
	_label.text = _lines.pop_front()
	_label.visible_ratio = 0.0
	_typing = true
	_time = 0.0
	_key.visible = false
	_start_type_sound()


## Starts somewhere in the first half of the recording, so it sounds different for each box.
## Silent while E is held to skip: the boxes go by too fast.
func _start_type_sound() -> void:
	if auto_advance or _held >= HOLD_TO_SKIP:
		return
	_type_player.pitch_scale = 1.0 + randf_range(-TYPE_PITCH_SHIFT, TYPE_PITCH_SHIFT)
	_type_player.play(randf_range(0.0, TYPE_SOUND.get_length() / 2.0))


## The box's text is all there: stop the typewriter and show the "E".
func _finish_typing() -> void:
	_label.visible_ratio = 1.0
	_typing = false
	_key.visible = true
	_type_player.stop()


func _close() -> void:
	_open = false
	_typing = false
	_type_player.stop()
	_lines.clear()
	_box.visible = false
	closed.emit()


func _advance() -> void:
	if _typing:
		_finish_typing()
	else:
		AudioManager.play_sfx.emit(CONFIRM_SOUND, 1.0, false)
		_next_line()


func _process(delta: float) -> void:
	if not _open:
		return
	if _typing:
		_time += delta
		var n := _label.get_total_character_count()
		_label.visible_ratio = 1.0 if n == 0 else minf(1.0, _time * CHARS_PER_SEC / n)
		if _label.visible_ratio >= 1.0:
			_finish_typing()
	else:
		_key.modulate.a = 0.8 + 0.2 * sin(Time.get_ticks_msec() / 160.0)
	# Holding E skips through everything.
	if Input.is_action_pressed(&"interact"):
		if _released:
			_held += delta
	else:
		_released = true
		_held = 0.0
	if _held >= HOLD_TO_SKIP:
		_skip_timer -= delta
		if _skip_timer <= 0.0:
			_skip_timer = SKIP_STEP
			_finish_typing()
			_next_line()


func _input(event: InputEvent) -> void:
	if not _open or not (event is InputEventKey or event is InputEventJoypadButton):
		return
	get_viewport().set_input_as_handled()   # nothing reaches the room while a box is up
	if event.is_echo() or not event.is_pressed():
		return
	if event.is_action(&"interact") or event.is_action(&"ui_accept"):
		if _released or event.is_action(&"ui_accept"):
			_released = true
			_advance()


func _build() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_box = PanelContainer.new()
	_box.anchor_left = 0.5
	_box.anchor_right = 0.5
	_box.anchor_top = 1.0
	_box.anchor_bottom = 1.0
	_box.offset_left = -360
	_box.offset_right = 360
	_box.offset_top = -150
	_box.offset_bottom = -24
	_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.border_color = EDGE
	style.set_border_width_all(3)
	style.set_corner_radius_all(0)
	style.set_content_margin_all(18)
	style.content_margin_right = 44
	_box.add_theme_stylebox_override(&"panel", style)
	_box.visible = false
	root.add_child(_box)

	_label = Label.new()
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_label.add_theme_font_size_override(&"font_size", 26)
	_label.add_theme_color_override(&"font_color", INK)
	_label.custom_minimum_size = Vector2(0, 84)
	_box.add_child(_label)

	# The "E" in the lower right corner: press it for the next box.
	_key = Label.new()
	_key.text = "E"
	_key.add_theme_font_size_override(&"font_size", 22)
	_key.add_theme_color_override(&"font_color", PAPER)
	var key_style := StyleBoxFlat.new()
	key_style.bg_color = EDGE
	key_style.set_content_margin_all(2)
	key_style.content_margin_left = 7
	key_style.content_margin_right = 7
	_key.add_theme_stylebox_override(&"normal", key_style)
	# In the label's lower right corner, out in the panel's right margin.
	_key.anchor_left = 1.0
	_key.anchor_right = 1.0
	_key.anchor_top = 1.0
	_key.anchor_bottom = 1.0
	_key.offset_left = 12
	_key.offset_right = 36
	_key.offset_top = -28
	_key.offset_bottom = 2
	_key.visible = false
	_label.add_child(_key)
