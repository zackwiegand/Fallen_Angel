extends SceneTree
## Makes every tile available in every map: adds the dungeon's tile + decal atlases to the park TileSet and the
## park's (with its Grass / Path terrain) to the dungeon TileSet, as sources 2 (tiles) and 3 (decals).
## Run after rebuilding a TileSet (build_park.gd / build_dungeon.gd `tileset`):
##   godot --headless --path . -s tools/share_tiles.gd
const PARK := "res://assets/env/park_tileset.tres"
const DUNGEON := "res://assets/env/dungeon_tileset.tres"


func _initialize() -> void:
	var park: TileSet = load(PARK)
	var dungeon: TileSet = load(DUNGEON)
	_share(park, dungeon)
	_share(dungeon, park)
	print("park sources %d, dungeon sources %d" % [park.get_source_count(), dungeon.get_source_count()])
	print(error_string(ResourceSaver.save(park, PARK)), " ", error_string(ResourceSaver.save(dungeon, DUNGEON)))
	quit()


## Copies `from`'s own atlases (sources 0, 1) into `to` as sources 2, 3 (replacing earlier copies).
func _share(to: TileSet, from: TileSet) -> void:
	for k in 2:
		if to.has_source(2 + k):
			to.remove_source(2 + k)
	# the park atlas carries terrain bits for terrain set 0 (Grass / Path): the receiving set needs it too
	if from.get_terrain_sets_count() > 0 and to.get_terrain_sets_count() == 0:
		to.add_terrain_set()
		to.set_terrain_set_mode(0, from.get_terrain_set_mode(0))
		for t in from.get_terrains_count(0):
			to.add_terrain(0)
			to.set_terrain_name(0, t, from.get_terrain_name(0, t))
			to.set_terrain_color(0, t, from.get_terrain_color(0, t))
	for k in 2:
		var src := from.get_source(k).duplicate(true) as TileSetAtlasSource
		to.add_source(src, 2 + k)
