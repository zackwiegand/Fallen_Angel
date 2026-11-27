extends SceneTree
## Review shots of any GLB (enemy, NPC or park prop) at real sprite size, game camera, outlined like the rigs.
##   godot --path . -s tools/model_shots.gd -- <out_dir> <name> <res://x.glb> <canvas_px> <cam_target_m> [clip:phase ...]
## Writes (needs a window, not --headless):
##   <name>_sheet.png  poses (rows; just the rest pose for static models) x 8 facings, 3x
##   <name>_scale.png  the model (facing the camera, first pose) next to the rocker in the game world, 3x
## and prints a crop check (opaque pixels on the canvas edge) for every pose x facing.

const OUTLINE := preload("res://shaders/sprite_outline.gdshader")
const PlayerScript := preload("res://scripts/player.gd")
const SCALE := 3


class View extends Node2D:
	var model: Node3D
	var anim: AnimationPlayer
	var vp: SubViewport

	func setup(glb: String, canvas: int, cam_y: float) -> void:
		vp = SubViewport.new()
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.size = Vector2i(canvas, canvas)
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(vp)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = canvas * PlayerScript.METRES_PER_PX
		cam.far = 200.0
		var e: float = PlayerScript.ELEVATION
		var target := Vector3(0, cam_y, 0)
		vp.add_child(cam)
		cam.look_at_from_position(target + Vector3(0, sin(e), cos(e)) * 60.0, target)
		model = load(glb).instantiate()
		vp.add_child(model)
		Toon.apply(model)
		var players := model.find_children("*", "AnimationPlayer", true, false)
		anim = players[0] if players.size() > 0 else null
		var s := Sprite2D.new()
		s.texture = vp.get_texture()
		var mat := ShaderMaterial.new()
		mat.shader = OUTLINE
		s.material = mat
		s.offset = Vector2(0, -round(cam_y * cos(e) / PlayerScript.METRES_PER_PX))
		add_child(s)

	func pose(clip: String, phase: float, dir: int) -> void:
		if anim and clip != "":
			anim.play(clip)
			anim.seek(phase * anim.current_animation_length, true)
			anim.pause()
		model.rotation.y = dir * PI / 4.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	var name: String = a[1]
	var glb: String = a[2]
	var canvas := int(a[3])
	var cam_y := float(a[4])
	var poses: Array = []
	for i in range(5, a.size()):
		var kv := a[i].split(":")
		poses.append([kv[0], float(kv[1]) if kv.size() > 1 else 0.0])
	if poses.is_empty():
		poses.append(["", 0.0])
	DirAccess.make_dir_recursive_absolute(out)
	var cell := canvas + 16
	var vp := SubViewport.new()
	vp.size = Vector2i(cell, cell)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color("5a4a44")
	bg.size = Vector2(cell, cell)
	vp.add_child(bg)
	var v := View.new()
	v.setup(glb, canvas, cam_y)
	var feet_y: float = cell / 2 + round(cam_y * cos(PlayerScript.ELEVATION) / PlayerScript.METRES_PER_PX)
	v.position = Vector2(cell / 2, feet_y)
	vp.add_child(v)
	for i in 3: await process_frame
	var sheet := Image.create(cell * 8 * SCALE, cell * poses.size() * SCALE, false, Image.FORMAT_RGBA8)
	var cropped := 0
	for r in poses.size():
		for d in 8:
			v.pose(poses[r][0], poses[r][1], d)
			for i in 3: await process_frame
			var img := vp.get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.resize(cell * SCALE, cell * SCALE, Image.INTERPOLATE_NEAREST)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(d, r) * cell * SCALE)
			if _touches_edge(v.vp.get_texture().get_image()):
				cropped += 1
				print("CROPPED: %s %.2f facing %d" % [poses[r][0], poses[r][1], d])
	sheet.save_png(out.path_join(name + "_sheet.png"))
	print("crop check: %d cropped" % cropped)

	vp.queue_free()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var world: Node2D = main.get_node("Game/GameViewport/World")
	if world.has_node("Enemies"):
		world.get_node("Enemies").free()
	var player: Node2D = world.get_node("Player")
	var w := View.new()
	w.setup(glb, canvas, cam_y)
	w.position = player.position + Vector2(canvas * 0.45, 4)
	world.add_child(w)
	await process_frame
	w.pose(poses[0][0], poses[0][1], 0)        # rotation 0 = facing the camera
	for i in 6: await process_frame
	var game: SubViewport = main.get_node("Game/GameViewport")
	var img := game.get_texture().get_image()
	var c := Vector2i(player.get_global_transform_with_canvas().origin)
	var half := maxi(canvas, 96)
	var crop := img.get_region(Rect2i(c - Vector2i(half / 2 + 20, half), Vector2i(half * 3 / 2 + 40, half + 30)))
	crop.resize(crop.get_width() * SCALE, crop.get_height() * SCALE, Image.INTERPOLATE_NEAREST)
	crop.save_png(out.path_join(name + "_scale.png"))
	print("saved shots to ", out)
	quit()


func _touches_edge(img: Image) -> bool:
	var w := img.get_width() - 1
	var h := img.get_height() - 1
	for i in img.get_width():
		if img.get_pixel(i, 0).a > 0.5 or img.get_pixel(i, h).a > 0.5 \
				or img.get_pixel(0, i).a > 0.5 or img.get_pixel(w, i).a > 0.5:
			return true
	return false
