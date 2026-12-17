class_name ProgressSwitch
extends Node2D
## Shows its children only once a level is cleared: the lit theater sign once the band has gone
## over, more people on the street later. Put the art (Sprite2D...) under it.
##
## With a cutscene set, it also waits until that "once" cutscene has played, so the cutscene can
## fade it in ({"reveal": "<this node's name>"}) the first time.

## Level id (LevelManager.LEVELS) that must be cleared, e.g. "jazz_club".
@export var level: StringName
## A "once" cutscene in this room that reveals it the first time. Empty = shows straight away.
@export var reveal_cutscene := ""


func _ready() -> void:
	var room := owner if owner else get_parent()
	var room_name: String = room.scene_file_path.get_file().get_basename() if room else ""
	visible = LevelManager.is_cleared(level) \
		and (reveal_cutscene == "" or Cutscenes.was_seen(room_name, reveal_cutscene))
