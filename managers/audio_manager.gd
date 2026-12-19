extends Node

signal play_music(stream: AudioStream, fade_duration: float)
signal play_playlist(streams: Array[AudioStream], fade_duration: float)
signal stop_music(fade_duration: float)
signal play_sfx(stream: AudioStream, custom_pitch: float, variance: bool)
signal stop_sfx(stream: AudioStream)
signal stop_all_sfx()
## A record from the collection, or a carried song, played to its end.
signal record_ended()
signal set_bus_volume(bus_name: String, volume_percent: float)

const BUS_MASTER := "Master"
const BUS_MUSIC := "Music"
const BUS_SFX := "SFX"

@onready var music_player_a: AudioStreamPlayer = AudioStreamPlayer.new()
@onready var music_player_b: AudioStreamPlayer = AudioStreamPlayer.new()
@onready var sfx_player_pool: Node = Node.new()
@onready var rng = RandomNumberGenerator.new()

const POOL_SIZE := 8

# Playlist tracking variables
var current_playlist: Array[AudioStream] = []
var playlist_index: int = 0
var playlist_active: bool = false

## Collection slot of the record that's playing, or -1.
var record_slot := -1
## A level's song that plays on after the ghost has left (see carry_song).
var carrying := false
var _current: AudioStreamPlayer   # the one playing or fading in; null = silence
var _fade: Tween

func _ready() -> void:
	add_to_group("persist")

	# Connect internal audio signals to handlers
	play_music.connect(_on_play_music)
	play_playlist.connect(_on_play_playlist)
	stop_music.connect(_on_stop_music)
	play_sfx.connect(_on_play_sfx)
	stop_sfx.connect(_on_stop_sfx)
	stop_all_sfx.connect(_on_stop_all_sfx)
	set_bus_volume.connect(_on_set_bus_volume)

	# Setup Music Players
	music_player_a.bus = BUS_MUSIC
	music_player_b.bus = BUS_MUSIC
	add_child(music_player_a)
	add_child(music_player_b)

	# Connect finished signals to automatically cycle playlist tracks
	music_player_a.finished.connect(_on_music_player_finished.bind(music_player_a))
	music_player_b.finished.connect(_on_music_player_finished.bind(music_player_b))

	# Setup SFX Player Pool
	sfx_player_pool.name = "SFXPlayerPool"
	add_child(sfx_player_pool)
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = BUS_SFX
		sfx_player_pool.add_child(p)

	load_data(SaveManager.section(name))

# --- PLAYLIST & MUSIC CONTROLS ---

func _on_play_playlist(streams: Array[AudioStream], fade_duration: float = 1.0) -> void:
	if streams.is_empty():
		return

	current_playlist = streams
	playlist_index = 0
	playlist_active = true
	_play_current_playlist_track(fade_duration)

func _play_current_playlist_track(fade_duration: float) -> void:
	if current_playlist.is_empty():
		return

	var stream := current_playlist[playlist_index]
	_on_play_music(stream, fade_duration)

func _on_music_player_finished(player: AudioStreamPlayer) -> void:
	if player != _current:
		return
	_current = null
	if record_slot != -1 or carrying:
		record_slot = -1   # it has played to its end
		carrying = false
		record_ended.emit()
		return
	if not playlist_active or current_playlist.is_empty():
		return

	# Advance to the next track, wrapping around to the beginning (looping)
	playlist_index = (playlist_index + 1) % current_playlist.size()
	_play_current_playlist_track(2.0) # 2-second fade between course tracks

func _on_play_music(stream: AudioStream, fade_duration: float = 1.0) -> void:
	if stream and record_slot == -1 and not carrying:
		_fade_to(stream, fade_duration)

func _on_stop_music(fade_duration: float = 1.0) -> void:
	if record_slot != -1 or carrying:
		return
	playlist_active = false
	current_playlist.clear()
	if _current:
		_fade_to(null, fade_duration)

