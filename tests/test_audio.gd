extends SceneTree
## Audio checks: godot --headless --path . -s tests/test_audio.gd
## Uses its own settings file so the player's volumes are never touched.
## The Audio autoload is looked up at runtime: a typed reference would make this -s script
## compile before autoloads exist.

const TEST_SETTINGS := "user://test_settings.cfg"
const SFX_NAMES := ["tick", "invalid", "undo", "hint", "restart", "click", "star", "star_lost",
		"level_start", "win"]

var failures := 0
var audio


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		printerr("FAIL ", msg)


func bus_db(bus: StringName) -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))


func bus_muted(bus: StringName) -> bool:
	return AudioServer.is_bus_mute(AudioServer.get_bus_index(bus))


func _initialize() -> void:
	Settings.save_path = TEST_SETTINGS
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	audio = root.get_node_or_null("Audio")
	await process_frame   # let the autoload run its _ready() before it is used
	check(audio != null, "the Audio autoload is in the scene tree")
	if audio == null:
		quit(1)
		return

	# --- buses
	check(AudioServer.get_bus_index(&"Music") >= 0, "the Music bus exists")
	check(AudioServer.get_bus_index(&"SFX") >= 0, "the SFX bus exists")

	# --- sound effect files
	for sfx_name in SFX_NAMES:
		check(audio.has_sfx(sfx_name), "sound effect '%s' has a file" % sfx_name)

	# --- music: the files come from the ElevenLabs music API, which needs a paid plan.
	for track in ["gameplay", "win"]:
		if audio.has_music(track):
			print("PASS music track '%s' has a file" % track)
		else:
			print("SKIP music track '%s' has no file yet (run tools/gen_audio.py)" % track)
	check(not audio.has_music("no_such_track"), "an unknown music track is reported, not found")

	# --- unknown names must not crash
	audio.play_sfx("no_such_sound")
	check(true, "play_sfx with an unknown name does not crash")

	# --- volume: the SFX bus follows the slider, and zero mutes it
	audio.set_sfx_volume(0.5)
	check(absf(bus_db(&"SFX") - linear_to_db(0.5)) < 0.01, "SFX slider 0.5 sets the bus to about -6 dB")
	audio.set_sfx_volume(0.0)
	check(bus_muted(&"SFX"), "SFX slider at 0 mutes the SFX bus")
	audio.set_sfx_volume(1.0)
	check(not bus_muted(&"SFX") and absf(bus_db(&"SFX")) < 0.01, "SFX slider at 1 unmutes it at 0 dB")

	# --- ducking: a popup lowers the music bus by 9 dB (audio.gd DUCK_DB)
	const DUCK_DB := 9.0
	audio.set_music_volume(0.6)
	var normal := bus_db(&"Music")
	audio.set_ducked(true)
	check(absf((normal - bus_db(&"Music")) - DUCK_DB) < 0.01, "ducking lowers the music bus by 9 dB")
	audio.set_ducked(false)
	check(absf(bus_db(&"Music") - normal) < 0.01, "releasing the duck restores the music level")

	# --- settings round trip, saved to the test file only
	audio.set_music_volume(0.3)
	audio.set_sfx_volume(0.7)
	audio.save_settings()
	var loaded := Settings.load_or_new()
	check(absf(loaded.music - 0.3) < 0.001, "saved music volume loads back")
	check(absf(loaded.sfx - 0.7) < 0.001, "saved sound volume loads back")

	print("%d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
