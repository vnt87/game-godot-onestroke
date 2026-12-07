class_name GraphSolver
extends RefCounted
## Euler-path helpers for one-stroke puzzles.


static func degrees(node_count: int, edges: Array[Vector2i]) -> PackedInt32Array:
	var deg := PackedInt32Array()
	deg.resize(node_count)
	for e in edges:
		deg[e.x] += 1
		deg[e.y] += 1
	return deg


static func odd_nodes(node_count: int, edges: Array[Vector2i]) -> PackedInt32Array:
	var deg := degrees(node_count, edges)
	var odd := PackedInt32Array()
	for i in node_count:
		if deg[i] % 2 == 1:
			odd.append(i)
	return odd


## Edge indices of an Euler path over the edges listed in `allowed` (indices into `edges`),
## starting at `start`. Returns an empty array if no such path uses every allowed edge.
static func euler_path_from(node_count: int, edges: Array[Vector2i], allowed: PackedInt32Array, start: int) -> PackedInt32Array:
	if allowed.is_empty():
		return PackedInt32Array()
	var adj: Array[PackedInt32Array] = []
	adj.resize(node_count)
	for i in node_count:
		adj[i] = PackedInt32Array()
	for ei in allowed:
		var e: Vector2i = edges[ei]
		adj[e.x].append(ei)
		adj[e.y].append(ei)
	# Start must be one of the odd nodes if there are any.
	var odd := 0
	for i in node_count:
		if adj[i].size() % 2 == 1:
			odd += 1
	if odd != 0 and odd != 2:
		return PackedInt32Array()
	if odd == 2 and adj[start].size() % 2 == 0:
		return PackedInt32Array()
	if adj[start].is_empty():
		return PackedInt32Array()

	# Iterative Hierholzer, tracking the edge used to reach each stack entry.
	var used := {}
	var ptr := PackedInt32Array()
	ptr.resize(node_count)
	var node_stack := PackedInt32Array([start])
	var edge_stack := PackedInt32Array([-1])
	var result := PackedInt32Array()
	while not node_stack.is_empty():
		var v: int = node_stack[node_stack.size() - 1]
		var advanced := false
		while ptr[v] < adj[v].size():
			var ei: int = adj[v][ptr[v]]
			ptr[v] += 1
			if used.has(ei):
				continue
			used[ei] = true
			var e: Vector2i = edges[ei]
			node_stack.append(e.y if e.x == v else e.x)
			edge_stack.append(ei)
			advanced = true
			break
		if not advanced:
			node_stack.remove_at(node_stack.size() - 1)
			var last: int = edge_stack[edge_stack.size() - 1]
			edge_stack.remove_at(edge_stack.size() - 1)
			if last >= 0:
				result.append(last)
	if result.size() != allowed.size():
		return PackedInt32Array()  # graph not connected
	result.reverse()
	return result


## A full solution for the level: {"start": node, "edges": PackedInt32Array}. Empty if unsolvable.
static func solve(node_count: int, edges: Array[Vector2i]) -> Dictionary:
	var all := PackedInt32Array()
	for i in edges.size():
		all.append(i)
	var odd := odd_nodes(node_count, edges)
	var starts := PackedInt32Array()
	if odd.size() == 2:
		starts = odd
	else:
		for i in node_count:
			starts.append(i)
	for s in starts:
		var path := euler_path_from(node_count, edges, all, s)
		if not path.is_empty():
			return {"start": s, "edges": path}
	return {}
