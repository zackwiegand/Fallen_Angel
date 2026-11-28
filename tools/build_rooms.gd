extends SceneTree
## Generates the room templates (scenes/rooms/*.tscn) and two sample room maps (scenes/maps/*_rooms.tscn).
##   godot --headless --path . -s tools/build_rooms.gd -- templates      # room + corridor templates
##   godot --headless --path . -s tools/build_rooms.gd -- samples [--force]
## Every room has a 3-wide door gap centred on each side (Door nodes: sealed unless a corridor/room floor lies
## beyond, so unused doors act as wall). Corridors are rooms (kind = corridor) with open ends sized to those
## gaps: horizontal ones line their 3 walkable rows up with a room's east/west gap, vertical ones their 3
## walkable columns with a north/south gap.

const T := 16
const DUNGEON_TS := "res://assets/env/dungeon_tileset.tres"
const PARK_TS := "res://assets/env/park_tileset.tres"
const DOOR := "res://scenes/level_kit/door.tscn"
const OUT := "res://scenes/rooms/"
const MAPS := "res://scenes/maps/"

## name: [kit, kind, width, height, boss]
const TEMPLATES := {
	"dungeon_room_small": ["dungeon", "room", 22, 16, false],
	"dungeon_room_medium": ["dungeon", "room", 30, 20, false],
	"dungeon_room_large": ["dungeon", "room", 38, 25, false],
	"dungeon_boss_room": ["dungeon", "room", 58, 38, true],
	"dungeon_corridor_h": ["dungeon", "corridor_h", 10, 10, false],
	"dungeon_corridor_v": ["dungeon", "corridor_v", 5, 8, false],
	"park_block_small": ["park", "room", 22, 16, false],
	"park_block_medium": ["park", "room", 30, 20, false],
	"park_block_large": ["park", "room", 38, 25, false],
	"park_boss_block": ["park", "room", 58, 38, true],
	"park_path_h": ["park", "corridor_h", 10, 8, false],
	"park_path_v": ["park", "corridor_v", 5, 8, false],
}

var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	rng.seed = 5
	var args := OS.get_cmdline_user_args()
	var mode: String = args[0] if args.size() > 0 else "templates"
	if mode == "templates":
		_door_scene()
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
		for n: String in TEMPLATES:
			var t: Array = TEMPLATES[n]
			var room := make_room(n, t[0], t[1], Vector2i(t[2], t[3]), t[4])
			_save(room, OUT + n + ".tscn")
	elif mode == "samples":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MAPS))
		for m in ["dungeon_rooms", "park_rooms"]:
			var path: String = MAPS + m + ".tscn"
			if FileAccess.file_exists(path) and not "--force" in args:
				print("%s exists (hand-edited?); pass --force to replace it" % path)
				continue
			_save(call("_sample_" + m), path)
	quit()


func _save(root: Node, path: String) -> void:
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err == OK:
		err = ResourceSaver.save(packed, path)
	print("wrote %s (%s)" % [path, error_string(err)])
	root.free()


func _own(n: Node, root: Node) -> void:
	for c in n.get_children():
		c.owner = root
		if c.scene_file_path.is_empty():
			_own(c, root)


func _door_scene() -> void:
	if ResourceLoader.exists(DOOR):
		return
	var d := StaticBody2D.new()
	d.name = "Door"
	d.set_script(load("res://scripts/level/door.gd"))
	_save(d, DOOR)


