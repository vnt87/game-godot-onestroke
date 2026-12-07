class_name LevelData
extends Resource
## One puzzle: nodes (positions in the 1080x1920 design space) joined by edges.
## The player must trace every edge exactly once in a single stroke.

@export var level_number: int = 1
@export var title: String = ""
@export var nodes: PackedVector2Array = PackedVector2Array()
## Each edge joins nodes[x] and nodes[y].
@export var edges: Array[Vector2i] = []
## Optional bend points per edge (same index as `edges`); empty = straight line.
@export var bends: Array[PackedVector2Array] = []


## Polyline for edge `i`, from its first node to its second.
func edge_points(i: int) -> PackedVector2Array:
	var e: Vector2i = edges[i]
	var pts := PackedVector2Array([nodes[e.x]])
	if i < bends.size():
		pts.append_array(bends[i])
	pts.append(nodes[e.y])
	return pts


## Polyline for edge `i` walked starting from node `from`.
func edge_points_from(i: int, from: int) -> PackedVector2Array:
	var pts := edge_points(i)
	if edges[i].x != from:
		pts.reverse()
	return pts


func other_end(i: int, node: int) -> int:
	var e: Vector2i = edges[i]
	return e.y if e.x == node else e.x
