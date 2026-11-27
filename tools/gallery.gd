extends SceneTree
## Approval gallery: every Map Kit piece (MapKitCatalog) rendered at game scale on one labelled contact sheet,
## each shown 1:1 and 3x, on a mid-dark floor tone. Needs a window:
##   godot --path . -s tools/gallery.gd -- <out.png> [category substring]
## e.g. `-- build/shots/gallery.png Dungeon` for just the dungeon pieces.
const CELL := Vector2i(220, 200)
const COLS := 6
const ZOOM := 3


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0] if a.size() > 0 else "build/shots/gallery.png"
	var only: String = a[1] if a.size() > 1 else ""
	var items: Array = []                                 # [category, path]
	for cat: Array in MapKitCatalog.CATEGORIES:
		if only != "" and not (cat[0] as String).containsn(only):
			continue
		for p in MapKitCatalog.scan(cat[1]):
			items.append([cat[0], p])
	var rows := ceili(items.size() / float(COLS))
	var sheet := Image.create(CELL.x * COLS, CELL.y * rows, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("1e1b22"))
	var font := ThemeDB.fallback_font
	for i in items.size():
		var vp := SubViewport.new()
		vp.size = Vector2i(400, 300)
		vp.transparent_bg = true
		vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var node: Node = load(items[i][1]).instantiate()
		if node is Node2D:
			(node as Node2D).position = Vector2(200, 240)
		vp.add_child(node)
		for k in 8:
			await process_frame
		var img := vp.get_texture().get_image()
		vp.queue_free()
		var used := img.get_used_rect()
		var o := Vector2i(i % COLS, i / COLS) * CELL
		if used.size.x > 0:
			var art := img.get_region(used)
			art.convert(Image.FORMAT_RGBA8)
			var big := art.duplicate() as Image
			var z := mini(ZOOM, maxi(1, mini((CELL.x - art.get_width() - 12) / maxi(art.get_width(), 1), (CELL.y - 30) / maxi(art.get_height(), 1))))
			big.resize(art.get_width() * z, art.get_height() * z, Image.INTERPOLATE_NEAREST)
			if big.get_width() > CELL.x - 8 or big.get_height() > CELL.y - 28:      # huge pieces: fit
				var k := minf((CELL.x - 8.0) / big.get_width(), (CELL.y - 28.0) / big.get_height())
				big.resize(maxi(1, int(big.get_width() * k)), maxi(1, int(big.get_height() * k)), Image.INTERPOLATE_NEAREST)
			sheet.blend_rect(big, Rect2i(Vector2i.ZERO, big.get_size()), o + Vector2i(4, 22))
			if art.get_width() + big.get_width() + 12 < CELL.x and art.get_height() < CELL.y - 28:
				sheet.blend_rect(art, Rect2i(Vector2i.ZERO, art.get_size()), o + Vector2i(CELL.x - art.get_width() - 4, CELL.y - art.get_height() - 4))
		_label(sheet, o + Vector2i(4, 4), (items[i][1] as String).get_file().get_basename())
	sheet.save_png(out)
	print("gallery: %d pieces -> %s" % [items.size(), out])
	quit()


## Tiny 3x5 pixel font label (no font rendering into Images): uppercase letters, digits, _ and space.
func _label(img: Image, at: Vector2i, text: String) -> void:
	var x := at.x
	for ch in text.to_upper():
		var g: String = GLYPHS.get(ch, "")
		for r in 5:
			for c in 3:
				if g.length() == 15 and g[r * 3 + c] == "#":
					for dy in 2:
						for dx in 2:
							img.set_pixel(x + c * 2 + dx, at.y + r * 2 + dy, Color("e8e0d0"))
		x += 8
		if x > at.x + CELL.x - 10:
			break


const GLYPHS := {
	"A": ".#.#.#####.##.#",
	"B": "##.#.###.#.###.",
	"C": ".###..#..#...##",
	"D": "##.#.##.##.###.",
	"E": "####..##.#..###",
	"F": "####..##.#..#..",
	"G": ".###..#.##.#.##",
	"H": "#.##.#####.##.#",
	"I": "###.#..#..#.###",
	"J": "..#..#..##.#.#.",
	"K": "#.##.###.#.##.#",
	"L": "#..#..#..#..###",
	"M": "#.########.##.#",
	"N": "##.#.##.##.##.#",
	"O": ".#.#.##.##.#.#.",
	"P": "##.#.###.#..#..",
	"Q": ".#.#.##.###..##",
	"R": "##.#.###.#.##.#",
	"S": ".###...#...###.",
	"T": "###.#..#..#..#.",
	"U": "#.##.##.##.####",
	"V": "#.##.##.##.#.#.",
	"W": "#.##.########.#",
	"X": "#.##.#.#.#.##.#",
	"Y": "#.##.#.#..#..#.",
	"Z": "###..#.#.#..###",
	"_": "............###",
	" ": "...............",
	"0": "####.##.##.####",
	"1": ".#.##..#..#.###",
	"2": "##...#.#.#..###",
	"3": "##...#.#...###.",
	"4": "#.##.####..#..#",
	"5": "####..##...###.",
	"6": ".###..####.####",
	"7": "###..#.#..#..#.",
	"8": "####.#####.####",
	"9": "####.####..###.",
}
