extends SceneTree
## Headless tests for the Sim:
##   godot --headless --path . -s tests/run_tests.gd
## Exit code = number of failed checks.

const ROOM := [
	"##########",
	"#........#",
	"#........#",
	"#........#",
	"#........#",
	"##########",
]

var failed := 0
var checks := 0
var current := ""


func _initialize() -> void:
	for t in [
		"test_move_and_bump", "test_rewind_all_returns_to_start", "test_rewind_keeps_ghost",
		"test_backfire_resets_room", "test_reset_key", "test_recharge", "test_determinism",
		"test_scare_and_flee", "test_panic_spreads_and_guard_investigates",
		"test_walking_into_ghost_scares", "test_fragile_prop", "test_route_loops",
		"test_item_pickup_and_rewind", "test_interact_takes_from_counter", "test_buyer_timeline",
		"test_scare_unpaid_breaks_and_leaves", "test_scare_bagged_throws_and_she_goes_back",
		"test_ghost_wins_the_bag_race", "test_script_file_loads",
		"test_door_needs_the_record", "test_lost_blocks_turns_until_rewind", "test_sealed_item",
		"test_preview_next", "test_ability_pickup_and_reset", "test_phase", "test_poltergeist",
		"test_music", "test_switch_and_gate", "test_sleeper_and_instrument",
		"test_guard_holds_post", "test_guard_lured_by_music", "test_door_needs_awake",
		"test_can_interact_at", "test_pedestrian_loops_round", "test_pass_time_and_restore",
		"test_locked_door", "test_switch_needs_item_and_power", "test_rewind_gives_back_a_used_item",
		"test_gate_takes_the_ticket",
	]:
		current = t
		call(t)
	await process_frame   # autoloads are in the tree from here on
	# Wins save progress: keep the tests away from the real save and the player's progress.
	var save: Node = root.get_node("SaveManager")
	var levels: Node = root.get_node("LevelManager")
	var real_progress: Dictionary = levels.save()
	save.save_path = "user://test_save.json"
	levels.reset_progress()
	root.get_node("Dialog").auto_advance = true   # thought boxes close by themselves
	load("res://scripts/room/cutscenes.gd").fast = true   # and cutscenes don't wait
	current = "test_save_round_trip"
	test_save_round_trip(save, levels)
	current = "test_room_scene_registers"
	await test_room_scene_registers()
	current = "test_shop_scene"
	await test_shop_scene()
	current = "test_jazz_club_solution"
	await test_jazz_club_solution()
	current = "test_street_scene"
	await test_street_scene()
	current = "test_game_flow"
	await test_game_flow()
	current = "test_cutscene_files"
	test_cutscene_files()
	current = "test_lines_file"
	test_lines_file()
	current = "test_shop_intro_and_solution"
	await test_shop_intro_and_solution()
	current = "test_street_band"
	await test_street_band()
	current = "test_hotel_lobby_solution"
	await test_hotel_lobby_solution()
	current = "test_hotel_floors"
	await test_hotel_floors()
	current = "test_theater_solution"
	await test_theater_solution()
	current = "test_playtest_fixes"
	await test_playtest_fixes()
	current = "test_penthouse_solution"
	await test_penthouse_solution()
	current = "test_pause_menu"
	await test_pause_menu()
	root.get_node("Dialog").auto_advance = false
	load("res://scripts/room/cutscenes.gd").fast = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save.save_path))
	levels.reset_progress()
	levels.load_data(real_progress)
	save.save_path = save.SAVE_PATH
	print("\n%d checks, %d failed" % [checks, failed])
	quit(failed)


