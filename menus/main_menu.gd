extends Control

@onready var new_game_button = $MC/VB/PC/MC/VB/NewGameButton
@onready var continue_button = $MC/VB/PC/MC/VB/ContinueButton
@onready var collection_button = $MC/VB/PC/MC/VB/CollectionButton
@onready var settings_button = $MC/VB/PC/MC/VB/SettingsButton
@onready var credits_button = $MC/VB/PC/MC/VB/CreditsButton

@onready var settings = $Settings
@onready var credits = $Credits
@onready var collection = $Collection

@export var menu_music: AudioStreamMP3

const MENU_CLICK: AudioStream = preload("res://assets/art/SFX/option selected.wav")
const MENU_HOVER: AudioStream = preload("res://assets/art/SFX/option hover.wav")

func _ready() -> void:
	AudioManager.drop_carried()
	AudioManager.play_music.emit(menu_music)
	# The menu's song comes back when a record ends, or when the collection closes with none on.
	AudioManager.record_ended.connect(_play_menu_music)
	collection.visibility_changed.connect(func() -> void:
		if not collection.visible:
			_play_menu_music())
	settings.visible = false
	credits.visible = false
	collection.visible = false
	new_game_button.pressed.connect(_on_new_game_pressed)
	continue_button.pressed.connect(_on_continue_pressed)
	collection_button.pressed.connect(_on_collection_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	credits_button.pressed.connect(_on_credits_pressed)
	
	new_game_button.mouse_entered.connect(_on_new_game_button_mouse_entered)
	continue_button.mouse_entered.connect(_on_continue_button_mouse_entered)
	collection_button.mouse_entered.connect(_on_collection_button_mouse_entered)
	settings_button.mouse_entered.connect(_on_settings_button_mouse_entered)
	credits_button.mouse_entered.connect(_on_credits_button_mouse_entered)

	# Continue once a level has been cleared (a save with only the volumes doesn't count)
	continue_button.disabled = LevelManager.get_completed_count() == 0
	
	new_game_button.grab_focus()


func _play_menu_music() -> void:
	AudioManager.play_music.emit(menu_music)


func _on_new_game_pressed() -> void:
	# Starts in the record shop (the tutorial); clearing it leads out onto the street.
	_on_option_sfx_pressed()
	LevelManager.new_game()


func _on_continue_pressed() -> void:
	# Progress is loaded at startup: back to the street, outside the last building.
	_on_option_sfx_pressed()
	LevelManager.continue_game()

func _on_collection_pressed() -> void:
	_on_option_sfx_pressed()
	collection.visible = true
	pass

func _on_settings_pressed() -> void:
	_on_option_sfx_pressed()
	settings.visible = true
	pass


func _on_credits_pressed() -> void:
	_on_option_sfx_pressed()
	credits.visible = true
	pass

func _on_option_sfx_pressed() -> void:
	AudioManager.play_sfx.emit(MENU_CLICK)
	
func on_hover_sfx() -> void:
	AudioManager.play_sfx.emit(MENU_HOVER)

func _on_new_game_button_mouse_entered():
	on_hover_sfx()

func _on_continue_button_mouse_entered():
	if not continue_button.disabled:
		on_hover_sfx()

func _on_collection_button_mouse_entered():
	on_hover_sfx()

func _on_settings_button_mouse_entered():
	on_hover_sfx()

func _on_credits_button_mouse_entered():
	on_hover_sfx()