# ------------------------------------------------------------------ one room
## kind: "room" (walls all round + a door gap per side), "corridor_h" / "corridor_v" (open ends).
func make_room(room_name: String, kit: String, kind: String, size: Vector2i, boss: bool) -> Room:
	var room := Room.new()
	room.name = room_name.to_pascal_case()
	room.size_cells = size
	room.boss = boss
	room.kind = "room" if kind == "room" else "corridor"
	var ts: TileSet = load(DUNGEON_TS if kit == "dungeon" else PARK_TS)
	var fl := _layer("Floor", ts, -1, false)
	var dec := _layer("Decals", ts, -1, false)
	var walls := _layer("Walls", ts, 0, true)
	for l in [fl, dec, walls]:
		room.add_child(l)
	for n in ["Props", "Spawns", "Doors"]:
		var g := Node2D.new()
		g.name = n
		g.y_sort_enabled = n != "Spawns"
		room.add_child(g)
	if kit == "dungeon":
		_dungeon(fl, walls, kind, size)
	else:
		_park(fl, walls, kind, size)
	if kind == "room":
		var top_base := 4 if kit == "dungeon" else 2
		var cx := size.x / 2
		var cy := size.y / 2
		_add_door(room, "north", Vector2(cx * T + T / 2, top_base * T + T / 2))
		_add_door(room, "south", Vector2(cx * T + T / 2, (size.y - 1) * T + T / 2))
		_add_door(room, "west", Vector2(T / 2, cy * T + T / 2))
		_add_door(room, "east", Vector2((size.x - 1) * T + T / 2, cy * T + T / 2))
	_own(room, room)
	return room


func _layer(n: String, ts: TileSet, z: int, ysort: bool) -> TileMapLayer:
	var l := TileMapLayer.new()
	l.name = n
	l.tile_set = ts
	l.z_index = z
	l.y_sort_enabled = ysort
	return l


func _add_door(room: Room, side: String, at: Vector2) -> void:
	var d: Door = load(DOOR).instantiate()
	d.name = "Door" + side.capitalize()
	d.side = side
	d.position = at
	room.get_node("Doors").add_child(d)


## Cells of the door gaps (3 wide, centred per side) for a room of `size`.
func _gaps(size: Vector2i, top_rows: int, bottom_rows: int) -> Dictionary:
	var g := {}
	var cx := size.x / 2
	var cy := size.y / 2
	for k in range(-1, 2):
		for y in top_rows:
			g[Vector2i(cx + k, y)] = true
		for y in range(size.y - bottom_rows, size.y):
			g[Vector2i(cx + k, y)] = true
		g[Vector2i(0, cy + k)] = true
		g[Vector2i(size.x - 1, cy + k)] = true
	return g


func _cobble(fl: TileMapLayer, c: Vector2i, shadow := false) -> void:
	if shadow:
		fl.set_cell(c, 0, Vector2i(c.x % 4, 4 + c.y % 4))
		return
	var r := rng.randf()
	var atlas: Vector2i = Vector2i(c.x % 4, c.y % 4)
	if r > 0.86:
		atlas = Vector2i(4 + c.x % 4, 4 + c.y % 4)
	elif r > 0.62:
		atlas = Vector2i(4 + c.x % 4, c.y % 4)
	fl.set_cell(c, 0, atlas)


func _dungeon(fl: TileMapLayer, w: TileMapLayer, kind: String, size: Vector2i) -> void:
	if kind == "corridor_v":                       # side caps, floor between, open ends
		for y in size.y:
			w.set_cell(Vector2i(0, y), 0, Vector2i(y % 4, 13))
			w.set_cell(Vector2i(size.x - 1, y), 0, Vector2i(y % 4, 14))
			for x in range(1, size.x - 1):
				_cobble(fl, Vector2i(x, y))
		return
	var gaps := _gaps(size, 5, 2) if kind == "room" else {}
	for x in size.x:                                # back wall: cap, 3 face rows, base
		for r in 5:
			var c := Vector2i(x, r)
			if gaps.has(c):
				_cobble(fl, c)
				continue
			if kind == "room" and (x == 0 or x == size.x - 1):
				continue
			w.set_cell(c, 0, Vector2i(x % 4, 12 if r == 0 else 7 + r))
	for y in range(5, size.y):
		for x in size.x:
			var c := Vector2i(x, y)
			var edge := kind == "room" and (x == 0 or x == size.x - 1)
			if edge and not gaps.has(c):
				continue
			if y >= size.y - 2 and not gaps.has(c):
				if y == size.y - 2:
					_cobble(fl, c)
					w.set_cell(c, 0, Vector2i(x % 4, 12))          # low front wall: cap ...
				else:
					w.set_cell(c, 0, Vector2i(x % 4, 11))          # ... on its base
				continue
			_cobble(fl, c, y == 5)
	if kind == "room":
		for y in size.y:                                          # side caps
			if not gaps.has(Vector2i(0, y)):
				w.set_cell(Vector2i(0, y), 0, Vector2i(y % 4, 13))
			if not gaps.has(Vector2i(size.x - 1, y)):
				w.set_cell(Vector2i(size.x - 1, y), 0, Vector2i(y % 4, 14))