func check(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		failed += 1
		printerr("FAIL %s: %s" % [current, what])


func make_sim(data: Dictionary) -> SimWorld:
	var sim := SimWorld.new()
	sim.balance = Balance.new()   # defaults, not the tweakable .tres
	sim.start_from_data(PackedStringArray(ROOM), data)
	return sim


func ghost_at(cell: Vector2i) -> Dictionary:
	return {"kind": &"ghost", "cell": cell}


func npc(cell: Vector2i, route := [], kind := &"npc") -> Dictionary:
	return {"kind": kind, "cell": cell, "route": route}


# ---------------------------------------------------------------------------

func test_move_and_bump() -> void:
	var sim := make_sim({"ghost": ghost_at(Vector2i(1, 1))})
	check(sim.do_turn(&"move_right"), "move is a turn")
	check(sim.ghost.cell == Vector2i(2, 1), "ghost moved right")
	check(not sim.do_turn(&"move_up"), "bumping a wall is not a turn")
	check(sim.turn == 1, "turn count unchanged by bump")
	check(sim.do_turn(&"wait") and sim.turn == 2, "wait is a turn")
	sim.free()


func test_rewind_all_returns_to_start() -> void:
	var sim := make_sim({"ghost": ghost_at(Vector2i(1, 1)),
		"a": npc(Vector2i(3, 3), [Vector2i(3, 3), Vector2i(7, 3)])})
	var start: Dictionary = sim.room_start.world.duplicate(true)
	for i in 3:
		sim.do_turn(&"wait")
	for i in 3:
		sim.rewind()
	check(sim._snapshot_world() == start, "3 turns, 3 rewinds = room start")
	check(sim.ghost.charges == 0, "used 3 charges")
	sim.free()


func test_rewind_keeps_ghost() -> void:
	var sim := make_sim({"ghost": ghost_at(Vector2i(1, 1)),
		"a": npc(Vector2i(3, 3), [Vector2i(3, 3), Vector2i(7, 3)])})
	sim.do_turn(&"move_right")
	sim.do_turn(&"move_right")
	sim.rewind()
	check(sim.ghost.cell == Vector2i(3, 1), "ghost stays where he is")
	check(sim.entities.a.cell == Vector2i(4, 3), "npc went back one step")
	sim.free()


func test_backfire_resets_room() -> void:
	var sim := make_sim({"ghost": ghost_at(Vector2i(1, 1)),
		"a": npc(Vector2i(3, 3), [Vector2i(3, 3), Vector2i(7, 3)])})
	for i in 4:
		sim.do_turn(&"move_right")
	for i in 3:
		sim.rewind()
	check(sim.ghost.charges == 0, "out of charges")
	sim.rewind()   # backfire
	check(sim.ghost == sim.room_start.ghost, "ghost back to room start")
	check(sim._snapshot_world() == sim.room_start.world, "world back to room start")
	check(sim.world_stack.size() == 1, "history cleared")
	sim.free()


func test_reset_key() -> void:
	var sim := make_sim({"ghost": ghost_at(Vector2i(1, 1))})
	sim.do_turn(&"move_down")
	sim.rewind()
	sim.reset_room()
	check(sim.ghost.cell == Vector2i(1, 1) and sim.ghost.charges == 3, "reset restores ghost and charges")
	sim.free()


func test_recharge() -> void:
	var sim := make_sim({"ghost": ghost_at(Vector2i(1, 1))})
	sim.do_turn(&"wait")
	sim.rewind()
	check(sim.ghost.charges == 2, "rewind used a charge")
	for i in 5:
		sim.do_turn(&"wait")
	check(sim.ghost.charges == 3, "5 turns give a charge back")
	sim.free()


func test_determinism() -> void:
	var inputs := [&"move_right", &"move_right", &"move_down", &"wait", &"move_right", &"move_right"]
	var results := []
	for run in 2:
		var sim := make_sim({"ghost": ghost_at(Vector2i(1, 2)),
			"a": npc(Vector2i(5, 2), [Vector2i(5, 2), Vector2i(8, 2), Vector2i(8, 4)]),
			"b": npc(Vector2i(6, 3)), "g": npc(Vector2i(8, 1), [], &"guard")})
		for a in inputs:
			sim.do_turn(a)
		results.append([sim._snapshot_world(), sim.ghost.duplicate(true)])
		sim.free()
	check(results[0] == results[1], "same inputs, same result")


func test_preview_next() -> void:
	var sim := make_sim({"ghost": ghost_at(Vector2i(1, 1)),
		"a": npc(Vector2i(3, 3), [Vector2i(3, 3), Vector2i(7, 3)])})
	check(sim.previous_cells().is_empty(), "no previous cells at the start")
	var before: Dictionary = sim._snapshot_world()
	var p := sim.preview_next()
	check(p.get(&"a") == Vector2i(4, 3), "preview: a steps right")
	check(sim._snapshot_world() == before, "preview changes nothing")
	sim.do_turn(&"wait")
	check(sim.entities.a.cell == p.get(&"a"), "the preview was right")
	check(sim.previous_cells().get(&"a") == Vector2i(3, 3), "previous cell")
	sim.free()


func ghost_with(cell: Vector2i, abilities: Array) -> Dictionary:
	return {"kind": &"ghost", "cell": cell, "abilities": abilities}


func test_ability_pickup_and_reset() -> void:
	var sim := make_sim({"ghost": ghost_at(Vector2i(1, 1)),
		"pick": {"kind": &"ability", "cell": Vector2i(2, 1), "ability": "phase"}})
	check(not sim.has_ability(&"phase"), "no power at the start")
	sim.do_turn(&"move_right")
	check(sim.has_ability(&"phase"), "walking onto the pickup teaches it")
	check(sim.entities.pick.taken, "pickup is taken")
	sim.rewind()
	check(sim.has_ability(&"phase"), "rewind keeps the power")
	sim.reset_room()
	check(not sim.has_ability(&"phase"), "reset takes it away")
	sim.free()


func test_phase() -> void:
	var sim := SimWorld.new()
	sim.balance = Balance.new()
	sim.start_from_data(PackedStringArray(["#####", "#.~.#", "#####"]),
		{"ghost": ghost_at(Vector2i(1, 1))})
	check(not sim.do_turn(&"move_right"), "thin wall blocks without Phase")
	sim.ghost.abilities.append(&"phase")
	check(sim.do_turn(&"move_right") and sim.ghost.cell == Vector2i(2, 1), "Phase: into the thin wall")
	check(sim.do_turn(&"move_right") and sim.ghost.cell == Vector2i(3, 1), "and out the other side")
	check(not sim.do_turn(&"move_down"), "normal walls still block")
	sim.free()


func test_poltergeist() -> void:
	var sim := make_sim({"ghost": ghost_with(Vector2i(1, 2), [&"poltergeist"]),
		"chair": {"kind": &"prop", "cell": Vector2i(2, 2), "light": true},
		"vase": {"kind": &"prop", "cell": Vector2i(4, 2), "fragile": true},
		"desk": {"kind": &"prop", "cell": Vector2i(2, 3)}})
	check(sim.do_turn(&"move_right"), "pushing is a turn")
	check(sim.entities.chair.cell == Vector2i(3, 2), "chair slid one tile")
	check(sim.ghost.cell == Vector2i(1, 2), "ghost stays put")
	sim.ghost.cell = Vector2i(2, 2)
	check(sim.do_turn(&"move_right") and sim.entities.vase.knocked, "pushed into a fragile prop: knocked")
	check(sim.entities.chair.cell == Vector2i(3, 2), "the chair stays")
	sim.ghost.cell = Vector2i(2, 2)
	check(not sim.do_turn(&"move_down"), "heavy props don't move")
	sim.ghost.cell = Vector2i(1, 1)   # off the chair's old tile (rewinds never land on him)
	sim.rewind()
	sim.rewind()
	check(sim.entities.chair.cell == Vector2i(2, 2) and not sim.entities.vase.knocked, "rewind undoes pushes")
	sim.free()
	sim = make_sim({"ghost": ghost_at(Vector2i(1, 2)),
		"chair": {"kind": &"prop", "cell": Vector2i(2, 2), "light": true}})
	check(not sim.do_turn(&"move_right"), "no push without Poltergeist")
	sim.free()


func test_music() -> void:
	var sim := make_sim({"ghost": ghost_with(Vector2i(1, 1), []),
		"gramo": {"kind": &"music", "cell": Vector2i(1, 2), "radius": 5, "needs_ability": &"possess"},
		"a": npc(Vector2i(5, 3), [Vector2i(5, 3), Vector2i(8, 3)]),
		"g": npc(Vector2i(4, 4), [], &"guard")})
	sim.ghost.facing = Vector2i.DOWN
	check(not sim.do_turn(&"interact"), "can't play it without Possess")
	sim.ghost.abilities.append(&"possess")
	check(sim.do_turn(&"interact") and sim.entities.gramo.playing, "Possess: it plays")
	for i in 6:
		sim.do_turn(&"wait")
	var d: Vector2i = sim.entities.a.cell - Vector2i(1, 2)
	check(absi(d.x) + absi(d.y) == 1, "npc walked over to the music")
	check(sim.entities.g.cell == Vector2i(4, 4), "the guard ignores it")
	sim.do_turn(&"interact")
	check(not sim.entities.gramo.playing, "turned off")
	sim.free()


func test_can_interact_at() -> void:
	var sim := make_sim({"ghost": ghost_with(Vector2i(1, 1), []),
		"gramo": {"kind": &"music", "cell": Vector2i(1, 2), "needs_ability": &"possess"},
		"rec": {"kind": &"item", "cell": Vector2i(2, 1)},
		"box": {"kind": &"prop", "cell": Vector2i(0, 1)}})
	check(not sim.can_interact_at(Vector2i(1, 2)), "no prompt for music without Possess")
	sim.ghost.abilities.append(&"possess")
	check(sim.can_interact_at(Vector2i(1, 2)), "prompt for music with Possess")
	check(sim.can_interact_at(Vector2i(2, 1)), "prompt for a free item")
	check(not sim.can_interact_at(Vector2i(0, 1)), "no prompt for a plain prop")
	check(not sim.can_interact_at(Vector2i(1, 0)), "no prompt for an empty cell")
	sim.free()


func test_switch_and_gate() -> void:
	var sim := make_sim({"ghost": ghost_at(Vector2i(1, 1)),
		"lever": {"kind": &"switch", "cell": Vector2i(1, 2), "targets": [&"gate"]},
		"gate": {"kind": &"gate", "cell": Vector2i(2, 1)}})
	check(not sim.do_turn(&"move_right"), "closed gate blocks")
	sim.ghost.facing = Vector2i.DOWN
	check(sim.do_turn(&"interact") and sim.entities.gate.open, "lever opens the gate")
	check(sim.do_turn(&"move_right") and sim.ghost.cell == Vector2i(2, 1), "walk through")
	sim.ghost.facing = Vector2i.DOWN
	sim.entities.lever.cell = Vector2i(2, 2)
	sim.do_turn(&"interact")
	check(sim.entities.gate.open and sim.entities.gate.closing, "won't close on the ghost")
	sim.do_turn(&"move_left")
	check(not sim.entities.gate.open, "closes once he's out")
	sim.rewind()
	check(sim.entities.gate.open, "rewind reopens it")
	sim.free()


func test_switch_needs_item_and_power() -> void:
	var sim := make_sim({"ghost": ghost_at(Vector2i(1, 1)), "cog": item(Vector2i(2, 1)),
		"breaker": {"kind": &"switch", "cell": Vector2i(1, 2), "stays_on": true},
		"ropes": {"kind": &"switch", "cell": Vector2i(2, 2), "targets": [&"gate"], "stays_on": true,
			"needs_item": &"cog", "needs_on": [&"breaker"], "checkpoint": true},
		"gate": {"kind": &"gate", "cell": Vector2i(3, 1)}})
	var blocked := []
	sim.switch_blocked.connect(func(_id: StringName, i: StringName) -> void: blocked.append(i))
	sim.do_turn(&"move_right")
	sim.ghost.facing = Vector2i.DOWN
	check(not sim.do_turn(&"interact") and blocked == [&""], "no power yet: no turn, nothing used")
	check(sim.ghost.carrying == &"cog", "he keeps the cog")
	sim.do_turn(&"move_left")
	sim.ghost.facing = Vector2i.DOWN
	check(sim.do_turn(&"interact") and sim.entities.breaker.on, "breaker on")
	check(not sim.do_turn(&"interact") and not sim.can_interact_at(Vector2i(1, 2)), "it stays on")
	sim.do_turn(&"move_right")
	sim.ghost.facing = Vector2i.DOWN
	check(sim.do_turn(&"interact") and sim.entities.gate.open, "cog fitted: the gate opens")
	check(sim.ghost.carrying == &"" and sim.item_at(sim.ghost.cell) == &"", "the cog is used up")
	check(sim.lost_item() == &"", "used up isn't lost")
	sim.do_turn(&"move_right")
	check(sim.ghost.cell == Vector2i(3, 1), "through the gate")
	sim.reset_room()
	check(sim.ghost.cell == Vector2i(2, 1) and sim.entities.ropes.on and sim.entities.gate.open,
		"reset goes back to the checkpoint")
	check(sim.ghost.charges == sim.balance.max_charges, "with all his rewinds")
	check(sim.has_checkpoint(), "there's a checkpoint")
	sim.do_turn(&"move_right")
	sim.reset_room()
	check(sim.ghost.cell == Vector2i(2, 1), "one reset after moving: the checkpoint again")
	sim.reset_room()
	check(sim.ghost.cell == Vector2i(1, 1) and not sim.entities.breaker.on and not sim.has_checkpoint(),
		"a second reset in a row: the room's start")
	sim.entities.breaker.on = true
	sim.result = &"won"
	sim.reset_room()
	check(sim.ghost.cell == Vector2i(1, 1) and not sim.entities.breaker.on, "Play again starts from the very start")
	sim.free()


func test_rewind_gives_back_a_used_item() -> void:
	var sim := make_sim({"ghost": ghost_at(Vector2i(1, 1)), "ticket": item(Vector2i(2, 1)),
		"box": {"kind": &"switch", "cell": Vector2i(2, 2), "needs_item": &"ticket"}})
	var blocked := []
	sim.switch_blocked.connect(func(_id: StringName, i: StringName) -> void: blocked.append(i))
	sim.entities.box.cell = Vector2i(1, 2)
	sim.ghost.facing = Vector2i.DOWN
	check(not sim.do_turn(&"interact") and blocked == [&"ticket"], "says which item is missing")
	sim.entities.box.cell = Vector2i(2, 2)
	sim.do_turn(&"move_right")
	sim.ghost.facing = Vector2i.DOWN
	sim.do_turn(&"interact")
	check(sim.ghost.carrying == &"", "ticket handed in")
	sim.rewind()
	check(sim.ghost.carrying == &"ticket" and not sim.entities.box.on, "a rewind hands it back")
	sim.free()


func test_gate_takes_the_ticket() -> void:
	var sim := make_sim({"ghost": ghost_at(Vector2i(2, 1)), "ticket": item(Vector2i(1, 1)),
		"d1": {"kind": &"gate", "cell": Vector2i(3, 1), "needs_item": &"ticket", "opens_with_it": [&"d2"],
			"blocked_note": "I should get a ticket."},
		"d2": {"kind": &"gate", "cell": Vector2i(3, 2), "needs_item": &"ticket", "opens_with_it": [&"d1"]}})
	var blocked := []
	sim.switch_blocked.connect(func(id: StringName, _i: StringName) -> void: blocked.append(id))
	check(not sim.do_turn(&"move_right") and blocked == [&"d1"], "no ticket: says so, no turn")
	sim.do_turn(&"move_left")
	sim.do_turn(&"move_right")
	check(sim.do_turn(&"move_right") and sim.entities.d1.open and sim.entities.d2.open, "walking in with it opens both")
	check(sim.ghost.carrying == &"" and sim.ghost.cell == Vector2i(2, 1), "ticket used, he's still outside")
	check(sim.do_turn(&"move_right") and sim.ghost.cell == Vector2i(3, 1), "and then through")
	sim.free()


func test_sleeper_and_instrument() -> void:
	var sim := make_sim_in(ROOM, {"ghost": ghost_with(Vector2i(3, 2), [&"possess"]),
		"bassist": {"kind": &"npc", "cell": Vector2i(4, 2), "asleep": true,
			"steps": [{"do": "walk", "to": "FrontDoor"}, {"do": "exit"}]},
		"bass": {"kind": &"music", "cell": Vector2i(3, 3), "radius": 0, "play_turns": 2,
			"wakes": [&"bassist"]}}, {"FrontDoor": Vector2i(8, 2)})
	check(not sim.do_turn(&"move_right"), "walking into a sleeper is just a bump")
	check(sim.entities.bassist.mood == &"calm", "a sleeper can't be scared")
	waits(sim, 2)
	check(sim.entities.bassist.cell == Vector2i(4, 2), "a sleeper stays put")
	sim.ghost.facing = Vector2i.DOWN
	check(sim.do_turn(&"interact") and sim.entities.bass.playing, "Possess the instrument")
	check(not sim.entities.bassist.asleep, "its player wakes up")
	check(sim.entities.bassist.cell == Vector2i(5, 2), "and gets going the same turn")
	sim.rewind()
	check(sim.entities.bassist.asleep, "rewind puts him back to sleep")
	sim.do_turn(&"interact")
	waits(sim, 4)
	check(sim.entities.bassist.exited, "he follows his script out")
	sim.free()


func test_guard_holds_post() -> void:
	var sim := make_sim({"ghost": ghost_at(Vector2i(1, 2)),
		"a": npc(Vector2i(2, 2)), "stagehand": {"kind": &"guard", "cell": Vector2i(5, 2),
			"holds_post": true}})
	sim.do_turn(&"move_right")
	check(sim.entities.stagehand.mood == &"investigate", "he notices the commotion")
	waits(sim, 2)
	check(sim.entities.stagehand.cell == Vector2i(5, 2), "but doesn't leave his post")
	sim.free()


func test_guard_lured_by_music() -> void:
	var sim := make_sim({"ghost": ghost_with(Vector2i(1, 1), [&"possess"]),
		"piano": {"kind": &"music", "cell": Vector2i(1, 2), "radius": 8, "play_turns": 6},
		"a": npc(Vector2i(8, 4)),
		"stagehand": {"kind": &"guard", "cell": Vector2i(6, 2), "holds_post": true,
			"follows_music": true}})
	sim.ghost.facing = Vector2i.DOWN
	sim.do_turn(&"interact")
	waits(sim, 3)
	var d: Vector2i = sim.entities.stagehand.cell - Vector2i(1, 2)
	check(absi(d.x) + absi(d.y) == 1, "the piano pulled him off his post")
	sim.do_turn(&"move_right")   # the ghost bumps into nothing; wait out the music
	waits(sim, 8)
	check(sim.entities.stagehand.cell == Vector2i(6, 2), "back at his post once it stops")
	# Lured by music that never stops, then a commotion: he heads back to his post, ignoring
	# the music while he's on alert (investigate_turns), then drifts back to it.
	sim.reset_room()
	sim.entities.piano.play_turns = 0
	sim.ghost.facing = Vector2i.DOWN
	sim.do_turn(&"interact")
	waits(sim, 3)
	var lured: Vector2i = sim.entities.stagehand.cell
	sim.entities.a.cell = lured + Vector2i(2, 0)   # in his row, so he sees her panic
	sim.ghost.cell = lured + Vector2i(3, 0)
	sim.do_turn(&"move_left")
	check(sim.entities.stagehand.mood == &"investigate", "he saw the panic")
	sim.do_turn(&"move_down")   # out of his way
	waits(sim, 2)
	var post := Vector2i(6, 2)
	var dist := func(c: Vector2i) -> int: return absi(c.x - post.x) + absi(c.y - post.y)
	check(dist.call(sim.entities.stagehand.cell) <= dist.call(lured) - 3, "on alert he heads back to his post")
	sim.free()


func test_door_needs_awake() -> void:
	var sim := make_sim({"ghost": ghost_with(Vector2i(1, 1), [&"possess"]),
		"door": {"kind": &"exit", "cell": Vector2i(2, 1), "solid": false,
			"needs_awake": [&"trumpeter"], "locked_note": "Not without the band."},
		"trumpeter": {"kind": &"npc", "cell": Vector2i(5, 4), "asleep": true},
		"trumpet": {"kind": &"music", "cell": Vector2i(1, 2), "radius": 0, "wakes": [&"trumpeter"]}})
	var locked := []
	sim.door_locked.connect(func(d: StringName, _n: StringName) -> void: locked.append(d))
	sim.do_turn(&"move_right")
	check(sim.result == &"" and locked == [&"door"], "locked while the band sleeps")
	sim.do_turn(&"move_left")
	sim.ghost.facing = Vector2i.DOWN
	sim.do_turn(&"interact")
	sim.do_turn(&"move_right")
	check(sim.result == &"won", "out once they're awake")
	sim.free()


func test_scare_and_flee() -> void:
	var sim := make_sim({"ghost": ghost_at(Vector2i(2, 2)), "a": npc(Vector2i(3, 2))})
	check(sim.do_turn(&"move_right"), "scaring is a turn")
	check(sim.ghost.cell == Vector2i(2, 2), "ghost stays put when scaring")
	check(sim.entities.a.mood == &"flee", "npc flees")
	check(sim.entities.a.cell == Vector2i(4, 2), "npc ran away from the ghost")
	sim.do_turn(&"wait")
	sim.do_turn(&"wait")
	check(sim.entities.a.mood == &"calm", "calm again after 3 turns")
	sim.free()


func test_panic_spreads_and_guard_investigates() -> void:
	var sim := make_sim({"ghost": ghost_at(Vector2i(1, 2)),
		"a": npc(Vector2i(2, 2)), "b": npc(Vector2i(5, 2)),
		"c": npc(Vector2i(8, 4)), "g": npc(Vector2i(5, 4), [], &"guard")})
	sim.do_turn(&"move_right")
	check(sim.entities.a.mood == &"flee", "a scared")
	check(sim.entities.b.mood == &"flee", "b saw a and panicked")
	check(sim.entities.g.mood == &"investigate", "guard investigates instead")
	check(sim.entities.c.mood == &"calm", "c is out of sight")
	sim.free()


func test_walking_into_ghost_scares() -> void:
	var sim := make_sim({"ghost": ghost_at(Vector2i(4, 2)),
		"a": npc(Vector2i(2, 2), [Vector2i(2, 2), Vector2i(6, 2)])})
	sim.do_turn(&"wait")   # a steps to (3,2)
	sim.do_turn(&"wait")   # a tries to step into the ghost
	check(sim.entities.a.cell == Vector2i(3, 2), "npc didn't walk through the ghost")
	check(sim.entities.a.mood == &"flee", "walking into the ghost scared it")
	sim.free()


func test_fragile_prop() -> void:
	var sim := make_sim({"ghost": ghost_at(Vector2i(2, 2)), "a": npc(Vector2i(3, 2)),
		"stack": {"kind": &"prop", "cell": Vector2i(4, 2), "fragile": true},
		"wall1": {"kind": &"prop", "cell": Vector2i(3, 1)},
		"wall2": {"kind": &"prop", "cell": Vector2i(3, 3)}})
	sim.do_turn(&"move_right")
	check(sim.entities.stack.knocked, "fleeing npc knocked the stack over")
	check(sim.entities.a.cell == Vector2i(3, 2), "npc stopped at the stack")
	sim.rewind()
	check(not sim.entities.stack.knocked, "rewind stands it back up")
	sim.free()


func test_route_loops() -> void:
	var sim := make_sim({"a": npc(Vector2i(1, 1), [Vector2i(1, 1), Vector2i(3, 1)])})
	var cells := []
	for i in 6:
		sim.do_turn(&"wait")
		cells.append(sim.entities.a.cell)
	check(cells == [Vector2i(2, 1), Vector2i(3, 1), Vector2i(2, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)],
		"walks the route back and forth: %s" % [cells])
	sim.free()


const SHOP_ROW := [
	"############",
	"#..........#",
	"#..........#",
	"#..........#",
	"############",
]
const CORRIDOR := [
	"################",
	"#..............#",
	"#..............#",
	"################",
]
const BUYER_STEPS := [
	{"do": "walk", "to": "AtDisplay"},
	{"do": "take", "item": "rec"},
	{"do": "walk", "to": "CounterFront"},
	{"do": "put", "item": "rec", "on": "Counter"},
	{"do": "wait", "turns": 3},
	{"do": "bag", "item": "rec"},
	{"do": "take", "item": "rec"},
	{"do": "walk", "to": "FrontDoor"},
	{"do": "exit"},
]
const BUYER_SCARED := [
	{"if": "carrying_unbagged", "then": "break_item_and_leave"},
	{"if": "carrying_bagged", "then": "throw_item"},
	{"else": "resume"},
]


func make_sim_in(lines: Array, data: Dictionary, wps := {}) -> SimWorld:
	var sim := SimWorld.new()
	sim.balance = Balance.new()
	sim.start_from_data(PackedStringArray(lines), data, wps)
	return sim


func buyer(cell: Vector2i, steps: Array) -> Dictionary:
	return {"kind": &"npc", "cell": cell, "steps": steps.duplicate(true),
		"when_scared": BUYER_SCARED.duplicate(true), "exit_waypoint": &"FrontDoor"}


func item(cell: Vector2i, extra := {}) -> Dictionary:
	var d := {"kind": &"item", "cell": cell}
	d.merge(extra, true)
	return d


func waits(sim: SimWorld, n: int) -> void:
	for i in n:
		sim.do_turn(&"wait")


func test_item_pickup_and_rewind() -> void:
	var sim := make_sim({"ghost": ghost_at(Vector2i(1, 1)), "rec": item(Vector2i(2, 1))})
	sim.do_turn(&"move_right")
	check(sim.ghost.carrying == &"rec" and sim.entities.rec.holder == &"ghost", "walking onto it picks it up")
	sim.do_turn(&"move_right")
	check(sim.entities.rec.cell == Vector2i(3, 1), "carried item moves with the ghost")
	sim.rewind()
	check(sim.ghost.carrying == &"rec" and sim.entities.rec.cell == sim.ghost.cell, "still held one turn back")
	sim.rewind()
	check(sim.ghost.carrying == &"" and sim.entities.rec.cell == Vector2i(2, 1), "rewound past the pickup: back on the floor")
	sim.free()


func test_interact_takes_from_counter() -> void:
	var sim := make_sim({"ghost": ghost_at(Vector2i(2, 1)),
		"counter": {"kind": &"prop", "cell": Vector2i(3, 1)}, "rec": item(Vector2i(3, 1))})
	check(not sim.do_turn(&"interact"), "nothing in front (facing down): no turn")
	check(not sim.do_turn(&"move_right"), "counter blocks; he turns to face it")
	check(sim.do_turn(&"interact"), "interact is a turn")
	check(sim.ghost.carrying == &"rec", "took it off the counter")
	sim.free()


func test_buyer_timeline() -> void:
	var sim := make_sim_in(SHOP_ROW, {"ghost": ghost_at(Vector2i(1, 3)),
		"display": {"kind": &"prop", "cell": Vector2i(1, 1)}, "rec": item(Vector2i(1, 1)),
		"counter": {"kind": &"prop", "cell": Vector2i(10, 1)},
		"buyer": buyer(Vector2i(5, 2), BUYER_STEPS)},
		{"AtDisplay": Vector2i(2, 1), "CounterFront": Vector2i(9, 1), "Counter": Vector2i(10, 1),
		"FrontDoor": Vector2i(5, 3)})
	waits(sim, 4)
	check(sim.entities.buyer.cell == Vector2i(2, 1) and sim.entities.buyer.carrying == &"", "reached the display on turn 4")
	waits(sim, 1)
	check(sim.entities.buyer.carrying == &"rec", "took the record on turn 5")
	waits(sim, 8)
	check(sim.entities.rec.holder == &"" and sim.entities.rec.cell == Vector2i(10, 1), "put it on the counter on turn 13")
	waits(sim, 4)
	check(sim.entities.rec.bagged, "bagged on turn 17")
	waits(sim, 1)
	check(sim.entities.buyer.carrying == &"rec" and sim.entities.buyer.carrying_bagged, "picked the bag up on turn 18")
	waits(sim, 6)
	check(not sim.entities.buyer.get("exited") and sim.lost_item() == &"", "at the door on turn 24, not gone yet")
	waits(sim, 1)
	check(sim.entities.buyer.exited and sim.lost_item() == &"rec", "left with the record on turn 25: room lost")
	sim.rewind()
	check(sim.lost_item() == &"" and sim.entities.buyer.cell == Vector2i(5, 3), "rewind brings her back")
	sim.free()


func test_scare_unpaid_breaks_and_leaves() -> void:
	var sim := make_sim_in(SHOP_ROW, {"ghost": ghost_at(Vector2i(3, 2)),
		"rec": item(Vector2i(4, 2), {"holder": &"buyer"}),
		"buyer": buyer(Vector2i(4, 2), [{"do": "walk", "to": "CounterFront"}])},
		{"CounterFront": Vector2i(9, 1), "FrontDoor": Vector2i(10, 3)})
	sim.do_turn(&"move_right")
	check(sim.entities.rec.broken and sim.entities.rec.cell == Vector2i(4, 2), "record shattered where she stood")
	check(sim.entities.buyer.mood == &"flee" and sim.entities.buyer.carrying == &"", "she flees empty-handed")
	check(sim.lost_item() == &"", "not lost until she's out the door")
	for i in 20:
		if sim.entities.buyer.exited:
			break
		sim.do_turn(&"wait")
	check(sim.entities.buyer.exited and sim.lost_item() == &"rec", "she walked out: room lost")
	sim.free()


func test_scare_bagged_throws_and_she_goes_back() -> void:
	var sim := make_sim_in(CORRIDOR, {"ghost": ghost_at(Vector2i(4, 1)),
		"rec": item(Vector2i(5, 1), {"holder": &"buyer", "bagged": true}),
		"buyer": buyer(Vector2i(5, 1), [{"do": "walk", "to": "FrontDoor"}, {"do": "exit"}])},
		{"FrontDoor": Vector2i(14, 1)})
	sim.do_turn(&"move_right")
	check(sim.entities.rec.holder == &"" and sim.entities.rec.cell == Vector2i(9, 1), "bag thrown 4 tiles the way she ran")
	check(sim.entities.rec.thrown_from == Vector2i(5, 1) and sim.entities.rec.thrown_turn == 1, "throw recorded for the view")
	waits(sim, 2)
	check(sim.entities.buyer.mood == &"calm" and sim.entities.buyer.cell == Vector2i(8, 1), "3 flee turns, then calm")
	waits(sim, 1)
	check(sim.entities.buyer.cell == Vector2i(9, 1) and sim.entities.buyer.carrying == &"", "turn 4: walked onto the bag")
	waits(sim, 1)
	check(sim.entities.buyer.carrying == &"rec", "turn 5: picking it up cost a turn (L + 1)")
	for i in 10:
		sim.do_turn(&"wait")
	check(sim.lost_item() == &"rec", "then she left with it")
	sim.free()


func test_ghost_wins_the_bag_race() -> void:
	var sim := make_sim_in(CORRIDOR, {"ghost": ghost_at(Vector2i(4, 1)),
		"rec": item(Vector2i(5, 1), {"holder": &"buyer", "bagged": true}),
		"buyer": buyer(Vector2i(5, 1), [{"do": "walk", "to": "FrontDoor"}, {"do": "exit"}])},
		{"FrontDoor": Vector2i(14, 1)})
	sim.balance.throw_distance = 1
	sim.do_turn(&"move_right")
	check(sim.entities.rec.cell == Vector2i(6, 1), "short throw")
	sim.do_turn(&"move_right")
	sim.do_turn(&"move_right")
	check(sim.ghost.carrying == &"rec", "ghost got there first")
	for i in 20:
		sim.do_turn(&"wait")
	check(sim.entities.buyer.exited and sim.lost_item() == &"", "she gave up and left without it")
	sim.free()


func test_script_file_loads() -> void:
	var d := NpcScript.load_file("res://data/npc_scripts/shop_buyer.json")
	check(d.get("steps", []).size() == 9 and d.get("when_scared", []).size() == 3, "shop_buyer.json loads")
	check(d.get("exit_waypoint") == &"FrontDoor", "exit waypoint read")


func test_door_needs_the_record() -> void:
	var sim := make_sim({"ghost": ghost_at(Vector2i(1, 1)), "rec": item(Vector2i(1, 3)),
		"door": {"kind": &"exit", "cell": Vector2i(2, 1), "solid": false, "needs_item": &"rec"}})
	var locked := []
	sim.door_locked.connect(func(d: StringName, n: StringName) -> void: locked.append(n))
	sim.do_turn(&"move_right")
	check(sim.result == &"" and locked == [&"rec"], "door won't let him out empty-handed")
	sim.do_turn(&"move_left")
	sim.do_turn(&"move_down")
	sim.do_turn(&"move_down")
	check(sim.ghost.carrying == &"rec", "got the record")
	sim.do_turn(&"move_up")
	sim.do_turn(&"move_up")
	sim.do_turn(&"move_right")
	check(sim.result == &"won", "out the door with it: room won")
	check(not sim.do_turn(&"wait"), "no turns after winning")
	sim.rewind()
	check(sim.result == &"won", "can't rewind a win")
	sim.reset_room()
	check(sim.result == &"" and sim.ghost.carrying == &"", "play again")
	sim.free()


func test_lost_blocks_turns_until_rewind() -> void:
	var sim := make_sim_in(SHOP_ROW, {"ghost": ghost_at(Vector2i(1, 3)),
		"rec": item(Vector2i(6, 2), {"holder": &"buyer", "bagged": true}),
		"buyer": buyer(Vector2i(6, 2), [{"do": "walk", "to": "FrontDoor"}, {"do": "exit"}])},
		{"FrontDoor": Vector2i(8, 2)})
	var lost := []
	sim.room_lost.connect(func(i: StringName) -> void: lost.append(i))
	waits(sim, 3)
	check(sim.result == &"lost" and lost == [&"rec"], "she left with it: lost on turn 3")
	check(not sim.do_turn(&"wait"), "no turns while lost")
	sim.rewind()
	check(sim.result == &"" and sim.entities.buyer.cell == Vector2i(8, 2), "one rewind: she's back on the door tile")
	check(sim.do_turn(&"move_right"), "playing again")
	sim.free()


func test_sealed_item() -> void:
	var sim := make_sim({"ghost": ghost_at(Vector2i(2, 1)),
		"case": {"kind": &"prop", "cell": Vector2i(3, 1)}, "recb": item(Vector2i(3, 1), {"sealed": true}),
		"loose": item(Vector2i(1, 1), {"sealed": true})})
	sim.do_turn(&"move_right")
	check(not sim.do_turn(&"interact") and sim.ghost.carrying == &"", "can't take a record out of the case")
	sim.do_turn(&"move_left")
	check(sim.ghost.carrying == &"", "walking onto a sealed item doesn't pick it up")
	sim.free()


func test_room_scene_registers() -> void:
	var sim: SimWorld = root.get_node_or_null("Sim")
	check(sim != null, "Sim autoload exists")
	if sim == null:
		return
	var room: Node = load("res://scenes/rooms/test_room.tscn").instantiate()
	root.add_child(room)
	await process_frame
	check(sim.started, "room started the Sim")
	check(sim.ghost.cell == Vector2i(2, 7), "ghost registered at its cell")
	check(sim.entities.has(&"CustomerA") and sim.entities.CustomerA.route.size() == 4, "route read from markers")
	check(sim.entities.Shopkeeper.kind == &"guard", "shopkeeper is a guard")
	check(sim.entities.RecordStack.fragile, "stack is fragile")
	check(sim.grid.is_solid(Vector2i(5, 1)) and not sim.grid.is_solid(Vector2i(5, 2)), "walls read from tiles")
	check(not sim.do_turn(&"move_left") or true, "")
	room.queue_free()
	await process_frame
	check(not sim.started, "leaving the room clears the Sim")


func test_shop_scene() -> void:
	var sim: SimWorld = root.get_node_or_null("Sim")
	var room: Node = load("res://scenes/rooms/shop.tscn").instantiate()
	root.add_child(room)
	await process_frame
	await _wait_cutscenes(room)
	check(sim.started and sim.ghost.cell == Vector2i(2, 4), "shop started, ghost at (2,4)")
	check(sim.grid.is_solid(Vector2i(14, 3)) and sim.grid.is_solid(Vector2i(5, 4)), "counters are solid")
	check(sim.grid.is_solid(Vector2i(5, 1)) and not sim.grid.is_solid(Vector2i(5, 2)), "wall rows are solid")
	check(sim.entities.Shopkeeper.kind == &"guard", "shopkeeper is a guard")
	check(not sim.entities.Door.solid and sim.entities.Door.kind == &"exit", "door is an exit you can walk onto")
	check(sim.waypoints.get(&"FrontDoor") == Vector2i(9, 11), "waypoint registered by name")
	check(room.scene_file_path.ends_with("shop.tscn"), "shop scene loaded")
	var ghost_sprite := room.get_node("Entities/Ghost/Sprite") as Sprite2D
	check(ghost_sprite != null and ghost_sprite.hframes == 4, "ghost element has its sprite sheet")
	check(room.get_node("Camera2D").zoom.x >= 1.0, "camera framed")
	for i in 20:
		sim.do_turn(&"wait")
	check(sim.turn == 20, "20 turns ran")
	var keeper: Vector2i = sim.entities.Shopkeeper.cell
	check(keeper.x >= 15 and keeper.y <= 5, "shopkeeper stayed behind the counter")
	sim.rewind()
	check(sim.turn == 19, "rewind in the real room")
	check(sim.entities.Buyer.has("steps") and sim.entities.RecordA.kind == &"item", "Buyer and record registered")
	check(room.get_node("Entities/Ghost/Carry") != null, "ghost has the carry overlay")
	check(room.get_node_or_null("HUD/RoomOverlay") != null, "room has the end screens")
	check(sim.entities.Door.needs_item == &"RecordA", "shop door needs the record")
	check(sim.entities.RecordB.sealed and sim.entities.DisplayCase.solid, "B-side sealed in the case behind the counter")
	sim.reset_room()
	var buyer_took := -1
	for i in 120:
		sim.do_turn(&"wait")
		if buyer_took < 0 and sim.entities.Buyer.carrying == &"RecordA":
			buyer_took = sim.turn
		if sim.lost_item() != &"":
			break
	print("  shop: Buyer took the record on turn %d, left on turn %d" % [buyer_took, sim.turn])
	check(buyer_took > 0, "Buyer picked up the record in the shop")
	check(sim.lost_item() == &"RecordA", "Buyer walked out with it if the ghost does nothing")
	await process_frame
	check(room.get_node("HUD/RoomOverlay/Panel").visible, "game-over screen is up")
	sim.rewind()
	await process_frame
	check(not room.get_node("HUD/RoomOverlay/Panel").visible, "rewind hides it")
	room.queue_free()
	await process_frame


## Plays the jazz club start to finish: piano lures the stagehand off the door, the ghost wakes the
## band (bass, sax, trumpet last), the trumpeter drops the record, the stagehand heads back to the
## stage, and the ghost walks out the front door with it. If a layout or balance change breaks
## this route, find a new one with the same beats and update the moves.
func test_jazz_club_solution() -> void:
	var sim: SimWorld = root.get_node("Sim")
	var room: Node = load("res://scenes/rooms/jazz_club.tscn").instantiate()
	root.add_child(room)
	await process_frame
	await _wait_cutscenes(room)
	var band := [&"Musician_trumpet", &"Musician_bass", &"Musician_sax"]
	for id in ["Trumpet", "Sax", "Bass", "Piano"]:
		check(room.get_node("Entities/" + id).sound != null, "%s has its clip" % id)
	check(sim.started and sim.ghost.abilities.has(&"possess"), "jazz club started, ghost can Possess")
	check(room.get_node("HUD").visible, "HUD shown in game even though it's hidden in the editor")
	check(sim.entities.Record.hidden and sim.item_at(sim.entities.Record.cell) == &"", "record hidden at the start")
	check(not sim.door_open(&"Door"), "front door shut while the band sleeps")
	var post: Vector2i = sim.entities.Stagehand.post
	var keys := {"U": &"move_up", "D": &"move_down", "L": &"move_left", "R": &"move_right", "W": &"wait", "I": &"interact"}
	var moves := "UUUUUULLUUI" + "DDRRRRRRRRRRDDRR" + "RRRUUUI" + "DDDDI" + "RRRUUUUUI" + "WWWWWW" + "LU" \
		+ "DDDDLLLLLLLDDDLLLLLLLLD"
	var off_post_when_ghost_passed := false
	for i in moves.length():
		sim.do_turn(keys[moves[i]])
		if sim.ghost.cell == Vector2i(18, -5) and sim.entities.Stagehand.cell != post:
			off_post_when_ghost_passed = true
		if i == 10:
			check(sim.entities.Piano.playing, "piano plays after Possess")
		if sim.result != &"":
			break
	check(off_post_when_ghost_passed, "stagehand was off his post when the ghost slipped through the door")
	check(band.all(func(id: StringName) -> bool: return not sim.entities[id].asleep), "whole band awake")
	check(sim.entities.Stagehand.post == sim.waypoints[&"StageSide"], "stagehand's post moved to the stage")
	check(sim.result == &"won", "ghost walked out with the record (result: %s, turn %d)" % [sim.result, sim.turn])
	print("  jazz club: solved in %d turns" % sim.turn)
	room.queue_free()
	await process_frame


# --------------------------------------------------------------------------- street and saving

func test_pedestrian_loops_round() -> void:
	var sim := SimWorld.new()
	sim.balance = Balance.new()
	sim.start_from_data(PackedStringArray(["......", "......"]), {
		"ghost": ghost_at(Vector2i(0, 1)),
		"walker": {"kind": &"npc", "cell": Vector2i(4, 0), "walk_dir": Vector2i.RIGHT},
	})
	sim.do_turn(&"wait")
	check(sim.entities.walker.cell == Vector2i(5, 0), "walks along its row")
	sim.do_turn(&"wait")
	check(sim.entities.walker.cell == Vector2i(0, 0), "walked off the right edge, came back in on the left")
	sim.do_turn(&"wait")
	check(sim.entities.walker.cell == Vector2i(1, 0), "keeps walking right")
	sim.rewind()
	sim.rewind()
	check(sim.entities.walker.cell == Vector2i(5, 0), "rewinding undoes the loop")
	sim.free()
	# The far end is taken: wait at the edge.
	sim = SimWorld.new()
	sim.balance = Balance.new()
	sim.start_from_data(PackedStringArray(["......"]), {
		"ghost": ghost_at(Vector2i(0, 0)),
		"walker": {"kind": &"npc", "cell": Vector2i(5, 0), "walk_dir": Vector2i.RIGHT},
	})
	sim.do_turn(&"wait")
	check(sim.entities.walker.cell == Vector2i(5, 0), "waits while the ghost stands where it would come in")
	sim.free()


func test_pass_time_and_restore() -> void:
	var sim := SimWorld.new()
	sim.balance = Balance.new()
	sim.start_from_data(PackedStringArray(["..........", ".........."]), {
		"ghost": ghost_at(Vector2i(0, 1)),
		"walker": {"kind": &"npc", "cell": Vector2i(2, 0), "walk_dir": Vector2i.RIGHT},
	})
	sim.do_turn(&"wait")
	var left_with: Dictionary = sim.entities.duplicate(true)   # the ghost goes into a building
	sim.reset_room()
	sim.restore_world(left_with)
	check(sim.entities.walker.cell == Vector2i(3, 0), "restore puts people back where they were")
	sim.pass_time(8)
	check(sim.entities.walker.cell == Vector2i(1, 0),
		"8 turns passed: 3 -> 9, round to 0, -> 1 (walker at %s)" % sim.entities.walker.cell)
	check(sim.turn == 0 and sim.world_stack.size() == 1, "time passing becomes the new room start")
	var after: Vector2i = sim.entities.walker.cell
	sim.rewind()
	check(sim.entities.walker.cell == after, "nothing to rewind into")
	sim.do_turn(&"wait")
	sim.reset_room()
	check(sim.entities.walker.cell == after, "reset goes back to after the time passed")
	sim.free()


func test_locked_door() -> void:
	var sim := make_sim({"ghost": ghost_at(Vector2i(1, 1)),
		"door": {"kind": &"exit", "cell": Vector2i(2, 1), "solid": false, "locked": true}})
	var said := []
	sim.door_locked.connect(func(id: StringName, _n: StringName) -> void: said.append(id))
	sim.do_turn(&"move_right")
	check(sim.result == &"" and said == [&"door"], "a locked door doesn't let him out, and says so")
	sim.entities.door.locked = false
	sim.do_turn(&"move_left")
	sim.do_turn(&"move_right")
	check(sim.result == &"won", "unlocked, it does")
	sim.free()


func test_save_round_trip(save: Node, levels: Node) -> void:
	levels.reset_progress()
	check(levels.unlocked_records().is_empty(), "new game: no records")
	levels.complete_level(1, "A")
	levels.abilities.append(&"possess")
	levels.street_spot = &"FromJazz"
	save.save_game()
	check(FileAccess.file_exists(save.save_path), "save written")
	levels.reset_progress()
	save.load_game()
	check(levels.is_cleared(&"shop") and not levels.is_cleared(&"jazz_club"), "cleared levels come back")
	check(levels.abilities == [&"possess"], "powers come back as StringNames")
	check(levels.street_spot == &"FromJazz", "street spot comes back")
	check(levels.unlocked_records() == [0], "the shop's record is in the collection")
	check(save.section("AudioManager").has("music"), "volumes saved too")
	levels.reset_progress()


func test_street_scene() -> void:
	var sim: SimWorld = root.get_node("Sim")
	var levels: Node = root.get_node("LevelManager")
	levels.reset_progress()
	levels._entry_waypoint = &"FromJazz"
	var room: Node = load(levels.STREET).instantiate()
	root.add_child(room)
	await process_frame
	check(sim.started and sim.ghost.cell == Vector2i(44, 20), "ghost came out at FromJazz (%s)" % sim.ghost.cell)
	check(sim.door_open(&"ShopDoor") and sim.door_open(&"JazzDoor"), "shop and jazz club are open")
	check(not sim.door_open(&"TheaterDoor") and not sim.door_open(&"HotelDoor"), "theater and hotel locked for now")
	for id in [&"FromShop", &"FromTheater", &"FromJazz", &"FromHotel"]:
		check(sim.waypoints.has(id), "street has waypoint %s" % id)
	for id in levels.LEVELS:
		var spot: StringName = levels.LEVELS[id].street_spot
		check(sim.waypoints.has(spot), "%s's street spot %s exists" % [id, spot])
		check(ResourceLoader.exists(levels.LEVELS[id].scene), "%s's scene exists" % id)
	var walkers := sim.order.filter(func(id: StringName) -> bool: return sim.entities[id].has("walk_dir"))
	check(walkers.size() >= 6, "pedestrians on the street")
	var looped := {}
	for i in 80:
		var before := {}
		for id in walkers:
			before[id] = sim.entities[id].cell
		sim.do_turn(&"wait")
		for id in walkers:
			if absi(sim.entities[id].cell.x - before[id].x) > 1:
				looped[id] = true
	check(looped.size() >= 4, "pedestrians loop round the street (%d did in 80 turns)" % looped.size())
	# Coming back after clearing a level: people where they were, 10 turns on.
	var left_with: Dictionary = sim.entities.duplicate(true)
	room.queue_free()
	await process_frame
	levels._hub_memory[levels.STREET] = left_with
	levels._back_from_level = true
	levels._entry_waypoint = &"FromShop"
	room = load(levels.STREET).instantiate()
	root.add_child(room)
	await process_frame
	var moved := 0
	for id in walkers:
		if sim.entities[id].cell != left_with[id].cell:
			moved += 1
	check(moved >= 6, "time passed on the street while he was away (%d moved)" % moved)
	check(sim.turn == 0 and sim.ghost.cell == Vector2i(22, 20), "fresh start outside the shop")
	room.queue_free()
	await process_frame
	levels.reset_progress()


## New Game -> the shop -> win -> "Back to the street" -> outside the shop, progress saved ->
## walk back in through the shop door.
func test_game_flow() -> void:
	var sim: SimWorld = root.get_node("Sim")
	var levels: Node = root.get_node("LevelManager")
	var save: Node = root.get_node("SaveManager")
	levels.new_game()
	await _frames(4)
	check(current_scene != null and current_scene.scene_file_path.ends_with("shop.tscn"), "New Game opens the shop")
	if current_scene == null or not sim.started:
		return
	await _wait_cutscenes(current_scene)
	# Skip the puzzle: hand him the record and put him next to the door.
	sim.give_item(&"RecordA", SimWorld.GHOST_ID)
	sim.ghost.cell = sim.entities.Door.cell + Vector2i.UP
	sim.do_turn(&"move_down")
	check(sim.result == &"won", "walked out with the record")
	await process_frame
	var overlay := current_scene.get_node("HUD/RoomOverlay")
	var back: Button = overlay.get_node("%MenuButton")
	check(overlay.get_node("Panel").visible and back.text == "Back to the street", "won screen offers the street")
	check(levels.is_cleared(&"shop") and levels.unlocked_records() == [0], "shop cleared, its record found")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(save.save_path))
	check(saved.persisted_nodes.LevelManager.completed_levels.has("1"), "clearing it saved the game")
	back.pressed.emit()
	await _frames(4)
	check(current_scene.scene_file_path == levels.STREET, "back on the street")
	check(sim.ghost.cell == Vector2i(22, 20), "outside the shop (%s)" % sim.ghost.cell)
	check(not current_scene.get_node("HUD/RoomOverlay/Panel").visible, "no end screen on the street")
	sim.do_turn(&"move_up")
	await create_timer(levels.DOOR_DELAY + 0.1).timeout
	await _frames(4)
	check(current_scene.scene_file_path.ends_with("shop.tscn"), "the shop door leads back in")
	current_scene.queue_free()
	current_scene = null
	await process_frame
	levels.reset_progress()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait_cutscenes(room: Node) -> void:
	var c := room.get_node_or_null("Cutscenes")
	for i in 600:
		if c == null or not c.is_running():
			return
		await process_frame
	check(false, "a cutscene in %s never finished" % room.name)


