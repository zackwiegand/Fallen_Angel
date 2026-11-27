# Building maps — quick guide

**Open a map:** FileSystem → `scenes/maps/park_rooms.tscn` / `dungeon_rooms.tscn` (room maps; the game starts in
the park one) or the open maps `scenes/park.tscn` / `scenes/dungeon.tscn`. Save: Cmd+S. Play: F5.

## Rooms (Gungeon-style)
- Map Kit → **Rooms**: click a room / corridor → it drops in at the view centre (snapped to tiles). Drag it.
- **Cmd+D** a room = a full copy (tiles, props, enemies, doors).
- Each room shows whole on screen; **boss** rooms (red outline) zoom out further.
- **Doors** sit in the gaps on every side. A door with no floor beyond it stays shut (acts as wall) —
  put a **corridor** against it and it opens. Doors lock while the room's enemies live.
- Line corridors up with the door gaps (3 tiles wide, centred on each side).
- Paint inside a room: select it, then use its own Floor / Walls (Map Kit's Paint buttons are for open maps).
- Enemies in a room wake when you enter and don't come back once dead.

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
- **Props / booths / decor / spawns:** click in Map Kit, drag. With the view centred on a room they go into that room.
- **Coaster:** select the coaster → click **coaster piece** → set its **Kind** in the Inspector. Order in the Scene tree = track order. First station = where you board.
- **Sky ride:** select the sky line → click **sky tower** → drag towers anywhere.
- **Enemies:** **hen / rooster / gremlin spawn** (in Spawns). Any other enemy: **enemy spawn**, drag its scene onto **Enemy**.
- **Portal:** set `portal_id`, `target_level` (other map), `target_portal`, `label`. Add the matching portal in the other map.
- **Player start:** drag the `Player` node.

## Light
- Map darkness: select the map root → **Ambient** colour (white = none). A room can override it (its **Ambient**).
- Torches, braziers, lamps, stage lights light themselves. String lights: add a **StringLights** node, put
  **string pole**s under it (Map Kit) — bulbs string between them.

## Tips
- Grid snap: magnet icon, step 8 or 16.
- New piece type: save a scene in its folder (`scenes/park/props/` …) → it shows in Map Kit (↻). Thumbnail: `godot --path . -s tools/map_kit_thumbs.gd`.
- Bigger map: `godot --headless --path . -s tools/resize_map.gd -- park 200 120 20 10` (width height shift-x shift-y; dungeon shifts in multiples of 4).
- New props are 3D models (Blender) — ask Claude, approve, then they appear in Map Kit.
