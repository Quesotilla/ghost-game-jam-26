class_name Lines
extends RefCounted
## The game's text outside cutscenes, from data/lines.json, so it can be reworded without code.
##   Lines.text("notes.needs_power", {"power": "Possess"})   -> "I'd need Possess for that."
##   Lines.list("hints.lost")                                -> one string per thought box
## A missing key shows as the key itself, so it's easy to spot.

const PATH := "res://data/lines.json"

static var _data: Dictionary = {}


static func text(key: String, args: Dictionary = {}) -> String:
	var v: Variant = _find(key)
	if v is Array:
		v = "\n".join(v)
	return str(v).format(args) if v != null else key


static func list(key: String, args: Dictionary = {}) -> Array[String]:
	var v: Variant = _find(key)
	var out: Array[String] = []
	if v is Array:
		for l in v:
			out.append(str(l).format(args))
	elif v != null:
		out.append(str(v).format(args))
	else:
		out.append(key)
	return out


static func has(key: String) -> bool:
	return _find(key) != null


static func _find(key: String) -> Variant:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) \
			if FileAccess.file_exists(PATH) else null
		if not parsed is Dictionary:
			push_error("Lines: %s is missing or isn't valid JSON" % PATH)
			return null
		_data = parsed
	var v: Variant = _data
	for part in key.split("."):
		if not v is Dictionary or not v.has(part):
			return null
		v = v[part]
	return v