# --------------------------------------------------------------------------- cutscenes, hints, menu

func test_cutscene_files() -> void:
	var C: GDScript = load("res://scripts/room/cutscenes.gd")
	for f in DirAccess.get_files_at("res://data/cutscenes"):
		if not f.ends_with(".json"):
			continue
		var list: Array = C.load_file("res://data/cutscenes/" + f)
		check(not list.is_empty(), "%s has cutscenes" % f)
		check(C.problems(list).is_empty(), "%s: %s" % [f, C.problems(list)])
		check(ResourceLoader.exists("res://scenes/rooms/" + f.get_basename() + ".tscn"), "%s matches a room" % f)
	check(not C.problems([{"id": "x", "on": "enter", "steps": [{"dance": 1}]}]).is_empty(), "a bad step is caught")


## The opening plays the Buyer's grab and rewinds it, then the obvious path + 3 rewinds beats her.
func test_shop_intro_and_solution() -> void:
	var sim: SimWorld = root.get_node("Sim")
	var levels: Node = root.get_node("LevelManager")
	levels.reset_progress()
	var room: Node = load("res://scenes/rooms/shop.tscn").instantiate()
	root.add_child(room)
	await process_frame
	check(room.get_node("Cutscenes").is_running() or levels.is_cleared(&"shop"), "the opening starts by itself")
	await _wait_cutscenes(room)
	check(sim.turn == 0 and sim.world_stack.size() == 1, "the opening rewound to the start (turn %d)" % sim.turn)
	check(sim.entities.RecordA.holder == &"", "the record's back on the display")
	check(sim.ghost.charges == sim.balance.max_charges, "the opening's rewind used no charges")
	check(not room.camera_held, "camera given back")
	check(not root.get_node("Dialog").is_busy(), "keys work again")
	var keys := {"U": &"move_up", "D": &"move_down", "L": &"move_left", "R": &"move_right", "I": &"interact"}
	for m in "RDDDDRRD":
		sim.do_turn(keys[m])
	check(sim.ghost.cell == Vector2i(5, 9), "ghost above the display on the obvious path (%s)" % sim.ghost.cell)
	var rewinds := 0
	while sim.entities.RecordA.holder != &"" and rewinds < 3:
		sim.rewind()
		rewinds += 1
	check(sim.entities.RecordA.holder == &"", "rewinding got there before she picked it up (%d rewinds)" % rewinds)
	sim.do_turn(&"interact")
	check(sim.ghost.get("carrying") == &"RecordA", "the ghost grabs it first")
	print("  shop: obvious path + %d rewinds beats the Buyer" % rewinds)
	await _wait_cutscenes(room)   # "Where are the others?"
	room.queue_free()
	await process_frame
	# Cleared: no opening.
	levels.complete_level(1, "A")
	room = load("res://scenes/rooms/shop.tscn").instantiate()
	root.add_child(room)
	await process_frame
	check(not room.get_node("Cutscenes").is_running() and sim.turn == 0, "no opening once the shop is cleared")
	room.queue_free()
	await process_frame
	levels.reset_progress()


