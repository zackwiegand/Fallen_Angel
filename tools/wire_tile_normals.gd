extends SceneTree
## Gives the tile + decal atlases their normal maps for 2D lights: saves a CanvasTexture per atlas (diffuse = the baked
## PNG, normal = its _n.png from tools/bake_tiles.gd) and points every TileSet source that uses that atlas at it
## (both TileSets, including the shared copies from tools/share_tiles.gd). Re-run after share_tiles.gd.
##   godot --headless --path . -s tools/wire_tile_normals.gd
const ATLASES := {
	"res://assets/env/dungeon_tiles.png": "res://assets/env/dungeon_tiles_lit.tres",
	"res://assets/env/park_tiles.png": "res://assets/env/park_tiles_lit.tres",
	"res://assets/env/dungeon_decals.png": "res://assets/env/dungeon_decals_lit.tres",
	"res://assets/env/park_decals.png": "res://assets/env/park_decals_lit.tres",
}
const TILESETS := ["res://assets/env/dungeon_tileset.tres", "res://assets/env/park_tileset.tres"]


func _initialize() -> void:
	var canvas := {}
	for png: String in ATLASES:
		var ct := CanvasTexture.new()
		ct.diffuse_texture = load(png)
		ct.normal_texture = load(png.replace(".png", "_n.png"))
		ct.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ResourceSaver.save(ct, ATLASES[png])
		canvas[png] = load(ATLASES[png])
	for path: String in TILESETS:
		var ts: TileSet = load(path)
		var n := 0
		for i in ts.get_source_count():
			var src := ts.get_source(ts.get_source_id(i)) as TileSetAtlasSource
			if src == null or src.texture == null:
				continue
			var p := src.texture.resource_path
			if src.texture is CanvasTexture:
				p = (src.texture as CanvasTexture).diffuse_texture.resource_path
			if canvas.has(p):
				src.texture = canvas[p]
				n += 1
		print("%s: %d sources lit (%s)" % [path, n, error_string(ResourceSaver.save(ts, path))])
	quit()
