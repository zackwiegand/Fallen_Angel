@tool
class_name StringLights
extends Node2D
## Carnival string lights: a sagging wire hung between this node's pole children (in order; drag them anywhere,
## Cmd+D for more), with bulbs along it that glow in the dark (unshaded) and soft pools of light on the ground
## under the strings. A pole = a PropModel with a `string` Empty (scenes/park/props/string_pole.tscn); any other
## Node2D child counts as a pole POLE_H_M tall.
## Wire + bulbs are cut into short chunks that y-sort by the ground under them, like the sky-ride cables.

const POLE_H_M := 4.3
const CHUNK_PX := 16

@export var closed_loop := true:
	set(v):
		closed_loop = v
		_rebuild()
@export var sag_m := 0.6:
	set(v):
		sag_m = v
		_rebuild()
@export var bulb_spacing_px := 9.0:
	set(v):
		bulb_spacing_px = v
		_rebuild()
@export var bulb_colors: Array[Color] = [Color("ff4a3a"), Color("ffd34a"), Color("fff4d8"), Color("4ac8ff")]
## Every Nth bulb also lights the ground under it.
@export var light_every := 4
@export var light_color := Color(1.0, 0.8, 0.55)
@export var light_radius_px := 46.0
@export var light_energy := 0.75
@export var wire_color := Color("1a1720")

var _chunks: Array[Node2D] = []
var _lights: Array[Node] = []
var _last_key := ""


func _ready() -> void:
	y_sort_enabled = true
	_rebuild.call_deferred()


func _process(_delta: float) -> void:
	if not Engine.is_editor_hint():
		set_process(false)
		return
	var key := ""
	for p in poles():
		key += "%s;" % p.position
	if key != _last_key:
		_rebuild()


func poles() -> Array[Node2D]:
	var out: Array[Node2D] = []
	for c in get_children():
		if c is Node2D and not c in _chunks and not c in _lights:
			out.append(c)
	return out


## A pole's attach point in 3D (m, relative to this node's ground origin; y = height).
func _anchor(p: Node2D) -> Vector3:
	var mpp: float = ModelView.PlayerScript.METRES_PER_PX
	var e: float = ModelView.PlayerScript.ELEVATION
	var base := Vector3(p.position.x * mpp, 0.0, p.position.y * mpp / sin(e))
	var h := POLE_H_M
	if p is PropModel and (p as PropModel).has_point("string"):
		var s: Vector3 = (p as PropModel)._points["string"]
		return base + s
	return base + Vector3(0, h, 0)


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for c in _chunks:
		c.queue_free()
	for l in _lights:
		l.queue_free()
	_chunks.clear()
	_lights.clear()
	var ps := poles()
	_last_key = ""
	for p in ps:
		_last_key += "%s;" % p.position
	if ps.size() < 2:
		return
	var pairs: Array = []
	for i in ps.size() - 1:
		pairs.append([ps[i], ps[i + 1]])
	if closed_loop and ps.size() > 2:
		pairs.append([ps[ps.size() - 1], ps[0]])
	var bulb_i := 0
	for pair: Array in pairs:
		var a := _anchor(pair[0])
		var b := _anchor(pair[1])
		var span_px := ModelView.project(a).distance_to(ModelView.project(b))
		var n := maxi(int(span_px / 2.0), 2)                # sample every ~2 px, rasterize below
		var run: Array = []                                  # [pixel, ground_y, is_bulb, colour]
		var since_bulb := 0.0
		var last := ModelView.project(a)
		for k in n + 1:
			var u := float(k) / n
			var q := a.lerp(b, u)
			q.y -= sag_m * 4.0 * u * (1.0 - u)
			var px := ModelView.project(q)
			since_bulb += px.distance_to(last)
			last = px
			var bulb := since_bulb >= bulb_spacing_px and k > 0 and k < n
			var col := wire_color
			if bulb:
				since_bulb = 0.0
				col = bulb_colors[bulb_i % bulb_colors.size()]
				if light_every > 0 and bulb_i % light_every == 0 and not Engine.is_editor_hint():
					var l := LightKit.point(light_color, light_radius_px, light_energy, 0.05)
					l.position = ModelView.project(Vector3(q.x, 0.0, q.z)).lerp(px, 0.25).round()
					add_child(l, false, Node.INTERNAL_MODE_BACK)
					_lights.append(l)
				bulb_i += 1
			run.append([px.round(), ModelView.project_ground(q).y, bulb, col])
			if run.size() >= CHUNK_PX:
				_add_chunk(run)
				run = []
		if not run.is_empty():
			_add_chunk(run)


func _add_chunk(run: Array) -> void:
	var c := Chunk.new()
	var gy := 0.0
	for r in run:
		gy += r[1]
	c.position = Vector2(0, round(gy / run.size()) + 1)
	for r in run:
		c.pixels.append([r[0] - c.position, r[2], r[3]])
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED      # bulbs glow in the dark
	c.material = mat
	add_child(c, false, Node.INTERNAL_MODE_BACK)
	_chunks.append(c)


class Chunk extends Node2D:
	var pixels: Array = []       # [Vector2 px, is_bulb, colour]

	func _draw() -> void:
		for p in pixels:
			if p[1]:
				draw_rect(Rect2(p[0] + Vector2(-1, 0), Vector2(2, 2)), p[2])
				draw_rect(Rect2(p[0] + Vector2(-1, 0), Vector2.ONE), Color(1, 1, 1, 0.9))
			else:
				draw_rect(Rect2(p[0], Vector2.ONE), p[2])