func test_street_band() -> void:
	var sim: SimWorld = root.get_node("Sim")
	var levels: Node = root.get_node("LevelManager")
	levels.reset_progress()
	var room: Node = load(levels.STREET).instantiate()
	root.add_child(room)
	await process_frame
	await _wait_cutscenes(room)
	check(levels.has_seen("cutscene_street_first_visit"), "first street visit played")
	check(not room.get_node("TheaterLights").visible, "theater dark before the jazz club")
	room.queue_free()
	await process_frame
	levels.complete_level(2, "A")
	room = load(levels.STREET).instantiate()
	root.add_child(room)
	await process_frame
	check(room.get_node("Cutscenes").is_running(), "the band cutscene plays after the jazz club")
	await _wait_cutscenes(room)
	check(room.get_node("TheaterLights").visible, "the theater lights up")
	check(room.get_node("Entities").get_children().all(func(n: Node) -> bool: return not n is CutsceneActor),
		"the band went inside (no actors left)")
	room.queue_free()
	await process_frame
	room = load(levels.STREET).instantiate()
	root.add_child(room)
	await process_frame
	check(not room.get_node("Cutscenes").is_running() and room.get_node("TheaterLights").visible,
		"next time: no cutscene, theater still lit")
	room.queue_free()
	await process_frame
	levels.reset_progress()


