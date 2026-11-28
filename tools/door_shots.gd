extends SceneTree
## Walks the player through a doorway into a locked room and saves a frame when the camera switches rooms,
## when the doors close, and a few after (checks the doors never shut before the player is through).
##   godot --path . -s tools/door_shots.gd -- <dir> [dungeon|park]
var main: Node
var world: LevelRoot
var player: CharacterBody2D
var dir := "build/shots/doors"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		dir = args[0]
	DirAccess.make_dir_recursive_absolute(dir)
	create_timer(60.0).timeout.connect(func() -> void: quit(1))
	_run.call_deferred(args[1] if args.size() > 1 else "dungeon")

func frames(n: int) -> void:
	for i in n:
		await process_frame

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	main.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name])
	print("shot ", name, " player ", player.global_position, " room ", world.current_room.name)

## Walk from `from` (global) in `step` direction until past `dist` px, shooting on room switch + door close.
func walk(tag: String, from: Vector2, action: StringName, dist: float) -> void:
	player.global_position = from
	await frames(30)
	var room0 := world.current_room
	Input.action_press(action)
	var start := player.global_position
	var closed_shot := false
	var switched := false
	for i in 1200:
		await physics_frame
		if world.current_room != room0 and not switched:
			switched = true
			await shot(tag + "_1_switch")
		var r := world.current_room
		if not closed_shot and r.doors().any(func(d: Door) -> bool: return d.closed and not d.sealed):
			closed_shot = true
			await shot(tag + "_2_closed")
		if player.global_position.distance_to(start) > dist:
			break
	Input.action_release(action)
	await frames(20)
	await shot(tag + "_3_after")

func _run(map: String) -> void:
	load("res://scripts/main.gd").level_path = "res://scenes/maps/%s_rooms.tscn" % map
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await frames(20)
	world = main.get_node("Game/GameViewport/World")
	player = world.get_node("Player")
	if map == "dungeon":
		# Hall1 (corridor) -> Guardroom west door (global x 512..528, y 136)
		await walk("dungeon_east", Vector2(440, 136), &"move_right", 140)
		# Hall2 -> Crypt north door (base row y 480..496, x 760): the tall north wall is the doorway
		await walk("dungeon_south", Vector2(760, 360), &"move_down", 190)
	else:
		# Path2 -> Booths west door
		var booths := world.get_node("Rooms/Booths") as Room
		var y := booths.global_position.y + 200
		await walk("park_east", Vector2(booths.global_position.x - 80, y), &"move_right", 160)
	quit(0)
