class_name MusicRules
extends EntityRules
## A gramophone or radio. The ghost Possesses it (Interact, needs the "possess" ability) to start
## or stop the music. While it plays, calm NPCs within `radius` that follow music walk over and
## stand next to it (see NpcRules). It still blocks its tile like any prop.
##
## State fields:
##   playing      true while the music is on
##   radius       tiles (up/down + left/right) the music reaches
##   listen_distance  how close listeners come, in tiles (1 = next to it)
##   play_turns   0 = plays until turned off; otherwise it stops by itself after that many turns
##   turns_left   turns left before it stops (when play_turns > 0)


func setup(_sim: SimWorld, e: Dictionary) -> void:
	e.merge({"solid": true, "playing": false, "radius": 4, "listen_distance": 1, "play_turns": 0, "turns_left": 0,
		"needs_ability": &"possess", "wakes": []}, false)


func can_interact(_e: Dictionary) -> bool:
	return true


func on_interact(sim: SimWorld, _id: StringName, e: Dictionary) -> bool:
	e.playing = not e.playing
	e.turns_left = e.play_turns if e.playing else 0
	if e.playing:
		for npc_id in e.wakes:
			var n: Dictionary = sim.entities.get(StringName(npc_id), {})
			if n.get("asleep", false):
				n.asleep = false
				sim.npc_woke(StringName(npc_id))
	return true


func take_turn(_sim: SimWorld, _id: StringName, e: Dictionary) -> void:
	if e.playing and e.play_turns > 0:
		e.turns_left -= 1
		if e.turns_left <= 0:
			e.playing = false
