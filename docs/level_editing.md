# Editing maps

**Short version: `docs/map_building.md`** (Map Kit dock + painting cheat sheet). Details below.

A map is a normal Godot scene (`scenes/park.tscn` = Buck'n Cluck Land, the one the game loads;
`scenes/dungeon.tscn` is the first one). It's built from pieces you paint,
drag, copy and paste in the 2D editor. Nothing in it is generated at runtime except the navigation mesh,
which rebuilds itself from whatever you placed.

## Layout of a map scene
| Node | What it is | How to edit |
|---|---|---|
| `World` (root, `LevelRoot`) | the map | Inspector: **Bake navigation** previews the blue nav mesh |
| `Floor` | walkable floor tiles | TileMap panel → paint. **The painted cells are the walkable area**, so any room shape works |
| `Decals` | moss, blood, bones, cracks (no collision) | paint single tiles |
| `Walls` | the room's walls (y-sorted) | paint. Tiles with collision (wall base rows) block movement and navigation |
| `Navigation` | the nav mesh enemies path on | don't edit; it's rebuilt every time the map loads |
| `Props` | placed objects: pillars, broken pillars, dummies | drag them around; Ctrl/Cmd+D duplicates; drop in more from `scenes/props/` |
| *(decor)* | bone piles, blood pool, puddle, chain, moss, skull | drag from `scenes/decor/` into `Props` (or anywhere); drawn on the floor |
| `Spawns` | spawn markers (`scenes/level_kit/`) | drag / duplicate; labelled rings in the editor, invisible in game |
| `Player` | the player start (when the game starts on this map; portals arrive at their own spot) | drag |

## Common jobs
- **Move or copy a dummy:** select it in the Scene tree (or click it once the layers are locked, see tips),
  drag it, Ctrl/Cmd+D to duplicate. Its navigation hole travels with it (cut from its collision shape).
- **Add / move a pillar:** pillars are props. Drag one, Cmd+D to copy, or drag `scenes/props/pillar.tscn` /
  `pillar_broken.tscn` from the FileSystem dock into `Props`. Its collision, floor shadow and navigation hole
  come with it.
- **Decor set pieces:** drag scenes from `scenes/decor/` (bone piles, blood pool, puddle, chain, moss, skull) into
  the map. Small single-tile details (moss tufts, splats, cracks, loose bones) are painted on `Decals`.
- **Paint a park path:** select `Floor`, TileMap panel → **Terrains** tab → terrain set 0 → **Path**, then paint
  (rectangle / line tools work too). The grass edges round off by themselves. Paint **Grass** to erase a path.
- **Park props:** drag scenes from `scenes/park/props/` (lamp post, bench, trash can, coop, popcorn cart, sign,
  stage) into `Props`. Chickens: duplicate a `HenSpawn` / `RoosterSpawn` (or drag `hen_spawn.tscn` /
  `rooster_spawn.tscn` from `scenes/level_kit/`).
- **Change the room shape:** paint or erase `Floor` cells (and put walls round the edge on `Walls`).
- **Add a gremlin spawn:** duplicate a `GremlinSpawn` or drag `scenes/level_kit/gremlin_spawn.tscn` into `Spawns`.
- **Spawn any other enemy:** drag `scenes/level_kit/enemy_spawn.tscn` into `Spawns`, then drag the enemy's scene
  (from `scenes/enemies/`) onto its **Enemy** field in the Inspector. The ring's label shows which enemy it is
  (`ENEMY?` = none picked, it spawns nothing).
- **Add a portal to another map:** drag `scenes/level_kit/portal.tscn` into `Props`. In the Inspector set
  `portal_id` (its name, e.g. `to_dungeon`), `target_level` (the other map's .tscn), `target_portal` (the
  `portal_id` of the portal to arrive at over there; empty = that map's `Player` start) and `label` (text above
  the ring). Its origin is the base on the floor; walking into the base travels. Put a matching portal in the
  other map so you can come back. The arrival spot is `arrive_offset` (default 18 px in front of the base).
- **Place a pedal pickup:** duplicate a `PedalSpawn`, pick the pedal in the Inspector (`pedal_id`).
- **See the navigation:** select `World`, press **Bake navigation** in the Inspector. Toggle the eye on
  `Navigation` to hide it. (The game always rebakes on load, so a stale preview doesn't matter.)

## Tips
- Clicks in the viewport hit the big tile layers first. Select `Floor`, `Decals`, `Walls`, `Navigation` in the
  Scene tree and press **Cmd+L** (lock) so viewport clicks reach props and markers.
- Turn on grid snapping (the magnet icon, step 16 px or 8 px) to keep props and markers tidy.

## Adding new kinds of pieces (for code)
- **Prop:** a scene in `scenes/props/` whose root is a `StaticBody2D` with `CollisionShape2D`s (circle,
  rectangle, capsule or convex polygon). That shape blocks the player *and* is cut out of the enemies'
  navigation automatically (see `scenes/props/dummy.tscn`). Props that shouldn't block (a rug, a sign) use a
  plain `Node2D` / `Sprite2D` root. Don't put a `NavigationObstacle2D` in a prop: in Godot 4.7.2 it crashes the
  editor when the map opens.
- **Enemy:** a scene in `scenes/enemies/` (root = the enemy body). Give the root a `var spawn_point := Vector2.ZERO`
  if it needs a home (the spawner sets it to the marker); the enemy handles its own respawning. No spawner
  changes needed: pick the scene on an `enemy_spawn` marker (or make a preset marker like `gremlin_spawn.tscn`).
- **Marker:** a scene in `scenes/level_kit/` whose root is a `SpawnMarker` (label, colour) in the group the
  gameplay code looks up; add exported fields for its settings (like `PedalSpawn.pedal_id`).
- **New map:** duplicate `dungeon.tscn` (keep the node names), repaint. A new tile theme = new atlas + TileSet
  (see `tools/build_dungeon.gd`). Don't add TileSet *patterns*: any pattern crashes the 4.7.2 editor when the
  map opens; make multi-tile pieces scenes instead (like `scenes/props/pillar.tscn`).
- `tools/build_dungeon.gd -- scene` writes a fresh starter map but won't overwrite an existing one without `--force`.
- Test: `godot --headless --path . -s tools/test_level.gd` (nav follows moved props, erased floor, painted walls).
