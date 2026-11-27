extends SceneTree
## Generates Buck'n Cluck Land's art (tile + decal + prop atlases), its TileSet, and a starter map. The map
## (scenes/park.tscn) is hand-edited afterwards (docs/level_editing.md), so `scene` refuses to overwrite it.
##   godot --headless --path . -s tools/build_park.gd -- art        # PNGs
##   godot --headless --path . --import
##   godot --headless --path . -s tools/build_park.gd -- tileset    # TileSet only (keeps the map)
##   godot --headless --path . -s tools/build_park.gd -- scene [--force]
##
## Same pixel scale as the dungeon (1 texel = 1 game px = 3/80 m, 38 deg front view; a 16 px tile is 0.6 m
## wide, 0.97 m deep on the ground, 0.76 m tall on a wall face). Grass and dirt are fine speckle with no
## structure crossing tile edges, so any tile sits next to any other without seams.
## After a `tileset` rebuild run tools/share_tiles.gd (both maps share each other's atlases).
## No TileSet patterns (they crash the 4.7.2 editor). Paths are a corner-matching terrain: in the TileMap
## panel pick the Terrains tab -> "Path" and paint; the grass edges are chosen for you.
##
## park_tiles.png (128 x 256, 16 px tiles):
##   row 0  cols 0-7   grass (8 variants; terrain Grass, col 0 most likely)
##   rows 1-2          path terrain, 16 tiles: index = TL + 2 TR + 4 BL + 8 BR (1 = dirt corner),
##                     col = index % 8, row = 1 + index / 8. Index 15 = full dirt.
##   row 3  cols 0-3   dirt variants (pebbles, ruts); cols 4-7 trampled grass
##   row 4  cols 0-3   plaza checker boards (place by x % 2, y % 2 for the checker; cols 2-3 worn)
##   row 4  cols 4-7   plaza edge curb: top, bottom, left, right
##   row 5  cols 0-3   hedge top (back of a hedge wall, seen from above; collision)
##   row 6  cols 0-3   hedge face, upper              row 7  hedge face, base (collision)
##   row 6  cols 4-7   iron fence (low: one tile, collision, y-sorted by its base)
##   row 7  cols 4-5   side fence (running away from the camera), left / right side (collision)
## park_decals.png (128 x 64, transparent, no collision): flowers, popcorn, feathers, confetti, tickets,
##   footprints, cracks, puddle, litter, chicken bones.
## park_props.png: art for the prop scenes (scenes/park/props/): lamp post, bench, trash can, coop, stage,
##   popcorn cart, sign.

const T := 16
const ART := "res://assets/env/park_tiles.png"
const DECALS := "res://assets/env/park_decals.png"
const PROPS := "res://assets/env/park_props.png"
const TILESET := "res://assets/env/park_tileset.tres"
const SCENE := "res://scenes/park.tscn"

# --- palettes (dark-to-light), evening-carnival tones that keep characters readable
const GRASS := [Color("17220f"), Color("1f2d15"), Color("28391b"), Color("324622"), Color("3f552a"), Color("4f6834")]
const DIRT := [Color("2b2019"), Color("3a2c21"), Color("4a392a"), Color("5b4733"), Color("6e573f"), Color("856c50")]
const PLAZA_RED := [Color("3e1216"), Color("5a1c20"), Color("74282a")]
const PLAZA_CREAM := [Color("554b3d"), Color("6e624f"), Color("857861")]
const CURB := [Color("2a2730"), Color("44404b"), Color("5f5a66"), Color("7a7482")]
const HEDGE := [Color("0c150a"), Color("142010"), Color("1d2e16"), Color("27401d"), Color("335226"), Color("436a31")]
const IRON := [Color("141218"), Color("26232c"), Color("3d3946"), Color("595363")]
const GOLD := [Color("6a4a14"), Color("a87a22"), Color("e0b040")]
const WOOD := [Color("2a1a10"), Color("43291a"), Color("5e3b24"), Color("7a5032")]
const RED := [Color("4a0d10"), Color("7a1619"), Color("a82424"), Color("d44038")]
const WHITE := [Color("8a8478"), Color("b8b2a4"), Color("e2ddd0")]
const YELLOW := [Color("8a6a10"), Color("c89a18"), Color("f0cc40")]
const OUTLINE := Color("0a0808")

# --- starter map (cells)
const W := 90
const H := 56
const PLAZA := Rect2i(36, 43, 18, 9)
const PLAYER_START := Vector2(45 * T, 48 * T)
## Paths as polylines over the corner lattice (cells), [points, half width in cells].
const PATHS := [
	[[Vector2(45, 43), Vector2(45, 30), Vector2(45, 12)], 1.6],                  # main avenue to Buck's stage
	[[Vector2(45, 30), Vector2(30, 28), Vector2(18, 24), Vector2(14, 16)], 1.3],  # west: chicken yard
	[[Vector2(45, 30), Vector2(60, 29), Vector2(72, 25), Vector2(76, 16)], 1.3],  # east: coaster grounds
	[[Vector2(30, 28), Vector2(26, 40), Vector2(36, 47)], 1.1],                   # loop back to the plaza
	[[Vector2(60, 29), Vector2(66, 40), Vector2(54, 47)], 1.1],
	[[Vector2(45, 12), Vector2(56, 9), Vector2(70, 9)], 1.0],                     # behind the stage
]
const YARD := Rect2i(6, 8, 18, 12)        # fenced chicken yard (gate on its south side)
const STAGE_POS := Vector2(45 * T, 9 * T)
const COOPS := [Vector2(10 * T, 12 * T), Vector2(19 * T, 11 * T)]
const LAMPS := [Vector2i(43, 38), Vector2i(48, 38), Vector2i(43, 24), Vector2i(48, 24), Vector2i(43, 15),
		Vector2i(48, 15), Vector2i(34, 30), Vector2i(57, 30), Vector2i(26, 34), Vector2i(64, 34)]
const BENCHES := [Vector2i(41, 33), Vector2i(50, 33), Vector2i(38, 41), Vector2i(53, 41)]
const BINS := [Vector2i(42, 42), Vector2i(49, 42), Vector2i(31, 26), Vector2i(61, 27)]
const CARTS := [Vector2i(39, 45), Vector2i(52, 45)]
const SIGNS := [Vector2i(70, 22)]
const HEN_SPAWNS := [Vector2i(9, 15), Vector2i(14, 17), Vector2i(20, 15), Vector2i(12, 11), Vector2i(28, 36),
		Vector2i(62, 37), Vector2i(36, 22)]
