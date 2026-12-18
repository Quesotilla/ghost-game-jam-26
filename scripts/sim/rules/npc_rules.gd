class_name NpcRules
extends EntityRules
## People. kind "npc" panics and flees; kind "guard" walks toward trouble instead.
##
## State fields:
##   mood         &"calm" | &"flee" | &"investigate"
##   route        Array of cells to walk through in a loop (a repeated cell = wait there a turn)
##   route_index  the route cell it's heading for
##   timer        turns left fleeing / investigating
##   threat       the cell it's fleeing from or walking toward
##   facing       Vector2i
##   carrying     item id it holds (filled in by the Sim from the item), carrying_bagged
##   follows_music  walks over to a playing gramophone/radio in range (default: yes, not guards)
##   asleep       does nothing and can't be scared; an instrument whose `wakes` lists it wakes it
##   holds_post   (guards) never walks off to a commotion: goes back to `post` and watches from there
##   post         where a holds_post guard stands (the first route cell, or where it starts)
##   post_when_awake  NPC ids: once all of them are awake, `post` moves to the `new_post` waypoint
##   new_post     waypoint name (the stagehand heads back to the stage when the band is up)
##   walk_dir     pedestrians (the street): walks this way every turn instead of a route, and
##                loops round to the far side of the map when it walks off the edge
## Scripted NPCs (a `steps` list, see NpcScript) follow their script instead of a route.
## Music beats the route and the script (they pick up where they left off when it stops);
## fear beats music. A guard that is investigating ignores music until it calms down.

const DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]


func setup(_sim: SimWorld, e: Dictionary) -> void:
	e.merge({
		"mood": &"calm", "route": [], "route_index": 0, "timer": 0,
		"threat": e.cell, "facing": Vector2i.DOWN, "carrying": &"", "carrying_bagged": false,
		"follows_music": e.kind != &"guard", "asleep": false, "holds_post": false,
	}, false)
	if not e.has("post"):
		e.post = e.route[0] if not e.route.is_empty() else e.cell
	NpcScript.setup(e)


func blocks(e: Dictionary) -> bool:
	return not e.get("exited", false)


func can_be_scared(e: Dictionary) -> bool:
	return not e.get("exited", false) and not e.get("asleep", false)


func on_scared(sim: SimWorld, id: StringName, e: Dictionary, from_cell: Vector2i) -> void:
	if not can_be_scared(e):
		return
	var was_calm: bool = e.mood == &"calm"
	if e.kind == &"guard":
		e.mood = &"investigate"
		e.timer = e.alert_turns if e.get("alert_turns", 0) > 0 else sim.balance.investigate_turns
	else:
		e.mood = &"flee"
		e.timer = sim.balance.flee_turns
	e.threat = from_cell
	if was_calm and e.kind != &"guard" and e.has("steps"):
		NpcScript.on_scared(sim, id, e)


func take_turn(sim: SimWorld, id: StringName, e: Dictionary) -> void:
	if e.get("exited", false) or e.get("asleep", false):
		return
	match e.mood:
		&"flee":
			_flee_step(sim, id, e)
			_count_down(e)
		&"investigate":
			if e.get("holds_post", false):
				# On alert, but won't leave his spot: hurry back to it and watch the commotion.
				if e.cell != e.post:
					_step(sim, id, e, sim.step_toward(e.cell, e.post))
				else:
					e.facing = _dir_toward(e.cell, e.threat, e.facing)
			elif _distance(e.cell, e.threat) <= 1:
				e.facing = _dir_toward(e.cell, e.threat, e.facing)
			else:
				_step(sim, id, e, sim.step_toward(e.cell, e.threat))
			_count_down(e)
		_:
			var source := _music_for(sim, e)
			if source != &"":
				var music: Vector2i = sim.entities[source].cell
				if _distance(e.cell, music) <= sim.entities[source].get("listen_distance", 1):
					e.facing = _dir_toward(e.cell, music, e.facing)
				else:
					_step(sim, id, e, sim.step_toward(e.cell, music))
			elif e.has("steps"):
				NpcScript.run_turn(sim, id, e, self)
			elif e.get("walk_dir", Vector2i.ZERO) != Vector2i.ZERO:
				_walk_step(sim, id, e)
			else:
				_route_step(sim, id, e)


