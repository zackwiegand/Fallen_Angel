extends SceneTree
## Snaps the coaster pieces (assets/park/coaster/*.glb) into a closed circuit by their `in` / `out` sockets
## (COASTER CONTRACT in blender/park/coaster.py) and renders it with the game camera at sprite scale.
##   godot --path . -s tools/coaster_shots.gd -- <out_dir>
## Writes coaster_circuit.png (3x) and coaster_pieces.png (each piece alone, 4 rotations, 3x); prints the
## gap between the last `out` and the first `in` (0 = the pieces chain exactly).

const OUTLINE := preload("res://shaders/sprite_outline.gdshader")
const PlayerScript := preload("res://scripts/player.gd")
const DIR := "res://assets/park/coaster/"
const CIRCUIT := ["station", "straight", "curve_left", "slope_up", "straight", "curve_left", "straight", "straight",
		"curve_left", "slope_down", "straight", "curve_left"]
const PIECES := ["straight", "curve_left", "curve_right", "slope_up", "slope_down", "station", "support", "car_chicken", "car"]
const SCALE := 3
const LEVEL := 0.9                       # coaster.py LEVEL
const H0 := 0.55                         # coaster.py H0


func _initialize() -> void:
	_run.call_deferred()


func _view(size: Vector2i, cam_target: Vector3) -> Array:
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.size = size
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = size.y * PlayerScript.METRES_PER_PX
	cam.far = 300.0
	var e: float = PlayerScript.ELEVATION
	vp.add_child(cam)
	cam.look_at_from_position(cam_target + Vector3(0, sin(e), cos(e)) * 100.0, cam_target)
	var holder := Node2D.new()
	var bg := ColorRect.new()
	bg.color = Color("3f6b34")
	bg.size = Vector2(size)
	holder.add_child(bg)
	var s := Sprite2D.new()
	s.centered = false
	s.texture = vp.get_texture()
	var mat := ShaderMaterial.new()
	mat.shader = OUTLINE
	s.material = mat
	holder.add_child(s)
	holder.add_child(vp)
	return [holder, vp]


func _socket(n: Node3D, sname: String) -> Node3D:
	return n.find_child(sname, true, false) as Node3D


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	# --- circuit
	var size := Vector2i(300, 220)
	var v := _view(size, Vector3(2.5, 0.5, 2.5))
	var outer := SubViewport.new()
	outer.size = size
	outer.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(outer)
	outer.add_child(v[0])
	var vp: SubViewport = v[1]
	var pos := Vector3(0, H0, 0)                         # first `in` at rail-top height over ground
	var heading := Vector3(0, 0, 1)
	var first_in := Vector3.ZERO
	var supports := 0
	for i in CIRCUIT.size():
		var p: Node3D = load(DIR + CIRCUIT[i] + ".glb").instantiate()
		vp.add_child(p)
		Toon.apply(p)
		var sin_: Node3D = _socket(p, "in")
		var sout: Node3D = _socket(p, "out")
		p.rotation.y = atan2(heading.x, heading.z) - atan2(sin_.basis.z.x, sin_.basis.z.z)
		p.position = pos - p.basis * sin_.position
		if i == 0:
			first_in = pos
		var level := roundi(p.position.y / LEVEL)            # raised piece: stack supports under its posts
		for c in p.find_children("post*", "", true, false):
			for k in level:
				var sup: Node3D = load(DIR + "support.glb").instantiate()
				vp.add_child(sup)
				Toon.apply(sup)
				sup.position = p.transform * (c as Node3D).position - Vector3(0, LEVEL * (k + 1), 0)
				supports += 1
		pos = p.transform * sout.position
		heading = (p.basis * sout.basis.z).normalized()
		if CIRCUIT[i] == "station":
			for k in 2:
				var car: Node3D = load(DIR + ("car_chicken" if k == 0 else "car") + ".glb").instantiate()
				vp.add_child(car)
				Toon.apply(car)
				car.transform = p.transform
				car.position += p.basis * Vector3(0, 0.55, 0.45 - k * 1.15)
				car.rotation.y = p.rotation.y
	print("circuit closes with gap %.4f m, heading %s, %d supports" % [(pos - first_in).length(), heading, supports])
	for i in 6: await process_frame
	var img := outer.get_texture().get_image()
	img.resize(size.x * SCALE, size.y * SCALE, Image.INTERPOLATE_NEAREST)
	img.save_png(out.path_join("coaster_circuit.png"))
	outer.queue_free()

	# --- each piece alone, 4 rotations
	var cell := Vector2i(96, 96)
	var sheet := Image.create(cell.x * 4 * SCALE, cell.y * PIECES.size() * SCALE, false, Image.FORMAT_RGBA8)
	for r in PIECES.size():
		for k in 4:
			var o := SubViewport.new()
			o.size = cell
			o.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			root.add_child(o)
			var w := _view(cell, Vector3(0, 0.9, 0))
			o.add_child(w[0])
			var p: Node3D = load(DIR + PIECES[r] + ".glb").instantiate()
			w[1].add_child(p)
			Toon.apply(p)
			p.rotation.y = k * PI / 2
			for i in 4: await process_frame
			var im := o.get_texture().get_image()
			im.convert(Image.FORMAT_RGBA8)
			im.resize(cell.x * SCALE, cell.y * SCALE, Image.INTERPOLATE_NEAREST)
			sheet.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(k, r) * cell * SCALE)
			o.queue_free()
	sheet.save_png(out.path_join("coaster_pieces.png"))
	print("saved shots to ", out)
	quit()
