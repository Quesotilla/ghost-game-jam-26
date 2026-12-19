extends Control
## The end-of-room screens, over the room (lives in room_base's HUD):
##   lost: "The record is gone" with Rewind (if charges are left) and Reset
##   won:  "Record recovered" with Play again and Back to the street (none on the street itself)
## plus a short note when the ghost tries a door without the item it needs.
## Placeholder look: restyle the nodes in scenes/ui/room_overlay.tscn freely; only the node
## names below are used by code. The keys still work while it's up (Z rewind, R reset).


@onready var _panel: Control = $Panel
@onready var _title: Label = %Title
@onready var _body: Label = %Body
@onready var _rewind: Button = %RewindButton
@onready var _reset: Button = %ResetButton
@onready var _menu: Button = %MenuButton
@onready var _note: Label = $Note

var _note_tween: Tween
var _onward: Button   # "Ride the elevator up", next to "Back to the street"

const ENDING := preload("res://scenes/ui/ending_screen.tscn")
var _ending: EndingScreen   # made when the last level is won

signal _floor_picked(level: String)


func _ready() -> void:
	add_to_group(&"room_overlay")
	_panel.visible = false
	_note.modulate.a = 0.0
	_rewind.pressed.connect(func() -> void: Sim.rewind())
	_reset.pressed.connect(func() -> void: Sim.reset_room())
	_onward = _menu.duplicate(0)
	_onward.unique_name_in_owner = false
	_onward.name = "OnwardButton"
	_onward.visible = false
	_menu.add_sibling(_onward)
	_menu.pressed.connect(func() -> void:
		if _in_hub():
			_floor_picked.emit(String(_menu.get_meta(&"level", "")))
		else:
			LevelManager.leave_level(true))
	_onward.pressed.connect(func() -> void:
		if _in_hub():
			_floor_picked.emit(String(_onward.get_meta(&"level", "")))
		else:
			LevelManager.leave_level())
	Sim.room_lost.connect(_on_lost)
	Sim.room_won.connect(_on_won)
	Sim.door_locked.connect(_on_door_locked)
	Sim.ability_gained.connect(_on_ability_gained)
	Sim.needs_ability.connect(_on_needs_ability)
	Sim.switch_blocked.connect(_on_switch_blocked)
	Sim.checkpoint_reached.connect(func() -> void: notify("checkpoint", Lines.text("notes.checkpoint")))
	Sim.rewound.connect(_refresh.unbind(1))
	Sim.room_reset.connect(_refresh)
	Sim.room_reset.connect(func() -> void:
		if Sim.has_checkpoint():
			show_note(Lines.text("notes.reset_again")))
	Sim.room_started.connect(_refresh)


func _refresh() -> void:
	if Sim.result == &"lost":
		_on_lost(Sim.lost_item())
	else:
		_panel.visible = Sim.result == &"won" and not _in_hub() \
			and LevelManager.current_level_id() != LevelManager.LAST_LEVEL


## On the street a door just leads into a building: no "room cleared" screen.
func _in_hub() -> bool:
	var room := get_tree().current_scene as Room
	return room != null and room.is_hub


func _on_lost(item: StringName) -> void:
	var who := ""
	var broken: bool = Sim.entities[item].broken
	for id in Sim.order:
		var e: Dictionary = Sim.entities[id]
		if e.get("exited", false) and (e.get("carrying", &"") == item or Sim.entities[item].broken_by == id):
			who = String(id)
	var label: String = "" if _is_record(item) else Sim.entities[item].get("label", "")
	_title.text = Lines.text("end_screens.lost_title") if label == "" \
		else Lines.text("end_screens.lost_title_other", {"item": label})
	item = StringName(_record_name(item))
	if broken:
		_body.text = Lines.text("end_screens.lost_broke", {"who": who, "item": item})
	else:
		_body.text = Lines.text("end_screens.lost_took", {"who": who, "item": item})
	var charges: int = Sim.ghost.charges
	_rewind.visible = true
	_rewind.disabled = charges <= 0
	_rewind.text = Lines.text("end_screens.rewind_button", {"left": charges}) if charges > 0 \
		else Lines.text("end_screens.no_rewinds")
	_reset.visible = true
	_reset.text = Lines.text("end_screens.reset_button")
	_menu.visible = false
	_onward.visible = false
	_panel.visible = true


