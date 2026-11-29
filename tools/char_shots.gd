extends SceneTree
## Character review: 8-facing sheet of key poses (idle, run x2, strum, swing x2, cast), a side-view run strip,
## the idle sprite height in game px and a canvas-edge crop check.
##   godot --path . -s tools/char_shots.gd -- <out_dir>
const POSES := [[&"idle", 0.0], [&"run", 0.0], [&"run", 0.25], [&"strum", 0.29], [&"swing", 0.15], [&"swing", 0.28], [&"cast", 0.35]]
const STRIP_FRAMES := 12
const STRIP_CROP := Rect2i(24, 30, 80, 90)
const SCALE := 4
const CELL := Rect2i(28, 36, 72, 84)   # sheet cells: the character's part of the 128 px canvas
const BG := Color("3a3440")

var _last_canvas: Image


func _initialize() -> void:
	create_timer(120.0).timeout.connect(func(): print("FAIL watchdog: hung"); quit(99))
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp"
	DirAccess.make_dir_recursive_absolute(out)
	load("res://scripts/main.gd").level_path = "res://scenes/dungeon.tscn"
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	var player = main.get_node("Game/GameViewport/World/Player")
	var rig: RockerRig = player.rig
	var canvas: SubViewport = player.get_node("RigViewport")
	rig.anim_tree.active = false
	player.set_physics_process(false)            # it would re-face the rig every frame
	rig.anim_event.disconnect(player._on_anim_event)   # no swing arcs / fireballs in the shots
	var px: int = canvas.size.x
	var cropped := 0
	var sheet := Image.create(CELL.size.x * 8 * SCALE, CELL.size.y * POSES.size() * SCALE, false, Image.FORMAT_RGBA8)
	sheet.fill(BG)
	for r in POSES.size():
		for d in 8:
			var cell := await _pose(rig, canvas, POSES[r][0], POSES[r][1], d)
			cropped += _edge_pixels(_last_canvas)
			_blit(sheet, cell.get_region(CELL), Vector2i(d, r) * CELL.size * SCALE)
	sheet.save_png(out.path_join("char_8dir.png"))
	await _pose(rig, canvas, &"idle", 0.0, 0)
	var used := _last_canvas.get_used_rect()
	print("idle front sprite: %d x %d px" % [used.size.x, used.size.y])
	for f: int in [2, 0]:
		var strip := Image.create(STRIP_CROP.size.x * STRIP_FRAMES * SCALE, STRIP_CROP.size.y * SCALE, false, Image.FORMAT_RGBA8)
		strip.fill(BG)
		for k in STRIP_FRAMES:
			var cell := await _pose(rig, canvas, &"run", float(k) / STRIP_FRAMES, f)
			_blit(strip, cell.get_region(STRIP_CROP), Vector2i(k * STRIP_CROP.size.x * SCALE, 0))
		strip.save_png(out.path_join("run_strip_facing%d.png" % f))
	print("opaque pixels on the canvas edge: ", cropped, " (0 = nothing crops)")
	print("saved ", out)
	quit(0)


func _pose(rig: RockerRig, canvas: SubViewport, anim: StringName, phase: float, facing: int) -> Image:
	rig.anim_player.play(anim)
	rig.anim_player.seek(phase * rig.anim_player.current_animation_length, true)
	rig.anim_player.pause()
	rig.face(facing * PI / 4.0)
	for i in 3:
		await process_frame
	_last_canvas = canvas.get_texture().get_image()
	_last_canvas.convert(Image.FORMAT_RGBA8)
	var img := _last_canvas.duplicate() as Image
	_outline(img)
	return img


func _blit(dst: Image, cell: Image, at: Vector2i) -> void:
	var big := cell.duplicate() as Image
	big.resize(cell.get_width() * SCALE, cell.get_height() * SCALE, Image.INTERPOLATE_NEAREST)
	dst.blend_rect(big, Rect2i(Vector2i.ZERO, big.get_size()), at)


func _edge_pixels(img: Image) -> int:
	var n := 0
	var w := img.get_width()
	var h := img.get_height()
	for i in w:
		for p: Vector2i in [Vector2i(i, 0), Vector2i(i, h - 1), Vector2i(0, i), Vector2i(w - 1, i)]:
			if img.get_pixelv(p).a > 0.5:
				n += 1
	return n


## 1 px dark outline like sprite_outline.gdshader, so the raw canvas reads like the game sprite.
func _outline(img: Image) -> void:
	var src := img.duplicate() as Image
	for y in img.get_height():
		for x in img.get_width():
			if src.get_pixel(x, y).a > 0.5:
				img.set_pixel(x, y, Color(src.get_pixel(x, y), 1.0))
				continue
			img.set_pixel(x, y, Color(0, 0, 0, 0))
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i(x, y) + o
				if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height() and src.get_pixelv(q).a > 0.5:
					img.set_pixel(x, y, Color("0a0810"))
					break
