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


func _ready() -> void:
	add_to_group(&"room_overlay")
	_panel.visible = false
	_note.modulate.a = 0.0
	_rewind.pressed.connect(func() -> void: Sim.rewind())
	_reset.pressed.connect(func() -> void: Sim.reset_room())
	_menu.pressed.connect(func() -> void: LevelManager.leave_level())
	Sim.room_lost.connect(_on_lost)
	Sim.room_won.connect(_on_won)
	Sim.door_locked.connect(_on_door_locked)
	Sim.ability_gained.connect(_on_ability_gained)
	Sim.needs_ability.connect(_on_needs_ability)
	Sim.rewound.connect(_refresh.unbind(1))
	Sim.room_reset.connect(_refresh)
	Sim.room_started.connect(_refresh)


func _refresh() -> void:
	if Sim.result == &"lost":
		_on_lost(Sim.lost_item())
	else:
		_panel.visible = Sim.result == &"won" and not _in_hub()


## On the street a door just leads into a building: no "room cleared" screen.
func _in_hub() -> bool:
	var room := get_tree().current_scene as Room
	return room != null and room.is_hub


func _on_lost(item: StringName) -> void:
	var who := ""
	for id in Sim.order:
		var e: Dictionary = Sim.entities[id]
		if e.get("exited", false) and (e.get("carrying", &"") == item or Sim.entities[item].broken_by == id):
			who = String(id)
	_title.text = "The record is gone"
	if Sim.entities[item].broken:
		_body.text = "%s broke %s and walked out." % [who, item]
	else:
		_body.text = "%s walked out with %s." % [who, item]
	var charges: int = Sim.ghost.charges
	_rewind.visible = true
	_rewind.disabled = charges <= 0
	_rewind.text = "Rewind (Z)  %d left" % charges if charges > 0 else "No rewinds left"
	_reset.visible = true
	_reset.text = "Reset room (R)"
	_menu.visible = false
	_panel.visible = true


func _on_won(_door: StringName) -> void:
	if _in_hub():
		return
	var held: StringName = Sim.ghost.get("carrying", &"")
	if held != &"":
		_title.text = "Record recovered!"
		_body.text = "%s is back where it belongs. Turns: %d" % [held, Sim.turn]
	else:
		_title.text = "Room cleared!"
		_body.text = "Turns: %d" % Sim.turn
	_rewind.visible = false
	_reset.visible = true
	_reset.text = "Play again (R)"
	_menu.text = "Back to the street"
	_menu.visible = true
	_panel.visible = true


func _on_door_locked(door: StringName, needs: StringName) -> void:
	var note: String = Sim.entities.get(door, {}).get("locked_note", "")
	if note == "":
		note = "Not without %s." % needs if needs != &"" else "Not yet."
	notify("door_" + String(door) + "_" + note, note)


## What each power does, in one line (shown when the ghost learns it).
const POWER_TEXT := {
	&"possess": "Possess! (Face a gramophone or radio and press E to play it.)",
	&"poltergeist": "Poltergeist! (Walk into light objects to push them.)",
	&"phase": "Phase! (Walk through thin walls.)",
}


func _on_ability_gained(ability: StringName) -> void:
	notify("power_" + String(ability), POWER_TEXT.get(ability, "New power: %s" % ability))


func _on_needs_ability(_id: StringName, ability: StringName) -> void:
	notify("needs_" + String(ability), "I'd need %s for that." % String(ability).capitalize())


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
