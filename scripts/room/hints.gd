class_name Hints
extends Node
## One-time help, as the ghost's thought boxes, the first time something happens (lives in
## room_base). Each shows once per save; New Game brings them back. The lines are in
## data/lines.json ("hints").

const KEYS := ["take_item", "broken", "lost"]   # their lines: data/lines.json, "hints"

var _cutscenes: Node


func _ready() -> void:
	_cutscenes = get_parent().get_node_or_null("Cutscenes")
	Sim.turn_finished.connect(_on_turn.unbind(1))
	Sim.room_lost.connect(func(_item: StringName) -> void: _show("lost"))
	Sim.state_changed.connect(_on_state)


func _busy() -> bool:
	return _cutscenes != null and _cutscenes.is_running()


func _show(key: String) -> void:
	if _busy():
		return
	Dialog.hint(key, Lines.list("hints." + key))


func _on_turn() -> void:
	if Sim.ghost.is_empty() or Sim.ghost.get("carrying", &"") != &"":
		return
	for dir in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if Sim.item_at(Sim.ghost.cell + dir) != &"":
			_show("take_item")
			return


func _on_state(_id: StringName, state: Dictionary, _d: float) -> void:
	if Sim.last_change == &"turn" and state.get("kind") == &"item" and state.get("broken", false):
		_show("broken")
