extends Control

const LEVEL_SELECT = preload("res://menus/Level_Select.tscn")

@onready var new_game_button = $MC/VB/PC/MC/VB/NewGameButton
@onready var continue_button = $MC/VB/PC/MC/VB/ContinueButton
@onready var settings_button = $MC/VB/PC/MC/VB/SettingsButton
@onready var credits_button = $MC/VB/PC/MC/VB/CreditsButton

func _ready() -> void:
	new_game_button.pressed.connect(_on_new_game_pressed)
	continue_button.pressed.connect(_on_continue_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	credits_button.pressed.connect(_on_credits_pressed)

	# Check SaveManager for Save File
	var has_save = SaveManager.has_save_file() 
	continue_button.disabled = not has_save
	
	new_game_button.grab_focus()


func _on_new_game_pressed() -> void:
	SaveManager.save_game()
	get_tree().change_scene_to_packed(LEVEL_SELECT)
	pass


func _on_continue_pressed() -> void:
	SaveManager.load_game()
	get_tree().change_scene_to_packed(LEVEL_SELECT)
	pass


func _on_settings_pressed() -> void:
	# open settings menu
	pass


func _on_credits_pressed() -> void:
	# open credits
	pass
