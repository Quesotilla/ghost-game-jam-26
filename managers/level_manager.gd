extends Node

signal level_completed(level_num: int, side: String, level_data: Dictionary)

enum Side { A, B }

const MAIN_LEVEL_COUNT := 6
const BONUS_LEVEL_NUM := 7 # Level 7 = Bonus level

# Set to true if the bonus level also has a B-side, or false if only the 6 main levels do
const BONUS_HAS_B_SIDE := false

# Nested dictionary: { level_num (int): { "A": {...}, "B": {...} } }
var completed_levels: Dictionary = {}


func _ready() -> void:
	add_to_group("persist")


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
		"completed_levels": completed_levels.duplicate(true)
	}


func load_data(data: Dictionary) -> void:
	if not data.has("completed_levels") or not (data["completed_levels"] is Dictionary):
		return

	completed_levels.clear()
	# JSON converts integer dictionary keys to strings on load, so normalize them back to ints
	for raw_key in data["completed_levels"]:
		var level_num := int(raw_key)
		completed_levels[level_num] = data["completed_levels"][raw_key].duplicate(true)
