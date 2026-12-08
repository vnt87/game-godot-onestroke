class_name Settings
extends RefCounted
## Player audio settings, saved to user://settings.cfg. Kept apart from progress.cfg
## because Progress.save() rewrites that whole file.

const DEFAULT_MUSIC := 0.6
const DEFAULT_SFX := 1.0

## Tests point this elsewhere so they never touch the player's settings.
static var save_path := "user://settings.cfg"

var music := DEFAULT_MUSIC   # linear 0..1
var sfx := DEFAULT_SFX       # linear 0..1


static func load_or_new() -> Settings:
	var s := Settings.new()
	var cfg := ConfigFile.new()
	if cfg.load(save_path) == OK:
		s.music = clampf(float(cfg.get_value("audio", "music", DEFAULT_MUSIC)), 0.0, 1.0)
		s.sfx = clampf(float(cfg.get_value("audio", "sfx", DEFAULT_SFX)), 0.0, 1.0)
	return s


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music", music)
	cfg.set_value("audio", "sfx", sfx)
	cfg.save(save_path)
