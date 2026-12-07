"""Builds levels/level_XXX.tres and scripts/levels.gd from the specs below.

Every level is validated (solvable one-stroke graph, readable geometry) and its
difficulty is measured with random play-outs; levels are written in the listed order.

Usage: python tools/make_levels.py [--report]
"""
import math
import random
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# Board area inside the lawn of the 1080x1920 design space.
X = [160, 350, 540, 730, 920]
Y = [690, 862, 1035, 1207, 1380]
MIN_NODE_GAP = 170.0      # 2 x board HIT_RADIUS (80) + margin
MIN_EDGE_CLEARANCE = 85.0  # an edge may not run close to a node it does not join


def g(c, r):
    """Grid helper: column/row (may be fractional) -> design-space point."""
    def lerp(arr, t):
        i = min(int(t), len(arr) - 2)
        return arr[i] + (arr[i + 1] - arr[i]) * (t - i)
    return (round(lerp(X, c)), round(lerp(Y, r)))


def polygon(n, cx, cy, radius, rot=-90.0):
    return [(round(cx + radius * math.cos(math.radians(rot + 360 * k / n))),
             round(cy + radius * math.sin(math.radians(rot + 360 * k / n)))) for k in range(n)]


LEVELS = []


def level(name, nodes, edges, bends=None):
    LEVELS.append({"name": name, "nodes": nodes, "edges": edges, "bends": bends or {}})


# 1. Diamond: 4 stones, 5 paths. Start on a side stone.
level("Diamond", [g(2, 0), g(0, 2), g(4, 2), g(2, 4)],
      [(0, 1), (0, 2), (1, 3), (2, 3), (1, 2)])

# 2. Little house: classic envelope house, 8 paths with a crossing X.
level("Little House", [g(2, 0), g(0.5, 1.5), g(3.5, 1.5), g(0.5, 4), g(3.5, 4)],
      [(0, 1), (0, 2), (1, 2), (1, 3), (2, 4), (3, 4), (1, 4), (2, 3)])

# 3. Butterfly: two triangles meeting at the centre plus antennae arch.
level("Butterfly", [g(0, 1), g(0, 4), g(2, 2.5), g(4, 1), g(4, 4), g(2, 0)],
      [(0, 1), (1, 2), (2, 0), (3, 4), (4, 2), (2, 3), (0, 5), (5, 3)])

# 4. Love letter: envelope with flap and a centre stone.
level("Love Letter", [g(0, 1), g(4, 1), g(0, 4), g(4, 4), g(2, 2.5), g(2, 0)],
      [(0, 1), (0, 2), (1, 3), (2, 3), (0, 4), (1, 4), (2, 4), (3, 4), (0, 5), (1, 5)])

# 5. Flower star: pentagon with every diagonal (all stones even -> start anywhere).
level("Flower Star", polygon(5, 540, 1050, 360),
      [(0, 1), (1, 2), (2, 3), (3, 4), (4, 0), (0, 2), (2, 4), (4, 1), (1, 3), (3, 0)])

# 6. Garden beds: 3x3 lattice + one diagonal.
_l = [g(c, r) for r in (0, 2, 4) for c in (0, 2, 4)]
level("Garden Beds", _l,
      [(0, 1), (1, 2), (3, 4), (4, 5), (6, 7), (7, 8),
       (0, 3), (3, 6), (1, 4), (4, 7), (2, 5), (5, 8), (3, 1)])

# 7. Cat's paw (the reference layout), with two bent paths.
level("Cat's Paw",
      [(540, 700), (300, 830), (780, 836), (150, 1040), (540, 1046), (930, 1046),
       (200, 1350), (540, 1360), (880, 1354)],
      [(0, 1), (0, 2), (0, 4), (1, 3), (2, 5), (3, 4), (4, 5), (3, 6), (6, 7), (7, 8),
       (5, 8), (4, 7), (3, 7), (5, 7)],
      bends={0: [(430, 830)], 1: [(660, 836)]})

# 8. Window panes: 3x3 lattice, two diagonals through the centre, two fixers.
level("Window Panes", _l,
      [(0, 1), (1, 2), (3, 4), (4, 5), (6, 7), (7, 8),
       (0, 3), (3, 6), (1, 4), (4, 7), (2, 5), (5, 8),
       (0, 4), (4, 8), (3, 7), (1, 5)])

# 9. Wagon wheel: hub, six rim stones, spokes and two chords.
_hex = polygon(6, 540, 1040, 370, rot=-90)
level("Wagon Wheel", [(540, 1040)] + _hex,
      [(1, 2), (2, 3), (3, 4), (4, 5), (5, 6), (6, 1),
       (0, 1), (0, 2), (0, 3), (0, 4), (0, 5), (0, 6),
       (1, 3), (4, 6)])

# 10. Grand garden: 3x4 lattice with four diagonals; only two stones can start.
_big = [g(c, r) for r in (0, 4 / 3, 8 / 3, 4) for c in (0, 2, 4)]
level("Grand Garden", _big,
      [(0, 1), (1, 2), (3, 4), (4, 5), (6, 7), (7, 8), (9, 10), (10, 11),
       (0, 3), (3, 6), (6, 9), (1, 4), (4, 7), (7, 10), (2, 5), (5, 8), (8, 11),
       (3, 1), (10, 8), (5, 6), (4, 8)])


