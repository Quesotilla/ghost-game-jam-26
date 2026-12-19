extends Control

@export var poke_offset := Vector2(0.0, -80.0)
@export var poke_duration := 0.35
@export var rehover_delay := 0.40
@export var snap_radius := 90.0
@export var ghost_alpha := 0.1
@export var arm_target_rotation_deg := 35
@export var arm_move_duration := 1
@export var hover_label_offset := Vector2(-16, -16)
@export var record_titles: Array[String] = []
@export var record_music: Array[AudioStream] = []

@onready var back_button: BaseButton = $Panel/MC/VB/Back
@onready var arm: Control = $Panel/MC/VB/InteractivePlayer/RecordPlayer/Arm
@onready var record_player: Control = $Panel/MC/VB/InteractivePlayer/RecordPlayer
@onready var snap_point = $Panel/MC/VB/InteractivePlayer/RecordPlayer/SnapPoint
@onready var now_playing_label: Label = $Panel/MC/VB/InteractivePlayer/NowPlayingLabel
@onready var hover_song_label: Label = $HoverSongLabel

@onready var records: Array[Control] = [
	$Panel/MC/VB/InteractivePlayer/RecordPlayer/Record1,
	$Panel/MC/VB/InteractivePlayer/RecordPlayer/Record2,
	$Panel/MC/VB/InteractivePlayer/RecordPlayer/Record3,
	$Panel/MC/VB/InteractivePlayer/RecordPlayer/Record4,
	$Panel/MC/VB/InteractivePlayer/RecordPlayer/Record5,
	$Panel/MC/VB/InteractivePlayer/RecordPlayer/Record6,
	$Panel/MC/VB/InteractivePlayer/RecordPlayer/Record7,
	$Panel/MC/VB/InteractivePlayer/RecordPlayer/Record8,
	$Panel/MC/VB/InteractivePlayer/RecordPlayer/Record9,
	$Panel/MC/VB/InteractivePlayer/RecordPlayer/Record10,
	$Panel/MC/VB/InteractivePlayer/RecordPlayer/Record11,
	$Panel/MC/VB/InteractivePlayer/RecordPlayer/Record12,
	$Panel/MC/VB/InteractivePlayer/RecordPlayer/Record13,
]

const MENU_CLICK: AudioStream = preload("res://assets/art/SFX/option selected.wav")
const MENU_HOVER: AudioStream = preload("res://assets/art/SFX/option hover.wav")

var _unlocked: Array[bool] = []
var _rest_positions: Array[Vector2] = []
var _dragging_index := -1
var _drag_offset := Vector2.ZERO
var _active_record_index := -1
var _snapped_index := -1
var _arm_rest_rotation_deg := 0.0
var _active_tween: Tween
var _rehover_until: Array[float] = []
var _hovered_index := -1


func _ready() -> void:
	back_button.pressed.connect(_on_back_pressed)
	back_button.mouse_entered.connect(_on_back_mouse_entered)
	_arm_rest_rotation_deg = arm.rotation_degrees

	hover_song_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hover_song_label.visible = false
	_set_now_playing("")

	var count := records.size()
	_unlocked.resize(count)
	_rest_positions.resize(count)
	_rehover_until.resize(count)

	for i in range(count):
		_unlocked[i] = false
		_rehover_until[i] = 0.0
		var rec := records[i]
		_rest_positions[i] = rec.position
		_apply_visual_state(i, false)
		rec.mouse_entered.connect(_on_record_mouse_entered.bind(i))
		rec.mouse_exited.connect(_on_record_mouse_exited.bind(i))
		rec.gui_input.connect(_on_record_gui_input.bind(i))

	_unlock_found_records()
	visibility_changed.connect(_unlock_found_records)
	visibility_changed.connect(_show_playing_record)
	AudioManager.record_ended.connect(_on_record_ended)
	await get_tree().process_frame   # the layout is done
	_show_playing_record()


## Every record the player has found (LevelManager), lit up.
func _unlock_found_records() -> void:
	for i in LevelManager.unlocked_records():
		unlock_record(i)


## A record left playing when the collection was closed is still on the player.
func _show_playing_record() -> void:
	var slot: int = AudioManager.record_slot
	if not is_visible_in_tree() or slot == -1 or slot >= records.size() or slot == _snapped_index:
		return
	_active_record_index = slot
	_snapped_index = slot
	_reset_poke_offset(slot)
	records[slot].global_position = _get_snap_center() - records[slot].size * 0.5
	arm.rotation_degrees = arm_target_rotation_deg
	_set_now_playing(_get_song_title(slot))


func _on_record_ended() -> void:
	if _snapped_index == -1:
		return
	var index := _snapped_index
	_active_record_index = -1
	_snapped_index = -1
	_return_record_to_rest(index)
	_return_arm_to_rest()
	_set_now_playing("")


func _process(_delta: float) -> void:
	if hover_song_label.visible:
		_update_hover_label_position()


func _get_song_title(index: int) -> String:
	if index >= 0 and index < record_titles.size() and record_titles[index] != "":
		return record_titles[index]
	return "Track %d" % (index + 1)


func _set_now_playing(title: String) -> void:
	now_playing_label.text = "" if title == "" else "Now Playing: %s" % title


func _show_hover_song(index: int) -> void:
	_hovered_index = index
	var is_collected := index >= 0 and index < _unlocked.size() and _unlocked[index]
	hover_song_label.text = _get_song_title(index) if is_collected else "???"
	hover_song_label.visible = true
	_update_hover_label_position()


func _hide_hover_song(index: int = -1) -> void:
	if index != -1 and _hovered_index != index:
		return
	_hovered_index = -1
	hover_song_label.visible = false