const ROOSTER_SPAWNS := [Vector2i(16, 13), Vector2i(22, 18), Vector2i(55, 20), Vector2i(62, 16)]
const PEDAL_SPAWNS := {&"chief_delay": Vector2i(14, 24), &"skyman_phaser": Vector2i(76, 14)}

var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	rng.seed = 11
	var args := OS.get_cmdline_user_args()
	var mode: String = args[0] if args.size() > 0 else "art"
	if mode == "art":
		_build_art()
	elif mode == "tileset":
		_build_tileset()
		print("wrote ", TILESET)
	elif mode == "scene":
		if FileAccess.file_exists(SCENE) and not "--force" in args:
			print("%s exists and is hand-edited; pass --force to replace it with a generated map" % SCENE)
		else:
			_build_scene()
	quit()


# ================================================================== art: tiles
func _build_art() -> void:
	var img := Image.create(128, 256, false, Image.FORMAT_RGBA8)
	for v in 8:
		img.blit_rect(_grass(v), Rect2i(0, 0, T, T), Vector2i(v * T, 0))
	for i in 16:
		img.blit_rect(_path_tile(i), Rect2i(0, 0, T, T), Vector2i((i % 8) * T, (1 + i / 8) * T))
	for v in 4:
		img.blit_rect(_dirt(100 + v, true), Rect2i(0, 0, T, T), Vector2i(v * T, 3 * T))
		img.blit_rect(_trampled(v), Rect2i(0, 0, T, T), Vector2i((4 + v) * T, 3 * T))
	for v in 4:
		img.blit_rect(_plaza(v % 2 == 0, v >= 2), Rect2i(0, 0, T, T), Vector2i(v * T, 4 * T))
	for side in 4:
		img.blit_rect(_curb(side), Rect2i(0, 0, T, T), Vector2i((4 + side) * T, 4 * T))
	for v in 4:
		img.blit_rect(_hedge_top(v), Rect2i(0, 0, T, T), Vector2i(v * T, 5 * T))
		img.blit_rect(_hedge_face(v, false), Rect2i(0, 0, T, T), Vector2i(v * T, 6 * T))
		img.blit_rect(_hedge_face(v, true), Rect2i(0, 0, T, T), Vector2i(v * T, 7 * T))
		img.blit_rect(_fence(v), Rect2i(0, 0, T, T), Vector2i((4 + v) * T, 6 * T))
	img.blit_rect(_fence_post(false), Rect2i(0, 0, T, T), Vector2i(4 * T, 7 * T))
	img.blit_rect(_fence_post(true), Rect2i(0, 0, T, T), Vector2i(5 * T, 7 * T))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/env"))
	img.save_png(ART)
	_decals().save_png(DECALS)
	_props().save_png(PROPS)
	print("wrote ", ART, " ", DECALS, " ", PROPS)


## Hash noise 0..1 per (x, y, seed): deterministic, no structure across tiles.
func _h(x: int, y: int, s: int) -> float:
	var n := (x * 374761393 + y * 668265263 + s * 2147483647) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	return float(n % 10007) / 10007.0


func _grass_px(x: int, y: int, s: int) -> Color:
	var r := _h(x, y, s)
	var k := 2 if r < 0.45 else (3 if r < 0.8 else (1 if r < 0.92 else 4))
	return GRASS[k]


## Grass: speckle + short blades (2 px, lit tip) kept inside the tile; variants add clumps / clover.
func _grass(v: int) -> Image:
	var img := Image.create(T, T, false, Image.FORMAT_RGBA8)
	for y in T:
		for x in T:
			img.set_pixel(x, y, _grass_px(x, y, v))
	var blades := 7 + (v % 3) * 3
	for i in blades:
		var x := 1 + int(_h(i, v, 3) * (T - 2))
		var y := 2 + int(_h(i, v, 4) * (T - 3))
		img.set_pixel(x, y, GRASS[4])
		img.set_pixel(x, y - 1, GRASS[5] if _h(i, v, 5) < 0.5 else GRASS[4])
		img.set_pixel(x, y + 1, GRASS[1])
	if v == 5 or v == 6:                     # dark clump
		_blob(img, Vector2(8, 8), 3.5, 2.2, GRASS[1], GRASS[0])
	if v == 7:                               # clover dots
		for p: Vector2i in [Vector2i(5, 6), Vector2i(10, 9), Vector2i(7, 11)]:
			img.set_pixel(p.x, p.y, GRASS[5])
			img.set_pixel(p.x + 1, p.y, GRASS[4])
	return img


func _dirt_px(x: int, y: int, s: int) -> Color:
	var r := _h(x, y, s + 50)
	return DIRT[2 if r < 0.5 else (3 if r < 0.82 else (1 if r < 0.95 else 4))]


func _dirt(s: int, detail: bool) -> Image:
	var img := Image.create(T, T, false, Image.FORMAT_RGBA8)
	for y in T:
		for x in T:
			img.set_pixel(x, y, _dirt_px(x, y, s))
	if detail:
		for i in 3:                                  # pebbles: lit top, dark bottom
			var x := 2 + int(_h(i, s, 7) * 11)
			var y := 2 + int(_h(i, s, 8) * 11)
			img.set_pixel(x, y, DIRT[5])
			img.set_pixel(x + 1, y, DIRT[4])
			img.set_pixel(x, y + 1, DIRT[1])
			img.set_pixel(x + 1, y + 1, DIRT[0])
		if s % 2 == 1:                               # cart rut
			for x in range(1, T - 1):
				img.set_pixel(x, 9 + int(_h(x, s, 9) * 1.5), DIRT[1])
	return img


func _trampled(v: int) -> Image:
	var img := _grass(v)
	for y in T:
		for x in T:
			if _h(x, y, 60 + v) < 0.35:
				img.set_pixel(x, y, _dirt_px(x, y, v))
	return img


## Corner terrain: each corner is grass (0) or dirt (1); bilinear blend + a wobble that is zero on the tile
## edges, so edges always match the neighbour's. Dirt gets a dark lip where it meets the grass.
func _path_tile(index: int) -> Image:
	var c := [index & 1, (index >> 1) & 1, (index >> 2) & 1, (index >> 3) & 1]     # TL TR BL BR
	var img := Image.create(T, T, false, Image.FORMAT_RGBA8)
	var field := []
	for y in T + 2:
		var row := []
		for x in T + 2:
			var u := clampf((x - 0.5) / T, 0.0, 1.0)
			var w := clampf((y - 0.5) / T, 0.0, 1.0)
			var top := lerpf(c[0], c[1], u)
			var bot := lerpf(c[2], c[3], u)
			var f := lerpf(top, bot, w)
			var window := sin(PI * u) * sin(PI * w)
			f += (_h(x / 3, y / 3, 90 + index) - 0.5) * 0.35 * window
			row.append(f)
		field.append(row)
	for y in T:
		for x in T:
			var f: float = field[y + 1][x + 1]
			if f >= 0.5:
				var below: float = field[y + 2][x + 1]
				var above: float = field[y][x + 1]
				var col := _dirt_px(x, y, index)
				if above < 0.5:
					col = DIRT[1]                        # grass overhang shadow on the dirt
				elif below < 0.5:
					col = DIRT[4]                        # lit lip on the far edge
				img.set_pixel(x, y, col)
			else:
				img.set_pixel(x, y, _grass_px(x, y, index + 20))
	if index == 0:
		return _grass(0)
	return img


