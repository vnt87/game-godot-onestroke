class_name Progress
extends RefCounted
## Saved progress: the furthest unlocked level and the best stars for each level.

## Tests point this elsewhere so they never touch the player's save.
static var save_path := "user://progress.cfg"

var unlocked := 0          # index into Levels.ALL
var current := 0
var best_stars: Dictionary[int, int] = {}


static func load_or_new() -> Progress:
	var p := Progress.new()
	var cfg := ConfigFile.new()
	if cfg.load(save_path) == OK:
		p.unlocked = cfg.get_value("progress", "unlocked", 0)
		p.current = cfg.get_value("progress", "current", 0)
		var stars: Dictionary = cfg.get_value("progress", "best_stars", {})
		for k in stars:
			p.best_stars[int(k)] = int(stars[k])
	p.unlocked = clampi(p.unlocked, 0, Levels.ALL.size() - 1)
	p.current = clampi(p.current, 0, p.unlocked)
	return p


func record_win(index: int, stars: int) -> void:
	best_stars[index] = maxi(best_stars.get(index, 0), stars)
	unlocked = clampi(maxi(unlocked, index + 1), 0, Levels.ALL.size() - 1)
	save()


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "unlocked", unlocked)
	cfg.set_value("progress", "current", current)
	cfg.set_value("progress", "best_stars", best_stars)
	cfg.save(save_path)
