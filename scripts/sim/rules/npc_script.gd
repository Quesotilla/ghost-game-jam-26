class_name NpcScript
extends RefCounted
## Scripted NPCs (the Buyer): a list of steps from a JSON file, run one turn at a time by NpcRules
## while the NPC is calm. A scare interrupts it; afterwards the NPC carries on with the step it was
## on (walking back by pathfinding), unless a `when_scared` rule changed the plan.
##
## File format (data/npc_scripts/*.json):
##   {
##     "exit_waypoint": "FrontDoor",          // where she leaves by when she bails out
##     "steps": [
##       {"do": "walk", "to": "AtDisplay"},     // waypoint name; arriving costs no extra turn
##       {"do": "take", "item": "RecordA"},     // item on her tile or next to it: 1 turn
##       {"do": "put",  "item": "RecordA", "on": "Counter"},  // waypoint (may be a counter tile)
##       {"do": "wait", "turns": 3},
##       {"do": "bag",  "item": "RecordA"},     // wrap it (it can be on the counter): 1 turn
##       {"do": "exit"}                         // leaves the room with whatever she holds
##     ],
##     "when_scared": [                         // first matching rule wins
##       {"if": "carrying_unbagged", "then": "break_item_and_leave"},
##       {"if": "carrying_bagged",   "then": "throw_item"},
##       {"else": "resume"}
##     ]
##   }
##
## Conditions: carrying, carrying_unbagged, carrying_bagged.
## Actions: resume, leave, break_item_and_leave, drop_item, throw_item.
## A step that can't be done is skipped: a `take` whose item is gone still costs her the turn
## (she stares at the empty spot); `put`/`bag` without the item cost nothing.
##
## State fields it adds to the NPC: steps, step, wait_left, when_scared, exit_waypoint,
## throw_item, exited.

const STEP_KINDS := ["walk", "wait", "take", "put", "bag", "exit"]
const CONDITIONS := ["carrying", "carrying_unbagged", "carrying_bagged"]
const ACTIONS := ["resume", "leave", "break_item_and_leave", "drop_item", "throw_item"]


## Read a script file into the fields an NPC's state needs. Empty on error.
static func load_file(path: String) -> Dictionary:
	if path == "":
		return {}
	# load() so it also works in exported builds (Godot loads .json files as JSON resources).
	var res := load(path) as JSON
	var data: Variant = res.data if res else JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY:
		push_error("NpcScript: %s is not a JSON object" % path)
		return {}
	return {
		"steps": data.get("steps", []),
		"when_scared": data.get("when_scared", []),
		"exit_waypoint": StringName(data.get("exit_waypoint", "FrontDoor")),
	}


static func setup(e: Dictionary) -> void:
	if not e.has("steps"):
		return
	e.merge({"step": 0, "wait_left": 0, "when_scared": [], "exit_waypoint": &"FrontDoor",
		"throw_item": &"", "exited": false}, false)