func _plaza(red: bool, worn: bool) -> Image:
	var img := Image.create(T, T, false, Image.FORMAT_RGBA8)
	var pal: Array = PLAZA_RED if red else PLAZA_CREAM
	for y in T:
		for x in T:
			var k := 1
			if y < 2:
				k = 2                                     # lit far edge of each board
			elif y > T - 3:
				k = 0
			if worn and _h(x, y, 70 + int(red)) < 0.12:
				k = 0
			img.set_pixel(x, y, pal[k])
	for x in T:                                           # board seam
		img.set_pixel(x, T - 1, OUTLINE.lerp(pal[0], 0.4))
	for y in T:
		img.set_pixel(T - 1, y, OUTLINE.lerp(pal[0], 0.5))
	if worn:
		_px(img, Vector2i(4, 6), pal[0])
		_px(img, Vector2i(11, 9), pal[0])
		_px(img, Vector2i(12, 9), pal[0])
	return img


## Stone curb round the plaza: side 0 top, 1 bottom, 2 left, 3 right (transparent elsewhere; the Decals
## layer can hold it over plaza or grass).
func _curb(side: int) -> Image:
	var img := Image.create(T, T, false, Image.FORMAT_RGBA8)
	for i in T:
		for d in 3:
			var col: Color = CURB[3 - d] if d == 0 else CURB[2 - d + 1]
			match side:
				0: img.set_pixel(i, d, col)
				1: img.set_pixel(i, T - 1 - d, CURB[d])
				2: img.set_pixel(d, i, CURB[3 - d])
				3: img.set_pixel(T - 1 - d, i, CURB[d + 1])
	return img


## Leafy clumps: round blobs, lit on top, dark beneath.
func _leaves(img: Image, rect: Rect2i, s: int, lit: bool) -> void:
	for y in rect.size.y:
		for x in rect.size.x:
			var r := _h(x + rect.position.x, y + rect.position.y, s)
			var k := 2 if r < 0.4 else (3 if r < 0.75 else (1 if r < 0.9 else 4))
			img.set_pixel(rect.position.x + x, rect.position.y + y, HEDGE[k])
	for i in 6:
		var cx := rect.position.x + int(_h(i, s, 1) * rect.size.x)
		var cy := rect.position.y + int(_h(i, s, 2) * rect.size.y)
		_px(img, Vector2i(cx, cy), HEDGE[5] if lit else HEDGE[4])
		_px(img, Vector2i(cx + 1, cy), HEDGE[4])
		_px(img, Vector2i(cx, cy + 1), HEDGE[1])


func _hedge_top(v: int) -> Image:
	var img := Image.create(T, T, false, Image.FORMAT_RGBA8)
	_leaves(img, Rect2i(0, 0, T, T), 200 + v, true)
	return img


func _hedge_face(v: int, base: bool) -> Image:
	var img := Image.create(T, T, false, Image.FORMAT_RGBA8)
	_leaves(img, Rect2i(0, 0, T, T), 300 + v + (10 if base else 0), not base)
	if not base:
		for x in T:                                       # rounded lit top edge of the face
			img.set_pixel(x, 0, HEDGE[4] if _h(x, v, 3) < 0.6 else HEDGE[5])
	else:
		for x in T:                                       # dark roots + ground shadow
			img.set_pixel(x, T - 1, HEDGE[0])
			img.set_pixel(x, T - 2, HEDGE[0] if _h(x, v, 4) < 0.6 else HEDGE[1])
			if _h(x, v, 5) < 0.15:
				img.set_pixel(x, T - 3, HEDGE[0])
	return img


## Low wrought-iron fence: bars with gold spear tips, two rails; transparent between bars.
func _fence(v: int) -> Image:
	var img := Image.create(T, T, false, Image.FORMAT_RGBA8)
	for bx in [1, 5, 9, 13]:
		var top := 2 + (0 if (bx / 4 + v) % 2 == 0 else 1)
		for y in range(top + 2, T - 1):
			img.set_pixel(bx, y, IRON[2])
			img.set_pixel(bx + 1, y, IRON[1])
		img.set_pixel(bx, top + 1, GOLD[1])
		img.set_pixel(bx + 1, top + 1, GOLD[0])
		img.set_pixel(bx, top, GOLD[2])
	for x in T:
		img.set_pixel(x, 6, IRON[3])
		img.set_pixel(x, 7, IRON[1])
		img.set_pixel(x, 12, IRON[2])
		img.set_pixel(x, 13, IRON[0])
	for x in T:
		img.set_pixel(x, T - 1, Color(0, 0, 0, 0.45))       # ground shadow line
	return img


## A fence running away from the camera (the yard's sides): the bars overlap into a narrow iron strip with
## the spear tips stepping up it; `right` shades it for the right-hand side.
func _fence_post(right: bool) -> Image:
	var img := Image.create(T, T, false, Image.FORMAT_RGBA8)
	var x0 := 6
	for y in T:
		img.set_pixel(x0, y, IRON[1] if right else IRON[3])
		img.set_pixel(x0 + 1, y, IRON[2])
		img.set_pixel(x0 + 2, y, IRON[1])
		img.set_pixel(x0 + 3, y, IRON[0] if right else IRON[1])
	for y in range(0, T, 4):
		img.set_pixel(x0 + 1, y, GOLD[2])
		img.set_pixel(x0 + 2, y, GOLD[1])
		img.set_pixel(x0 + 1, y + 1, GOLD[0])
	for y in T:                                            # shadow on the ground beside it
		img.set_pixel(x0 + (-1 if right else 4), y, Color(0, 0, 0, 0.35))
	return img


