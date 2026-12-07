extends SceneTree
## Renders the game and saves a PNG, for checking visuals without playing.
## godot --path . -s tools/screenshot.gd -- <out.png> [level=1] [edges=4] [delay=0.8] [mode=after]
##   edges: how many solution edges to draw (99 = solve, which triggers the win)
##   mode "intro": capture `delay` seconds into the level intro instead.


func _initialize() -> void:
	Progress.save_path = "user://screenshot_progress.cfg"   # never touch the real save
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "user://screenshot.png"
	var level_idx := (int(args[1]) if args.size() > 1 else 1) - 1
	var n_edges := int(args[2]) if args.size() > 2 else 4
	var delay := float(args[3]) if args.size() > 3 else 0.8
	var mode := args[4] if args.size() > 4 else "after"
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main._load_level(level_idx, false)
	if mode == "intro":
		await create_timer(delay).timeout
	else:
		while main._busy:
			await process_frame
		var board: Board = main.get_node("World/Board")
		var sol := GraphSolver.solve(board.level.nodes.size(), board.level.edges)
		board._start_at(sol["start"])
		var edges := sol["edges"] as PackedInt32Array
		for k in mini(n_edges, edges.size()):
			board._take_edge(edges[k])
		await create_timer(delay).timeout
	var img := root.get_texture().get_image()
	img.save_png(out)
	print("saved ", out, " ", img.get_size())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.save_path))
	quit()
