@tool
class_name LightKit
## Lighting for the pixel world. A map (LevelRoot) or room sets an `ambient` darkness (CanvasModulate); light
## sources add light back with 2D PointLights whose textures fall off in a few hard steps (pixel-art banding,
## no smooth gradients). Lights are made by the props themselves (PropModel: Empties named light* = point
## lights, spot* = stage spots pooling on the floor) and by StringLights.
##   LightKit.point(color, radius_px, energy, flicker)  -> PointLight2D
##   LightKit.pool(color, size_px, energy)               -> PointLight2D (a foreshortened ellipse on the floor)

const STEPS := 5                 # bands of the falloff
const TEX_PX := 128

static var _textures := {}


## A round light texture that falls off in STEPS hard bands (squashed `squash` vertically for floor pools).
static func texture(squash := 1.0) -> Texture2D:
	var key := snappedf(squash, 0.01)
	if _textures.has(key):
		return _textures[key]
	var img := Image.create(TEX_PX, TEX_PX, false, Image.FORMAT_RGBA8)
	var c := Vector2(TEX_PX, TEX_PX) * 0.5
	for y in TEX_PX:
		for x in TEX_PX:
			var d := Vector2(x + 0.5 - c.x, (y + 0.5 - c.y) / squash).length() / (TEX_PX * 0.5)
			if d >= 1.0:
				continue
			var band := floorf((1.0 - d) * STEPS) / STEPS        # 0.2, 0.4 ... 1.0: hard steps
			var v := pow(band, 1.6)
			img.set_pixel(x, y, Color(v, v, v, 1.0))
	var tex := ImageTexture.create_from_image(img)
	_textures[key] = tex
	return tex


## A warm / coloured point light. radius_px = how far its light reaches (game px). `flicker` 0..1 (torches).
static func point(color: Color, radius_px: float, energy := 1.0, flicker := 0.0) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = texture()
	l.texture_scale = radius_px * 2.0 / TEX_PX
	l.color = color
	l.energy = energy
	l.height = 24.0                                  # for normal-mapped tiles: the light sits above the floor
	if flicker > 0.0:
		l.set_script(load("res://scripts/level/flicker.gd"))
		l.set(&"amount", flicker)
	return l


## A pool of light on the floor (a stage spot's footprint): an ellipse foreshortened like the ground.
static func pool(color: Color, size_px: float, energy := 1.2) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = texture(sin(deg_to_rad(38.0)))
	l.texture_scale = size_px * 2.0 / TEX_PX
	l.color = color
	l.energy = energy
	l.height = 48.0
	return l


## Light layer that only characters receive (their sprites add it to their light_mask): a character's own
## "self light" lifts it out of the ambient darkness without lighting the floor, so the player and enemies
## always read clearly (legibility hierarchy: characters > props > floor).
const CHARACTER_LAYER := 2


## Give a character sprite its self light (call on the sprite; the light rides along as its child).
static func self_light(sprite: CanvasItem, radius_px := 56.0, energy := 0.55) -> PointLight2D:
	sprite.light_mask |= CHARACTER_LAYER
	var l := PointLight2D.new()
	l.name = "SelfLight"
	l.texture = texture()
	l.texture_scale = radius_px * 2.0 / TEX_PX
	l.color = Color(1.0, 0.96, 0.9)
	l.energy = energy
	l.range_item_cull_mask = CHARACTER_LAYER
	sprite.add_child(l)
	return l


## Darkness for a canvas: a CanvasModulate (one per viewport canvas). Returns the existing one if any.
static func ambient(parent: Node, color: Color) -> CanvasModulate:
	var cm := parent.get_node_or_null(^"Ambient") as CanvasModulate
	if cm == null:
		cm = CanvasModulate.new()
		cm.name = "Ambient"
		parent.add_child(cm)
	cm.color = color
	return cm