# ================================================================== art: decals
## park_decals.png (8 x 4 cells):
##   row 0  cols 0-3 flower patches (red, yellow, white, mixed)    cols 4-5 popcorn spill    cols 6-7 confetti
##   row 1  cols 0-1 white feathers   cols 2-3 russet feathers     cols 4-5 ticket stubs     cols 6-7 chicken tracks
##   row 2  cols 0-1 path cracks      cols 2-3 puddle (2x1)        cols 4-5 litter (cup, wrapper)  col 6 drumstick bones
##   row 2  col 7  contact shadow (props)
##   row 3  cols 0-3 grass tufts      cols 4-7 fallen balloons
func _decals() -> Image:
	var img := Image.create(128, 64, false, Image.FORMAT_RGBA8)
	var flower_cols := [[RED[2], RED[3]], [YELLOW[1], YELLOW[2]], [WHITE[1], WHITE[2]], [RED[3], YELLOW[2]]]
	for i in 4:
		var o := Vector2i(i * T, 0)
		for k in 5:
			var p := o + Vector2i(2 + int(_h(k, i, 1) * 11), 3 + int(_h(k, i, 2) * 10))
			var pair: Array = flower_cols[i] if i < 3 else [flower_cols[k % 3][0], flower_cols[k % 3][1]]
			_px(img, p + Vector2i(0, 1), HEDGE[3])           # stem
			_px(img, p, pair[1])
			_px(img, p + Vector2i(-1, 0), pair[0])
			_px(img, p + Vector2i(1, 0), pair[0])
			_px(img, p + Vector2i(0, -1), pair[1])
	for i in 2:                                               # popcorn
		var o := Vector2i((4 + i) * T, 0)
		for k in 14:
			var p := o + Vector2i(3 + int(_h(k, i, 3) * 10), 4 + int(_h(k, i, 4) * 9))
			_px(img, p, Color("f2e6b0") if k % 3 else Color("d8b860"))
		if i == 0:                                            # tipped box
			for y in 4:
				for x in 4:
					_px(img, o + Vector2i(2 + x, 10 + y), RED[2] if (x + y) % 2 == 0 else WHITE[2])
	for i in 2:                                               # confetti
		var o := Vector2i((6 + i) * T, 0)
		for k in 12:
			var p := o + Vector2i(1 + int(_h(k, i, 5) * 14), 1 + int(_h(k, i, 6) * 14))
			_px(img, p, [RED[3], YELLOW[2], Color("4aa0e0"), Color("e070c0"), WHITE[2]][k % 5])
	for i in 4:                                               # feathers: white, russet
		var o := Vector2i(i * T, T)
		var pal: Array = [WHITE[0], WHITE[1], WHITE[2]] if i < 2 else [Color("6a2a10"), Color("a04a1c"), Color("d07030")]
		for k in 3:
			var p := o + Vector2i(3 + int(_h(k, i, 7) * 9), 4 + int(_h(k, i, 8) * 8))
			for d in 4:
				_px(img, p + Vector2i(d, -d / 2), pal[2] if d < 2 else pal[1])
				_px(img, p + Vector2i(d, -d / 2 + 1), pal[0])
	for i in 2:                                               # ticket stubs
		var o := Vector2i((4 + i) * T, T)
		for k in 2:
			var p := o + Vector2i(3 + k * 6, 5 + k * 3 + i)
			for y in 2:
				for x in 4:
					_px(img, p + Vector2i(x, y), YELLOW[1] if x < 3 else RED[1])
	for i in 2:                                               # chicken tracks: three-toed prints in a line
		var o := Vector2i((6 + i) * T, T)
		for k in 3:
			var p := o + Vector2i(3 + k * 4, 4 + k * 3 + (k % 2) * 2)
			_px(img, p, DIRT[0])
			_px(img, p + Vector2i(-1, -1), DIRT[0])
			_px(img, p + Vector2i(1, -1), DIRT[0])
			_px(img, p + Vector2i(0, 1), DIRT[0])
	for i in 2:                                               # cracks
		var o := Vector2i(i * T, 2 * T)
		var p := Vector2(3, 5 + i * 3)
		for k in 9:
			_px(img, o + Vector2i(p), DIRT[0])
			p += Vector2(1.0, (_h(k, i, 9) - 0.5) * 1.6)
	for x in 30:                                              # puddle (2x1)
		for y in 10:
			var e := pow((x - 15.0) / 14.0, 2) + pow((y - 5.0) / 4.5, 2)
			if e < 1.0:
				_px(img, Vector2i(2 * T + 1 + x, 2 * T + 3 + y), Color("1a2230") if e > 0.6 else (Color("3a4a60") if y < 4 else Color("243040")))
	# litter: a striped cup and a wrapper
	for y in 5:
		for x in 4:
			_px(img, Vector2i(4 * T + 5 + x, 2 * T + 6 + y), RED[2] if x % 2 == 0 else WHITE[2])
	for y in 3:
		for x in 5:
			_px(img, Vector2i(5 * T + 4 + x, 2 * T + 8 + y), YELLOW[2] if (x + y) % 3 else YELLOW[0])
	# drumstick bones
	_bone(img, Vector2(6 * T + 3, 2 * T + 10), Vector2(6 * T + 11, 2 * T + 6))
	_bone(img, Vector2(6 * T + 5, 2 * T + 13), Vector2(6 * T + 12, 2 * T + 12))
	for x in T:                                               # contact shadow
		for y in T:
			var e := pow((x - 7.5) / 7.5, 2) + pow((y - 7.5) / 4.0, 2)
			if e < 1.0:
				_px(img, Vector2i(7 * T + x, 2 * T + y), Color(0, 0, 0, 0.35))
	for i in 4:                                               # grass tufts (for dirt edges)
		var o := Vector2i(i * T, 3 * T)
		for k in 5:
			var p := o + Vector2i(3 + int(_h(k, i, 11) * 10), 6 + int(_h(k, i, 12) * 7))
			_px(img, p, GRASS[4])
			_px(img, p + Vector2i(0, -1), GRASS[5])
			_px(img, p + Vector2i(1, 0), GRASS[3])
	for i in 4:                                               # fallen balloons
		var o := Vector2i((4 + i) * T, 3 * T)
		var col: Color = [RED[3], YELLOW[2], Color("4aa0e0"), Color("e070c0")][i]
		_blob(img, Vector2(o) + Vector2(8, 7), 3.5, 3.0, col, col.darkened(0.45))
		_px(img, o + Vector2i(7, 5), col.lightened(0.5))
		for k in 4:
			_px(img, o + Vector2i(8 + k / 2, 11 + k), WHITE[1])
	return img


