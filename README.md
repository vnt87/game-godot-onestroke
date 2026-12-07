# One Stroke Garden (vertical slice)

Cozy one-stroke puzzle in Godot 4.7: trace every stone path exactly once without lifting your finger.

## Run
- Open in Godot 4.7, or: `godot --path .`
- The design resolution is 1080x1920 portrait. The desktop window is 540x960 and the mouse emulates touch.

## Play
- Press a flower stone and drag along the paths. Each path can only be used once.
- You can lift your finger mid-way and continue by pressing the stone at the end of your line.
- **Undo** removes the last path. **Restart** clears the line. **Hint** draws the next correct path (3 per level) and backs out of a dead end first.
- Stars: 3 with no hints or restarts, 2 with one, 1 otherwise.

## Layout
| Path | What |
|---|---|
| `scenes/main.tscn`, `scripts/main.gd` | wiring, scoring, layout centring |
| `scenes/board.tscn`, `scripts/board.gd` | path lines, particles; script adds the level's edges/nodes and handles touch, undo/hint/restart |
| `scenes/flower_node.tscn` | one flower stone with its glow |
| `scripts/graph_solver.gd` | Euler path solver (hints and validation) |
| `scripts/level_data.gd`, `levels/*.tres` | level format: nodes, edges, optional bend points |
| `scenes/hud.tscn`, `scripts/hud.gd` | top bar, star bar, bottom buttons, toast |
| `scenes/ui/*.tscn`, `scripts/ui/*.gd` | reusable pill/round buttons, win and pause popups |
| `themes/game_theme.tres`, `assets/fonts/` | Fredoka (SIL OFL, licence in `OFL.txt`) |
| `scripts/mascot.gd` | cat and bird tween animations |
| `shaders/glow_line.gdshader` | neon path |
| `assets/art/` | game art; `raw/` holds the unprocessed Codex output (ignored by Godot) |

## Tests
```
godot --headless --path . -s tests/test_graph.gd   # solver and level validity
godot --headless --path . -s tests/test_board.gd   # simulated-touch playthrough
```

## Art pipeline
Art is generated with the Codex CLI and keyed out of a magenta background:
```
pwsh tools/gen_art.ps1 -Only "cat,bird"              # uses your Codex/ChatGPT quota
python tools/chroma_key.py assets/art/raw/cat.png assets/art/cat.png --max 640
godot --path . -s tools/screenshot.gd -- shot.png 4  # render a preview with 4 paths drawn
```

## Levels
The 10 levels are defined in `tools/make_levels.py`, which writes `levels/level_XXX.tres` and `scripts/levels.gd`:
```
python tools/make_levels.py --report   # validate + difficulty table only
python tools/make_levels.py            # validate and write
```
Every level is checked before anything is written:
- It must be connected and have 0 or 2 stones with an odd number of paths.
- It must have no duplicate paths.
- Stones must be at least 170 px apart.
- No path may run within 85 px of a stone it doesn't join.

Difficulty is measured as the share of 4,000 random players who finish the level. Levels are ordered from easiest (Diamond, 51%) to hardest (Grand Garden, 10%). `tests/test_graph.gd` checks the same rules inside Godot.

Progress (current level, unlocked level and best stars) is saved to `user://progress.cfg`.

## Particle sprites
`python tools/make_particles.py` draws `assets/art/fx/` (petal, sparkle, ring). Pillow is required.
