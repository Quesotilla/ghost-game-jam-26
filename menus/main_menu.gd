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
	AudioManager.play_music.emit(menu_music)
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

	# Check SaveManager for Save File
	var has_save = SaveManager.has_save_file()
	continue_button.disabled = not has_save
	
	new_game_button.grab_focus()


func _on_new_game_pressed() -> void:
	# The shop is the first level. Swap for the hub world once it exists.
	_on_option_sfx_pressed()
	get_tree().change_scene_to_file("res://scenes/rooms/shop.tscn")


func _on_continue_pressed() -> void:
	_on_option_sfx_pressed()
	SaveManager.load_game()
	# get_tree().change_scene_to_packed(HUB_WORLD)
	pass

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