func _bone(img: Image, a: Vector2, b: Vector2) -> void:
	for k in 9:
		var p := a.lerp(b, k / 8.0)
		_px(img, Vector2i(p), WHITE[2])
		_px(img, Vector2i(p) + Vector2i(0, 1), WHITE[0])
	for e: Vector2 in [a, b]:
		_px(img, Vector2i(e) + Vector2i(-1, -1), WHITE[2])
		_px(img, Vector2i(e) + Vector2i(1, -1), WHITE[2])


# ================================================================== art: props
## park_props.png (256 x 136; 2+ px gaps so outlines don't bleed between props). Regions (x, y, w, h), origin = bottom centre of each:
const PROP_REGIONS := {
	"lamp": Rect2i(0, 0, 16, 64),
	"bench": Rect2i(20, 40, 32, 24),
	"bin": Rect2i(56, 40, 16, 24),
	"coop": Rect2i(76, 0, 64, 64),
	"cart": Rect2i(144, 16, 32, 48),
	"sign": Rect2i(180, 24, 32, 40),
	"stage": Rect2i(0, 70, 128, 64),
	"lamp_glow": Rect2i(220, 0, 32, 32),
}

func _props() -> Image:
	var img := Image.create(256, 136, false, Image.FORMAT_RGBA8)
	_lamp(img, PROP_REGIONS["lamp"].position)
	_bench(img, PROP_REGIONS["bench"].position)
	_bin(img, PROP_REGIONS["bin"].position)
	_coop(img, PROP_REGIONS["coop"].position)
	_cart(img, PROP_REGIONS["cart"].position)
	_sign(img, PROP_REGIONS["sign"].position)
	_stage(img, PROP_REGIONS["stage"].position)
	_glow(img, PROP_REGIONS["lamp_glow"].position)
	_outline(img)
	return img


func _rect(img: Image, r: Rect2i, col: Color) -> void:
	for y in r.size.y:
		for x in r.size.x:
			_px(img, r.position + Vector2i(x, y), col)


## Carnival lamp post: iron pole, gold bands, a warm globe.
func _lamp(img: Image, o: Vector2i) -> void:
	_rect(img, Rect2i(o + Vector2i(6, 14), Vector2i(2, 48)), IRON[2])
	_rect(img, Rect2i(o + Vector2i(8, 14), Vector2i(2, 48)), IRON[1])
	_rect(img, Rect2i(o + Vector2i(4, 58), Vector2i(8, 6)), IRON[2])
	_rect(img, Rect2i(o + Vector2i(4, 62), Vector2i(8, 2)), IRON[0])
	for y in [30, 46]:
		_rect(img, Rect2i(o + Vector2i(5, y), Vector2i(6, 2)), GOLD[1])
	_rect(img, Rect2i(o + Vector2i(4, 12), Vector2i(8, 2)), GOLD[1])
	_blob(img, Vector2(o) + Vector2(8, 7), 5.0, 5.5, Color("ffd890"), Color("e0902c"))
	_px(img, o + Vector2i(6, 4), Color("fff4d0"))
	_px(img, o + Vector2i(7, 4), Color("fff4d0"))
	_rect(img, Rect2i(o + Vector2i(5, 0), Vector2i(6, 2)), GOLD[2])


func _glow(img: Image, o: Vector2i) -> void:
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, (y - 15.5) * 1.6).length() / 16.0
			if d < 1.0:
				img.set_pixel(o.x + x, o.y + y, Color(1.0, 0.75, 0.35, 0.18 * (1.0 - d)))


func _bench(img: Image, o: Vector2i) -> void:
	for k in 3:                                           # backrest slats
		_rect(img, Rect2i(o + Vector2i(2, 2 + k * 3), Vector2i(28, 2)), WOOD[3] if k == 0 else WOOD[2])
	_rect(img, Rect2i(o + Vector2i(1, 11), Vector2i(30, 3)), WOOD[3])     # seat
	_rect(img, Rect2i(o + Vector2i(1, 14), Vector2i(30, 2)), WOOD[1])
	for x in [3, 27]:                                     # iron legs / arms
		_rect(img, Rect2i(o + Vector2i(x, 1), Vector2i(2, 22)), IRON[2])
	_rect(img, Rect2i(o + Vector2i(1, 22), Vector2i(30, 2)), Color(0, 0, 0, 0.4))


func _bin(img: Image, o: Vector2i) -> void:
	for y in 18:
		for x in 12:
			var stripe := (x / 3) % 2 == 0
			_px(img, o + Vector2i(2 + x, 5 + y), (RED[2] if stripe else WHITE[1]) if x < 9 else (RED[1] if stripe else WHITE[0]))
	_rect(img, Rect2i(o + Vector2i(1, 3), Vector2i(14, 3)), IRON[3])
	_rect(img, Rect2i(o + Vector2i(6, 1), Vector2i(4, 2)), IRON[2])
	_rect(img, Rect2i(o + Vector2i(5, 8), Vector2i(1, 1)), Color("f2e6b0"))  # popcorn peeking out


## Chicken coop: little red barn with a white X door, ramp and a straw nest window.
func _coop(img: Image, o: Vector2i) -> void:
	for y in 26:                                          # roof (front 3/4: we see its slope)
		var half := 4 + y
		for x in range(32 - half, 32 + half):
			if x >= 0 and x < 64:
				var col: Color = WOOD[1] if (y % 4 == 3) else (Color("3a3036") if x < 32 else Color("2a2228"))
				_px(img, o + Vector2i(x, 6 + y), col)
	_rect(img, Rect2i(o + Vector2i(6, 32), Vector2i(52, 26)), RED[2])
	_rect(img, Rect2i(o + Vector2i(44, 32), Vector2i(14, 26)), RED[1])       # shaded side
	for x in range(6, 58, 6):
		_rect(img, Rect2i(o + Vector2i(x, 32), Vector2i(1, 26)), RED[0])
	_rect(img, Rect2i(o + Vector2i(24, 42), Vector2i(16, 16)), Color("1a0a0a"))   # door
	for k in 16:                                          # white X
		_px(img, o + Vector2i(24 + k, 42 + k), WHITE[2])
		_px(img, o + Vector2i(39 - k, 42 + k), WHITE[2])
	_rect(img, Rect2i(o + Vector2i(24, 42), Vector2i(16, 1)), WHITE[2])
	_rect(img, Rect2i(o + Vector2i(10, 36), Vector2i(8, 6)), Color("1a0a0a"))     # nest window
	_rect(img, Rect2i(o + Vector2i(10, 40), Vector2i(8, 2)), YELLOW[1])
	_rect(img, Rect2i(o + Vector2i(4, 58), Vector2i(56, 3)), WOOD[0])             # sill
	for k in 6:                                           # ramp
		_rect(img, Rect2i(o + Vector2i(26 + k / 2, 58 + k / 2 + 1), Vector2i(12, 1)), WOOD[2])
	_rect(img, Rect2i(o + Vector2i(28, 0), Vector2i(8, 8)), RED[2])               # rooster weathervane-ish
	_px(img, o + Vector2i(31, 0), RED[3])


