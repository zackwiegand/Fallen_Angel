extends SceneTree
## Review shots of the hen and rooster at real sprite size (scaled up nearest), on the floor tiles.
##   godot --path . -s tools/chicken_shots.gd -- <out_dir>
## Writes (needs a window, not --headless):
##   chicken_sheet.png   key poses (rows) x 8 facings (columns), hen then rooster
##   chicken_motion.png  each clip (rows) over time, hen + rooster, side view and 3/4 front view
##   chicken_scale.png   both next to the rocker and a gremlin
## and checks every clip x 8 facings for pixels touching the 64px rig canvas edge (cropping).
## Self-contained renderer (same camera as GremlinRig), so it doesn't depend on ChickenRig.

const VARIANTS := ["res://assets/enemies/chicken/hen.glb", "res://assets/enemies/chicken/rooster.glb"]
const OUTLINE := preload("res://shaders/sprite_outline.gdshader")
const PlayerScript := preload("res://scripts/player.gd")
const CANVAS := 64
const CAM_TARGET_Y := 0.4
const CELL := 80
const SCALE := 4
const CROP := Rect2i(8, 6, 64, 64)
const FLOOR_ART := "res://assets/env/dungeon_tiles.png"
const POSES := [["idle", 0.0], ["idle", 0.25], ["walk", 0.25], ["run", 0.0], ["peck", 0.44], ["crow", 0.3],
		["kick", 0.2], ["kick", 0.45], ["kick", 0.75], ["hit", 0.15], ["death", 1.0]]
const MOTION := ["idle", "walk", "run", "peck", "crow", "kick", "hit", "death"]
const MOTION_SAMPLES := 12