## Problems with a script (unknown steps, waypoints or items), for an error at room start.
static func validate(sim: SimWorld, e: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for i in e.steps.size():
		var s: Dictionary = e.steps[i]
		var what := String(s.get("do", ""))
		if what not in STEP_KINDS:
			out.append("step %d: unknown step '%s'" % [i, what])
		for key in ["to", "on"]:
			if s.has(key) and not sim.waypoints.has(StringName(s[key])):
				out.append("step %d: no waypoint named '%s'" % [i, s[key]])
		if s.has("item") and not sim.entities.has(StringName(s.item)):
			out.append("step %d: no item named '%s'" % [i, s.item])
	for r in e.when_scared:
		var cond := String(r.get("if", ""))
		var act := String(r.get("then", r.get("else", "")))
		if not r.has("else") and cond not in CONDITIONS:
			out.append("when_scared: unknown condition '%s'" % cond)
		if act not in ACTIONS:
			out.append("when_scared: unknown action '%s'" % act)
	if any_step_leaves(e) and not sim.waypoints.has(e.exit_waypoint):
		out.append("no exit waypoint named '%s'" % e.exit_waypoint)
	return out


static func any_step_leaves(e: Dictionary) -> bool:
	for r in e.when_scared:
		if String(r.get("then", r.get("else", ""))) in ["leave", "break_item_and_leave"]:
			return true
	return false


## One calm turn. Steps that are already done (arrived) don't use up the turn.
static func run_turn(sim: SimWorld, id: StringName, e: Dictionary, rules: NpcRules) -> void:
	for _i in 16:
		if e.step >= e.steps.size():
			return   # script finished: stand there
		var s: Dictionary = e.steps[e.step]
		match String(s.get("do", "")):
			"walk":
				var target: Variant = _walk_target(sim, s)
				if target == null or _arrived(sim, e.cell, target):
					e.step += 1
					continue
				rules._step(sim, id, e, sim.step_toward(e.cell, target))
				return
			"wait":
				if e.wait_left <= 0:
					e.wait_left = maxi(1, int(s.get("turns", 1)))
				e.wait_left -= 1
				if e.wait_left <= 0:
					e.step += 1
				return
			"take":
				var item := StringName(s.get("item", ""))
				e.step += 1
				if sim.item_free(item) and _reach(e.cell, sim.entities[item].cell):
					_face(e, sim.entities[item].cell)
					if sim.carried_by(id) == &"":
						sim.give_item(item, id)
				return   # done or not, the turn is spent (she looks for it)
			"put":
				var item := StringName(s.get("item", ""))
				if sim.entities.get(item, {}).get("holder") != id:
					e.step += 1
					continue
				var cell: Vector2i = sim.waypoints.get(StringName(s.get("on", "")), e.cell + e.facing)
				_face(e, cell)
				sim.release_item(item, cell)
				e.step += 1
				return
			"bag":
				var item := StringName(s.get("item", ""))
				var it: Dictionary = sim.entities.get(item, {})
				if it.is_empty() or it.broken or not (it.holder == id or (it.holder == &"" and _reach(e.cell, it.cell))):
					e.step += 1
					continue
				it.bagged = true
				e.step += 1
				return
			"exit":
				e.exited = true
				e.mood = &"calm"
				e.cell = SimWorld.OFF_MAP
				e.step += 1
				return
			_:
				e.step += 1


## Called right after the NPC got scared (it's already fleeing). Applies the first matching rule.
static func on_scared(sim: SimWorld, id: StringName, e: Dictionary) -> void:
	var item := sim.carried_by(id)
	var bagged: bool = item != &"" and sim.entities[item].bagged
	for r in e.when_scared:
		if not r.has("else"):
			var cond := String(r.get("if", ""))
			if cond == "carrying" and item == &"":
				continue
			if cond == "carrying_unbagged" and (item == &"" or bagged):
				continue
			if cond == "carrying_bagged" and not bagged:
				continue
		var act := String(r.get("then", r.get("else", "resume")))
		match act:
			"leave":
				_leave(e)
			"break_item_and_leave":
				if item != &"":
					sim.release_item(item, e.cell)
					sim.entities[item].broken = true
					sim.entities[item].broken_by = id
				_leave(e)
			"drop_item":
				if item != &"":
					sim.release_item(item, e.cell)
					_go_back_for(e, item)
			"throw_item":
				if item != &"":
					e.throw_item = item   # thrown on her first flee step (NpcRules._flee_step)
					_go_back_for(e, item)
		return


## Throw the item up to balance.throw_distance tiles along `dir` from where she stands. It stops
## before a wall, counter, person or the ghost.
static func throw_now(sim: SimWorld, e: Dictionary, dir: Vector2i) -> void:
	var item: StringName = e.throw_item
	e.throw_item = &""
	if not sim.entities.has(item):
		return
	var start: Vector2i = e.cell
	var land := start
	if dir != Vector2i.ZERO:
		for _i in sim.balance.throw_distance:
			var n := land + dir
			if sim.is_blocked(n) or n == sim.ghost_cell():
				break
			land = n
	sim.release_item(item, land)
	sim.entities[item].thrown_from = start
	sim.entities[item].thrown_turn = sim.turn + 1


static func _leave(e: Dictionary) -> void:
	e.steps = [{"do": "walk", "to": String(e.exit_waypoint)}, {"do": "exit"}]
	e.step = 0
	e.wait_left = 0


## After the panic: walk to the item, pick it up (1 turn), then carry on with the current step.
static func _go_back_for(e: Dictionary, item: StringName) -> void:
	e.steps.insert(e.step, {"do": "take", "item": String(item)})
	e.steps.insert(e.step, {"do": "walk", "to_item": String(item)})


static func _walk_target(sim: SimWorld, s: Dictionary) -> Variant:
	if s.has("to"):
		return sim.waypoints.get(StringName(s.to))
	if s.has("to_item"):
		var item := StringName(s.to_item)
		return sim.entities[item].cell if sim.item_free(item) else null
	return null


## On the tile, or next to it when the tile can't be stood on (a counter or display).
static func _arrived(sim: SimWorld, cell: Vector2i, target: Vector2i) -> bool:
	if cell == target:
		return true
	return _reach(cell, target) and sim.is_blocked(target)


static func _reach(a: Vector2i, b: Vector2i) -> bool:
	return absi(a.x - b.x) + absi(a.y - b.y) <= 1


static func _face(e: Dictionary, cell: Vector2i) -> void:
	var d: Vector2i = cell - e.cell
	if d != Vector2i.ZERO:
		e.facing = Vector2i(signi(d.x), 0) if absi(d.x) >= absi(d.y) else Vector2i(0, signi(d.y))


## One line for the debug HUD: "walk → CounterFront", "wait 2", "done".
static func describe(e: Dictionary) -> String:
	if e.get("exited", false):
		return "left the room"
	if e.step >= e.steps.size():
		return "done"
	var s: Dictionary = e.steps[e.step]
	var what := String(s.get("do", "?"))
	match what:
		"walk": return "walk → %s" % s.get("to", s.get("to_item", "?"))
		"wait": return "wait %d" % (e.wait_left if e.wait_left > 0 else int(s.get("turns", 1)))
		"exit": return "exit"
	return "%s %s" % [what, s.get("item", "")]