## Popcorn cart: striped awning, glass box full of popcorn, two wheels.
func _cart(img: Image, o: Vector2i) -> void:
	for x in 32:
		for y in 8:
			_px(img, o + Vector2i(x, y + (1 if x % 8 < 4 else 0)), RED[2] if (x / 4) % 2 == 0 else WHITE[2])
	for x in [3, 28]:
		_rect(img, Rect2i(o + Vector2i(x, 8), Vector2i(1, 12)), GOLD[1])
	_rect(img, Rect2i(o + Vector2i(4, 18), Vector2i(24, 14)), Color("3a3a48"))
	for k in 40:
		_px(img, o + Vector2i(5 + int(_h(k, 1, 1) * 22), 22 + int(_h(k, 1, 2) * 9)), Color("f2e6b0") if k % 4 else Color("d8b860"))
	_rect(img, Rect2i(o + Vector2i(5, 19), Vector2i(3, 1)), Color(1, 1, 1, 0.6))
	_rect(img, Rect2i(o + Vector2i(2, 32), Vector2i(28, 8)), RED[1])
	_rect(img, Rect2i(o + Vector2i(2, 32), Vector2i(28, 1)), GOLD[2])
	for cx in [7, 25]:
		_blob(img, Vector2(o) + Vector2(cx, 42), 4.0, 4.0, IRON[2], IRON[0])
		_px(img, o + Vector2i(cx, 42), GOLD[2])


## "BUCK'N CLUCK LAND" style arrow sign (no text: a red arrow + chicken head on a post).
func _sign(img: Image, o: Vector2i) -> void:
	_rect(img, Rect2i(o + Vector2i(14, 14), Vector2i(3, 26)), WOOD[2])
	for y in 12:
		var w := 26 if y > 1 and y < 10 else 24
		for x in w:
			_px(img, o + Vector2i(2 + x, 2 + y), YELLOW[2] if y < 6 else YELLOW[1])
	for k in 5:                                          # arrow tip
		_rect(img, Rect2i(o + Vector2i(28 + k, 3 + k), Vector2i(1, 10 - 2 * k)), YELLOW[1])
	_rect(img, Rect2i(o + Vector2i(14, 6), Vector2i(10, 3)), RED[2])         # arrow shaft
	for k in 4:
		_rect(img, Rect2i(o + Vector2i(24 + k, 4 + k), Vector2i(1, 7 - 2 * k)), RED[2])
	_blob(img, Vector2(o) + Vector2(8, 8), 3.0, 3.0, WHITE[2], WHITE[0])    # chicken head
	_px(img, o + Vector2i(8, 4), RED[3])
	_px(img, o + Vector2i(9, 4), RED[3])
	_px(img, o + Vector2i(5, 8), YELLOW[2])
	_px(img, o + Vector2i(7, 7), OUTLINE)


## Buck's little bandstand: wooden deck with red/white bunting and a striped backdrop (the tent comes later).
func _stage(img: Image, o: Vector2i) -> void:
	for x in 128:                                         # backdrop
		for y in 30:
			var stripe := (x / 8) % 2 == 0
			_px(img, o + Vector2i(x, 4 + y), (RED[2] if stripe else WHITE[1]) if y > 1 else GOLD[2])
	for k in 16:                                          # bunting triangles
		for d in 4:
			_rect(img, Rect2i(o + Vector2i(k * 8 + d, 2 + d), Vector2i(8 - 2 * d, 1)), YELLOW[2] if k % 2 else RED[3])
	_rect(img, Rect2i(o + Vector2i(0, 34), Vector2i(128, 18)), WOOD[2])      # deck (top, seen at 38 deg)
	for y in range(34, 52, 4):
		_rect(img, Rect2i(o + Vector2i(0, y), Vector2i(128, 1)), WOOD[1])
	_rect(img, Rect2i(o + Vector2i(0, 52), Vector2i(128, 10)), WOOD[1])      # front face
	for x in range(0, 128, 16):
		_rect(img, Rect2i(o + Vector2i(x, 52), Vector2i(1, 10)), WOOD[0])
	_rect(img, Rect2i(o + Vector2i(0, 52), Vector2i(128, 1)), WOOD[3])
	_rect(img, Rect2i(o + Vector2i(0, 62), Vector2i(128, 2)), Color(0, 0, 0, 0.45))


func _outline(img: Image) -> void:
	var src := img.duplicate() as Image
	for y in img.get_height():
		for x in img.get_width():
			if src.get_pixel(x, y).a > 0.5:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i(x, y) + d
				if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height() and src.get_pixelv(q).a > 0.5:
					img.set_pixel(x, y, OUTLINE)
					break


func _blob(img: Image, c: Vector2, rx: float, ry: float, col: Color, dark: Color) -> void:
	for y in range(int(c.y - ry - 1), int(c.y + ry + 2)):
		for x in range(int(c.x - rx - 1), int(c.x + rx + 2)):
			var e := pow((x - c.x) / rx, 2) + pow((y - c.y) / ry, 2)
			if e < 1.0:
				_px(img, Vector2i(x, y), dark if (y - c.y) > ry * 0.4 else col)


func _px(img: Image, p: Vector2i, c: Color) -> void:
	if p.x >= 0 and p.y >= 0 and p.x < img.get_width() and p.y < img.get_height():
		img.set_pixelv(p, c)