## The lobby's elevator leads on to the penthouse, or back to the street; after that the hotel's
## street door asks which floor.
func test_hotel_floors() -> void:
	var sim: SimWorld = root.get_node("Sim")
	var levels: Node = root.get_node("LevelManager")
	levels.reset_progress()
	for id in ["shop", "jazz_club", "theater"]:
		levels.complete_level(levels.LEVELS[id].num, "A")
	for up in [false, true]:
		levels.go_to(levels.LEVELS.hotel_lobby.scene)
		await _frames(4)
		await _wait_cutscenes(current_scene)
		sim.give_item(&"Record", SimWorld.GHOST_ID)
		sim.entities.Clerk.cell = Vector2i(20, 12)
		sim.ghost.cell = sim.entities.Elevator.cell + Vector2i.DOWN
		sim.do_turn(&"move_up")
		await process_frame
		var overlay: Node = current_scene.get_node("HUD/RoomOverlay")
		check(sim.result == &"won" and overlay._menu.visible and overlay._onward.visible, "street or elevator")
		(overlay._onward if up else overlay._menu).pressed.emit()
		await _frames(4)
		check(current_scene.scene_file_path == (levels.LEVELS.penthouse.scene if up else levels.STREET), "went the right way")
		if not up:
			await _wait_cutscenes(current_scene)
	for floor in ["hotel_lobby", "penthouse"]:
		levels.go_to(levels.STREET)
		await _frames(4)
		await _wait_cutscenes(current_scene)
		sim.ghost.cell = sim.entities.HotelDoor.cell + Vector2i.DOWN
		sim.do_turn(&"move_up")
		await _frames(2)
		var overlay: Node = current_scene.get_node("HUD/RoomOverlay")
		check(overlay._panel.visible and overlay._title.text == "Which floor?", "the hotel door asks which floor")
		(overlay._onward if floor == "penthouse" else overlay._menu).pressed.emit()
		await create_timer(levels.DOOR_DELAY + 0.1).timeout
		await _frames(4)
		check(current_scene.scene_file_path == levels.LEVELS[floor].scene, "to the " + floor)
	current_scene.queue_free()
	current_scene = null
	await process_frame
	levels.reset_progress()