func _grass(fl: TileMapLayer, c: Vector2i) -> void:
	var r := rng.randf()
	fl.set_cell(c, 0, Vector2i(0 if r < 0.5 else (1 + rng.randi() % 4 if r < 0.92 else 5 + rng.randi() % 3), 0))


func _park(fl: TileMapLayer, w: TileMapLayer, kind: String, size: Vector2i) -> void:
	if kind == "corridor_v":
		for y in size.y:
			w.set_cell(Vector2i(0, y), 0, Vector2i(y % 4, 5))
			w.set_cell(Vector2i(size.x - 1, y), 0, Vector2i(y % 4, 5))
			for x in range(1, size.x - 1):
				fl.set_cell(Vector2i(x, y), 0, Vector2i(15 % 8, 1 + 15 / 8))     # dirt path
		return
	var gaps := _gaps(size, 3, 2) if kind == "room" else {}
	for y in size.y:
		for x in size.x:
			var c := Vector2i(x, y)
			if gaps.has(c):
				fl.set_cell(c, 0, Vector2i(15 % 8, 1 + 15 / 8))
				continue
			var side_edge := kind == "room" and (x == 0 or x == size.x - 1)
			if y < 3:
				if not side_edge:
					w.set_cell(c, 0, Vector2i(x % 4, 5 + y))              # hedge: top, face, base
				continue
			if side_edge:
				w.set_cell(c, 0, Vector2i(y % 4, 5))
				continue
			if y >= size.y - 2:
				_grass(fl, c)
				w.set_cell(c, 0, Vector2i(x % 4, 6 if y == size.y - 2 else 7))   # front hedge
				continue
			if kind == "corridor_h":
				fl.set_cell(c, 0, Vector2i(15 % 8, 1 + 15 / 8))
			else:
				_grass(fl, c)
	if kind == "room":
		for y in 3:                                               # corners: hedge tops
			w.set_cell(Vector2i(0, y), 0, Vector2i(y % 4, 5))
			w.set_cell(Vector2i(size.x - 1, y), 0, Vector2i(y % 4, 5))


# ------------------------------------------------------------------ sample maps
func _map(map_name: String) -> Node2D:
	var root := Node2D.new()
	root.name = map_name
	root.y_sort_enabled = true
	root.set_script(load("res://scripts/level/level.gd"))
	var nav := NavigationRegion2D.new()
	nav.name = "Navigation"
	root.add_child(nav)
	var rooms := Node2D.new()
	rooms.name = "Rooms"
	rooms.y_sort_enabled = true
	root.add_child(rooms)
	return root


func _place(root: Node2D, template: String, cell: Vector2i, room_name: String) -> Room:
	var r: Room = load(OUT + template + ".tscn").instantiate()
	r.name = room_name
	r.position = Vector2(cell * T)
	root.get_node("Rooms").add_child(r)
	return r


func _finish(root: Node2D, player_at: Vector2) -> Node2D:
	var player: Node2D = load("res://scenes/player.tscn").instantiate()
	player.position = player_at
	root.add_child(player)
	for n in root.get_children():
		n.owner = root
		if n.name == "Rooms":
			for r in n.get_children():
				r.owner = root
				r.scene_file_path = ""                 # local copies: their tiles / props are this map's to edit
				_own(r, root)
	return root


## Wall torches along a dungeon room's back wall (every `every` tiles, skipping the door gap), on its base line.
func _torches(room: Room, every := 7) -> void:
	var w := room.size_cells.x
	var cx := w / 2
	var x := 3
	while x < w - 2:
		if absi(x - cx) > 2:
			_prop(room, "res://scenes/park/props/torch_wall.tscn", Vector2(x * T + T / 2, 5 * T))
		x += every


func _spawn(room: Room, marker: String, cell: Vector2i) -> void:
	var m: Node2D = load("res://scenes/level_kit/%s.tscn" % marker).instantiate()
	m.position = Vector2(cell * T) + Vector2(T, T) * 0.5
	room.get_node("Spawns").add_child(m, true)


