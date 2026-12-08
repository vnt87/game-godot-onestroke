class_name Board
extends Node2D
## Draws a one-stroke level and turns touch drags into a path along unused edges.

signal path_changed(used_edges: int, total_edges: int)
signal node_visited(node: int, pos: Vector2)
signal invalid_move(pos: Vector2)
signal completed

const HIT_RADIUS := 80.0       # touch tolerance around a node
const STONE_WIDTH := 34.0
const OUTLINE_WIDTH := 46.0
const CAT_SHEET := preload("res://assets/art/cat_path_sheet.png")
const CAT_UP_SHEET := preload("res://assets/art/cat_path_up_sheet.png")
const CAT_JUMP_DURATION := 0.44
const CAT_JUMP_FRAMES := 16
const CAT_HOP_HEIGHT := 150.0   # arc height of the cat's hop between nodes and home
const FLOWER_NODE := preload("res://scenes/flower_node.tscn")

@export var level: LevelData
## Where the cat rests (its feet) before the first node is tapped.
@export var cat_home := Vector2(255, 560)

var path_nodes := PackedInt32Array()   # nodes visited, in order
var path_edges := PackedInt32Array()   # edge indices used, in order
var used := {}                         # edge index -> true
var hints_used := 0
var restarts := 0
var input_enabled := true

var _dragging := false
var _finger := Vector2.ZERO
var _node_glows: Array[Sprite2D] = []
var _node_sprites: Array[Node2D] = []
var _edge_lines: Array[Line2D] = []   # 3 per edge: outline, stone, shine
var _grow := 1.0          # how much of the newest path segment is drawn (animated)
var _grow_tween: Tween
var _intro_tween: Tween
var _path_cat: Sprite2D
var _cat_queue: Array[PackedVector2Array] = []
var _cat_jump_time := 0.0

@onready var _edge_layer: Node2D = $Edges
@onready var _node_layer: Node2D = $Nodes
@onready var _path_line: Line2D = $PathLine
@onready var _band_line: Line2D = $BandLine
@onready var _sparkles: CPUParticles2D = $Sparkles
@onready var _burst: CPUParticles2D = $Burst


func _ready() -> void:
	_path_cat = Sprite2D.new()
	_path_cat.hframes = 4
	_path_cat.vframes = 4
	_set_cat_pose(Vector2.ZERO, 0)
	_path_cat.position = cat_home
	add_child(_path_cat)
	if level:
		build()


func _process(delta: float) -> void:
	if _path_cat == null or _cat_queue.is_empty():
		return
	_cat_jump_time += delta
	while _cat_jump_time >= CAT_JUMP_DURATION and not _cat_queue.is_empty():
		var landed_path := _cat_queue[0]
		_path_cat.position = landed_path[-1]
		_cat_queue.pop_front()
		_cat_jump_time -= CAT_JUMP_DURATION
		if _cat_queue.is_empty():
			_set_cat_pose(landed_path[-1] - landed_path[0], 0)
	if _cat_queue.is_empty():
		_cat_jump_time = 0.0
		return

	var progress := _cat_jump_time / CAT_JUMP_DURATION
	var jump := _cat_queue[0]
	var traveled := _polyline_prefix(jump, progress)
	_path_cat.position = traveled[-1]
	var frame := mini(int(progress * CAT_JUMP_FRAMES), CAT_JUMP_FRAMES - 1)
	_set_cat_pose(jump[-1] - jump[0], frame)


func _set_cat_pose(direction: Vector2, frame: int) -> void:
	var upward := direction.y < 0.0
	var sheet := CAT_UP_SHEET if upward else CAT_SHEET
	if _path_cat.texture != sheet:
		_path_cat.texture = sheet
		_path_cat.scale = Vector2.ONE * (0.80 if upward else 0.63)
	# The rear sheet's last row sits higher in its cells.
	var ground_offset := (-105.0 if frame >= 12 else -142.5) if upward else -183.0
	_path_cat.offset = Vector2(0, ground_offset)
	# The original front pose faces left; the rear pose faces right.
	_path_cat.flip_h = direction.x < 0.0 if upward else direction.x > 0.0
	_path_cat.frame = frame