## Panic spreads by sight: repeat until nothing changes. A calm NPC that sees a fleeing NPC
## flees from it; a calm guard walks over to investigate. Called by the Sim after everyone moved.
func spread_panic(sim: SimWorld) -> void:
	var changed := true
	while changed:
		changed = false
		for id in sim.order:
			var e: Dictionary = sim.entities[id]
			if not e.has("mood") or e.mood != &"calm" or not can_be_scared(e):
				continue
			for other_id in sim.order:
				var o: Dictionary = sim.entities[other_id]
				if other_id == id or o.get("mood") != &"flee":
					continue
				if sim.can_see(e.cell, o.cell, e.sight if e.get("sight", 0) > 0 else sim.balance.sight_range):
					on_scared(sim, id, e, o.cell)
					changed = true
					break


## The nearest playing music source this NPC can hear (its id), or &"".
func _music_for(sim: SimWorld, e: Dictionary) -> StringName:
	if not e.follows_music:
		return &""
	var best: StringName = &""
	var best_d := 1 << 30
	for id in sim.order:
		var m: Dictionary = sim.entities[id]
		if m.kind != &"music" or not m.playing:
			continue
		var d := _distance(e.cell, m.cell)
		if d <= m.radius and d < best_d:
			best = id
			best_d = d
	return best


func _route_step(sim: SimWorld, id: StringName, e: Dictionary) -> void:
	var route: Array = e.route
	if route.is_empty():
		# A guard on a post with no route walks back to it (after the music, for example).
		if e.get("holds_post", false) and e.cell != e.post:
			_step(sim, id, e, sim.step_toward(e.cell, e.post))
		return
	if e.cell == route[e.route_index]:
		e.route_index = (e.route_index + 1) % route.size()
	var target: Vector2i = route[e.route_index]
	if target != e.cell:
		_step(sim, id, e, sim.step_toward(e.cell, target))


## A pedestrian: one step along `walk_dir`. Off the edge of the map (no tile painted there) it
## comes back in at the far end of the same row, if that tile is free; otherwise it waits.
func _walk_step(sim: SimWorld, id: StringName, e: Dictionary) -> void:
	var dir: Vector2i = e.walk_dir
	var target: Vector2i = e.cell + dir
	if sim.grid.floor_cells.has(target):
		_step(sim, id, e, dir)
		return
	var far: Vector2i = e.cell
	while sim.grid.floor_cells.has(far - dir):
		far -= dir
	e.facing = dir
	if far != e.cell and far != sim.ghost_cell() and not sim.is_blocked(far):
		e.cell = far


## Pick the free neighbour furthest (straight-line) from the threat. Running into a fragile prop knocks it over.
func _flee_step(sim: SimWorld, id: StringName, e: Dictionary) -> void:
	var best_dir := Vector2i.ZERO
	var best_score := _away(e.cell, e.threat)
	for dir in DIRS:
		var cell: Vector2i = e.cell + dir
		if cell == sim.ghost_cell() or sim.grid.is_solid(cell):
			continue
		var other := sim.entity_at(cell)
		if other != &"" and not sim.is_fragile(other) and sim.blocks(other):
			continue
		var score := _away(cell, e.threat)
		if score > best_score:
			best_score = score
			best_dir = dir
	if e.get("throw_item", &"") != &"":
		NpcScript.throw_now(sim, e, best_dir)
	if best_dir == Vector2i.ZERO:
		return
	e.facing = best_dir
	var target: Vector2i = e.cell + best_dir
	var hit := sim.entity_at(target)
	if hit != &"" and sim.is_fragile(hit):
		sim.entities[hit].knocked = true
		return
	e.cell = target


## Move one step, or stay put if blocked. Walking into the ghost can scare the NPC.
func _step(sim: SimWorld, id: StringName, e: Dictionary, dir: Vector2i) -> void:
	if dir == Vector2i.ZERO:
		return
	e.facing = dir
	var target: Vector2i = e.cell + dir
	if target == sim.ghost_cell():
		if sim.balance.scared_walking_into_ghost:
			on_scared(sim, id, e, target)
		return
	if not sim.is_blocked(target):
		e.cell = target


func _count_down(e: Dictionary) -> void:
	e.timer -= 1
	if e.timer <= 0:
		e.mood = &"calm"


static func _distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


## Squared straight-line distance: prefers running directly away over sidestepping.
static func _away(a: Vector2i, b: Vector2i) -> int:
	return (a - b).length_squared()


static func _dir_toward(from: Vector2i, to: Vector2i, fallback: Vector2i) -> Vector2i:
	var d := to - from
	if d == Vector2i.ZERO:
		return fallback
	if absi(d.x) >= absi(d.y):
		return Vector2i(signi(d.x), 0)
	return Vector2i(0, signi(d.y))