func _prop(room: Room, scene: String, at: Vector2) -> Node2D:
	var p: Node2D = load(scene).instantiate()
	p.position = at
	room.get_node("Props").add_child(p, true)
	return p


## Start (small) -E-> corridor -> medium (gremlins) -S-> corridor -> large (gremlins, pillars) -E-> corridor -> boss.
func _sample_dungeon_rooms() -> Node2D:
	var root := _map("DungeonRooms")
	var start := _place(root, "dungeon_room_small", Vector2i(0, 0), "Start")         # 22x16, E gap rows 7..9
	_place(root, "dungeon_corridor_h", Vector2i(22, 2), "Hall1")                   # floor rows 5..7 -> 7..9
	var mid := _place(root, "dungeon_room_medium", Vector2i(32, -2), "Guardroom")  # 30x20, W gap rows 9..11 -> 7..9
	_place(root, "dungeon_corridor_v", Vector2i(32 + 15 - 2, 18), "Hall2")         # cols 46..48 = mid's S gap 46..48
	var big := _place(root, "dungeon_room_large", Vector2i(32 + 15 - 19, 26), "Crypt")   # 38 wide: N gap cols 46..48
	_place(root, "dungeon_corridor_h", Vector2i(28 + 38, 26 + 12 - 6), "Hall3")    # E gap rows 37..39 -> floor 5..7
	var boss := _place(root, "dungeon_boss_room", Vector2i(76, 26 + 12 - 19), "BossRoom")  # W gap rows 18..20 -> 37..39
	for c in [Vector2i(8, 8), Vector2i(20, 6), Vector2i(14, 13)]:
		_spawn(mid, "gremlin_spawn", c)
	for c in [Vector2i(8, 9), Vector2i(29, 9), Vector2i(12, 18), Vector2i(26, 18)]:
		_spawn(big, "gremlin_spawn", c)
	for c in [Vector2i(12, 12), Vector2i(26, 12)]:
		_prop(big, "res://scenes/props/pillar.tscn", Vector2(c * T) + Vector2(T, T))
	for c in [Vector2i(20, 14), Vector2i(36, 14), Vector2i(28, 24), Vector2i(20, 30), Vector2i(36, 30)]:
		_spawn(boss, "gremlin_spawn", c)
	root.set(&"ambient", Color(0.44, 0.45, 0.62))         # lit, darker between the torches; cool shadow vs warm fire
	for r: Room in [start, mid, big, boss]:
		_torches(r)
	for r: Room in [big, boss]:
		for c in [Vector2i(3, 8), Vector2i(r.size_cells.x - 4, 8), Vector2i(3, r.size_cells.y - 4), Vector2i(r.size_cells.x - 4, r.size_cells.y - 4)]:
			_prop(r, "res://scenes/park/props/brazier.tscn", Vector2(c * T) + Vector2(T, T) * 0.5)
	for n in ["Hall1", "Hall2", "Hall3"]:
		var hall: Room = root.get_node("Rooms/" + n)
		if hall.size_cells.y >= 10:
			_prop(hall, "res://scenes/park/props/torch_wall.tscn", Vector2(hall.size_cells.x * T / 2, 5 * T))
	var portal: Node2D = _prop(start, "res://scenes/level_kit/portal.tscn", Vector2(6 * T, 9 * T))
	portal.set(&"portal_id", &"to_park")
	portal.set(&"target_level", "res://scenes/maps/park_rooms.tscn")
	portal.set(&"target_portal", &"to_dungeon")
	portal.set(&"label", "PARK")
	return _finish(root, Vector2(11 * T, 10 * T))


