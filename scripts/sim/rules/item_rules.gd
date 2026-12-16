class_name ItemRules
extends EntityRules
## Things that can be carried (the record). Never blocks; never acts on its own.
##
## State fields:
##   holder       id of whoever carries it (an NPC id or "ghost"), or &"" if it's lying somewhere
##   bagged       wrapped and paid for (the bag sprite)
##   broken       shattered; can't be picked up
##   broken_by    the NPC that broke it (the room is lost once she has left)
##   sealed       locked away (e.g. in a display case): visible, but nobody can take it
##   appears_when_awake  NPC ids: the item is hidden until all of them are awake, then it
##                       drops on the tile of whoever woke last (the band member with the record)
##   hidden       not in the room yet (see appears_when_awake)
##   thrown_from  for the view: where a throw started
##   thrown_turn  for the view: the turn the throw landed (-1 = never thrown)


func setup(_sim: SimWorld, e: Dictionary) -> void:
	e.merge({
		"holder": &"", "bagged": false, "broken": false, "broken_by": &"", "sealed": false,
		"appears_when_awake": [],
		"thrown_from": e.cell, "thrown_turn": -1,
	}, false)
	e.holder = StringName(e.holder)
	e.merge({"hidden": not e.appears_when_awake.is_empty()}, false)


func blocks(_e: Dictionary) -> bool:
	return false
