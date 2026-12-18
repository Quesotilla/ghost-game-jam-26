extends Control


@onready var master_slider = $Panel/MarginContainer/VB/TabC/Audio/VB/Master/HSlider
@onready var master_percent = $Panel/MarginContainer/VB/TabC/Audio/VB/Master/Percent
@onready var music_slider = $Panel/MarginContainer/VB/TabC/Audio/VB/Music/HSlider
@onready var music_percent = $Panel/MarginContainer/VB/TabC/Audio/VB/Music/Percent
@onready var sfx_slider = $Panel/MarginContainer/VB/TabC/Audio/VB/SFX/HSlider
@onready var sfx_percent = $Panel/MarginContainer/VB/TabC/Audio/VB/SFX/Percent
@onready var back_button = $Panel/MarginContainer/VB/Back

const MENU_CLICK: AudioStream = preload("res://assets/art/SFX/option selected.wav")
const MENU_HOVER: AudioStream = preload("res://assets/art/SFX/option hover.wav")

func _ready() -> void:
	_sync_bus_ui(AudioManager.BUS_MASTER, master_slider, master_percent)
	_sync_bus_ui(AudioManager.BUS_MUSIC, music_slider, music_percent)
	_sync_bus_ui(AudioManager.BUS_SFX, sfx_slider, sfx_percent)

	master_slider.value_changed.connect(_on_master_slider_changed)
	music_slider.value_changed.connect(_on_music_slider_changed)
	sfx_slider.value_changed.connect(_on_sfx_slider_changed)
	back_button.pressed.connect(_on_back_pressed)
	back_button.mouse_entered.connect(_on_back_mouse_entered)

func _on_back_mouse_entered()  -> void:
	on_hover_sfx()
	
func on_hover_sfx() -> void:
	AudioManager.play_sfx.emit(MENU_HOVER)

func _sync_bus_ui(bus_name: String, slider: HSlider, label: Label) -> void:
	var linear_vol: float = AudioManager.get_bus_volume(bus_name)
	var slider_val: float = linear_vol * slider.max_value
	slider.set_block_signals(true)
	slider.value = slider_val
	slider.set_block_signals(false)
	_update_percent_label(label, slider_val, slider.max_value)

func _update_percent_label(label: Label, value: float, max_val: float) -> void:
	var ratio: float = value / max_val if max_val > 0.0 else 0.0
	label.text = "%d%%" % roundi(ratio * 100.0)

func _on_master_slider_changed(value: float) -> void:
	var ratio: float = value / master_slider.max_value if master_slider.max_value > 0.0 else 0.0
	AudioManager.set_bus_volume.emit(AudioManager.BUS_MASTER, ratio)
	_update_percent_label(master_percent, value, master_slider.max_value)

func _on_music_slider_changed(value: float) -> void:
	var ratio: float = value / music_slider.max_value if music_slider.max_value > 0.0 else 0.0
	AudioManager.set_bus_volume.emit(AudioManager.BUS_MUSIC, ratio)
	_update_percent_label(music_percent, value, music_slider.max_value)

func _on_sfx_slider_changed(value: float) -> void:
	var ratio: float = value / sfx_slider.max_value if sfx_slider.max_value > 0.0 else 0.0
	AudioManager.set_bus_volume.emit(AudioManager.BUS_SFX, ratio)
	_update_percent_label(sfx_percent, value, sfx_slider.max_value)
	
func _on_back_pressed() -> void:
	_on_option_sfx_pressed()
	SaveManager.save_game()   # keep the volumes
	visible = false

func _on_option_sfx_pressed() -> void:
	AudioManager.play_sfx.emit(MENU_CLICK)
