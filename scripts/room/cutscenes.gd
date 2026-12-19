class_name Cutscenes
extends Node
## Short scripted scenes in a room: the ghost's thought boxes, the camera moving to something, the
## world playing on by itself. Lives in room_base, so every room has one.
##
## One file per room: data/cutscenes/<scene file name>.json (shop.tscn -> shop.json). No file, no
## cutscenes. Change the lines there without touching code.
##
##   {"cutscenes": [
##     {"id": "intro", "on": "enter", "show": "until_cleared", "steps": [
##       {"camera_to": "RecordA", "zoom": 1.5},
##       {"say": ["What the heck!", "My records!"]},
##       {"camera_back": true}
##     ]}
##   ]}
##
## When ("on"):
##   "enter"                          when the ghost comes into the room
##   "pickup", "item": "RecordA"      when the ghost picks that item up
##   "scared", "npc": "Stagehand", "count": 3   the 3rd time that person is scared
##   "bumped", "npc": "Stagehand", "count": 3   the 3rd time the ghost walks into that person
##                                    (every bump counts, even while they're still scared)
##   "switched", "switch": "Breaker"  when the ghost turns that switch on
## How often ("show"):
##   "until_cleared" (default)  every visit until this level is cleared
##   "once"                     the first time only (remembered in the save)
##   "always"                   every time
## Only if: "if_cleared": "jazz_club" / "if_not_cleared": "jazz_club"
## Each cutscene plays at most once per visit, and never again after R (reset).
##
## Steps (one key each, plus options):
##   {"say": "text"} or {"say": ["line 1", "line 2"]}      thought boxes, one per line
##   {"camera_to": "Name", "zoom": 1.5, "time": 0.6}      pan to an entity, waypoint or node
##                                                        (zoom x the room's zoom, rounded down)
##   {"camera_back": true}                                back to the ghost
##   {"wait": 0.5}                                        seconds
##   {"turns": 6}                                         the world plays 6 turns, the ghost waits
##   {"turns_until": "Buyer", "item": "RecordA", "max": 30}   ...until Buyer holds RecordA
##   {"rewind_to_start": true}                            time runs back to the room start (free)
##   {"ghost_from": "Gramophone"}                         the ghost floats out of that thing
##   {"walk": ["FromJazz", "FromTheater", "TheaterDoor"], "actors": [{"color": "#33395a"}, ...]}
##                                                        figures walk that path, then go in
##   {"reveal": "TheaterLights"}                          fade in a hidden node (ProgressSwitch)

const DIR := "res://data/cutscenes/"
const STEP_KEYS := ["say", "camera_to", "camera_back", "wait", "turns", "turns_until",
	"rewind_to_start", "ghost_from", "walk", "reveal"]
const TRIGGERS := ["enter", "pickup", "scared", "bumped", "switched"]
const SHOWS := ["until_cleared", "once", "always"]

## Seconds between turns the world plays in a cutscene, and between rewind steps.
const TURN_GAP := 0.3
const REWIND_GAP := 0.12

## Tests: no waiting.
static var fast := false

var room: Room
var _list: Array = []
var _played := {}
var _scares := {}
var _bumps := {}
var _moods := {}
var _switched := {}
var _carrying: StringName = &""
var _triggered: Array = []
var _queue: Array = []
var _running := false
var _cam_home := {}


func start(r: Room) -> void:
	room = r
	_list = load_file(DIR + room_id() + ".json")
	if _list.is_empty():
		return
	_carrying = Sim.ghost.get("carrying", &"")
	Sim.state_changed.connect(_on_state)
	Sim.turn_finished.connect(_on_turn)
	Sim.person_bumped.connect(_on_person_bumped)
	_check("enter", {})


func room_id() -> String:
	return room.scene_file_path.get_file().get_basename() if room else ""


func is_running() -> bool:
	return _running