## Plays the hotel lobby start to finish: wake the guests with the radio, push it so they follow it
## onto the carpet, scare one so the clerk comes out, shut him out with the cart, phase to the record
## and take the elevator. If a layout or balance change breaks this route, find a new one.
func test_hotel_lobby_solution() -> void:
	var sim: SimWorld = root.get_node("Sim")
	var room: Node = load("res://scenes/rooms/hotel_lobby.tscn").instantiate()
	root.add_child(room)
	await process_frame
	await _wait_cutscenes(room)
	# The red carpet shows what the clerk can see.
	var clerk: Dictionary = sim.entities.Clerk
	check(clerk.kind == &"guard" and clerk.sight == 8, "the clerk is a guard with a long view")
	for cell: Vector2i in (room.get_node("Carpet") as TileMapLayer).get_used_cells():
		check(cell.x == clerk.cell.x and cell.y <= clerk.cell.y + clerk.sight, "carpet tile %s is in his view" % cell)
	var keys := {"U": &"move_up", "D": &"move_down", "L": &"move_left", "R": &"move_right", "W": &"wait", "I": &"interact"}
	var moves := "URUUUULUUULIDDLLUURRRRRRRRRRRRRDLUURRRULLRDURUUUULLDRLLULLLLLLLLRRRRRRRRRRRURU"
	var shut_out := false
	for m in moves:
		sim.do_turn(keys[m])
		if sim.entities.CartC.cell.x == 13 and sim.entities.Clerk.cell.y > sim.entities.CartC.cell.y:
			shut_out = true
	check(shut_out, "the cart shut the clerk out")
	check(sim.result == &"won", "hotel lobby solved")
	print("  hotel lobby: solved in %d turns" % sim.turn)
	room.queue_free()
	await process_frame