func _update_hover_label_position() -> void:
	var target_global := get_global_mouse_position() + hover_label_offset
	var viewport_size := get_viewport_rect().size
	var label_size := hover_song_label.size
	target_global.x = clampf(target_global.x, 8.0, maxf(8.0, viewport_size.x - label_size.x - 8.0))
	target_global.y = clampf(target_global.y, 8.0, maxf(8.0, viewport_size.y - label_size.y - 8.0))
	hover_song_label.global_position = target_global


# Level Manager hook: replace this stub with your real Level Manager query later.
func is_record_unlocked(record_index: int) -> bool:
	return _unlocked[record_index]


func refresh_unlocked_records() -> void:
	for i in range(records.size()):
		_unlocked[i] = is_record_unlocked(i)
		_apply_visual_state(i, false)


func unlock_record(record_index: int) -> void:
	if record_index < 0 or record_index >= records.size():
		return
	_unlocked[record_index] = true
	_apply_visual_state(record_index, _dragging_index == record_index)


func _get_control_center(ctrl: Control) -> Vector2:
	return ctrl.global_position + ctrl.size * 0.5


func _get_snap_center() -> Vector2:
	if snap_point is Control:
		return _get_control_center(snap_point)
	return snap_point.global_position


func _should_snap_to_player(record_control: Control) -> bool:
	var record_center := _get_control_center(record_control)
	return record_center.distance_to(_get_snap_center()) <= snap_radius


func _apply_visual_state(index: int, is_poked: bool) -> void:
	var rec := records[index]
	var mod := rec.modulate
	mod.a = 1.0 if _unlocked[index] else ghost_alpha
	rec.modulate = mod
	if _dragging_index != index and _snapped_index != index:
		rec.position = _rest_positions[index]
		rec.offset_transform_position = poke_offset if is_poked else Vector2.ZERO


func _animate_poke(index: int, is_poked: bool) -> void:
	if _dragging_index == index or _snapped_index == index:
		return
	var rec := records[index]
	var target_offset := poke_offset if is_poked else Vector2.ZERO
	var tw := create_tween()
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(rec, "offset_transform_position", target_offset, poke_duration)


func _reset_poke_offset(index: int) -> void:
	records[index].offset_transform_position = Vector2.ZERO


func _on_record_mouse_entered(index: int) -> void:
	_show_hover_song(index)
	if _active_record_index == index:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now < _rehover_until[index]:
		return
	on_hover_sfx()
	_animate_poke(index, true)


func _on_record_mouse_exited(index: int) -> void:
	_hide_hover_song(index)
	if _active_record_index == index:
		return
	var now := Time.get_ticks_msec() / 1000.0
	_rehover_until[index] = now + rehover_delay
	_animate_poke(index, false)


func _on_record_gui_input(event: InputEvent, index: int) -> void:
	if not _unlocked[index]:
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if _active_record_index != -1 and _active_record_index != index:
				var prev_index := _active_record_index
				_active_record_index = -1
				if _snapped_index == prev_index:
					_snapped_index = -1
				_return_record_to_rest(prev_index)
				_return_arm_to_rest()
				_set_now_playing("")
				AudioManager.stop_record()

			_dragging_index = index
			var rec := records[index]
			rec.z_index = 10
			_drag_offset = rec.global_position - get_global_mouse_position()
			_on_option_sfx_pressed()
		elif _dragging_index == index:
			_finish_drag(index)
	elif event is InputEventMouseMotion and _dragging_index == index:
		records[index].global_position = get_global_mouse_position() + _drag_offset


func _return_record_to_rest(index: int) -> void:
	_reset_poke_offset(index)
	var rec := records[index]
	var tw := create_tween()
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(rec, "position", _rest_positions[index], 0.2)


func _return_arm_to_rest() -> void:
	if _active_tween and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = create_tween()
	_active_tween.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	_active_tween.tween_property(arm, "rotation_degrees", _arm_rest_rotation_deg, arm_move_duration)


func _finish_drag(index: int) -> void:
	var rec := records[index]
	_dragging_index = -1
	rec.z_index = 0
	_reset_poke_offset(index)

	if _should_snap_to_player(rec):
		if _snapped_index != -1 and _snapped_index != index:
			var old_index := _snapped_index
			_snapped_index = -1
			_return_record_to_rest(old_index)

		_snapped_index = index
		rec.global_position = _get_snap_center() - rec.size * 0.5
		_play_record_on_player(index)
	else:
		if _active_record_index == index or _snapped_index == index:
			_active_record_index = -1
			_snapped_index = -1
			_return_arm_to_rest()
			_set_now_playing("")
			AudioManager.stop_record()
		_return_record_to_rest(index)


func _play_record_on_player(index: int) -> void:
	_active_record_index = index
	if _active_tween and _active_tween.is_valid():
		_active_tween.kill()

	_active_tween = create_tween()
	_active_tween.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	_active_tween.tween_property(arm, "rotation_degrees", arm_target_rotation_deg, arm_move_duration)
	_active_tween.tween_callback(_start_music_for_index.bind(index))


func _start_music_for_index(index: int) -> void:
	if index < 0 or index >= record_music.size():
		return
	var stream := record_music[index]
	if stream == null:
		return
	_set_now_playing(_get_song_title(index))
	AudioManager.play_record(index, stream)


func _on_back_mouse_entered() -> void:
	on_hover_sfx()


func on_hover_sfx() -> void:
	AudioManager.play_sfx.emit(MENU_HOVER)


func _on_back_pressed() -> void:
	_on_option_sfx_pressed()
	_hide_hover_song()
	visible = false


func _on_option_sfx_pressed() -> void:
	AudioManager.play_sfx.emit(MENU_CLICK)