## A record from the collection. It plays on through every room and menu, instead of their own
## music, until it's taken off (stop_record) or ends (record_ended).
func play_record(slot: int, stream: AudioStream) -> void:
	carrying = false
	record_slot = slot
	_fade_to(stream, 1.0)

## Whatever is playing now plays on through the street and the next levels, instead of their own
## music, until it ends (the band's song, when they leave the jazz club with the ghost).
func carry_song() -> void:
	carrying = record_slot == -1 and _current != null

## Let the next room or menu pick its own music again.
func drop_carried() -> void:
	carrying = false

func stop_record() -> void:
	if record_slot == -1:
		return
	record_slot = -1
	_fade_to(null, 1.0)

## Fade over to `stream`; null = to silence.
func _fade_to(stream: AudioStream, fade_duration: float) -> void:
	if stream and _current and _current.playing and _current.stream == stream:
		return   # already playing (or fading in)
	if _fade:
		_fade.kill()
	var old := _current
	if old == null:
		old = music_player_a if music_player_a.playing else music_player_b
	var other := music_player_b if old == music_player_a else music_player_a
	_current = null
	_fade = create_tween().set_parallel(true)
	_fade.tween_interval(0.01)
	if stream:
		_current = other
		other.stream = stream
		other.volume_db = -80.0
		other.play()
		_fade.tween_property(other, "volume_db", 0.0, fade_duration)
	elif other.playing:
		other.stop()   # what was left of an earlier fade
	if old.playing:
		_fade.tween_property(old, "volume_db", -80.0, fade_duration)
		_fade.chain().tween_callback(old.stop)

# --- SFX ---
func _on_play_sfx(stream: AudioStream, custom_pitch: float = 1.0, variance: bool = true) -> void:
	for player in sfx_player_pool.get_children():
		if not player.playing:
			player.stream = stream
			if variance:
				player.pitch_scale = custom_pitch + rng.randf_range(-0.2,0.2)
			else:
				player.pitch_scale = custom_pitch
			player.play()
			return
	var fallback_player: AudioStreamPlayer = sfx_player_pool.get_child(0)
	fallback_player.stream = stream
	fallback_player.play()

func _on_stop_sfx(stream: AudioStream) -> void:
	if not stream:
		return

	for player in sfx_player_pool.get_children():
		if player.playing and player.stream == stream:
			player.stop()

func _on_stop_all_sfx() -> void:
	for player in sfx_player_pool.get_children():
		if player.playing:
			player.stop()

# --- VOLUME CONTROLS ---
func _on_set_bus_volume(bus_name: String, volume_percent: float) -> void:
	var bus_idx := AudioServer.get_bus_index(bus_name)
	if bus_idx == -1: return
	if volume_percent <= 0.0:
		AudioServer.set_bus_mute(bus_idx, true)
	else:
		AudioServer.set_bus_mute(bus_idx, false)
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(volume_percent))

func get_bus_volume(bus_name: String) -> float:
	var bus_idx := AudioServer.get_bus_index(bus_name)
	if bus_idx == -1 or AudioServer.is_bus_mute(bus_idx): return 0.0
	return db_to_linear(AudioServer.get_bus_volume_db(bus_idx))

func save() -> Dictionary:
	return {
		"master": get_bus_volume(BUS_MASTER),
		"music": get_bus_volume(BUS_MUSIC),
		"sfx": get_bus_volume(BUS_SFX),
	}

func load_data(data: Dictionary = {}) -> void:
	if data.is_empty():
		return

	_on_set_bus_volume(BUS_MASTER, clampf(float(data.get("master", 1.0)), 0.0, 1.5))
	_on_set_bus_volume(BUS_MUSIC, clampf(float(data.get("music", 1.0)), 0.0, 1.5))
	_on_set_bus_volume(BUS_SFX, clampf(float(data.get("sfx", 1.0)), 0.0, 1.5))
	
	
	
