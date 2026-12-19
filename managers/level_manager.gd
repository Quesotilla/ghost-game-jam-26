extends Node
## Progress through the game and the way between rooms (autoloaded as LevelManager).
##
## The street is the hub. A level's exit door leads back to the street outside that building,
## and the street then skips ahead a few turns (Room.turns_away) to show that time has passed.
## Add a new room to LEVELS: its id is the scene's file name.
##
## What's saved (SaveManager): cleared levels, the ghost's powers, and where he was on the street.
## The street's people are remembered only while the game runs.

signal level_completed(level_num: int, side: String, level_data: Dictionary)

enum Side { A, B }

const MAIN_LEVEL_COUNT := 6
const BONUS_LEVEL_NUM := 7 # Level 7 = Bonus level

# Set to true if the bonus level also has a B-side, or false if only the 6 main levels do
const BONUS_HAS_B_SIDE := false

const STREET := "res://scenes/rooms/street.tscn"
const COLLECTION := "res://menus/collection.tscn"
const MAIN_MENU := "res://menus/Main_Menu.tscn"
## id (scene file name) -> num: level number (Tanner's A/B numbering);
## song: the Collection slot of the song that plays once it's beaten, if that isn't its record;
## street_spot: the street waypoint the ghost comes out at; record: Collection slot of its A-side.
const LEVELS := {
	"shop": {"num": 1, "scene": "res://scenes/rooms/shop.tscn", "street_spot": &"FromShop", "record": 0},
	"jazz_club": {"num": 2, "scene": "res://scenes/rooms/jazz_club.tscn", "street_spot": &"FromJazz", "record": 2, "song": 5},
	"theater": {"num": 3, "scene": "res://scenes/rooms/theater.tscn", "street_spot": &"FromTheater", "record": 4},
	"hotel_lobby": {"num": 4, "scene": "res://scenes/rooms/hotel_lobby.tscn", "street_spot": &"FromHotel", "record": 6},
	"penthouse": {"num": 5, "scene": "res://scenes/rooms/penthouse.tscn", "street_spot": &"FromHotel", "record": 8},
}
const FIRST_LEVEL := "shop"
## Winning this one ends the game: the ending screen instead of "Record recovered!".
const LAST_LEVEL := "penthouse"
## Slots in the Collection.
const RECORD_COUNT := 13
## A level reached through another one, by the same street door.
const UPSTAIRS := {"hotel_lobby": "penthouse"}
## Seconds to let the ghost's last step play before the next room loads.
const DOOR_DELAY := 0.15

# Nested dictionary: { level_num (int): { "A": {...}, "B": {...} } }
var completed_levels: Dictionary = {}
## Powers the ghost keeps from cleared rooms ("possess", "poltergeist", "phase").
var abilities: Array[StringName] = []
## Where the ghost was last on the street (Continue puts him back there).
var street_spot: StringName = &"FromShop"
## One-time hints and "once" cutscenes already shown (keys). New Game clears them.
var seen: Array[String] = []
## Levels the ghost has been inside (ids). Help shows a level's answer once it's here.
var visited: Array[String] = []

## The last level beaten (id), or "". See last_song().
var last_beaten := ""

var _entry_waypoint: StringName = &""
var _record_titles: Array[String] = []
var _record_songs: Array[AudioStream] = []
var _hub_memory: Dictionary = {}   # scene path -> Sim entities when the ghost left it
var _back_from_level := false
var _exit_door: Dictionary = {}    # the door a level was cleared by, for leave_level()


func _ready() -> void:
	add_to_group("persist")
	load_data(SaveManager.section(name))
	Sim.room_won.connect(_on_room_won)


# ---------------------------------------------------------------- moving between rooms

func new_game() -> void:
	AudioManager.stop_record()
	reset_progress()
	go_to(LEVELS[FIRST_LEVEL].scene)


func continue_game() -> void:
	go_to(STREET, street_spot)


## Load a room; the ghost appears at `waypoint` if it has one by that name.
func go_to(scene_path: String, waypoint: StringName = &"") -> void:
	_entry_waypoint = waypoint
	get_tree().change_scene_to_file.call_deferred(scene_path)


## After "Record recovered": back to the street outside the building (or where the door says).
## `to_street`: skip the door's own target (the lobby's elevator goes up to the penthouse).
func leave_level(to_street := false) -> void:
	var id := current_level_id()
	var target: String = _exit_door.get("target_room", "")
	var spot := StringName(_exit_door.get("entry_waypoint", &""))
	if target == "" or to_street:
		target = STREET
		spot = &""
	if spot == &"" and LEVELS.has(id):
		spot = LEVELS[id].street_spot
	if target == STREET:
		_back_from_level = true
	_exit_door = {}
	go_to(target, spot)