# Play order, easiest first: by the random play-out win rate, except that the tiny
# Diamond opens and the forgiving all-even Flower Star comes second as a breather.
ORDER = ["Diamond", "Flower Star", "Little House", "Butterfly", "Love Letter", "Cat's Paw",
         "Wagon Wheel", "Garden Beds", "Window Panes", "Grand Garden"]
LEVELS.sort(key=lambda lv: ORDER.index(lv["name"]))


# ------------------------------------------------------------------ validation

def degrees(n, edges):
    d = [0] * n
    for a, b in edges:
        d[a] += 1
        d[b] += 1
    return d


def connected(n, edges):
    adj = {i: set() for i in range(n)}
    for a, b in edges:
        adj[a].add(b)
        adj[b].add(a)
    seen, stack = {0}, [0]
    while stack:
        for v in adj[stack.pop()]:
            if v not in seen:
                seen.add(v)
                stack.append(v)
    return len(seen) == n


def seg_dist(p, a, b):
    ax, ay = a
    bx, by = b
    px, py = p
    dx, dy = bx - ax, by - ay
    t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)))
    return math.hypot(px - (ax + t * dx), py - (ay + t * dy))


def edge_poly(lv, i):
    a, b = lv["edges"][i]
    return [lv["nodes"][a]] + lv["bends"].get(i, []) + [lv["nodes"][b]]


def validate(lv):
    n, edges = len(lv["nodes"]), lv["edges"]
    errs = []
    odd = [i for i, d in enumerate(degrees(n, edges)) if d % 2]
    if len(odd) not in (0, 2):
        errs.append(f"{len(odd)} odd nodes {odd}")
    if not connected(n, edges):
        errs.append("not connected")
    keys = [tuple(sorted(e)) for e in edges]
    if len(set(keys)) != len(keys):
        errs.append("duplicate edge")
    for i in range(n):
        for j in range(i + 1, n):
            if math.dist(lv["nodes"][i], lv["nodes"][j]) < MIN_NODE_GAP:
                errs.append(f"nodes {i},{j} too close")
    for ei, (a, b) in enumerate(edges):
        pts = edge_poly(lv, ei)
        for k in range(n):
            if k in (a, b):
                continue
            d = min(seg_dist(lv["nodes"][k], pts[s], pts[s + 1]) for s in range(len(pts) - 1))
            if d < MIN_EDGE_CLEARANCE:
                errs.append(f"edge {a}-{b} passes {d:.0f}px from node {k}")
    return odd, errs


def random_playout_success(lv, trials=4000, seed=1):
    """Share of random players (random legal start + random legal moves) that finish."""
    rng = random.Random(seed)
    n, edges = len(lv["nodes"]), lv["edges"]
    adj = {i: [] for i in range(n)}
    for ei, (a, b) in enumerate(edges):
        adj[a].append(ei)
        adj[b].append(ei)
    wins = 0
    for _ in range(trials):
        at = rng.randrange(n)
        used = set()
        while True:
            options = [e for e in adj[at] if e not in used]
            if not options:
                break
            e = rng.choice(options)
            used.add(e)
            a, b = edges[e]
            at = b if a == at else a
        wins += len(used) == len(edges)
    return wins / trials


# ------------------------------------------------------------------ output

def vec_list(pts):
    return ", ".join(f"{x}, {y}" for x, y in pts)


def write_level(num, lv):
    edges = ", ".join(f"Vector2i({a}, {b})" for a, b in lv["edges"])
    bends = ", ".join(f"PackedVector2Array({vec_list(lv['bends'].get(i, []))})"
                      for i in range(len(lv["edges"])))
    text = f"""[gd_resource type="Resource" script_class="LevelData" load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/level_data.gd" id="1_lvl"]

[resource]
script = ExtResource("1_lvl")
level_number = {num}
title = "{lv['name']}"
nodes = PackedVector2Array({vec_list(lv['nodes'])})
edges = Array[Vector2i]([{edges}])
bends = Array[PackedVector2Array]([{bends}])
"""
    (ROOT / "levels" / f"level_{num:03d}.tres").write_text(text, encoding="utf-8", newline="\n")


def main():
    failed = False
    rows = []
    for num, lv in enumerate(LEVELS, 1):
        odd, errs = validate(lv)
        rate = random_playout_success(lv)
        rows.append((num, lv["name"], len(lv["nodes"]), len(lv["edges"]), len(odd), rate, errs))
        failed |= bool(errs)
    print(f"{'#':>2} {'name':<14} {'nodes':>5} {'paths':>5} {'odd':>3} {'random win':>10}")
    for num, name, nn, ne, no, rate, errs in rows:
        print(f"{num:>2} {name:<14} {nn:>5} {ne:>5} {no:>3} {rate:>9.1%}  {'; '.join(errs)}")
    if failed:
        sys.exit("validation failed; nothing written")
    if "--report" in sys.argv:
        return
    for old in (ROOT / "levels").glob("level_*.tres"):
        old.unlink()
    for num, lv in enumerate(LEVELS, 1):
        write_level(num, lv)
    lines = ["class_name Levels", "extends RefCounted",
             "## Generated by tools/make_levels.py. Easiest first.", "", "const ALL: Array[LevelData] = ["]
    lines += [f'\tpreload("res://levels/level_{num:03d}.tres"),' for num in range(1, len(LEVELS) + 1)]
    lines += ["]", ""]
    (ROOT / "scripts" / "levels.gd").write_text("\n".join(lines), encoding="utf-8", newline="\n")
    print(f"wrote {len(LEVELS)} levels")


if __name__ == "__main__":
    main()