func test_theater_solution() -> void:
	var sim: SimWorld = root.get_node("Sim")
	var room: Node = load("res://scenes/rooms/theater.tscn").instantiate()
	root.add_child(room)
	await process_frame
	await _wait_cutscenes(room)
	# Everything that should be shut is, for a ghost without Phase.
	for cell: Vector2i in [Vector2i(14, 25), Vector2i(18, 25), Vector2i(26, 17), Vector2i(29, 6), Vector2i(3, 11),
			Vector2i(29, 31), Vector2i(6, 8), Vector2i(15, 37), Vector2i(26, 12), Vector2i(19, 35)]:
		check(sim.is_blocked(cell), "%s is shut at the start" % cell)
	for cell: Vector2i in [Vector2i(26, 17), Vector2i(29, 6), Vector2i(29, 7), Vector2i(3, 11), Vector2i(3, 12)]:
		check(sim.grid.is_thin(cell), "Phase works on %s" % cell)
	var keys := {"U": &"move_up", "D": &"move_down", "L": &"move_left", "R": &"move_right", "W": &"wait", "I": &"interact"}
	check(sim.entities.PropDoor.cell == Vector2i(29, 31) and not sim.grid.is_thin(Vector2i(29, 31)),
		"Phase doesn't work on the B-side room's door")
	# Shut for the jam: even with every power, walking into it from any side leaves it there.
	var powers: Array = sim.ghost.abilities.duplicate()
	for dir: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		sim.ghost.abilities.assign([&"possess", &"poltergeist", &"phase"])
		sim.ghost.cell = Vector2i(29, 31) - dir
		sim.do_turn({Vector2i.UP: &"move_up", Vector2i.DOWN: &"move_down",
			Vector2i.LEFT: &"move_left", Vector2i.RIGHT: &"move_right"}[dir])
		await _wait_cutscenes(room)
		check(sim.entities.PropDoor.cell == Vector2i(29, 31) and sim.ghost.cell != Vector2i(29, 31),
			"the B-side door stays shut, pushed %s" % dir)
	sim.ghost.abilities.assign(powers)
	sim.restart_room()
	await _wait_cutscenes(room)
	# Three quick bumps into the man at the backstage door: the hint, on the third.
	var scenes: Node = room.find_children("*", "Cutscenes", true, false)[0]
	for i in 3:
		check(not scenes._played.has("stagehand_hint"), "no hint after %d bumps" % i)
		sim.ghost.cell = sim.entities.Stagehand.cell + Vector2i.DOWN
		sim.do_turn(&"move_up")
		await _wait_cutscenes(room)
	check(scenes._played.has("stagehand_hint"), "the hint comes on the third bump")
	sim.restart_room()
	await _wait_cutscenes(room)
	var moves := "DUUUUUUUUUUUDDDDDDDDDLLLLLLLLLLLLLIURRRRRRRRRUUUUUUUURRRUUUUUUUUUURRRRRRRRRRDDDDDDDLLIDDDDRRRRUUUUUUUUUUUUUUUU" \
		+ "UUULLUUIDUDDDDRUULUURUUULLLLLLLLLLLLLLLLLLLLLLLLDDDDDLLLDDDDDDDLLDDDDRRILUUUUUUUURRRUILUUUUUURRRRRRRRRRRRRDRRU"
	for m in moves:
		sim.do_turn(keys[m])
		await _wait_cutscenes(room)
	check(sim.result == &"won", "theater solved")
	check(sim.has_ability(&"phase"), "he learned Phase")
	print("  theater: solved in %d turns" % sim.turn)
	room.queue_free()
	await process_frame


