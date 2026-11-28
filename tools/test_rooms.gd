extends SceneTree
## Rooms (Gungeon-style) in the sample dungeon: framing + whole-pixel zoom, enemies asleep until you enter,
## doors lock while they live and open when the room is clear (no respawn), sealed doors block, boss zoom.
##   godot --headless --path . --fixed-fps 60 -s tools/test_rooms.gd
var fails: Array[String] = []
var main: Node
var world: LevelRoot
var player: CharacterBody2D

func check(what: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails.append(what)

func _initialize() -> void:
	create_timer(120.0).timeout.connect(func() -> void:
		print("FAIL watchdog timeout")
		quit(1))
	_run.call_deferred()

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func room(n: String) -> Room:
	return world.get_node("Rooms/" + n) as Room

func _run() -> void:
	load("res://scripts/main.gd").level_path = "res://scenes/maps/dungeon_rooms.tscn"
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await frames(10)
	world = main.get_node("Game/GameViewport/World")
	player = world.get_node("Player")
	var cam: PixelCamera = player.get_node("Camera2D")
	var start := room("Start")
	check("starts in the Start room", world.current_room == start)
	check("camera limits = the room", Rect2(cam.limit_left, cam.limit_top, cam.limit_right - cam.limit_left,
			cam.limit_bottom - cam.limit_top) == start.rect())
	var view: Vector2 = main.get_viewport().get_visible_rect().size / main.pixel_scale
	check("zoom = the largest whole scale the room fits at (%dx, view %s)" % [main.pixel_scale, view],
			main.pixel_scale == main.scale_to_fit(start.rect().size))
	var guard := room("Guardroom")
	var guards := world.room_enemies(guard)
	check("guardroom has its gremlins (%d)" % guards.size(), guards.size() == 3)
	check("they sleep while you're elsewhere", guards.all(func(e: Node) -> bool: return e.process_mode == Node.PROCESS_MODE_DISABLED))
	check("the start room's unused north door is sealed", (start.get_node("Doors/DoorNorth") as Door).sealed)
	check("the start room's east door (corridor) is open", not (start.get_node("Doors/DoorEast") as Door).sealed
			and not (start.get_node("Doors/DoorEast") as Door).closed)

	# walk into the guardroom
	player.global_position = guard.rect().get_center()
	await frames(5)
	check("entered the guardroom", world.current_room == guard)
	check("its gremlins wake up", guards.all(func(e: Node) -> bool: return e.process_mode == Node.PROCESS_MODE_INHERIT))
	check("doors lock while they live", guard.doors().all(func(d: Door) -> bool: return d.closed))
	for e in guards:
		e.respawns = e.respawns                      # (rooms switched respawn off)
	check("room enemies don't respawn", guards.all(func(e: Node) -> bool: return not e.respawns))
	for e in guards:
		e.take_damage(999, &"melee", Vector2.RIGHT)
	await frames(5)
	check("doors open when the room is clear", guard.doors().all(func(d: Door) -> bool: return not d.closed or d.sealed))
	await frames(int((Gremlin.RESPAWN_S + 1.0) * 60))
	check("still clear after the respawn time", guards.all(func(e: Node) -> bool: return e.is_dead()))

	# doorway: the room only counts as entered past its door line, and its doors lock only once you're clear
	var crypt := room("Crypt")
	var north := crypt.get_node("Doors/DoorNorth") as Door
	player.global_position = room("Hall2").rect().get_center()
	await frames(5)
	player.global_position = Vector2(north.global_position.x, crypt.rect().position.y + 24)   # in the tall north doorway
	await frames(5)
	check("in the doorway: still the corridor's room (%s)" % world.current_room.name, world.current_room == room("Hall2"))
	check("in the doorway: the crypt's doors stay open", not north.closed)
	player.global_position = Vector2(north.global_position.x, north.global_position.y + 12)   # on the bars' line
	await frames(5)
	check("past the door line: entered the crypt", world.current_room == crypt)
	check("on the threshold: doors still open", not north.closed)
	player.global_position = crypt.rect().get_center()
	await frames(5)
	check("well inside: doors lock", north.closed)

	# boss room: zooms further out (whole pixels, at most 2x)
	var boss := room("BossRoom")
	var before: int = main.pixel_scale
	player.global_position = boss.rect().get_center()
	await frames(40)
	check("boss room framed", world.current_room == boss)
	check("boss zoom <= 2x and <= the normal zoom (%d -> %d)" % [before, main.pixel_scale], main.pixel_scale <= 2 and main.pixel_scale <= before)
	print("ALL PASS" if fails.is_empty() else "FAILURES: %d" % fails.size())
	quit(fails.size())