## Entrance block -N-> path -> chicken yard block -E-> path -> booth block -N-> path -> Buck's boss block.
func _sample_park_rooms() -> Node2D:
	var root := _map("ParkRooms")
	var entrance := _place(root, "park_block_small", Vector2i(0, 40), "Entrance")     # 22x16, N gap cols 10..12
	_place(root, "park_path_v", Vector2i(9, 32), "Path1")                           # cols 10..12
	var yard := _place(root, "park_block_medium", Vector2i(-4, 12), "ChickenYard")  # 30x20: S gap cols 10..12
	_place(root, "park_path_h", Vector2i(26, 12 + 10 - 4), "Path2")                 # E gap rows 21..23 -> floor 3..5
	var booths := _place(root, "park_block_large", Vector2i(36, 12 + 10 - 12 - 0), "Booths")   # W gap rows 12..14 (+10)
	_place(root, "park_path_v", Vector2i(36 + 19 - 2, 2), "Path3")                  # N gap cols 54..56
	var boss := _place(root, "park_boss_block", Vector2i(36 + 19 - 29, -36), "BucksStage")    # S gap cols 54..56
	for c in [Vector2i(8, 8), Vector2i(14, 12), Vector2i(20, 7), Vector2i(10, 15)]:
		_spawn(yard, "hen_spawn", c)
	for c in [Vector2i(17, 10), Vector2i(23, 14)]:
		_spawn(yard, "rooster_spawn", c)
	_prop(yard, "res://scenes/park/props/coop.tscn", Vector2(6 * T, 6 * T))
	var bx := 6
	for b in ["water_gun", "fishbowl", "basketball", "pins"]:
		_prop(booths, "res://scenes/park/booths/booth_%s.tscn" % b, Vector2(bx * T, 8 * T))
		bx += 9
	for c in [Vector2i(10, 16), Vector2i(26, 16), Vector2i(18, 20)]:
		_spawn(booths, "rooster_spawn", c)
	root.set(&"ambient", Color(0.38, 0.4, 0.62))           # carnival night: cool blue-violet vs warm lamps
	for r: Room in [entrance, yard, booths]:                # lamp posts light the blocks
		var w := r.size_cells.x
		var h := r.size_cells.y
		for c in [Vector2i(4, 5), Vector2i(w - 5, 5), Vector2i(4, h - 4), Vector2i(w - 5, h - 4), Vector2i(w / 2 - 5, h / 2), Vector2i(w / 2 + 5, h / 2)]:
			_prop(r, "res://scenes/park/props/lamp.tscn", Vector2(c * T) + Vector2(T / 2, T))
	var stage := _prop(boss, "res://scenes/park/props/stage_big.tscn", Vector2(29 * T, 15 * T))
	var buck: Node2D = load("res://scenes/park/buck.tscn").instantiate()
	buck.position = stage.position + Vector2(0, 1)
	buck.set(&"lift_px", 18.0)                              # the deck is 1 m up
	boss.get_node("Props").add_child(buck, true)
	boss.ambient = Color(0.32, 0.32, 0.52)                   # darker: the stage lights and the strings carry it
	var strings := StringLights.new()                        # circus lights round the block
	strings.name = "StringLights"
	boss.get_node("Props").add_child(strings)
	var w := boss.size_cells.x
	var h := boss.size_cells.y
	for c in [Vector2i(3, 5), Vector2i(w / 4, 5), Vector2i(w * 3 / 4, 5), Vector2i(w - 4, 5),
			Vector2i(w - 4, h / 2), Vector2i(w - 4, h - 4), Vector2i(w * 3 / 4, h - 4), Vector2i(w / 4, h - 4),
			Vector2i(3, h - 4), Vector2i(3, h / 2)]:
		var pole: Node2D = load("res://scenes/park/props/string_pole.tscn").instantiate()
		pole.position = Vector2(c * T) + Vector2(T, T) * 0.5
		strings.add_child(pole, true)
	for c in [Vector2i(w / 2 - 12, 25), Vector2i(w / 2 + 12, 25)]:  # floor spots aimed at the stage
		_prop(boss, "res://scenes/park/props/stage_light.tscn", Vector2(c * T)).set(&"turns", 2)   # facing the stage
	var portal: Node2D = _prop(entrance, "res://scenes/level_kit/portal.tscn", Vector2(5 * T, 9 * T))
	portal.set(&"portal_id", &"to_dungeon")
	portal.set(&"target_level", "res://scenes/maps/dungeon_rooms.tscn")
	portal.set(&"target_portal", &"to_park")
	portal.set(&"label", "DUNGEON")
	return _finish(root, Vector2(11 * T, (40 + 10) * T))