## Called by room.gd before the Sim starts: the entry waypoint picked by the door used, once.
func take_entry_waypoint() -> StringName:
	var w := _entry_waypoint
	_entry_waypoint = &""
	return w


## Called by room.gd once the Sim has started. The street gets its people back where they were,
## then moves on a few turns if the ghost has just cleared a level.
func room_started(room: Room) -> void:
	var id := room.scene_file_path.get_file().get_basename()
	if LEVELS.has(id) and not visited.has(id):
		visited.append(id)
	if not room.is_hub:
		return
	var path := room.scene_file_path
	if _hub_memory.has(path):
		Sim.restore_world(_hub_memory[path])
	if _back_from_level:
		Sim.pass_time(room.turns_away)
	_back_from_level = false


func has_seen(key: String) -> bool:
	return seen.has(key)


func mark_seen(key: String) -> void:
	if not seen.has(key):
		seen.append(key)


func current_level_id() -> String:
	var scene := get_tree().current_scene
	return scene.scene_file_path.get_file().get_basename() if scene else ""


func is_cleared(id: StringName) -> bool:
	var level: Dictionary = LEVELS.get(String(id), {})
	return not level.is_empty() and is_level_completed(level.num)


## Collection slots (0-12) of the records found so far: a level's A-side is LEVELS[id].record,
## its B-side the slot after it. Finishing the game unlocks every one.
func unlocked_records() -> Array[int]:
	var out: Array[int] = []
	if is_cleared(LAST_LEVEL):
		out.assign(range(RECORD_COUNT))
		return out
	for id in LEVELS:
		var level: Dictionary = LEVELS[id]
		if is_level_completed(level.num, "A"):
			out.append(level.record)
		if is_level_completed(level.num, "B"):
			out.append(level.record + 1)
	return out


## The song on a level's record (its A-side, or the B-side), as the collection names it.
func record_title(level_id: String, b_side := false) -> String:
	if not LEVELS.has(level_id):
		return ""
	_read_collection()
	var slot: int = LEVELS[level_id].record + (1 if b_side else 0)
	return _record_titles[slot] if slot < _record_titles.size() else ""


## The last level beaten (id): its song plays from then on, until the next one is beaten.
func last_song() -> AudioStream:
	return record_song(last_beaten)


## The song a level leaves playing: its record's, unless LEVELS names another. Null if none.
func record_song(level_id: String) -> AudioStream:
	if not LEVELS.has(level_id):
		return null
	_read_collection()
	var slot: int = LEVELS[level_id].get("song", LEVELS[level_id].record)
	return _record_songs[slot] if slot < _record_songs.size() else null


## The titles and songs are set in the collection's scene.
func _read_collection() -> void:
	if not _record_titles.is_empty():
		return
	var c: Node = load(COLLECTION).instantiate()
	_record_titles = c.record_titles.duplicate()
	_record_songs = c.record_music.duplicate()
	c.free()


## The level the door that cleared this room leads straight on to (the lobby's elevator), or "".
func onward_level() -> String:
	var id := String(_exit_door.get("target_room", "")).get_file().get_basename()
	return id if LEVELS.has(id) else ""


func _on_room_won(door: StringName) -> void:
	var d: Dictionary = Sim.entities.get(door, {}).duplicate(true)
	var room := get_tree().current_scene as Room
	if room and room.is_hub:
		# A street door: straight into the building. Remember where everyone was.
		_hub_memory[room.scene_file_path] = Sim.entities.duplicate(true)
		var into := String(d.get("target_room", "")).get_file().get_basename()
		if LEVELS.has(into):
			street_spot = LEVELS[into].street_spot
		# Same building, more than one level (the hotel): ask which, once the first is cleared.
		var above: String = UPSTAIRS.get(into, "")
		if above != "" and is_cleared(into):
			var overlay := get_tree().get_first_node_in_group(&"room_overlay")
			if overlay and await overlay.ask_floor(into, above) == above:
				go_to(LEVELS[above].scene)
				return
		await get_tree().create_timer(DOOR_DELAY).timeout
		go_to(d.get("target_room", ""), StringName(d.get("entry_waypoint", &"")))
		return
	# A level cleared: the overlay shows "Record recovered" and calls leave_level().
	_exit_door = d
	var id := current_level_id()
	for a in Sim.ghost.get("abilities", []):
		if not abilities.has(StringName(a)):
			abilities.append(StringName(a))
	if LEVELS.has(id):
		street_spot = LEVELS[id].street_spot
		complete_level(LEVELS[id].num, "A", {"turns": Sim.turn})
	SaveManager.save_game()


