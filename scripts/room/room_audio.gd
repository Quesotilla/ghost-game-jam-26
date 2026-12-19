class_name RoomAudio
extends Node
## A room's music and sound effects (lives in room_base, so every room has one). It only
## listens to the Sim and plays through AudioManager; swap any sound in the Inspector.
##
## Music is picked from the room's state after every turn, rewind and reset, so a rewind that
## undoes the band waking also undoes their song:
##   1. the band's song once everyone in `band` is awake (the jazz club),
##   2. else the `track` of a gramophone or radio that's playing,
##   3. else the room's `music` (empty = silence).

const VOICES: Array[AudioStream] = [
	preload("res://assets/art/SFX/female spooked Voice 1.wav"),
	preload("res://assets/art/SFX/Female spooked voice 2.wav"),
	preload("res://assets/art/SFX/Male spooked voice 1.wav"),
	preload("res://assets/art/SFX/male spooked voice 2.wav"),
]

## The room's own music.
@export var music: AudioStream
## Sleeping NPCs (sim ids). Once all of them are awake, `band_music` plays instead.
@export var band: Array[StringName] = []
@export var band_music: AudioStream
## Seconds to fade between songs.
@export var music_fade := 1.0

@export_group("Sound effects")
## Someone starts to panic (one at random per turn, however many panic).
@export var scare_sounds: Array[AudioStream] = VOICES
## Something fragile gets knocked over.
@export var knock_sound: AudioStream = preload("res://assets/art/SFX/GLASBrk_Glass Break Hit_04_MWSFX_GL.wav")
## Poltergeist pushes a light object.
@export var push_sound: AudioStream = preload("res://assets/art/SFX/OBJPack_Big Cardboard Box Impact_ 02_MWSFX_CDAP.wav")
@export var rewind_sound: AudioStream = preload("res://assets/art/SFX/GLASTonl_Dark Tone Thrill_07_MWSFX_GL.wav")
## Reset (R), or a rewind that backfired.
@export var reset_sound: AudioStream = preload("res://assets/art/SFX/swoosh.wav")
## Leaving by a door.
@export var door_sound: AudioStream = preload("res://assets/art/SFX/BELLHand_Metallic Bell_ 22_MWSFX_SEC.wav")
## Learning a new power.
@export var power_sound: AudioStream = preload("res://assets/art/SFX/Flexible Pipe - BLOW - Long - Low Intensity - Mono - 100k.wav")

var _seen: Dictionary = {}   # id -> {mood, knocked, cell} as last drawn
var _scared := false
var _knocked := false
var _pushed := false


func _ready() -> void:
	Sim.state_changed.connect(_on_state_changed)
	Sim.turn_finished.connect(_on_turn_finished)
	Sim.rewound.connect(func(_c: int) -> void: _sfx(rewind_sound); _update_music())
	Sim.room_reset.connect(func() -> void:
		_sfx(reset_sound)
		if not band.is_empty():
			AudioManager.drop_carried()   # Play again: they're back asleep
		_update_music())
	if not band.is_empty():
		AudioManager.drop_carried()   # the band is asleep again in here
	Sim.room_started.connect(_update_music)
	Sim.room_won.connect(_carry_band_song.unbind(1))
	Sim.room_won.connect(func(_d: StringName) -> void: _sfx(door_sound))
	Sim.music_changed.connect(func(_id: StringName, _p: bool) -> void: _update_music())
	AudioManager.record_ended.connect(_update_music)
	Sim.ability_gained.connect(func(_a: StringName) -> void: _sfx(power_sound))


func _on_state_changed(id: StringName, state: Dictionary, _duration: float) -> void:
	var before: Dictionary = _seen.get(id, {})
	_seen[id] = {"mood": state.get("mood"), "knocked": state.get("knocked", false), "cell": state.get("cell")}
	if Sim.last_change != &"turn" or before.is_empty():
		return
	if state.get("mood") == &"flee" and before.mood != &"flee":
		_scared = true
	if state.get("knocked", false) and not before.knocked:
		_knocked = true
	if state.get("light", false) and state.get("cell") != before.cell:
		_pushed = true


func _on_turn_finished(_turn: int) -> void:
	if _scared and not scare_sounds.is_empty():
		_sfx(scare_sounds.pick_random())
	if _knocked:
		_sfx(knock_sound)
	if _pushed:
		_sfx(push_sound)
	_scared = false
	_knocked = false
	_pushed = false
	_update_music()


## Put the room's music back after something else played (the collection in the Escape menu).
func refresh_music() -> void:
	_update_music()


func _update_music() -> void:
	if not Sim.started:
		return
	var song := music
	var source := _playing_track()
	if source:
		song = source
	if not band.is_empty() and band_music and Sim.all_awake(band):
		song = band_music
	if song:
		AudioManager.play_music.emit(song, music_fade)
	else:
		AudioManager.stop_music.emit(music_fade)


## Leaving with the whole band: their song follows the ghost out until it ends.
func _carry_band_song() -> void:
	if not band.is_empty() and band_music and Sim.all_awake(band):
		AudioManager.carry_song()


## The track of a playing gramophone or radio in this room, or null.
func _playing_track() -> AudioStream:
	for id in Sim.order:
		var e: Dictionary = Sim.entities[id]
		if e.kind != &"music" or not e.get("playing", false):
			continue
		var view := _view_of(id)
		if view is MusicView and view.track:
			return view.track
	return null


func _view_of(id: StringName) -> Node:
	var room := owner if owner else get_parent()
	for n in room.find_children("*", "", true, false):
		if n is SimObject and n.sim_id == id:
			return n
	return null


func _sfx(stream: AudioStream) -> void:
	if stream:
		AudioManager.play_sfx.emit(stream, 1.0, false)
