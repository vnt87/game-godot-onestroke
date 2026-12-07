extends SceneTree
## Headless checks: godot --headless --path . -s tests/test_graph.gd
## Every level must be a solvable one-stroke graph with readable geometry.

const MIN_NODE_GAP := 170.0
const MIN_EDGE_CLEARANCE := 85.0

var failures := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		printerr("FAIL ", msg)


func _initialize() -> void:
	var tri: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 2), Vector2i(2, 0)]
	check(GraphSolver.solve(3, tri).get("edges", PackedInt32Array()).size() == 3, "triangle solvable")
	var star: Array[Vector2i] = [Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 3)]
	check(GraphSolver.solve(4, star).is_empty(), "3-leaf star unsolvable")
	var split: Array[Vector2i] = [Vector2i(0, 1), Vector2i(2, 3)]
	check(GraphSolver.solve(4, split).is_empty(), "disconnected graph unsolvable")

	check(Levels.ALL.size() >= 10, "at least 10 levels (%d)" % Levels.ALL.size())
	var prev_edges := 0
	for i in Levels.ALL.size():
		var lvl: LevelData = Levels.ALL[i]
		var tag := "level %d %s" % [i + 1, lvl.title]
		check(lvl.level_number == i + 1, "%s numbered in order" % tag)
		check(lvl.bends.size() == lvl.edges.size(), "%s bends match edges" % tag)
		var odd := GraphSolver.odd_nodes(lvl.nodes.size(), lvl.edges)
		check(odd.size() == 0 or odd.size() == 2, "%s has 0 or 2 odd stones" % tag)
		var sol := GraphSolver.solve(lvl.nodes.size(), lvl.edges)
		check(not sol.is_empty() and _valid_walk(lvl, sol), "%s has a valid one-stroke solution" % tag)
		check(_geometry_ok(lvl), "%s geometry is readable" % tag)
		# Difficulty trend: the last level has the most paths, and the first the fewest.
		prev_edges = maxi(prev_edges, lvl.edges.size())
	check(Levels.ALL[0].edges.size() == _min_edges(), "first level is the smallest")
	check(Levels.ALL[Levels.ALL.size() - 1].edges.size() == prev_edges, "last level is the largest")

	print("%d failure(s)" % failures)
	quit(1 if failures > 0 else 0)


func _valid_walk(lvl: LevelData, sol: Dictionary) -> bool:
	var at: int = sol["start"]
	var seen := {}
	for ei in sol["edges"] as PackedInt32Array:
		var e: Vector2i = lvl.edges[ei]
		if seen.has(ei) or (e.x != at and e.y != at):
			return false
		seen[ei] = true
		at = lvl.other_end(ei, at)
	return seen.size() == lvl.edges.size()


func _geometry_ok(lvl: LevelData) -> bool:
	var ok := true
	for i in lvl.nodes.size():
		for j in range(i + 1, lvl.nodes.size()):
			if lvl.nodes[i].distance_to(lvl.nodes[j]) < MIN_NODE_GAP:
				printerr("  stones %d,%d too close" % [i, j])
				ok = false
	for ei in lvl.edges.size():
		var pts := lvl.edge_points(ei)
		var e: Vector2i = lvl.edges[ei]
		for k in lvl.nodes.size():
			if k == e.x or k == e.y:
				continue
			for s in range(1, pts.size()):
				var q := Geometry2D.get_closest_point_to_segment(lvl.nodes[k], pts[s - 1], pts[s])
				if q.distance_to(lvl.nodes[k]) < MIN_EDGE_CLEARANCE:
					printerr("  path %d-%d runs over stone %d" % [e.x, e.y, k])
					ok = false
	return ok


func _min_edges() -> int:
	var m := 1 << 30
	for lvl: LevelData in Levels.ALL:
		m = mini(m, lvl.edges.size())
	return m
