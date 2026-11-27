@tool
class_name MapKitCatalog
## What the Map Kit dock offers: categories scanned from folders (a new .tscn in one of them appears by
## itself) + where each piece's thumbnail lives (made by tools/map_kit_thumbs.gd).

const CATEGORIES := [
	["Rooms", ["res://scenes/rooms/"]],
	["Park props", ["res://scenes/park/props/"]],
	["Booths", ["res://scenes/park/booths/"]],
	["Rides", ["res://scenes/park/coaster/", "res://scenes/park/sky/"]],
	["Characters", ["res://scenes/park/buck.tscn"]],
	["Dungeon props", ["res://scenes/props/", "res://scenes/dungeon/props/"]],
	["Decor", ["res://scenes/decor/"]],
	["Spawns & portals", ["res://scenes/level_kit/"]],
]
const THUMBS := "res://addons/map_kit/thumbs/"


static func scan(sources: Array) -> PackedStringArray:
	var out := PackedStringArray()
	for src: String in sources:
		if src.ends_with(".tscn"):
			if ResourceLoader.exists(src):
				out.append(src)
			continue
		if not DirAccess.dir_exists_absolute(src):
			continue
		for f in DirAccess.get_files_at(src):
			if f.ends_with(".tscn"):
				out.append(src + f)
	return out


static func all_scenes() -> PackedStringArray:
	var out := PackedStringArray()
	for cat: Array in CATEGORIES:
		out.append_array(scan(cat[1]))
	return out


static func thumb_path(scene_path: String) -> String:
	return THUMBS + scene_path.trim_prefix("res://scenes/").trim_suffix(".tscn").replace("/", "_") + ".png"
