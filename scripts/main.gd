extends Node2D
## Runs the level sequence: loads levels, scores them, saves progress and plays the
## between-level animations.

const MAX_HINTS := 3

@onready var world: Node2D = $World
@onready var board: Board = $World/Board
@onready var cat: Mascot = $World/Cat
@onready var bird: Mascot = $World/Bird
@onready var confetti: CPUParticles2D = $World/Confetti
@onready var hud: Hud = $Hud

var progress: Progress
var level_index := 0
var hints_left := MAX_HINTS
var _busy := false   # true while a level transition is running


func _ready() -> void:
	get_viewport().size_changed.connect(_layout)
	_layout()

	board.path_changed.connect(func(_u: int, _t: int) -> void: hud.set_stars(_stars()))
	board.node_visited.connect(func(_n: int, _p: Vector2) -> void: cat.react())
	board.invalid_move.connect(func(_p: Vector2) -> void: hud.toast("No path there!"))
	board.completed.connect(_on_completed)
	hud.undo_pressed.connect(func() -> void: board.undo())
	hud.restart_pressed.connect(_on_restart)
	hud.hint_pressed.connect(_on_hint)
	hud.replay_pressed.connect(func() -> void: _go_to(level_index))
	hud.next_pressed.connect(_on_next)

	progress = Progress.load_or_new()
	_load_level(progress.current, false)


## Keep the 1080x1920 design area centred when the window is a different shape.
func _layout() -> void:
	var vp := get_viewport_rect().size
	world.position = ((vp - Vector2(1080, 1920)) / 2.0).round()


func _stars() -> int:
	var penalties := board.hints_used + board.restarts
	return 3 if penalties == 0 else (2 if penalties == 1 else 1)


func _load_level(index: int, animate_out: bool) -> void:
	_busy = true
	hud.hide_win()
	if animate_out:
		await board.play_outro()
		if not is_inside_tree():
			return
	level_index = index
	progress.current = index
	progress.save()
	hints_left = MAX_HINTS
	board.level = Levels.ALL[index]
	board.build()
	hud.set_hints(hints_left)
	hud.announce_level(board.level.level_number, board.level.title)
	await board.play_intro()
	_busy = false


func _go_to(index: int) -> void:
	if not _busy:
		_load_level(index, true)


func _on_next() -> void:
	_go_to((level_index + 1) % Levels.ALL.size())


func _on_hint() -> void:
	if _busy:
		return
	if hints_left <= 0:
		hud.toast("No hints left")
		return
	if board.hint():
		hints_left -= 1
		hud.set_hints(hints_left)
		hud.set_stars(_stars())
		cat.react()


func _on_restart() -> void:
	if _busy:
		return
	board.restart()
	hud.set_stars(_stars())


func _on_completed() -> void:
	_busy = true
	var stars := _stars()
	progress.record_win(level_index, stars)
	cat.cheer()
	bird.cheer()
	confetti.restart()
	await board.play_win()
	if not is_inside_tree():
		return
	hud.show_win(stars, board.level.title, level_index == Levels.ALL.size() - 1)
	_busy = false