# ---------------------------------------------------------------- progress


func complete_level(level_num: int, side: String = "A", extra_data: Dictionary = {}) -> void:
	side = side.to_upper()
	if not _is_valid_level(level_num, side):
		push_warning("Attempted to complete invalid level: %d-%s" % [level_num, side])
		return

	if not completed_levels.has(level_num):
		completed_levels[level_num] = {}

	var entry: Dictionary = completed_levels[level_num].get(side, {}).duplicate(true)
	entry["completed"] = true
	entry["completions"] = int(entry.get("completions", 0)) + 1

	for key in extra_data:
		entry[key] = extra_data[key]

	completed_levels[level_num][side] = entry
	for id in LEVELS:
		if LEVELS[id].num == level_num:
			last_beaten = id
	level_completed.emit(level_num, side, entry)


func is_level_completed(level_num: int, side: String = "A") -> bool:
	side = side.to_upper()
	return bool(completed_levels.get(level_num, {}).get(side, {}).get("completed", false))


# Example unlock logic:
# - Level 1-A is always unlocked
# - Next A-side unlocks when the previous A-side is beaten
# - Any B-side unlocks when its corresponding A-side is beaten
# - Bonus level (7-A) unlocks when all 6 main A-sides are beaten
func is_level_unlocked(level_num: int, side: String = "A") -> bool:
	side = side.to_upper()
	if not _is_valid_level(level_num, side):
		return false

	if side == "B":
		return is_level_completed(level_num, "A")

	if level_num == 1:
		return true

	if level_num == BONUS_LEVEL_NUM:
		return are_all_main_a_sides_completed()

	return is_level_completed(level_num - 1, "A")


func are_all_main_a_sides_completed() -> bool:
	for i in range(1, MAIN_LEVEL_COUNT + 1):
		if not is_level_completed(i, "A"):
			return false
	return true


func get_total_levels_count() -> int:
	# 6 A-sides + 6 B-sides + 1 bonus = 13 (or 14 if BONUS_HAS_B_SIDE is true)
	var total := MAIN_LEVEL_COUNT * 2 + 1
	if BONUS_HAS_B_SIDE:
		total += 1
	return total


func get_completed_count() -> int:
	var count := 0
	for level_num in completed_levels:
		for side in completed_levels[level_num]:
			if is_level_completed(level_num, side):
				count += 1
	return count


func get_level_data(level_num: int, side: String = "A") -> Dictionary:
	side = side.to_upper()
	return completed_levels.get(level_num, {}).get(side, {}).duplicate(true)


func reset_progress() -> void:
	completed_levels.clear()
	abilities.clear()
	last_beaten = ""
	street_spot = LEVELS[FIRST_LEVEL].street_spot
	seen.clear()
	visited.clear()
	_hub_memory.clear()
	_back_from_level = false
	_exit_door = {}


func _is_valid_level(level_num: int, side: String) -> bool:
	if side != "A" and side != "B":
		return false
	if level_num >= 1 and level_num <= MAIN_LEVEL_COUNT:
		return true
	if level_num == BONUS_LEVEL_NUM:
		return side == "A" or BONUS_HAS_B_SIDE
	return false


func save() -> Dictionary:
	return {
		"node_path": get_path(),
		"completed_levels": completed_levels.duplicate(true),
		"abilities": abilities.map(func(a: StringName) -> String: return String(a)),
		"street_spot": String(street_spot),
		"last_beaten": last_beaten,
		"seen": seen.duplicate(),
		"visited": visited.duplicate(),
	}


func load_data(data: Dictionary) -> void:
	if data.get("abilities") is Array:
		abilities.assign(data.abilities.map(func(a: Variant) -> StringName: return StringName(str(a))))
	for key in ["seen", "visited"]:
		if data.get(key) is Array:
			get(key).assign(data[key].map(func(v: Variant) -> String: return str(v)))
	if data.get("street_spot") is String and data.street_spot != "":
		street_spot = StringName(data.street_spot)
	if not data.has("completed_levels") or not (data["completed_levels"] is Dictionary):
		return

	completed_levels.clear()
	# JSON converts integer dictionary keys to strings on load, so normalize them back to ints
	for raw_key in data["completed_levels"]:
		var level_num := int(raw_key)
		var sides: Variant = data["completed_levels"][raw_key]
		if sides is Dictionary:
			completed_levels[level_num] = sides.duplicate(true)
	last_beaten = ""
	for id in LEVELS:   # a save from before this was kept: the furthest level
		if is_cleared(id):
			last_beaten = id
	if LEVELS.has(data.get("last_beaten", "")):
		last_beaten = data.last_beaten
