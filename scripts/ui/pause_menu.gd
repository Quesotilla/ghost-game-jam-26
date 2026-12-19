class_name PauseMenu
extends Control
## The Escape menu in every room (lives in room_base's HUD): Resume, Collection, Help, Sound,
## Save, Main menu.
## Nothing in the room moves while it's open (the game is turn-based; keys are just ignored).
##
## Help: the rules, and for each level the ghost has been inside, a nudge and a "Show the answer"
## button. The text is in data/help.json.

const HELP_PATH := "res://data/help.json"
const THEME := preload("res://assets/theme/menu_theme.tres")
const SETTINGS := preload("res://menus/settings.tscn")
const COLLECTION := preload("res://menus/collection.tscn")
const INK := Color(0.93, 0.89, 0.8)

var _main: VBoxContainer
var _help: VBoxContainer
var _level_box: VBoxContainer
var _help_title: Label
var _rules: Label
var _level_text: Label
var _answer_button: Button
var _answer: Label
var _saved: Label
var _settings: Control
var _center: CenterContainer
var _collection: Control   # only exists while it's open
var _resume: Button
var _leave: Button     # only shown in a level that has been beaten
var _restart: Button   # only shown when there's a checkpoint; otherwise R does the same
var _help_data: Dictionary = {}
var _open := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = THEME
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(HELP_PATH)) \
		if FileAccess.file_exists(HELP_PATH) else null
	_help_data = data if data is Dictionary else {}
	_build()


func is_open() -> bool:
	return _open


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and not event.is_echo():
		if _open:
			if _collection:
				_close_collection()
			elif _settings.visible:
				_settings.visible = false
			elif _help.visible:
				_help_back()
			else:
				close()
		elif not Dialog.is_busy():
			open()
		get_viewport().set_input_as_handled()
	elif _open and event is InputEventKey:
		# Keys that aren't for the menu's buttons don't reach the room.
		if not (event.is_action(&"ui_accept") or event.is_action(&"ui_up") or event.is_action(&"ui_down")
				or event.is_action(&"ui_left") or event.is_action(&"ui_right") or event.is_action(&"ui_focus_next")):
			get_viewport().set_input_as_handled()


func open() -> void:
	_open = true
	visible = true
	Dialog.lock()
	_show_main()


func close() -> void:
	if not _open:
		return
	_open = false
	visible = false
	_settings.visible = false
	_close_collection()
	Dialog.unlock()


func _exit_tree() -> void:
	if _open:
		Dialog.unlock()


func _show_main() -> void:
	_main.visible = true
	_help.visible = false
	_saved.text = ""
	_restart.visible = Sim.has_checkpoint()
	_leave.visible = LevelManager.is_cleared(LevelManager.current_level_id())
	_resume.grab_focus.call_deferred()


## The record collection. A record left on its player keeps playing after it closes.
func _open_collection() -> void:
	_center.visible = false   # so the arrow keys can't reach the buttons behind it
	_collection = COLLECTION.instantiate()
	add_child(_collection)
	_collection.back_button.pressed.connect(_close_collection)
	_collection.back_button.grab_focus.call_deferred()


func _close_collection() -> void:
	if _collection == null:
		return
	_collection.queue_free()
	_collection = null
	_center.visible = true
	_show_main()
	# The room's music comes back, unless a record is still on.
	var audio := owner.get_node_or_null("RoomAudio") as RoomAudio if owner else null
	if audio and is_inside_tree():
		audio.refresh_music()


func _show_help() -> void:
	_main.visible = false
	_help.visible = true
	_help_title.text = "How it works"
	_rules.visible = true
	_level_box.visible = true
	for c in _level_box.get_children():
		c.queue_free()
	var levels: Dictionary = _help_data.get("levels", {})
	for id in LevelManager.LEVELS:
		if not LevelManager.visited.has(id) or not levels.has(id):
			continue
		var b := Button.new()
		b.text = levels[id].get("name", id)
		b.pressed.connect(_show_level.bind(id))
		_level_box.add_child(b)
	_level_text.text = "Pick a place for a nudge." if _level_box.get_child_count() > 0 else ""
	_answer_button.visible = false
	_answer.text = ""


func _show_level(id: String) -> void:
	var level: Dictionary = _help_data.get("levels", {}).get(id, {})
	# A page of its own: with the rules above it, the answer ran off the screen.
	_help_title.text = level.get("name", id)
	_rules.visible = false
	_level_box.visible = false
	_level_text.text = level.get("nudge", "")
	_answer.text = ""
	var answer := _as_text(level.get("answer", ""))
	_answer_button.visible = answer != ""
	_answer_button.set_meta(&"answer", answer)


## Back from a level's page to the rules, and from the rules to the menu.
func _help_back() -> void:
	if _level_box.visible:
		_show_main()
	else:
		_show_help()


## A list in help.json becomes one bullet per line; plain text stays as it is.
func _as_text(value: Variant) -> String:
	if value is Array:
		return "\n".join(value.map(func(line: Variant) -> String: return "- " + str(line)))
	return str(value)


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.04, 0.07, 0.75)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_center = CenterContainer.new()
	_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_center)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.09, 0.12, 0.96)
	style.border_color = Color(0.55, 0.85, 0.82)
	style.set_border_width_all(3)
	style.set_content_margin_all(24)
	panel.add_theme_stylebox_override(&"panel", style)
	panel.custom_minimum_size = Vector2(520, 0)
	_center.add_child(panel)
	var stack := VBoxContainer.new()
	panel.add_child(stack)

	_main = VBoxContainer.new()
	_main.add_theme_constant_override(&"separation", 10)
	stack.add_child(_main)
	_main.add_child(_title("Paused"))
	_button(_main, "Main menu", func() -> void:
		close()
		LevelManager.go_to(LevelManager.MAIN_MENU))
	_restart = _button(_main, "Restart level", func() -> void:
		close()
		Sim.restart_room())
	_leave = _button(_main, "Back to the street", func() -> void:
		close()
		LevelManager.leave_level(true))
	_button(_main, "Collection", _open_collection)
	_button(_main, "Help", _show_help)
	_button(_main, "Sound", func() -> void: _settings.visible = true)
	_button(_main, "Save", func() -> void:
		SaveManager.save_game()
		_saved.text = "Progress saved.")
	_resume = _button(_main, "Resume", close)
	_saved = _text(18)
	
	_saved.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_main.add_child(_saved)

	_help = VBoxContainer.new()
	_help.add_theme_constant_override(&"separation", 10)
	_help.custom_minimum_size = Vector2(640, 0)
	stack.add_child(_help)
	_help_title = _title("How it works")
	_help.add_child(_help_title)
	_rules = _text(18)
	_rules.text = _as_text(_help_data.get("rules", []))
	_help.add_child(_rules)
	_level_box = VBoxContainer.new()
	_help.add_child(_level_box)
	_level_text = _text(18)
	_help.add_child(_level_text)
	_answer_button = Button.new()
	_answer_button.text = "Show the answer"
	_answer_button.pressed.connect(func() -> void:
		_answer.text = str(_answer_button.get_meta(&"answer", ""))
		_answer_button.visible = false)
	_help.add_child(_answer_button)
	_answer = _text(18)
	_help.add_child(_answer)
	_button(_help, "Back", _help_back)

	_settings = SETTINGS.instantiate()
	_settings.visible = false
	add_child(_settings)


func _title(t: String) -> Label:
	var l := _text(30)
	l.text = t
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _text(size: int) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", INK)
	return l


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	parent.add_child(b)
	return b