func _on_won(_door: StringName) -> void:
	if _in_hub():
		return
	if LevelManager.current_level_id() == LevelManager.LAST_LEVEL:
		if _ending == null:
			_ending = ENDING.instantiate()
			add_child(_ending)
		_ending.play()
		return
	# The theater: let the curtains close before the end screen comes up.
	var curtains := get_tree().get_first_node_in_group(&"curtains")
	if curtains:
		await get_tree().create_timer(curtains.close_time + 0.4).timeout
		if Sim.result != &"won":
			return   # played again in the meantime
	var held: StringName = Sim.ghost.get("carrying", &"")
	if held != &"":
		_title.text = Lines.text("end_screens.won_title")
		_body.text = Lines.text("end_screens.won_body", {"item": _record_name(held), "turns": Sim.turn})
		_body.text = _body.text.left(1).to_upper() + _body.text.substr(1)   # "my record is back..."
	else:
		_title.text = Lines.text("end_screens.cleared_title")
		_body.text = Lines.text("end_screens.cleared_body", {"turns": Sim.turn})
	_rewind.visible = false
	_reset.visible = true
	_reset.text = Lines.text("end_screens.play_again")
	_menu.text = Lines.text("end_screens.back_to_street")
	_menu.visible = true
	_onward.visible = LevelManager.onward_level() != ""
	_onward.text = Lines.text("end_screens.ride_up")
	_panel.visible = true


func _is_record(item: StringName) -> bool:
	return Sim.entities.get(item, {}).get("is_record", false)


## What the end screens call it: a record goes by its song, anything else by its own name.
func _record_name(item: StringName) -> String:
	var title := LevelManager.record_title(LevelManager.current_level_id(), item == &"RecordB") if _is_record(item) else ""
	return title if title != "" else Sim.item_name(item)


## The hotel's street door, once the lobby is cleared: which floor? Returns the level's id.
func ask_floor(below: String, above: String) -> String:
	_title.text = Lines.text("end_screens.floor_title")
	_body.text = ""
	_rewind.visible = false
	_reset.visible = false
	_menu.text = Lines.text("floors." + below)
	_menu.set_meta(&"level", below)
	_menu.visible = true
	_onward.text = Lines.text("floors." + above)
	_onward.set_meta(&"level", above)
	_onward.visible = true
	_panel.visible = true
	return await _floor_picked


func _on_door_locked(door: StringName, needs: StringName) -> void:
	var note: String = Sim.entities.get(door, {}).get("locked_note", "")
	if note == "":
		note = Lines.text("notes.door_needs_item", {"item": "my record" if _is_record(needs) else Sim.item_name(needs)}) if needs != &"" \
			else Lines.text("notes.door_not_yet")
	notify("door_" + String(door) + "_" + note, note)


func _on_switch_blocked(id: StringName, item: StringName) -> void:
	var note: String = Sim.entities.get(id, {}).get("blocked_note", "")
	if note == "":
		note = Lines.text("notes.door_needs_item", {"item": Sim.item_name(item)}) if item != &"" \
			else Lines.text("notes.switch_dead")
	notify("switch_" + String(id) + "_" + note, note)


func _on_ability_gained(ability: StringName) -> void:
	var key := "notes.power_" + String(ability)
	notify("power_" + String(ability), Lines.text(key) if Lines.has(key)
		else Lines.text("notes.power_other", {"power": String(ability).capitalize()}))


func _on_needs_ability(_id: StringName, ability: StringName) -> void:
	notify("needs_" + String(ability), Lines.text("notes.needs_power", {"power": String(ability).capitalize()}))


## The first time (per save) as a thought box the player has to press E on; after that as a
## short note. Anything in the room can call it:
## get_tree().call_group(&"room_overlay", &"notify", "unique_key", "text")
func notify(key: String, text: String) -> void:
	if LevelManager.has_seen("hint_" + key):
		show_note(text)
	else:
		Dialog.hint(key, text)


## A short line at the bottom of the screen that fades out.
## get_tree().call_group(&"room_overlay", &"show_note", "text")
func show_note(text: String, hold := 2.5) -> void:
	_note.text = text
	if _note_tween:
		_note_tween.kill()
	_note.modulate.a = 1.0
	_note_tween = create_tween()
	_note_tween.tween_interval(hold)
	_note_tween.tween_property(_note, "modulate:a", 0.0, 0.5)