# ================================================================== tileset
func _build_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(T, T)
	ts.add_physics_layer()
	ts.add_terrain_set()
	ts.set_terrain_set_mode(0, TileSet.TERRAIN_MODE_MATCH_CORNERS)
	ts.add_terrain(0)
	ts.set_terrain_name(0, 0, "Grass")
	ts.set_terrain_color(0, 0, Color("4f6834"))
	ts.add_terrain(0)
	ts.set_terrain_name(0, 1, "Path")
	ts.set_terrain_color(0, 1, Color("856c50"))
	var src := TileSetAtlasSource.new()
	src.texture = load(ART)
	src.texture_region_size = Vector2i(T, T)
	ts.add_source(src, 0)
	var full := PackedVector2Array([Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)])
	var low := PackedVector2Array([Vector2(-8, 2), Vector2(8, 2), Vector2(8, 8), Vector2(-8, 8)])
	var side := PackedVector2Array([Vector2(-3, -8), Vector2(3, -8), Vector2(3, 8), Vector2(-3, 8)])
	var corners := [TileSet.CELL_NEIGHBOR_TOP_LEFT_CORNER, TileSet.CELL_NEIGHBOR_TOP_RIGHT_CORNER,
			TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_CORNER, TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_CORNER]
	var cells: Array[Vector2i] = []
	for y in 5:
		for x in 8:
			cells.append(Vector2i(x, y))          # grass, path terrain, dirt / trampled, plaza + curbs
	for x in 4:
		cells.append(Vector2i(x, 5))              # hedge top
	for x in 8:
		cells.append(Vector2i(x, 6))              # hedge face upper, fence
	for x in 6:
		cells.append(Vector2i(x, 7))              # hedge base, fence posts
	for c in cells:
			var x := c.x
			var y := c.y
			src.create_tile(c)
			var td := src.get_tile_data(c, 0)
			var solid: PackedVector2Array = []
			if y == 0:                                    # grass: terrain Grass, base tile most likely
				td.terrain_set = 0
				td.terrain = 0
				for k in corners:
					td.set_terrain_peering_bit(k, 0)
				td.probability = 4.0 if x == 0 else (0.25 if x >= 5 else 1.0)
			elif y == 1 or y == 2:                        # path terrain
				var index := (y - 1) * 8 + x
				td.terrain_set = 0
				td.terrain = 1 if index == 15 else 0
				for k in 4:
					td.set_terrain_peering_bit(corners[k], (index >> k) & 1)
			elif y == 3 and x < 4:                        # dirt variants: full Path, rarer
				td.terrain_set = 0
				td.terrain = 1
				for k in corners:
					td.set_terrain_peering_bit(k, 1)
				td.probability = 0.3
			elif y == 5:                                  # hedge top (collision), sits 2 rows above its base
				td.y_sort_origin = 2 * T + T / 2
				solid = full
			elif y == 6 and x < 4:                        # hedge face upper: sorts by the base below it
				td.y_sort_origin = T + T / 2
			elif y == 7 and x < 4:                        # hedge base
				td.y_sort_origin = T / 2
				solid = full
			elif y == 6:                                  # fence across the view
				td.y_sort_origin = T / 2
				solid = low
			elif y == 7:                                  # side fence (runs away from the camera)
				td.y_sort_origin = T / 2
				solid = side
			if not solid.is_empty():
				td.add_collision_polygon(0)
				td.set_collision_polygon_points(0, 0, solid)
	src.get_tile_data(Vector2i(15 % 8, 1 + 15 / 8), 0).probability = 3.0
	var dec := TileSetAtlasSource.new()
	dec.texture = load(DECALS)
	dec.texture_region_size = Vector2i(T, T)
	ts.add_source(dec, 1)
	var dimg: Image = dec.texture.get_image()
	for y in 4:
		for x in 8:
			if not dimg.get_region(Rect2i(x * T, y * T, T, T)).is_invisible():
				dec.create_tile(Vector2i(x, y))
	ResourceSaver.save(ts, TILESET)
	return load(TILESET)


# ================================================================== scene
var _floor: TileMapLayer
var _decal_layer: TileMapLayer
var _walls: TileMapLayer


## Corner lattice: true where a corner is dirt (within a path's half width of any segment).
func _dirt_corners() -> Dictionary:
	var d := {}
	for y in H + 1:
		for x in W + 1:
			var p := Vector2(x, y)
			for path: Array in PATHS:
				var pts: Array = path[0]
				for i in pts.size() - 1:
					var q := Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1])
					if p.distance_to(q) <= path[1]:
						d[Vector2i(x, y)] = true
	return d


