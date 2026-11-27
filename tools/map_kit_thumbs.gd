extends SceneTree
## Renders a thumbnail of every Map Kit piece (addons/map_kit/thumbs/*.png) at the game's camera and scale,
## cropped and fitted into THUMB px. Needs a window:  godot --path . -s tools/map_kit_thumbs.gd
## Re-run after adding pieces (the dock falls back to Godot's own preview for pieces without one).
const THUMB := 64
const CANVAS := Vector2i(420, 320)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MapKitCatalog.THUMBS))
	var n := 0
	for path in MapKitCatalog.all_scenes():
		var vp := SubViewport.new()
		vp.size = CANVAS
		vp.transparent_bg = true
		vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var node: Node = load(path).instantiate()
		if node is EnemySpawn and node.enemy != null:         # markers are invisible in game: show what spawns
			node.free()
			node = node_from(load(path))
		if node is Node2D:
			(node as Node2D).position = Vector2(CANVAS.x * 0.5, CANVAS.y * 0.8)
		vp.add_child(node)
		for i in 8:
			await process_frame
		var img := vp.get_texture().get_image()
		var used := img.get_used_rect()
		if used.size.x > 0:
			img = img.get_region(used)
			var k := float(THUMB) / maxf(img.get_width(), img.get_height())
			if k < 1.0:
				img.resize(maxi(1, int(img.get_width() * k)), maxi(1, int(img.get_height() * k)), Image.INTERPOLATE_LANCZOS)
			else:
				var s := maxi(1, int(floor(k)))
				img.resize(img.get_width() * s, img.get_height() * s, Image.INTERPOLATE_NEAREST)
			img.save_png(MapKitCatalog.thumb_path(path))
			n += 1
		else:
			print("no visible art: ", path)
		vp.queue_free()
	print("thumbnails: %d" % n)
	quit()


## For an EnemySpawn marker scene: an instance of the enemy it spawns.
func node_from(scene: PackedScene) -> Node:
	var m: EnemySpawn = scene.instantiate()
	var e: Node = m.enemy.instantiate()
	m.free()
	return e