## The cutscene list from a file, or [] (with errors for anything malformed).
static func load_file(path: String) -> Array:
	if not FileAccess.file_exists(path):
		return []
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or not data.get("cutscenes") is Array:
		push_error("Cutscenes: %s needs {\"cutscenes\": [...]}" % path)
		return []
	for p in problems(data.cutscenes):
		push_error("Cutscenes: %s: %s" % [path, p])
	return data.cutscenes


## What's wrong with a cutscene list (unknown triggers or steps...), for errors and tests.
static func problems(list: Array) -> Array[String]:
	var out: Array[String] = []
	for i in list.size():
		var c: Variant = list[i]
		if not c is Dictionary:
			out.append("cutscene %d isn't an object" % i)
			continue
		var name := "cutscene '%s'" % c.get("id", i)
		if not c.has("id"):
			out.append("%s has no id" % name)
		if not TRIGGERS.has(c.get("on", "")):
			out.append("%s: \"on\" must be one of %s" % [name, TRIGGERS])
		if not SHOWS.has(c.get("show", "until_cleared")):
			out.append("%s: \"show\" must be one of %s" % [name, SHOWS])
		if c.get("on") == "pickup" and not c.has("item"):
			out.append("%s: a pickup needs \"item\"" % name)
		if c.get("on") in ["scared", "bumped"] and not c.has("npc"):
			out.append("%s: %s needs \"npc\"" % [name, c.on])
		if c.get("on") == "switched" and not c.has("switch"):
			out.append("%s: switched needs \"switch\"" % name)
		var steps: Variant = c.get("steps", [])
		if not steps is Array:
			out.append("%s: steps must be a list" % name)
			continue
		for j in steps.size():
			var s: Variant = steps[j]
			if not s is Dictionary or not STEP_KEYS.any(func(k: String) -> bool: return s.has(k)):
				out.append("%s, step %d: needs one of %s" % [name, j + 1, STEP_KEYS])
	return out


# ---------------------------------------------------------------- triggers

func _on_state(id: StringName, state: Dictionary, _d: float) -> void:
	if Sim.last_change != &"turn":
		if id == SimWorld.GHOST_ID:
			_carrying = state.get("carrying", &"")
		if state.has("mood"):
			_moods[id] = state.mood
		if state.get("kind") == &"switch":
			_switched[id] = state.on
		return
	if id == SimWorld.GHOST_ID:
		var held: StringName = state.get("carrying", &"")
		if held != &"" and held != _carrying:
			_triggered.append(["pickup", {"item": held}])
		_carrying = held
	elif state.get("kind") == &"switch":
		if state.on and not _switched.get(id, false):
			_triggered.append(["switched", {"switch": id}])
		_switched[id] = state.on
	elif state.has("mood"):
		var was: StringName = _moods.get(id, &"calm")
		_moods[id] = state.mood
		if was == &"calm" and state.mood != &"calm":
			_scares[id] = int(_scares.get(id, 0)) + 1
			_triggered.append(["scared", {"npc": id, "count": _scares[id]}])


func _on_person_bumped(id: StringName) -> void:
	_bumps[id] = int(_bumps.get(id, 0)) + 1
	_triggered.append(["bumped", {"npc": id, "count": _bumps[id]}])


func _on_turn(_turn: int) -> void:
	var hits := _triggered
	_triggered = []
	for h in hits:
		_check(h[0], h[1])


func _check(trigger: String, info: Dictionary) -> void:
	for c in _list:
		if c.get("on") != trigger or not _allowed(c):
			continue
		match trigger:
			"pickup":
				if StringName(c.item) != info.item:
					continue
			"scared", "bumped":
				if StringName(c.npc) != info.npc or info.count != int(c.get("count", 1)):
					continue
			"switched":
				if StringName(c.switch) != info.switch:
					continue
		_played[c.id] = true
		_queue.append(c)
	_pump()