func _build_scene() -> void:
	var ts := _build_tileset()
	var world := Node2D.new()
	world.name = "World"
	world.y_sort_enabled = true
	world.set_script(load("res://scripts/level/level.gd"))
	_floor = TileMapLayer.new()
	_floor.name = "Floor"
	_floor.tile_set = ts
	_floor.z_index = -1
	_decal_layer = TileMapLayer.new()
	_decal_layer.name = "Decals"
	_decal_layer.tile_set = ts
	_decal_layer.z_index = -1
	_walls = TileMapLayer.new()
	_walls.name = "Walls"
	_walls.tile_set = ts
	_walls.y_sort_enabled = true
	world.add_child(_floor)
	world.add_child(_decal_layer)
	world.add_child(_walls)

	var dirt := _dirt_corners()
	for y in range(3, H - 1):
		for x in range(1, W - 1):
			var cell := Vector2i(x, y)
			if PLAZA.has_point(cell):
				var worn := rng.randf() < 0.18
				_floor.set_cell(cell, 0, Vector2i((x + y) % 2 + (2 if worn else 0), 4))
				continue
			var index := 0
			for k in 4:
				if dirt.has(cell + [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)][k]):
					index |= 1 << k
			if index == 15 and rng.randf() < 0.18:
				_floor.set_cell(cell, 0, Vector2i(rng.randi() % 4, 3))
			elif index == 0:
				var r := rng.randf()
				var v := 0 if r < 0.5 else (1 + rng.randi() % 4 if r < 0.92 else 5 + rng.randi() % 3)
				_floor.set_cell(cell, 0, Vector2i(v, 0))
			else:
				_floor.set_cell(cell, 0, Vector2i(index % 8, 1 + index / 8))
	# plaza curbs (decal layer, top + sides)
	for x in range(PLAZA.position.x, PLAZA.end.x):
		_decal_layer.set_cell(Vector2i(x, PLAZA.position.y), 0, Vector2i(4, 4))
	for y in range(PLAZA.position.y, PLAZA.end.y):
		_decal_layer.set_cell(Vector2i(PLAZA.position.x, y), 0, Vector2i(6, 4))
		_decal_layer.set_cell(Vector2i(PLAZA.end.x - 1, y), 0, Vector2i(7, 4))
	# hedge border: back hedge = top row (y 0) + face (1, 2); sides = hedge tops; front = low hedge
	for x in W:
		_walls.set_cell(Vector2i(x, 0), 0, Vector2i(x % 4, 5))
		_walls.set_cell(Vector2i(x, 1), 0, Vector2i(x % 4, 6))
		_walls.set_cell(Vector2i(x, 2), 0, Vector2i(x % 4, 7))
		if x < PLAZA.position.x + 6 or x >= PLAZA.end.x - 6:        # entrance gap in the front hedge
			_walls.set_cell(Vector2i(x, H - 2), 0, Vector2i(x % 4, 6))
			_walls.set_cell(Vector2i(x, H - 1), 0, Vector2i(x % 4, 7))
		else:
			_walls.set_cell(Vector2i(x, H - 1), 0, Vector2i(4 + x % 4, 6))   # gate fence across the entrance
	for y in range(0, H):
		_walls.set_cell(Vector2i(0, y), 0, Vector2i(y % 4, 5))
		_walls.set_cell(Vector2i(W - 1, y), 0, Vector2i((y + 1) % 4, 5))
	# chicken yard fence with a gate gap on the south side
	for x in range(YARD.position.x, YARD.end.x):
		_walls.set_cell(Vector2i(x, YARD.position.y), 0, Vector2i(4 + x % 4, 6))
		var gate: bool = absi(x - (YARD.position.x + YARD.size.x / 2)) <= 1
		if not gate:
			_walls.set_cell(Vector2i(x, YARD.end.y), 0, Vector2i(4 + x % 4, 6))
	for y in range(YARD.position.y, YARD.end.y + 1):
		_walls.set_cell(Vector2i(YARD.position.x, y), 0, Vector2i(4, 7))
		_walls.set_cell(Vector2i(YARD.end.x - 1, y), 0, Vector2i(5, 7))
	_place_decals(dirt)

	var owned: Array[Node] = [_floor, _decal_layer, _walls]
	var nav := NavigationRegion2D.new()
	nav.name = "Navigation"
	world.add_child(nav)
	owned.append(nav)
	var props := Node2D.new()
	props.name = "Props"
	props.y_sort_enabled = true
	world.add_child(props)
	owned.append(props)
	var placed := {"lamp": LAMPS, "bench": BENCHES, "bin": BINS, "cart": CARTS, "sign": SIGNS}
	for kind: String in placed:
		var i := 0
		for c: Vector2i in placed[kind]:
			i += 1
			owned.append(_prop(props, kind, "%s%d" % [kind.capitalize(), i], Vector2(c * T) + Vector2(T / 2, T)))
	for i in COOPS.size():
		owned.append(_prop(props, "coop", "Coop%d" % (i + 1), COOPS[i]))
	owned.append(_prop(props, "stage", "Stage", STAGE_POS))
	var spawns := Node2D.new()
	spawns.name = "Spawns"
	world.add_child(spawns)
	owned.append(spawns)
	for i in HEN_SPAWNS.size():
		owned.append(_marker(spawns, "HenSpawn%d" % (i + 1), HEN_SPAWNS[i], "res://scenes/level_kit/hen_spawn.tscn"))
	for i in ROOSTER_SPAWNS.size():
		owned.append(_marker(spawns, "RoosterSpawn%d" % (i + 1), ROOSTER_SPAWNS[i], "res://scenes/level_kit/rooster_spawn.tscn"))
	for id: StringName in PEDAL_SPAWNS:
		var m := _marker(spawns, "PedalSpawn_%s" % id, PEDAL_SPAWNS[id], "res://scenes/level_kit/pedal_spawn.tscn")
		m.pedal_id = String(id)
		owned.append(m)
	if ResourceLoader.exists("res://scenes/park/buck.tscn"):
		var buck: Node2D = load("res://scenes/park/buck.tscn").instantiate()
		buck.position = STAGE_POS + Vector2(0, 1)        # just in front of the stage base: sorts on top
		buck.lift_px = 21.0                              # stands on the deck
		props.add_child(buck)
		owned.append(buck)

	var player: Node2D = load("res://scenes/player.tscn").instantiate()
	player.position = PLAYER_START
	world.add_child(player)
	owned.append(player)
	for n in owned:
		n.owner = world
	var packed := PackedScene.new()
	packed.pack(world)
	ResourceSaver.save(packed, SCENE)
	world.free()
	print("wrote ", SCENE)


func _prop(parent: Node, kind: String, node_name: String, at: Vector2) -> Node2D:
	var p: Node2D = load("res://scenes/park/props/%s.tscn" % kind).instantiate()
	p.name = node_name
	p.position = at
	parent.add_child(p)
	return p


func _marker(parent: Node, node_name: String, cell: Vector2i, kit_scene: String) -> Marker2D:
	var m: Marker2D = load(kit_scene).instantiate()
	m.name = node_name
	m.position = Vector2(cell * T) + Vector2(T, T) * 0.5
	parent.add_child(m)
	return m


## Flowers along the hedges and in the grass, popcorn / tickets / litter near the plaza and carts,
## feathers and tracks in and around the chicken yard, confetti and balloons on the avenue.
func _place_decals(dirt: Dictionary) -> void:
	var used := {}
	var put := func(cell: Vector2i, atlas: Vector2i) -> void:
		if used.has(cell) or _walls.get_cell_source_id(cell) != -1:
			return
		used[cell] = true
		_decal_layer.set_cell(cell, 1, atlas)
	var on_dirt := func(cell: Vector2i) -> bool:
		return dirt.has(cell) and dirt.has(cell + Vector2i(1, 1))
	for x in range(2, W - 2):                                   # flowers below the back hedge
		if rng.randf() < 0.35:
			put.call(Vector2i(x, 3), Vector2i(rng.randi() % 4, 0))
	for i in 140:
		var c := Vector2i(rng.randi_range(2, W - 3), rng.randi_range(4, H - 3))
		var grass: bool = not on_dirt.call(c) and not PLAZA.has_point(c)
		if YARD.has_point(c):
			put.call(c, Vector2i(rng.randi() % 4, 1) if rng.randf() < 0.7 else Vector2i(6 + rng.randi() % 2, 1))
		elif grass:
			var r := rng.randf()
			put.call(c, Vector2i(rng.randi() % 4, 0) if r < 0.45 else (Vector2i(rng.randi() % 4, 3) if r < 0.8
					else Vector2i(4 + rng.randi() % 4, 3)))
		else:
			var r := rng.randf()
			put.call(c, Vector2i(6 + rng.randi() % 2, 0) if r < 0.3 else (Vector2i(4 + rng.randi() % 2, 1) if r < 0.5
					else (Vector2i(rng.randi() % 2, 2) if r < 0.7 else (Vector2i(6 + rng.randi() % 2, 1) if r < 0.85
					else Vector2i(4 + rng.randi() % 2, 2)))))
	for c: Vector2i in CARTS:                                   # popcorn round the carts
		for d: Vector2i in [Vector2i(-1, 1), Vector2i(1, 1), Vector2i(0, 2)]:
			put.call(c + d, Vector2i(4 + rng.randi() % 2, 0))
	put.call(Vector2i(20, 30), Vector2i(2, 2))                  # a puddle by the west path
	put.call(Vector2i(46, 27), Vector2i(6, 2))                  # someone ate a chicken. bold.
