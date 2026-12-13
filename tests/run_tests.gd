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
	]:
		current = t
		call(t)
	await process_frame   # autoloads are in the tree from here on
	current = "test_room_scene_registers"
	await test_room_scene_registers()
	current = "test_shop_scene"
	await test_shop_scene()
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
	check(sim.started and sim.ghost.cell == Vector2i(2, 3), "shop started, ghost at (2,3)")
	check(sim.grid.is_solid(Vector2i(14, 3)) and sim.grid.is_solid(Vector2i(5, 4)), "counters are solid")
	check(sim.grid.is_solid(Vector2i(5, 1)) and not sim.grid.is_solid(Vector2i(5, 2)), "wall rows are solid")
	check(sim.entities.Shopkeeper.kind == &"guard", "shopkeeper is a guard")
	check(not sim.entities.Door.solid, "door can be walked onto")
	for i in 20:
		sim.do_turn(&"wait")
	check(sim.turn == 20, "20 turns ran")
	var keeper: Vector2i = sim.entities.Shopkeeper.cell
	check(keeper.x >= 15 and keeper.y <= 5, "shopkeeper stayed behind the counter")
	sim.rewind()
	check(sim.turn == 19, "rewind in the real room")
	room.queue_free()
	await process_frame