func wait_for_cat() -> void:
	while is_inside_tree() and not _cat_queue.is_empty():
		await get_tree().process_frame


## Squash for a small reaction; skipped while the cat is mid-hop.
func react() -> void:
	if _path_cat == null or not _cat_queue.is_empty():
		return
	var base := _path_cat.scale
	var tw := create_tween()
	tw.tween_property(_path_cat, "scale", Vector2(base.x * 1.06, base.y * 0.94), 0.07)
	tw.tween_property(_path_cat, "scale", base, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Excited bounces, for a win. Call after the cat has landed.
func cheer() -> void:
	if _path_cat == null or not _cat_queue.is_empty():
		return
	var base := _path_cat.position
	var tw := create_tween()
	for i in 3:
		tw.tween_property(_path_cat, "position:y", base.y - 60.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(_path_cat, "position:y", base.y, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## Points of a quadratic arc from `from` to `to`, rising above both ends.
static func _hop_arc(from: Vector2, to: Vector2) -> PackedVector2Array:
	var ctrl := (from + to) * 0.5 + Vector2(0, -CAT_HOP_HEIGHT)
	var pts := PackedVector2Array()
	for i in 13:
		var t := float(i) / 12.0
		pts.append(from.lerp(ctrl, t).lerp(ctrl.lerp(to, t), t))
	return pts


## Drops any hop in flight and puts the cat back on its resting spot.
func _sync_cat() -> void:
	_cat_queue.clear()
	_cat_jump_time = 0.0
	if _path_cat == null:
		return
	_set_cat_pose(Vector2.ZERO, 0)
	_path_cat.position = cat_home


## (Re)creates the level-specific edges and flower nodes from `level`.
func build() -> void:
	if _intro_tween:
		_intro_tween.kill()
	for c in _edge_layer.get_children() + _node_layer.get_children():
		c.queue_free()
	_node_glows.clear()
	_node_sprites.clear()
	_edge_lines.clear()
	for i in level.edges.size():
		var pts := level.edge_points(i)
		var shine := _make_line(pts, 8.0, Color(1, 1, 1, 0.45))
		shine.position = Vector2(-3, -5)
		for l in [_make_line(pts, OUTLINE_WIDTH, Color(0.66, 0.52, 0.40, 0.9)),
				_make_line(pts, STONE_WIDTH, Color(0.99, 0.93, 0.83)), shine]:
			_edge_layer.add_child(l)
			_edge_lines.append(l)
	for i in level.nodes.size():
		var n: Node2D = FLOWER_NODE.instantiate()
		n.position = level.nodes[i]
		_node_layer.add_child(n)
		_node_glows.append(n.get_node("Glow") as Sprite2D)
		_node_sprites.append(n)
	(_path_line.material as ShaderMaterial).set_shader_parameter("sweep", -1.0)
	modulate.a = 1.0
	scale = Vector2.ONE
	position = Vector2.ZERO
	reset_path()
	restarts = 0
	hints_used = 0


# ---------------------------------------------------------------- state

func total_edges() -> int:
	return level.edges.size()


func is_complete() -> bool:
	return used.size() == level.edges.size()


func end_node() -> int:
	return path_nodes[path_nodes.size() - 1] if not path_nodes.is_empty() else -1


func reset_path() -> void:
	path_nodes = PackedInt32Array()
	path_edges = PackedInt32Array()
	used.clear()
	_dragging = false
	input_enabled = true
	_sync_cat()
	_refresh()


func restart() -> void:
	if not path_edges.is_empty():
		restarts += 1
	var had_path := not path_nodes.is_empty()
	var cat_from := level.nodes[end_node()] if had_path else cat_home
	reset_path()
	if had_path:
		# The cat hops from the last node back to its resting spot.
		_path_cat.position = cat_from
		_cat_queue.append(_hop_arc(cat_from, cat_home))


func undo() -> bool:
	if not input_enabled or path_nodes.is_empty():
		return false
	if path_edges.is_empty():
		_cat_queue.append(_hop_arc(level.nodes[path_nodes[0]], cat_home))
		path_nodes = PackedInt32Array()
	else:
		var removed_edge := path_edges[-1]
		# The queued route ends at the current node, even while the cat is in flight.
		_cat_queue.append(level.edge_points_from(removed_edge, end_node()))
		used.erase(removed_edge)
		path_edges.remove_at(path_edges.size() - 1)
		path_nodes.remove_at(path_nodes.size() - 1)
		if path_edges.is_empty():
			# Back at the first node: the cat hops home from there.
			_cat_queue.append(_hop_arc(level.nodes[path_nodes[0]], cat_home))
			path_nodes = PackedInt32Array()
		if _grow_tween:
			_grow_tween.kill()
		_grow = 1.0
	_dragging = false
	_refresh()
	return true


## Draws the next correct edge for the player. Backs out of a dead end first.
func hint() -> bool:
	if not input_enabled or is_complete():
		return false
	var next := _next_solution_edge()
	while next.is_empty() and not path_edges.is_empty():
		undo()
		next = _next_solution_edge()
	if next.is_empty():
		return false
	hints_used += 1
	if path_nodes.is_empty():
		_start_at(next["start"])
	var from := end_node()
	_take_edge(next["edge"])
	_flash_hint(level.edge_points_from(next["edge"], from))
	return true


## Golden pulse along the edge a hint just drew.
func _flash_hint(pts: PackedVector2Array) -> void:
	var l := Line2D.new()
	l.points = pts
	l.width = 74.0
	l.default_color = Color(1.0, 0.85, 0.25, 0.0)
	l.joint_mode = Line2D.LINE_JOINT_ROUND
	l.begin_cap_mode = Line2D.LINE_CAP_ROUND
	l.end_cap_mode = Line2D.LINE_CAP_ROUND
	add_child(l)
	move_child(l, _path_line.get_index())
	var tw := l.create_tween()
	for i in 2:
		tw.tween_property(l, "default_color:a", 0.85, 0.15)
		tw.tween_property(l, "default_color:a", 0.0, 0.25)
	tw.tween_callback(l.queue_free)


func _next_solution_edge() -> Dictionary:
	if path_nodes.is_empty():
		var sol := GraphSolver.solve(level.nodes.size(), level.edges)
		if sol.is_empty():
			return {}
		return {"start": sol["start"], "edge": (sol["edges"] as PackedInt32Array)[0]}
	var remaining := PackedInt32Array()
	for i in level.edges.size():
		if not used.has(i):
			remaining.append(i)
	var path := GraphSolver.euler_path_from(level.nodes.size(), level.edges, remaining, end_node())
	if path.is_empty():
		return {}
	return {"start": end_node(), "edge": path[0]}


## The cat hops from where it rests onto the first node, rather than appearing there.
func _start_at(node: int) -> void:
	path_nodes = PackedInt32Array([node])
	_cat_queue.clear()
	_cat_jump_time = 0.0
	_cat_queue.append(_hop_arc(_path_cat.position, level.nodes[node]))
	_pop_node(node)
	_refresh()


func _take_edge(ei: int) -> void:
	var from := end_node()
	_cat_queue.append(level.edge_points_from(ei, from))
	var to := level.other_end(ei, from)
	used[ei] = true
	path_edges.append(ei)
	path_nodes.append(to)
	_pop_node(to)
	# Let the glow run along the new segment instead of snapping into place.
	if _grow_tween:
		_grow_tween.kill()
	_grow = 0.0
	_grow_tween = create_tween()
	_grow_tween.tween_method(_set_grow, 0.0, 1.0, 0.14).set_ease(Tween.EASE_OUT)
	_refresh()
	if is_complete():
		input_enabled = false
		_dragging = false
		_refresh()
		completed.emit()


## Unused edge between the path end and `node`, or -1.
func _free_edge_to(node: int) -> int:
	var from := end_node()
	for i in level.edges.size():
		if used.has(i):
			continue
		var e: Vector2i = level.edges[i]
		if (e.x == from and e.y == node) or (e.y == from and e.x == node):
			return i
	return -1


func _node_at(p: Vector2) -> int:
	var best := -1
	var best_d := HIT_RADIUS
	for i in level.nodes.size():
		var d := p.distance_to(level.nodes[i])
		if d < best_d:
			best_d = d
			best = i
	return best


# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled or level == null:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		var p := _to_board(t.position)
		if t.pressed:
			_on_press(p)
		else:
			_dragging = false
			_refresh()
	elif event is InputEventScreenDrag and _dragging:
		var d := event as InputEventScreenDrag
		_on_drag(_to_board(d.position))


func _to_board(screen_pos: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * screen_pos


func _on_press(p: Vector2) -> void:
	var n := _node_at(p)
	if n < 0:
		return
	_finger = p
	if path_nodes.is_empty():
		_start_at(n)
		_dragging = true
	elif n == end_node():
		_dragging = true
	else:
		var ei := _free_edge_to(n)
		if ei >= 0:
			_take_edge(ei)
			_dragging = input_enabled
		else:
			invalid_move.emit(level.nodes[n])
			_reject_node(n)
	get_viewport().set_input_as_handled()
	_refresh()


func _on_drag(p: Vector2) -> void:
	# Sample the segment since the last event so fast swipes don't skip nodes.
	var from := _finger
	var steps := maxi(1, ceili(from.distance_to(p) / 40.0))
	for s in range(1, steps + 1):
		if not input_enabled:
			break
		var q := from.lerp(p, float(s) / steps)
		var n := _node_at(q)
		if n >= 0 and n != end_node():
			var ei := _free_edge_to(n)
			if ei >= 0:
				_take_edge(ei)
	_finger = p
	_update_band()


# ---------------------------------------------------------------- big animations

## Stones pop in one by one while the stone paths draw themselves. Input waits for it.
func play_intro() -> void:
	input_enabled = false
	modulate.a = 1.0
	scale = Vector2.ONE
	position = Vector2.ZERO
	if _intro_tween:
		_intro_tween.kill()
	var tw := create_tween().set_parallel(true)
	_intro_tween = tw
	for i in level.edges.size():
		var pts := level.edge_points(i)
		for k in 3:
			var l := _edge_lines[i * 3 + k]
			l.points = PackedVector2Array([pts[0]])
			tw.tween_method(_set_partial.bind(i * 3 + k, pts), 0.0, 1.0, 0.32) \
				.set_delay(0.05 * i).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for i in _node_sprites.size():
		var n := _node_sprites[i]
		n.scale = Vector2.ZERO
		n.rotation = -0.6
		tw.tween_property(n, "scale", Vector2.ONE, 0.45).set_delay(0.15 + 0.06 * i) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(n, "rotation", 0.0, 0.45).set_delay(0.15 + 0.06 * i) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished
	if is_inside_tree():
		input_enabled = true


## Board shrinks and fades away, for moving to the next level.
func play_outro() -> void:
	input_enabled = false
	var c := _center()
	var tw := create_tween().set_parallel(true)
	tw.tween_method(_scale_about.bind(c), 1.0, 0.82, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "modulate:a", 0.0, 0.3)
	await tw.finished


## A golden wave runs along the finished line and every stone hops in drawing order.
func play_win() -> void:
	var mat := _path_line.material as ShaderMaterial
	var dur := 0.5 + 0.06 * path_edges.size()
	var tw := create_tween().set_parallel(true)
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("sweep", v), 0.0, 1.15, dur)
	for k in path_nodes.size():
		var n := _node_sprites[path_nodes[k]]
		var t := dur * float(k) / path_nodes.size()
		tw.tween_callback(_hop.bind(n, path_nodes[k])).set_delay(t)
	await tw.finished
	if is_inside_tree():
		mat.set_shader_parameter("sweep", -1.0)


func _hop(n: Node2D, idx: int) -> void:
	var base := level.nodes[idx]
	var tw := create_tween()
	tw.tween_property(n, "position", base + Vector2(0, -26), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(n, "scale", Vector2(0.9, 1.15), 0.12)
	tw.tween_property(n, "position", base, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(n, "scale", Vector2(1.15, 0.88), 0.14)
	tw.tween_property(n, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_burst.position = base
	_burst.restart()


func _center() -> Vector2:
	var r := Rect2(level.nodes[0], Vector2.ZERO)
	for p in level.nodes:
		r = r.expand(p)
	return r.get_center()


func _scale_about(s: float, c: Vector2) -> void:
	scale = Vector2.ONE * s
	position = c - c * s


## Shows the first `t` (0..1) of polyline `pts` on `line`, measured by length.
func _set_partial(t: float, line_index: int, pts: PackedVector2Array) -> void:
	if line_index < _edge_lines.size():
		_edge_lines[line_index].points = _polyline_prefix(pts, t)


static func _polyline_prefix(pts: PackedVector2Array, t: float) -> PackedVector2Array:
	if t >= 1.0:
		return pts
	var total := 0.0
	for i in range(1, pts.size()):
		total += pts[i - 1].distance_to(pts[i])
	var want := total * clampf(t, 0.0, 1.0)
	var out := PackedVector2Array([pts[0]])
	for i in range(1, pts.size()):
		var seg := pts[i - 1].distance_to(pts[i])
		if want <= seg:
			out.append(pts[i - 1].lerp(pts[i], want / maxf(seg, 0.001)))
			return out
		want -= seg
		out.append(pts[i])
	return out


# ---------------------------------------------------------------- visuals

func _refresh() -> void:
	if _path_line == null:
		return
	var pts := PackedVector2Array()
	if not path_nodes.is_empty():
		pts.append(level.nodes[path_nodes[0]])
		for k in path_edges.size():
			var seg := level.edge_points_from(path_edges[k], path_nodes[k])
			if k == path_edges.size() - 1 and _grow < 1.0:
				seg = _polyline_prefix(seg, _grow)
			for j in range(1, seg.size()):
				pts.append(seg[j])
	_path_line.points = pts
	_path_line.visible = pts.size() >= 2
	for i in _node_glows.size():
		_node_glows[i].visible = path_nodes.has(i)
	_update_band()
	path_changed.emit(used.size(), level.edges.size())


func _update_band() -> void:
	if _band_line == null:
		return
	var show := _dragging and not path_nodes.is_empty()
	_band_line.visible = show
	_sparkles.emitting = show
	if show:
		var a := level.nodes[end_node()]
		_band_line.points = PackedVector2Array([a, _finger])
		_sparkles.position = _finger


func _set_grow(v: float) -> void:
	_grow = v
	_refresh()


func _pop_node(n: int) -> void:
	var holder := _node_sprites[n]
	holder.scale = Vector2.ONE
	var tw := create_tween()
	tw.tween_property(holder, "scale", Vector2.ONE * 1.25, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(holder, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	# Expanding ring ripple.
	var ring := holder.get_node("Ring") as Sprite2D
	ring.visible = true
	ring.scale = Vector2.ONE * 0.9
	ring.modulate.a = 1.0
	var rt := create_tween().set_parallel(true)
	rt.tween_property(ring, "scale", Vector2.ONE * 2.1, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	rt.tween_property(ring, "modulate:a", 0.0, 0.45)
	_burst.position = level.nodes[n]
	_burst.restart()
	node_visited.emit(n, level.nodes[n])


## Wrong move: the stone flushes red and wobbles, and the board gives a small shudder.
func _reject_node(n: int) -> void:
	var holder := _node_sprites[n]
	var base := level.nodes[n]
	var tw := create_tween()
	for dx in [14.0, -12.0, 8.0, -5.0, 0.0]:
		tw.tween_property(holder, "position", base + Vector2(dx, 0), 0.04)
	var stone := holder.get_node("Stone") as CanvasItem
	var ft := create_tween()
	ft.tween_property(stone, "modulate", Color(1.0, 0.45, 0.45), 0.06)
	ft.tween_property(stone, "modulate", Color.WHITE, 0.3)
	var bt := create_tween()
	for d in [Vector2(6, 0), Vector2(-5, 2), Vector2(3, -1), Vector2.ZERO]:
		bt.tween_property(self, "position", d, 0.04)


func _make_line(pts: PackedVector2Array, width: float, color: Color) -> Line2D:
	var l := Line2D.new()
	l.points = pts
	l.width = width
	l.default_color = color
	l.joint_mode = Line2D.LINE_JOINT_ROUND
	l.begin_cap_mode = Line2D.LINE_CAP_ROUND
	l.end_cap_mode = Line2D.LINE_CAP_ROUND
	l.antialiased = true
	return l

