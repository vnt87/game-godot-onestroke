extends Node
## Music, ambience and sound effects. Autoloaded as `Audio`.
## Runs while the tree is paused, so popup buttons click and music keeps going.
## Missing audio files are skipped with a warning, so the game still runs before they exist.

const SFX_FILES := {
	"tick": "res://assets/audio/sfx/tick.mp3",
	"invalid": "res://assets/audio/sfx/invalid.mp3",
	"undo": "res://assets/audio/sfx/undo.mp3",
	"hint": "res://assets/audio/sfx/hint.mp3",
	"restart": "res://assets/audio/sfx/restart.mp3",
	"click": "res://assets/audio/sfx/click.mp3",
	"star": "res://assets/audio/sfx/star.mp3",
	"star_lost": "res://assets/audio/sfx/star_lost.mp3",
	"level_start": "res://assets/audio/sfx/level_start.mp3",
	"win": "res://assets/audio/sfx/sfx_win.mp3",
}
const MUSIC_FILES := {
	"gameplay": "res://assets/audio/music/music_gameplay.mp3",
	"win": "res://assets/audio/music/music_win.mp3",
}
const AMBIENCE_FILE := "res://assets/audio/ambience/amb_garden.mp3"
const POOL_SIZE := 8
const DUCK_DB := -9.0          # how much quieter the music gets while a popup is open
const AMBIENCE_DB := -6.0      # ambience sits under the music
const SILENT_DB := -60.0       # level used for fades in and out

var music_volume := Settings.DEFAULT_MUSIC   # linear 0..1, mirrors the Music slider
var sfx_volume := Settings.DEFAULT_SFX       # linear 0..1, mirrors the Sound slider

var _settings := Settings.new()              # replaced with the saved values in _ready()
var _cache: Dictionary = {}                  # path -> AudioStream (null when missing)
var _sfx_pool: Array[AudioStreamPlayer] = []
var _music: Array[AudioStreamPlayer] = []    # two players, so tracks can crossfade
var _ambience: AudioStreamPlayer
var _current_track := ""
var _music_tween: Tween
var _ducked := false
var _next_sfx := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_settings = Settings.load_or_new()
	music_volume = _settings.music
	sfx_volume = _settings.sfx

	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_sfx_pool.append(p)
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.bus = &"Music"
		m.volume_db = SILENT_DB
		add_child(m)
		_music.append(m)
	_ambience = AudioStreamPlayer.new()
	_ambience.bus = &"Music"
	_ambience.volume_db = AMBIENCE_DB
	add_child(_ambience)

	_apply_volumes()


## Plays a one-shot sound. `pitch` shifts it (1.0 is normal), `volume_db` adds gain.
func play_sfx(sfx_name: String, pitch := 1.0, volume_db := 0.0) -> void:
	var stream := _lookup(SFX_FILES, sfx_name)
	if stream == null:
		return
	var player := _free_sfx_player()
	player.stream = stream
	player.pitch_scale = pitch
	player.volume_db = volume_db
	player.play()


## Crossfades to a music track. Calling it with the track already playing does nothing.
func play_music(track: String, fade := 0.8) -> void:
	if track == _current_track:
		return
	var stream := _lookup(MUSIC_FILES, track)
	if stream == null:
		return
	_loop(stream)
	_current_track = track

	var outgoing: AudioStreamPlayer = _music[0] if _music[0].playing else _music[1]
	var incoming: AudioStreamPlayer = _music[1] if outgoing == _music[0] else _music[0]
	incoming.stream = stream
	incoming.volume_db = SILENT_DB
	incoming.play()

	if _music_tween:
		_music_tween.kill()
	_music_tween = create_tween().set_parallel(true)
	_music_tween.tween_property(incoming, "volume_db", 0.0, fade)
	_music_tween.tween_property(outgoing, "volume_db", SILENT_DB, fade)
	_music_tween.chain().tween_callback(outgoing.stop)


## Starts the looping garden ambience. Does nothing if it is already playing.
func play_ambience() -> void:
	if _ambience.playing:
		return
	var stream := _load_file(AMBIENCE_FILE)
	if stream == null:
		return
	_loop(stream)
	_ambience.stream = stream
	_ambience.play()


## Music and ambience volume, linear 0..1. Zero mutes the bus.
func set_music_volume(v: float) -> void:
	music_volume = clampf(v, 0.0, 1.0)
	_apply_volumes()


## Sound effect volume, linear 0..1. Zero mutes the bus.
func set_sfx_volume(v: float) -> void:
	sfx_volume = clampf(v, 0.0, 1.0)
	_apply_volumes()


## Lowers the music while a popup is open.
func set_ducked(on: bool) -> void:
	_ducked = on
	_apply_volumes()


## Writes the current volumes to user://settings.cfg.
func save_settings() -> void:
	_settings.music = music_volume
	_settings.sfx = sfx_volume
	_settings.save()


func has_sfx(sfx_name: String) -> bool:
	return _lookup(SFX_FILES, sfx_name) != null


func has_music(track: String) -> bool:
	return _lookup(MUSIC_FILES, track) != null


func _apply_volumes() -> void:
	_set_bus(&"Music", music_volume, DUCK_DB if _ducked else 0.0)
	_set_bus(&"SFX", sfx_volume, 0.0)


func _set_bus(bus: StringName, linear: float, extra_db: float) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx < 0:
		push_warning("Audio: bus %s is missing from default_bus_layout.tres" % bus)
		return
	AudioServer.set_bus_mute(idx, linear <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.001)) + extra_db)


func _free_sfx_player() -> AudioStreamPlayer:
	for p in _sfx_pool:
		if not p.playing:
			return p
	# Every player is busy: steal the next one in rotation.
	_next_sfx = (_next_sfx + 1) % POOL_SIZE
	return _sfx_pool[_next_sfx]


func _lookup(table: Dictionary, key: String) -> AudioStream:
	if not table.has(key):
		push_warning("Audio: unknown sound '%s'" % key)
		return null
	return _load_file(table[key])


func _load_file(path: String) -> AudioStream:
	if not _cache.has(path):
		if ResourceLoader.exists(path):
			_cache[path] = load(path)
		else:
			push_warning("Audio: missing file %s" % path)
			_cache[path] = null
	return _cache[path] as AudioStream


func _loop(stream: AudioStream) -> void:
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