class Rig extends Node2D:
	var model: Node3D
	var anim: AnimationPlayer
	var vp: SubViewport

	func setup(glb: String) -> void:
		vp = SubViewport.new()
		vp.name = "RigViewport"
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.size = Vector2i(CANVAS, CANVAS)
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(vp)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = CANVAS * PlayerScript.METRES_PER_PX
		cam.far = 60.0
		var e: float = PlayerScript.ELEVATION
		var target := Vector3(0, CAM_TARGET_Y, 0)
		vp.add_child(cam)
		cam.look_at_from_position(target + Vector3(0, sin(e), cos(e)) * 20.0, target)
		model = load(glb).instantiate()
		vp.add_child(model)
		Toon.apply(model)
		anim = model.find_children("*", "AnimationPlayer", true, false)[0]
		var s := Sprite2D.new()
		s.texture = vp.get_texture()
		var mat := ShaderMaterial.new()
		mat.shader = OUTLINE
		s.material = mat
		s.offset = Vector2(0, -round(CAM_TARGET_Y * cos(e) / PlayerScript.METRES_PER_PX))
		add_child(s)

	func pose(clip: String, phase: float, dir: int) -> void:
		anim.play(clip)
		anim.seek(phase * anim.current_animation_length, true)
		anim.pause()
		model.rotation.y = dir * PI / 4.0        # = GremlinRig facing (sin yaw, -cos yaw)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://"
	DirAccess.make_dir_recursive_absolute(out)
	var vp := SubViewport.new()
	vp.size = Vector2i(CELL, CELL)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var floor := TextureRect.new()
	var tile := AtlasTexture.new()
	tile.atlas = load(FLOOR_ART)
	tile.region = Rect2(0, 0, 64, 64)
	floor.texture = tile
	floor.stretch_mode = TextureRect.STRETCH_TILE
	floor.size = Vector2(CELL, CELL)
	vp.add_child(floor)
	var rigs: Array[Rig] = []
	for glb: String in VARIANTS:
		var r := Rig.new()
		r.setup(glb)
		r.position = Vector2(CELL / 2, 46)
		r.visible = false
		vp.add_child(r)
		rigs.append(r)
	for i in 3: await process_frame

	var sheet := Image.create(CROP.size.x * 8 * SCALE, CROP.size.y * POSES.size() * 2 * SCALE, false, Image.FORMAT_RGBA8)
	var strip := Image.create(CROP.size.x * MOTION_SAMPLES * SCALE, CROP.size.y * MOTION.size() * 4 * SCALE, false, Image.FORMAT_RGBA8)
	var cropped := 0
	for v in rigs.size():
		var rig := rigs[v]
		for r in rigs:
			r.visible = r == rig
		for p in POSES.size():
			for d in 8:
				await _pose(rig, POSES[p][0], POSES[p][1], d)
				_blit(sheet, vp, Vector2i(d, v * POSES.size() + p))
		for m in MOTION.size():
			for k in MOTION_SAMPLES:
				for w in 2:
					await _pose(rig, MOTION[m], float(k) / MOTION_SAMPLES, [2, 1][w])
					_blit(strip, vp, Vector2i(k, m * 4 + v * 2 + w))
		for clip: String in MOTION:
			for k in MOTION_SAMPLES + 1:
				for d in 8:
					await _pose(rig, clip, float(k) / MOTION_SAMPLES, d)
					if _touches_edge(rig.vp.get_texture().get_image()):
						cropped += 1
						print("CROPPED: %s %s phase %.2f facing %d" % [VARIANTS[v].get_file(), clip, float(k) / MOTION_SAMPLES, d])
	sheet.save_png(out.path_join("chicken_sheet.png"))
	strip.save_png(out.path_join("chicken_motion.png"))
	print("crop check: %d cropped frames" % cropped)

	# scale: hens + roosters around the rocker and a gremlin in the real room
	vp.queue_free()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var world: Node2D = main.get_node("Game/GameViewport/World")
	if world.has_node("Enemies"):
		world.get_node("Enemies").free()
	var player: Node2D = world.get_node("Player")
	var g := GremlinRig.new()
	g.position = player.position + Vector2(-44, 4)
	world.add_child(g)
	var pack := [[Vector2(-22, 18), 0, "idle", 0.2, 1], [Vector2(26, 8), 1, "walk", 0.3, 7], [Vector2(46, 22), 0, "peck", 0.44, 6],
			[Vector2(4, 30), 1, "crow", 0.3, 0], [Vector2(-50, 30), 1, "kick", 0.45, 2]]
	for c: Array in pack:
		var r := Rig.new()
		r.setup(VARIANTS[c[1]])
		r.position = player.position + c[0]
		world.add_child(r)
		await process_frame
		r.pose(c[2], c[3], c[4])
	for i in 6: await process_frame
	var game: SubViewport = main.get_node("Game/GameViewport")
	var img := game.get_texture().get_image()
	var cc := Vector2i(player.get_global_transform_with_canvas().origin)
	var crop := img.get_region(Rect2i(cc - Vector2i(80, 70), Vector2i(160, 110)))
	crop.resize(crop.get_width() * SCALE, crop.get_height() * SCALE, Image.INTERPOLATE_NEAREST)
	crop.save_png(out.path_join("chicken_scale.png"))
	print("saved shots to ", out)
	quit()


func _pose(rig: Rig, clip: String, phase: float, dir: int) -> void:
	rig.pose(clip, phase, dir)
	for i in 3: await process_frame


func _touches_edge(img: Image) -> bool:
	var w := img.get_width() - 1
	var h := img.get_height() - 1
	for i in img.get_width():
		if img.get_pixel(i, 0).a > 0.5 or img.get_pixel(i, h).a > 0.5 \
				or img.get_pixel(0, i).a > 0.5 or img.get_pixel(w, i).a > 0.5:
			return true
	return false


func _blit(sheet: Image, vp: SubViewport, cell: Vector2i) -> void:
	var img := vp.get_texture().get_image().get_region(CROP)
	img.convert(Image.FORMAT_RGBA8)
	img.resize(CROP.size.x * SCALE, CROP.size.y * SCALE, Image.INTERPOLATE_NEAREST)
	sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), cell * CROP.size * SCALE)