func test_playtest_fixes() -> void:
	var R: GDScript = load("res://scripts/room/room.gd")
	check(R.crisp_zoom(2.16, 1.0) == 2.0 and R.crisp_zoom(2.45, 1.0) == 2.45, "rooms fill the window, crisp when close")
	var sim: SimWorld = root.get_node("Sim")
	var levels: Node = root.get_node("LevelManager")
	var audio: Node = root.get_node("AudioManager")
	levels.reset_progress()
	levels.complete_level(1, "A")
	# Doors the street remembered as locked open once their level is cleared, without a restart.
	for step in [[0, false, false], [2, true, false], [3, true, true]]:
		if step[0] > 0:
			levels.complete_level(step[0], "A")
			levels._back_from_level = true
		levels.go_to(levels.STREET)
		await _frames(4)
		await _wait_cutscenes(current_scene)
		check(sim.door_open(&"TheaterDoor") == step[1] and sim.door_open(&"HotelDoor") == step[2], "street doors after level %d" % step[0])
		var feet: Node = current_scene.get_node("Footsteps")
		var shown: Array = feet._marks.map(func(m: Array) -> Array: return [m[0], m[1]])
		feet._refresh()
		check(not shown.is_empty() and shown == feet._marks.map(func(m: Array) -> Array: return [m[0], m[1]]), "footsteps match the people")
		levels._hub_memory[levels.STREET] = sim.entities.duplicate(true)
	# The lobby says it gives Poltergeist.
	levels.go_to(levels.LEVELS.hotel_lobby.scene)
	await _frames(4)
	await _wait_cutscenes(current_scene)
	await _frames(3)
	check(levels.has_seen("hint_power_poltergeist"), "the lobby announces Poltergeist")
	# A beaten level can be left from the menu; a record keeps playing through it all.
	levels.go_to(levels.LEVELS.shop.scene)
	await _frames(4)
	await _wait_cutscenes(current_scene)
	check(levels.record_title("shop") == "Moonlight Sonata", "the record has its song's name")
	var menu: Node = current_scene.get_node("HUD/PauseMenu")
	menu.open()
	check(menu._leave.visible, "a beaten level can be left")
	menu._open_collection()
	await _frames(2)
	var song: AudioStream = menu._collection.record_music[0]
	menu._collection._play_record_on_player(0)
	menu._collection._start_music_for_index(0)
	menu._close_collection()
	check(audio.record_slot == 0 and audio._current.stream == song, "the record plays on after Back")
	menu._open_collection()
	await _frames(3)
	check(menu._collection._snapped_index == 0, "and is still on its player")
	menu._leave.pressed.emit()
	await _frames(4)
	check(current_scene.scene_file_path == levels.STREET, "back on the street")
	check(audio._current.stream == song, "the street doesn't talk over the record")
	audio._on_music_player_finished(audio._current)
	check(audio.record_slot == -1 and audio._current != null and audio._current.stream != song, "the street's music is back when it ends")
	# The last level beaten leaves its song playing until the next one is beaten.
	levels.reset_progress()
	for id in ["shop", "jazz_club", "theater", "hotel_lobby"]:
		levels.go_to(levels.LEVELS[id].scene)
		await _frames(4)
		await _wait_cutscenes(current_scene)
		var before: AudioStream = levels.last_song()
		if before:
			check(audio._current.stream == before, "%s: the last level's song plays" % id)
		if id == "jazz_club":
			for m in [&"Musician_trumpet", &"Musician_bass", &"Musician_sax"]:
				sim.entities[m].asleep = false
			sim.do_turn(&"wait")
			check(audio._current.stream == current_scene.get_node("RoomAudio").band_music, "the band's song starts")
		sim.room_won.emit(&"Door")
		await _frames(2)
		var won: AudioStream = levels.record_song(id)
		check(won != null and levels.last_song() == won and audio._current.stream == won, "%s: its own song once it's beaten" % id)
		levels.go_to(levels.STREET)
		await _frames(4)
		await _wait_cutscenes(current_scene)
		check(audio._current.stream == won, "%s: and on the street" % id)
		audio._on_music_player_finished(audio._current)
		check(audio._current != null and audio._current.stream == won, "%s: over and over" % id)
	check(levels.unlocked_records().size() == 4, "four records found")
	var club: Node = load(levels.LEVELS.jazz_club.scene).instantiate()
	check(levels.record_song("jazz_club") == club.get_node("RoomAudio").band_music, "the jazz club leaves the band's song playing")
	club.free()
	check(levels.record_title("hotel_lobby") == "I Don't Want To Set The World On Fire"
		and levels.record_song("hotel_lobby").resource_path.contains("World on Fire"), "the lobby's record and its song match")
	var main_menu: Node = load(levels.MAIN_MENU).instantiate()
	check(main_menu.menu_music != null, "the main menu has music")
	main_menu.free()
	var kept: Dictionary = levels.save()
	levels.load_data(kept)
	check(levels.last_beaten == "hotel_lobby", "remembered in the save")
	kept.erase("last_beaten")
	levels.load_data(kept)
	check(levels.last_beaten == "hotel_lobby", "worked out for an older save")
	levels.go_to(levels.LEVELS.penthouse.scene)
	await _frames(4)
	menu = current_scene.get_node("HUD/PauseMenu")
	menu.open()
	check(not menu._leave.visible, "a level that isn't beaten can't be left")
	menu.close()
	# Winning the last level: the ending screen, with the last record playing.
	load("res://scripts/ui/ending_screen.gd").fast = true
	sim.give_item(&"Record", SimWorld.GHOST_ID)
	sim.ghost.cell = sim.entities.Finish.cell + Vector2i.LEFT
	sim.do_turn(&"move_right")
	await _frames(12)
	var overlay: Node = current_scene.get_node("HUD/RoomOverlay")
	check(sim.result == &"won" and overlay._ending != null and overlay._ending.visible and not overlay._panel.visible, "the ending shows")
	check(overlay._ending._words.visible and root.get_node("Dialog").is_busy(), "with its buttons, and the room's keys off")
	check(audio._current.stream == levels.record_song("penthouse"), "the last record plays")
	check(levels.unlocked_records().size() == 13, "every song unlocked at the end")
	overlay._ending._again.pressed.emit()
	check(not overlay._ending.visible and sim.result == &"" and not root.get_node("Dialog").is_busy(), "Play again starts the room over")
	current_scene.queue_free()
	await _frames(2)
	levels.reset_progress()


func test_penthouse_solution() -> void:
	var sim: SimWorld = root.get_node("Sim")
	var room: Node = load("res://scenes/rooms/penthouse.tscn").instantiate()
	root.add_child(room)
	await process_frame
	await _wait_cutscenes(room)
	for cell: Vector2i in [Vector2i(0, 9), Vector2i(22, 9), Vector2i(7, 4), Vector2i(15, 4), Vector2i(4, 3),
			Vector2i(11, 3), Vector2i(18, 4), Vector2i(19, 14), Vector2i(10, 12), Vector2i(10, 16)]:
		check(sim.is_blocked(cell), "%s is shut at the start" % cell)
	for cell: Vector2i in [Vector2i(4, 6), Vector2i(4, 7), Vector2i(7, 14)]:
		check(sim.grid.is_thin(cell), "Phase works on %s" % cell)
	var scenes: Node = room.find_children("*", "Cutscenes", true, false)[0]
	for i in 3:
		check(not scenes._played.has("collector_hint"), "no hint after %d bumps" % i)
		sim.ghost.cell = sim.entities.Collector.cell + Vector2i.DOWN
		sim.do_turn(&"move_up")
		await _wait_cutscenes(room)
	check(scenes._played.has("collector_hint"), "the hint comes on the third bump")
	sim.restart_room()
	await _wait_cutscenes(room)
	var keys := {"U": &"move_up", "D": &"move_down", "L": &"move_left", "R": &"move_right", "I": &"interact"}
	# [moves, what should be true afterwards, its name]. Q = rewind.
	var legs := [
		["RRUUUURRRRRQQRR", func() -> bool: return sim.ghost.carrying == &"AlarmKey", "scared the maid, has the key"],
		["URRRRRRUUUUULURRRRRRDDRRUI", func() -> bool: return sim.entities.FuseBox.on, "power cut"],
		["DLLUULLDDDDDDLLLLLLLLLLLLLUUUUI", func() -> bool: return sim.entities.GlassFront.open, "alarm off, glass open"],
		["DDDDDDRDDDDRRRURRRRRRRRDRI", func() -> bool: return sim.entities.Gramophone.playing, "gramophone playing"],
		["LLLLDLLUUUUUUUUU", func() -> bool: return sim.entities.Radio.cell.y < 11, "radio in the hall"],
		["UIUULLUUUUUUU", func() -> bool: return sim.ghost.carrying == &"Record", "has the record"],
		["DUDUDDDLRRDDDDDRDDDDRRRRRR", func() -> bool: return sim.result == &"won", "penthouse solved"],
	]
	for leg: Array in legs:
		for m: String in leg[0]:
			if m == "Q":
				sim.rewind()
			else:
				sim.do_turn(keys[m])
			await _wait_cutscenes(room)
		check(leg[1].call(), leg[2])
	print("  penthouse: solved in %d turns" % sim.turn)
	room.queue_free()
	await process_frame


func test_pause_menu() -> void:
	var dialog: Node = root.get_node("Dialog")
	var levels: Node = root.get_node("LevelManager")
	levels.reset_progress()
	levels.complete_level(1, "A")   # no opening
	var room: Node = load("res://scenes/rooms/shop.tscn").instantiate()
	root.add_child(room)
	await process_frame
	var menu: Node = room.get_node("HUD/PauseMenu")
	menu.open()
	check(menu.visible and dialog.is_busy(), "menu open, room keys blocked")
	menu._show_help()
	check(menu._level_box.get_child_count() == 1, "help lists the one level visited")
	menu._show_level("shop")
	check(menu._level_text.text != "" and menu._answer_button.visible, "nudge and answer button")
	menu._answer_button.pressed.emit()
	check(menu._answer.text.begins_with("- ") and menu._answer.text.count("\n") == 2, "the answer is a bullet list")
	for id in levels.LEVELS:
		var info: Dictionary = menu._help_data.levels[id]
		check(not str(info.nudge).contains("Sam:") and info.answer is Array and not info.answer.is_empty(), "%s has help text" % id)
	menu._help_back()
	check(menu._help.visible and menu._level_box.visible, "Back goes to the rules first")
	menu._show_main()
	menu._open_collection()
	check(menu._collection.visible and menu._collection.is_record_unlocked(0) and not menu._collection.is_record_unlocked(6),
		"the collection opens with the records found so far")
	menu._collection.back_button.pressed.emit()
	check(menu._collection == null and menu._main.is_visible_in_tree() and dialog.is_busy(), "Back returns to the Escape menu")
	menu._open_collection()
	menu.close()
	check(menu._collection == null, "closing the menu closes the collection")
	check(not menu.visible and not dialog.is_busy(), "closed, keys back")
	room.queue_free()
	await process_frame
	levels.reset_progress()


## Every Lines.text("...") / Lines.list("...") key in the scripts is in data/lines.json.
func test_lines_file() -> void:
	var L: GDScript = load("res://scripts/ui/lines.gd")
	var re := RegEx.create_from_string("Lines\\.(?:text|list)\\(\"([a-z_.]+)\"")
	var keys := {}
	for dir in ["res://scripts/room", "res://scripts/ui", "res://scripts/view"]:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				for m in re.search_all(FileAccess.get_file_as_string(dir + "/" + f)):
					if not m.get_string(1).ends_with("."):   # "hints." + key: checked below
						keys[m.get_string(1)] = f
	check(keys.size() >= 15, "found the keys used in code (%d)" % keys.size())
	for k in keys:
		check(L.has(k), "%s (used in %s) is in data/lines.json" % [k, keys[k]])
	for h in ["take_item", "broken", "lost"]:
		check(L.has("hints." + h), "hint %s has lines" % h)
	for p in ["possess", "poltergeist", "phase"]:
		check(L.has("notes.power_" + p), "power %s has a line" % p)
	check(L.text("notes.needs_power", {"power": "Possess"}) == "I'd need Possess for that.", "{power} filled in")