func _allowed(c: Dictionary) -> bool:
	if _played.has(c.id):
		return false
	match c.get("show", "until_cleared"):
		"until_cleared":
			if LevelManager.is_cleared(StringName(room_id())):
				return false
		"once":
			if LevelManager.has_seen(_seen_key(c)):
				return false
	if c.has("if_cleared") and not LevelManager.is_cleared(StringName(c.if_cleared)):
		return false
	if c.has("if_not_cleared") and LevelManager.is_cleared(StringName(c.if_not_cleared)):
		return false
	return true


func _seen_key(c: Dictionary) -> String:
	return "cutscene_%s_%s" % [room_id(), c.id]


## Has a "once" cutscene in this room played already? (ProgressSwitch asks.)
static func was_seen(room_name: String, cutscene_id: String) -> bool:
	return LevelManager.has_seen("cutscene_%s_%s" % [room_name, cutscene_id])


# ---------------------------------------------------------------- running

func _pump() -> void:
	if _running or _queue.is_empty():
		return
	_running = true
	Dialog.lock()
	while not _queue.is_empty():
		var c: Dictionary = _queue.pop_front()
		if c.get("show") == "once":
			LevelManager.mark_seen(_seen_key(c))
		for step in c.get("steps", []):
			await _step(step)
			if not is_inside_tree():
				return   # the room was left mid-cutscene (_exit_tree unlocked)
		if room.camera_held:
			await _camera_back(0.4)
	_running = false
	Dialog.unlock()


func _exit_tree() -> void:
	if _running:
		_running = false
		Dialog.unlock()


func _step(s: Dictionary) -> void:
	if s.has("say"):
		await Dialog.say(s.say)
	elif s.has("wait"):
		await _pause(float(s.wait))
	elif s.has("camera_to"):
		await _camera_to(_target_pos(String(s.camera_to)), float(s.get("zoom", 1.0)), float(s.get("time", 0.6)))
	elif s.has("camera_back"):
		await _camera_back(float(s.get("time", 0.5)))
	elif s.has("turns"):
		for i in int(s.turns):
			await _play_turn()
	elif s.has("turns_until"):
		var who := StringName(s.turns_until)
		var item := StringName(s.get("item", ""))
		for i in int(s.get("max", 30)):
			if Sim.entities.get(item, {}).get("holder", &"") == who:
				break
			await _play_turn()
	elif s.has("rewind_to_start"):
		await _rewind_to_start()
	elif s.has("ghost_from"):
		await _ghost_from(_target_pos(String(s.ghost_from)))
	elif s.has("walk"):
		await _walk(s)
	elif s.has("reveal"):
		var node := room.find_child(String(s.reveal), true, false) as CanvasItem
		if node:
			node.visible = true
			node.modulate.a = 0.0
			var t := create_tween()
			t.tween_property(node, "modulate:a", 1.0, 0.0 if fast else float(s.get("time", 1.0)))
			await t.finished
		else:
			push_error("Cutscenes: nothing named '%s' to reveal" % s.reveal)


func _pause(seconds: float) -> void:
	if fast or seconds <= 0.0:
		await get_tree().process_frame
	else:
		await get_tree().create_timer(seconds).timeout


func _play_turn() -> void:
	Sim.do_turn(&"wait")
	await _pause(TURN_GAP)


func _rewind_to_start() -> void:
	var audio := room.get_node_or_null("RoomAudio")
	if audio and audio.rewind_sound:
		AudioManager.play_sfx.emit(audio.rewind_sound, 1.0, false)
	var tint := _flash(Color(0.55, 0.85, 0.82, 0.18))
	while Sim.rewind_free():
		await _pause(REWIND_GAP)
	Sim.room_started.emit()   # everything that draws "what happens next" redraws from the start
	if tint:
		var t := create_tween()
		t.tween_property(tint, "color:a", 0.0, 0.0 if fast else 0.4)
		t.tween_callback(tint.queue_free)


## A see-through colour over the whole screen (the rewind tint).
func _flash(color: Color) -> ColorRect:
	var hud := room.get_node_or_null("HUD")
	if hud == null:
		return null
	var r := ColorRect.new()
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.add_child(r)
	hud.move_child(r, 0)
	return r


