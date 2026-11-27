@tool
class_name Portal
extends Area2D
## Level-kit portal (scenes/level_kit/portal.tscn): a stone ring with a swirling vortex that sends the
## player to another map. Walk into its base to travel. Drop it into a map's `Props` (y-sorted), set
## `target_level` and `target_portal` (the `portal_id` of the portal to arrive at over there).
## The target is a file path, not a PackedScene, on purpose: a PackedScene export would load the other
## map (and its portal's map...) together with this one. main.gd does the travelling (Main.travel):
## the old map is freed before the new one loads, so only one map is ever in memory.
## The node origin is the portal's base on the ground (y-sort line); it doesn't block movement.

## Emitted when the player walks in (main.gd connects every portal of the loaded map).
signal entered(portal: Portal)

@export var portal_id := &"portal"
@export_file("*.tscn") var target_level := ""
## portal_id of the portal to arrive at in target_level (empty = the map's own Player start).
@export var target_portal := &""
## Where the player stands after arriving here (relative to the base): in front, facing the camera.
@export var arrive_offset := Vector2(0, 18)
## Shown above the ring (PixelFont: capitals, digits).
@export var label := "":
	set(v):
		label = v
		queue_redraw()

const RING_CENTER := Vector2(0, -36)    # px above the base
const RING := Vector2(19, 35)           # outer half-size of the stone ring
const HOLE := Vector2(14, 29)           # vortex half-size
const SWIRL_DOTS := 40
const OUTLINE := Color("080408")
const STONE := Color("5a5262")
const STONE_DARK := Color("38323f")
const STONE_LIGHT := Color("8a8296")
const VOID := Color("1e0a38")
const CORE := Color("6a2ec8")
const SWIRL := Color("b98aff")
const SPARK := Color("e8dcff")
const GLOW := Color(0.55, 0.3, 1.0)

var _time := 0.0
var _armed := false      # arms once the player is outside, so arriving on the pad doesn't bounce you back


func _ready() -> void:
	add_to_group(&"portal")
	monitorable = false
	_time = randf() * 10.0


func arrive_point() -> Vector2:
	return position + arrive_offset


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var player: Node2D = null
	for b: Node2D in get_overlapping_bodies():
		if b.is_in_group(&"player") and b.get(&"ride") == null:
			player = b
	if player == null:
		_armed = true
	elif _armed and not target_level.is_empty():
		_armed = false
		entered.emit(self)


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_time * 3.0)
	# glow on the floor + the stone base slab
	_oval(Vector2(0, 0), Vector2(26, 9), Color(GLOW, 0.18 + 0.1 * pulse))
	_oval(Vector2(0, 0), Vector2(18, 5), Color(GLOW, 0.22 + 0.12 * pulse))
	draw_rect(Rect2(-23, -4, 46, 6), OUTLINE)
	draw_rect(Rect2(-22, -3, 44, 4), STONE_DARK)
	draw_rect(Rect2(-22, -3, 44, 1), STONE)
	# stone ring: outline, stone, a lit upper-left edge, then the hole
	var c := RING_CENTER
	_oval(c, RING + Vector2.ONE, OUTLINE)
	_oval(c, RING, STONE_DARK)
	_oval(c + Vector2(-1, -1), RING - Vector2(1, 1), STONE)
	_oval(c + Vector2(-1, -2), RING - Vector2(3, 3), STONE_LIGHT)
	_oval(c, RING - Vector2(2, 2), STONE)
	for k in 8:                                          # mortar joints
		var a := TAU * (k + 0.5) / 8.0
		var p := c + Vector2(cos(a) * (RING.x - 1.5), sin(a) * (RING.y - 1.5))
		draw_rect(Rect2(p.round(), Vector2.ONE), STONE_DARK)
	_oval(c, HOLE + Vector2.ONE, OUTLINE)
	_oval(c, HOLE, VOID)
	_oval(c, Vector2(7, 14) + Vector2(2, 4) * pulse, CORE)
	_oval(c, Vector2(3, 6) + Vector2(1, 2) * pulse, SWIRL)
	# vortex: dots spiralling in, faster and brighter towards the core
	for i in SWIRL_DOTS:
		var r := 1.0 - fposmod(_time * 0.45 + float(i) / SWIRL_DOTS, 1.0)       # 1 = rim -> 0 = core
		var a := i * 2.39996 + _time * 2.2 + (1.0 - r) * 5.0
		var p := c + Vector2(cos(a) * HOLE.x, sin(a) * HOLE.y) * (0.15 + 0.8 * r)
		var col := SPARK if r < 0.35 else SWIRL
		var s := 2.0 if r > 0.65 else 1.0
		draw_rect(Rect2(p.round(), Vector2(s, s)), col)
	# sparks rising off the ring
	for i in 4:
		var t := fposmod(_time * 0.6 + i * 0.25, 1.0)
		var x := -RING.x + 4 + i * (2 * RING.x - 8) / 3.0 + sin(_time * 2.0 + i) * 1.5
		var y := c.y - RING.y - t * 14.0
		draw_rect(Rect2(Vector2(x, y).round(), Vector2.ONE), Color(SPARK, 1.0 - t))
	if not label.is_empty():
		var w := PixelFont.width(label)
		PixelFont.draw(self, Vector2(-roundi(w / 2.0), c.y - RING.y - 10), label, SPARK)


## A filled pixel ellipse, drawn as whole-pixel rows (crisp at any scale).
func _oval(center: Vector2, half: Vector2, color: Color) -> void:
	var c := center.round()
	var ry := int(half.y)
	for y in range(-ry, ry + 1):
		var f := float(y) / (half.y + 0.5)
		var w := roundf(half.x * sqrt(maxf(1.0 - f * f, 0.0)))
		draw_rect(Rect2(c.x - w, c.y + y, 2 * w + 1, 1), color)
