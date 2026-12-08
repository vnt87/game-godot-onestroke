extends SceneTree
## Plays the game through simulated input: godot --headless --path . -s tests/test_board.gd
## Uses its own save file so the player's progress is never touched.

const TEST_SAVE := "user://test_progress.cfg"

var failures := 0
var main: Node
var board: Board
# Untyped on purpose: a `Hud` type would make the -s script compile hud.gd before the
# Audio autoload exists, and hud.gd calls Audio.
var hud


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		printerr("FAIL ", msg)


func touch(pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.position = board.get_global_transform_with_canvas() * pos
	e.pressed = pressed
	board._unhandled_input(e)


func drag(pos: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.position = board.get_global_transform_with_canvas() * pos
	board._unhandled_input(e)


## Waits until intros/outros/win animations are done (wall clock, with a timeout).
func idle() -> void:
	await process_frame   # let signals/_ready from the last action run first
	var t0 := Time.get_ticks_msec()
	# Long levels take 16-21 cat hops (0.44 s each) before the win popup, so allow 20 s.
	while (main._busy or not board.input_enabled and not board.is_complete()) and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
	await process_frame


## Drags along the level's solution, lifting the finger once in the middle.
func solve_by_drag() -> void:
	var lvl := board.level
	var sol := GraphSolver.solve(lvl.nodes.size(), lvl.edges)
	var at: int = sol["start"]
	touch(lvl.nodes[at], true)
	var edges := sol["edges"] as PackedInt32Array
	for k in edges.size():
		for p in lvl.edge_points_from(edges[k], at):
			drag(p)
		at = lvl.other_end(edges[k], at)
		if k == edges.size() / 2:
			touch(lvl.nodes[at], false)
			touch(lvl.nodes[at], true)
	touch(lvl.nodes[at], false)


func _initialize() -> void:
	Progress.save_path = TEST_SAVE
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	board = main.get_node("World/Board")
	hud = main.get_node("Hud")
	await idle()
	check(main.level_index == 0 and board.level.level_number == 1, "a fresh save starts at level 1")

	# --- level 1: rules
	var lvl := board.level
	var sol := GraphSolver.solve(lvl.nodes.size(), lvl.edges)
	var start: int = sol["start"]
	touch(lvl.nodes[start], true)
	check(board.path_nodes.size() == 1, "press on a stone starts the line")
	touch(lvl.nodes[start], false)
	var far := -1
	for i in lvl.nodes.size():
		if i != start and board._free_edge_to(i) < 0:
			far = i
	if far >= 0:
		touch(lvl.nodes[far], true)
		touch(lvl.nodes[far], false)
		check(board.path_edges.is_empty(), "tapping an unconnected stone does nothing")
	board.reset_path()

	# --- HUD buttons
	hud.hint_pressed.emit()
	check(board.path_edges.size() == 1 and main.hints_left == 2 and hud.hint_label.text == "2", "Hint draws an edge and counts down")
	check(main._stars() == 2, "one hint = 2 stars")
	hud.undo_pressed.emit()
	check(board.path_nodes.is_empty(), "Undo removes the hinted edge")
	hud.restart_pressed.emit()
	hud.hint_pressed.emit()
	hud.restart_pressed.emit()
	check(board.path_nodes.is_empty() and main._stars() == 1, "hint + restart = 1 star")
	hud.replay_pressed.emit()
	await idle()
	check(main.hints_left == 3 and main._stars() == 3, "Replay resets hints and stars")

	# --- real input pipeline: mouse -> touch emulation -> viewport -> board
	var a: int = sol["start"]
	var b := lvl.other_end((sol["edges"] as PackedInt32Array)[0], a)
	var to_window := func(p: Vector2) -> Vector2:
		return root.get_final_transform() * (board.get_global_transform_with_canvas() * p)
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	mb.button_mask = MOUSE_BUTTON_MASK_LEFT
	mb.position = to_window.call(lvl.nodes[a])
	mb.global_position = mb.position
	Input.parse_input_event(mb)
	Input.flush_buffered_events()
	await process_frame
	var mm := InputEventMouseMotion.new()
	mm.button_mask = MOUSE_BUTTON_MASK_LEFT
	mm.position = to_window.call(lvl.nodes[b])
	mm.global_position = mm.position
	mm.relative = mm.position - mb.position
	Input.parse_input_event(mm)
	Input.flush_buffered_events()
	await process_frame
	check(board.path_edges.size() == 1, "mouse drag through the engine input draws an edge")
	var up := mb.duplicate() as InputEventMouseButton
	up.pressed = false
	up.button_mask = 0
	Input.parse_input_event(up)
	Input.flush_buffered_events()
	await process_frame
	board.reset_path()

	# --- play every level in order, by drag, going on with Next
	for i in Levels.ALL.size():
		check(main.level_index == i, "on level %d" % (i + 1))
		solve_by_drag()
		check(board.is_complete(), "level %d (%s) solved by dragging" % [i + 1, board.level.title])
		await idle()
		check(hud.win_popup.visible, "level %d win popup shows" % (i + 1))
		var p := Progress.load_or_new()
		check(p.best_stars.get(i, 0) == 3, "level %d saved with 3 stars" % (i + 1))
		hud.next_pressed.emit()
		await idle()
	check(main.level_index == 0, "Next after the last level returns to level 1")

	# --- dead-end recovery and fast swipe on a fresh level 1
	board._start_at(0)
	if board._free_edge_to(1) >= 0:
		board._take_edge(board._free_edge_to(1))
	check(board.hint(), "hint backs out of a dead end")
	board.reset_path()
	for i in board.level.edges.size():
		board.hint()
	check(board.is_complete(), "hints alone can finish a level")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	print("%d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
