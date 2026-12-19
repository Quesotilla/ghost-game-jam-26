@tool
class_name MusicView
extends PropView
## A gramophone, radio or jukebox. The ghost Possesses it (face it, press E; needs the "possess"
## power) to start or stop the music. While it plays, calm NPCs within `radius` walk over and
## stand next to it. Guards, and NPCs with `ignores_music`, don't.
##
## Art: any Sprite2D child named "Sprite". It pulses teal while playing; the tiles the music
## reaches are outlined faintly so the player can plan around them.

## How far the music reaches, in tiles (up/down + left/right, through walls).
@export var radius := 4
## How close listeners come, in tiles. 1 = right next to it. More leaves room for the ghost to stand
## there and push it without them walking into him.
@export var listen_distance := 1
## 0 = plays until the ghost turns it off. Otherwise it stops by itself after this many turns.
@export var play_turns := 0
## The power needed to use it. Empty = anyone can switch it on (a radio with a big button).
@export var needs_ability: StringName = &"possess"
@export var glow_color := Color(0.37, 0.89, 0.85)
## Sleeping NPCs (their sim ids, usually the node names) that wake up when this starts playing.
## For a band member's own instrument. Set `radius` to 0 so it doesn't pull anyone over.
@export var wakes: Array[StringName] = []
## The song it plays while possessed (the room's RoomAudio plays it). Empty = keep the room's music.
@export var track: AudioStream
## A short clip played once when the ghost starts it (a lick on the band's instruments). Plays over
## the room's music. Empty = none.
@export var sound: AudioStream

var _playing := false
var _time := 0.0


func _init() -> void:
	super()
	kind = &"music"
	placeholder_letter = "M"
	placeholder_color = Color(0.85, 0.7, 0.35)


func to_sim() -> Dictionary:
	var d := super()
	d.merge({"radius": radius, "listen_distance": listen_distance, "play_turns": play_turns, "needs_ability": needs_ability,
		"wakes": wakes.duplicate()}, true)
	return d


func show_state(state: Dictionary, duration: float) -> void:
	super(state, duration)
	var was := _playing
	_playing = state.get("playing", false)
	if was != _playing and not Engine.is_editor_hint():
		Sim.music_changed.emit(sim_id, _playing)
		if sound and _playing and Sim.last_change == &"turn":
			AudioManager.play_sfx.emit(sound, 1.0, false)
		elif sound and Sim.last_change != &"turn":
			AudioManager.stop_sfx.emit(sound)   # rewound or reset: it never happened
	queue_redraw()


func _process(delta: float) -> void:
	if not _playing:
		if modulate != Color.WHITE and rotation == 0.0:
			modulate = Color.WHITE
		return
	_time += delta
	modulate = Color.WHITE.lerp(glow_color, 0.35 + 0.25 * sin(_time * 5.0))
	queue_redraw()


func _draw() -> void:
	super()
	if not _playing:
		return
	var t := tile_size()
	var c := Color(glow_color, 0.10)
	var me: Vector2i = Sim.state_of(sim_id).get("cell", Vector2i.ZERO)
	for dx in range(-radius, radius + 1):
		var span := radius - absi(dx)
		for dy in range(-span, span + 1):
			if (dx == 0 and dy == 0) or Sim.grid.is_solid(me + Vector2i(dx, dy)):
				continue
			draw_rect(Rect2(Vector2(dx, dy) * t - t / 2, t), c)
