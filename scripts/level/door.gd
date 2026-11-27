@tool
class_name Door
extends StaticBody2D
## A doorway in a room's wall gap (Gungeon-style). Its node sits on the centre of the gap's blocking row
## (the wall base for north / south, the side column for east / west); `width_cells` wide.
##   open     nothing blocks (the default)
##   closed   bars drop and block while the room's enemies are alive (Room.lock_doors)
##   sealed   no floor lies beyond the gap (no corridor attached): stays shut for good, so unused doors in a
##            room template simply act as wall. Attach a corridor and the door works.
## PLACEHOLDER ART: the bars are drawn here until a 3D door model is approved.

const T := 16

@export_enum("north", "south", "east", "west") var side := "north":
	set(v):
		side = v
		_layout()
@export_range(1, 8) var width_cells := 3:
	set(v):
		width_cells = v
		_layout()

var closed := false
var sealed := false
var _drop := 0.0                 # 0 = bars up (open), 1 = down (closed)
var _shape: CollisionShape2D


func _ready() -> void:
	if _shape == null:
		_shape = CollisionShape2D.new()
		_shape.shape = RectangleShape2D.new()
		_shape.disabled = true               # open while the level bakes its navigation
		add_child(_shape, false, Node.INTERNAL_MODE_FRONT)
	_layout()
	_apply()


func _layout() -> void:
	if _shape == null:
		return
	var across := side == "north" or side == "south"
	(_shape.shape as RectangleShape2D).size = Vector2(width_cells * T, T) if across else Vector2(T, width_cells * T)
	queue_redraw()


## Close / open (animated). Sealed doors stay closed.
func set_closed(v: bool) -> void:
	closed = v or sealed
	_apply()


func _apply() -> void:
	if _shape:
		_shape.set_deferred(&"disabled", not (closed or sealed) or Engine.is_editor_hint())
	set_process(true)


## Sealed unless some Floor tile (another room's / corridor's / the map's) lies just past the room's edge
## in front of this gap.
func check_sealed(level: Node) -> void:
	var room := _room()
	var p := global_position
	if room:
		var r := room.rect()
		match side:
			"north": p.y = r.position.y - T / 2.0
			"south": p.y = r.end.y + T / 2.0
			"east": p.x = r.end.x + T / 2.0
			"west": p.x = r.position.x - T / 2.0
	var attached := false
	for layer in level.find_children("Floor", "TileMapLayer", true, false):
		var l := layer as TileMapLayer
		if room and l.get_parent() == room:
			continue
		if l.get_cell_source_id(l.local_to_map(l.to_local(p))) != -1:
			attached = true
			break
	sealed = not attached
	set_closed(closed)


func _room() -> Room:
	var n := get_parent()
	while n and not n is Room:
		n = n.get_parent()
	return n as Room


func _process(delta: float) -> void:
	var want := 1.0 if (closed or sealed) and not Engine.is_editor_hint() else 0.0
	if Engine.is_editor_hint():
		want = 0.35                      # editor: show half-dropped bars so doors are easy to spot
	var before := _drop
	_drop = move_toward(_drop, want, delta * 7.0)
	if _drop != before or Engine.is_editor_hint():
		queue_redraw()
	if _drop == want and not Engine.is_editor_hint():
		set_process(false)


func _draw() -> void:
	if _drop <= 0.0:
		return
	var iron := Color("2a2730")
	var lit := Color("6c6874")
	var tip := Color("b89a4a")
	var w := width_cells * T
	if side == "north" or side == "south":
		var tall := (4 if side == "north" else 2) * T        # the wall face height above the base
		var h := int(tall * _drop)
		var top := T / 2 - h
		for x in range(-w / 2 + 2, w / 2 - 1, 5):            # bars
			draw_rect(Rect2(x, top, 2, h), iron)
			draw_rect(Rect2(x, top, 1, h), lit)
			draw_rect(Rect2(x, top + h - 2, 2, 2), tip)
		for y in [top + 3, top + h / 2]:                     # cross rails
			draw_rect(Rect2(-w / 2, y, w, 2), iron)
			draw_rect(Rect2(-w / 2, y, w, 1), lit)
	else:                                                    # side door: the bars seen edge-on
		var h := int(w * _drop)
		draw_rect(Rect2(-2, -w / 2, 4, h), iron)
		draw_rect(Rect2(-2, -w / 2, 1, h), lit)
		for y in range(-w / 2, -w / 2 + h, 6):
			draw_rect(Rect2(-3, y, 6, 2), tip)
