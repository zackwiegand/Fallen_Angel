# Building maps — quick guide

**Open a map:** FileSystem → `scenes/park.tscn` (carnival) or `scenes/dungeon.tscn`. Save: Cmd+S. Play: F5.

## Map Kit (right dock)
| Button | Does |
|---|---|
| **Paint Floor / Decals / Walls** | picks the layer; tiles appear in the **TileMap** panel (bottom) |
| **Lock tiles** | clicks in the view pick props, not tiles |
| **Tidy tiles** | lines tiles up (also automatic after each stroke) |
| **Bake navigation** | preview where enemies can walk (blue) |
| **Guide** | this page |
| piece buttons | click = add at view centre, then drag (W = move, Cmd+D = copy, Cmd+Z = undo) |

## Paint
- **Floor** = where you can walk. Paint it, erase it (right-click) — any shape.
- **Dungeon cobbles:** paint any cobble tile; it aligns itself.
- **Dungeon walls:** paint only the **bottom row** (the base); face + top build themselves. Erase the base to remove the wall.
- **Park paths:** TileMap → **Terrains** tab → **Path**, paint. Edges blend. **Grass** erases paths.
- **Park hedges:** paint the bottom row; the face grows. **Plaza** tiles checker themselves.
- **Decals** (moss, blood, flowers, popcorn…): no collision, paint freely.
- **All textures in both maps:** the TileMap panel's atlas list has the park *and* dungeon sheets (stone walls in the park, grass in the dungeon…). They tidy the same way.

## Pieces
- **Props / booths / decor:** click in Map Kit, drag.
- **Coaster:** select the coaster → click **coaster piece** → set its **Kind** in the Inspector. Order in the Scene tree = track order. First station = where you board.
- **Sky ride:** select the sky line → click **sky tower** → drag towers anywhere.
- **Enemies:** **hen / rooster / gremlin spawn** (in Spawns). Any other enemy: **enemy spawn**, drag its scene onto **Enemy**.
- **Portal:** set `portal_id`, `target_level` (other map), `target_portal`, `label`. Add the matching portal in the other map.
- **Player start:** drag the `Player` node.

## Tips
- Grid snap: magnet icon, step 8 or 16.
- New piece type: save a scene in its folder (`scenes/park/props/` …) → it shows in Map Kit (↻). Thumbnail: `godot --path . -s tools/map_kit_thumbs.gd`.
- Bigger map: `godot --headless --path . -s tools/resize_map.gd -- park 200 120 20 10` (width height shift-x shift-y; dungeon shifts in multiples of 4).
- New props are 3D models (Blender) — ask Claude, approve, then they appear in Map Kit.
