# Editing maps

A map is a normal Godot scene (`scenes/dungeon.tscn` is the first one). It's built from pieces you paint,
drag, copy and paste in the 2D editor. Nothing in it is generated at runtime except the navigation mesh,
which rebuilds itself from whatever you placed.

## Layout of a map scene
| Node | What it is | How to edit |
|---|---|---|
| `World` (root, `LevelRoot`) | the map | Inspector: **Bake navigation** previews the blue nav mesh |
| `Floor` | walkable floor tiles | TileMap panel → paint. **The painted cells are the walkable area**, so any room shape works |
| `Decals` | moss, blood, bones, cracks (no collision) | paint single tiles, or stamp patterns |
| `Walls` | walls, pillars (y-sorted) | paint, or stamp the pillar patterns. Tiles with collision (wall/pillar base rows) block movement and navigation |
| `Navigation` | the nav mesh enemies path on | don't edit; it's rebuilt every time the map loads |
| `Props` | placed objects (dummies, ...) | drag them around; Ctrl/Cmd+D duplicates; drop in more from `scenes/props/` |
| `Spawns` | spawn markers (`scenes/level_kit/`) | drag / duplicate; labelled rings in the editor, invisible in game |
| `Player` | the player start | drag |

## Common jobs
- **Move or copy a dummy:** select it in the Scene tree (or click it once the layers are locked, see tips),
  drag it, Ctrl/Cmd+D to duplicate. Its navigation hole travels with it (its `NavBlock` child).
- **Add a pillar:** select `Walls`, open the TileMap panel at the bottom → **Patterns** tab → pick the pillar
  (first) or broken pillar (second) → click to stamp. Stamp the **pillar shadow** pattern on `Decals`, under its base.
- **Decal set pieces:** select `Decals` → Patterns: bone piles (left/right corner), blood pool, puddle, chain,
  big moss, pillar shadow.
- **Change the room shape:** paint or erase `Floor` cells (and put walls round the edge on `Walls`).
- **Add a gremlin spawn:** duplicate a `GremlinSpawn` or drag `scenes/level_kit/gremlin_spawn.tscn` into `Spawns`.
- **Place a pedal pickup:** duplicate a `PedalSpawn`, pick the pedal in the Inspector (`pedal_id`).
- **See the navigation:** select `World`, press **Bake navigation** in the Inspector. Toggle the eye on
  `Navigation` to hide it. (The game always rebakes on load, so a stale preview doesn't matter.)

## Tips
- Clicks in the viewport hit the big tile layers first. Select `Floor`, `Decals`, `Walls`, `Navigation` in the
  Scene tree and press **Cmd+L** (lock) so viewport clicks reach props and markers.
- Turn on grid snapping (the magnet icon, step 16 px or 8 px) to keep props and markers tidy.

## Adding new kinds of pieces (for code)
- **Prop:** a scene in `scenes/props/`. If it should block enemies' paths, give it a `NavigationObstacle2D` with
  `affect_navigation_mesh` on and `vertices` around its footprint (see `scenes/props/dummy.tscn`). Collision for
  the player is its own `CollisionShape2D`.
- **Marker:** a scene in `scenes/level_kit/` whose root is a `SpawnMarker` (label, colour) in the group the
  gameplay code looks up; add exported fields for its settings (like `PedalSpawn.pedal_id`).
- **New map:** duplicate `dungeon.tscn` (keep the node names), repaint. A new tile theme = new atlas + TileSet
  (see `tools/build_dungeon.gd` for how the dungeon one is made, incl. patterns).
- `tools/build_dungeon.gd -- scene` writes a fresh starter map but won't overwrite an existing one without `--force`.
- Test: `godot --headless --path . -s tools/test_level.gd` (nav follows moved props, erased floor, painted pillars).