func _ghost_from(from: Vector2) -> void:
	var g := room.ghost_node()
	if g == null:
		return
	var home := g.global_position
	g.global_position = from
	g.modulate.a = 0.0
	var t := create_tween().set_parallel(true)
	var time := 0.0 if fast else 1.0
	t.tween_property(g, "modulate:a", 1.0, time)
	t.tween_property(g, "global_position", home, time).set_trans(Tween.TRANS_SINE)
	await t.finished


func _walk(s: Dictionary) -> void:
	var path: Array[Vector2] = []
	for p in s.walk:
		path.append(_target_pos(String(p)))
	if path.size() < 2:
		return
	var actors: Array = s.get("actors", [{}])
	var gap := 0.0 if fast else float(s.get("gap", 0.5))
	var speed := float(s.get("tiles_per_sec", 3.0)) * 16.0
	var parent := room.get_node_or_null("Entities")
	if parent == null:
		parent = room
	var last: Tween
	for i in actors.size():
		var a := CutsceneActor.new()
		a.setup(actors[i])
		a.global_position = path[0]
		a.modulate.a = 0.0
		parent.add_child(a)
		var t := create_tween()
		t.tween_interval(gap * i)
		t.tween_property(a, "modulate:a", 1.0, 0.0 if fast else 0.2)
		for j in range(1, path.size()):
			var time := 0.0 if fast else path[j - 1].distance_to(path[j]) / speed
			t.tween_callback(a.face.bind(path[j] - path[j - 1]))
			t.tween_property(a, "global_position", path[j], time)
		t.tween_property(a, "modulate:a", 0.0, 0.0 if fast else 0.3)   # in through the door
		t.tween_callback(a.queue_free)
		last = t
	if last:
		await last.finished


# ---------------------------------------------------------------- camera

func _target_pos(target: String) -> Vector2:
	var id := StringName(target)
	if Sim.entities.has(id):
		return Sim.cell_to_pos(Sim.entities[id].cell)
	if id == SimWorld.GHOST_ID and not Sim.ghost.is_empty():
		return Sim.cell_to_pos(Sim.ghost.cell)
	if Sim.waypoints.has(id):
		return Sim.cell_to_pos(Sim.waypoints[id])
	var node := room.find_child(target, true, false) as Node2D
	if node:
		return node.global_position
	push_error("Cutscenes: nothing named '%s' in %s" % [target, room_id()])
	return Sim.cell_to_pos(Sim.ghost.get("cell", Vector2i.ZERO))


func _camera_to(pos: Vector2, zoom: float, time: float) -> void:
	var cam := room.camera()
	if cam == null:
		return
	if not room.camera_held:
		_cam_home = {"pos": cam.global_position, "zoom": cam.zoom, "offset": cam.offset}
		room.camera_held = true
	var t := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if fast:
		time = 0.0
	t.tween_property(cam, "global_position", pos, time)
	t.tween_property(cam, "offset", Vector2.ZERO, time)
	# Whole-number zoom keeps the pixels crisp: 1.5 x 3 = 4.5 -> 4.
	var z: float = _cam_home.zoom.x if zoom == 1.0 else maxf(_cam_home.zoom.x, floorf(_cam_home.zoom.x * zoom))
	t.tween_property(cam, "zoom", Vector2(z, z), time)
	await t.finished


func _camera_back(time: float) -> void:
	var cam := room.camera()
	if cam == null or not room.camera_held:
		return
	var pos: Vector2 = _cam_home.pos
	if room.follow_ghost and room.ghost_node():
		pos = room.ghost_node().global_position.round()
	var t := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if fast:
		time = 0.0
	t.tween_property(cam, "global_position", pos, time)
	t.tween_property(cam, "offset", _cam_home.offset, time)
	t.tween_property(cam, "zoom", _cam_home.zoom, time)
	await t.finished
	room.camera_held = false
