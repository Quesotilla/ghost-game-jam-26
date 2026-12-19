class_name EndingScreen
extends CanvasLayer
## The end of the game: the party picture, shown when the last level is won instead of "Record
## recovered!". The room fades to black, the picture fades in to the last record's song, then the
## words and the buttons. The words are in data/lines.json ("ending"); the picture is
## assets/art/penthouse/ending_384x216.png.

const MENU_CLICK: AudioStream = preload("res://assets/art/SFX/option selected.wav")

## Tests: no waiting.
static var fast := false

@onready var _black: ColorRect = $Black
@onready var _picture: TextureRect = $Picture
@onready var _title: Label = $Title
@onready var _words: Control = $Words
@onready var _line: Label = %Line
@onready var _thanks: Label = %Thanks
@onready var _again: Button = %AgainButton
@onready var _credits_button: Button = %CreditsButton
@onready var _street: Button = %StreetButton
@onready var _menu: Button = %MenuButton
@onready var _credits: Control = $Credits

var _showing := false


func _ready() -> void:
	visible = false
	_credits.visible = false
	_title.text = Lines.text("ending.title")
	_line.text = Lines.text("ending.line")
	_again.text = Lines.text("ending.play_again")
	_credits_button.text = Lines.text("ending.credits")
	_street.text = Lines.text("ending.street")
	_menu.text = Lines.text("ending.main_menu")
	_again.pressed.connect(func() -> void:
		_click()
		close()
		Sim.restart_room())
	_credits_button.pressed.connect(func() -> void:
		_click()
		_credits.visible = true)
	_credits.visibility_changed.connect(func() -> void:
		if _showing and not _credits.visible:
			_credits_button.grab_focus())
	_street.pressed.connect(func() -> void:
		_click()
		close()
		LevelManager.leave_level(true))
	_menu.pressed.connect(func() -> void:
		_click()
		close()
		LevelManager.go_to(LevelManager.MAIN_MENU))


func play() -> void:
	if _showing:
		return
	_showing = true
	Dialog.lock()   # the room and the Escape menu don't get the keys
	_thanks.text = Lines.text("ending.thanks", {"turns": Sim.turn})
	for part: CanvasItem in [_black, _picture, _title, _words]:
		part.modulate.a = 0.0
	_words.visible = false   # no pressing a button that can't be seen yet
	visible = true
	await _fade_in(_black, 0.8)
	if not _showing:
		return
	var song := LevelManager.record_song(LevelManager.current_level_id())
	if song:
		AudioManager.drop_carried()
		AudioManager.play_music.emit(song, 1.0)
	await _fade_in(_picture, 1.8)
	await _fade_in(_title, 0.8)
	_words.visible = true
	_again.grab_focus()
	await _fade_in(_words, 0.8)


func close() -> void:
	if not _showing:
		return
	_showing = false
	visible = false
	_credits.visible = false
	Dialog.unlock()


func _exit_tree() -> void:
	if _showing:
		_showing = false
		Dialog.unlock()


func _fade_in(part: CanvasItem, time: float) -> void:
	var t := create_tween()
	t.tween_property(part, "modulate:a", 1.0, 0.0 if fast else time)
	await t.finished


func _click() -> void:
	AudioManager.play_sfx.emit(MENU_CLICK)
