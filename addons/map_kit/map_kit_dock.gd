@tool
extends VBoxContainer
## The Map Kit dock. Top: tile-layer shortcuts (pick Floor / Decals / Walls to paint, lock them so clicks reach
## props, tidy, bake navigation). Below: every piece, by category, scanned from its folder (a new .tscn in one
## of these folders shows up here by itself). Click a piece: it's added to the open map at the centre of the
## 2D view, selected, ready to drag (Ctrl/Cmd+Z undoes it).

const THUMB_PX := 48
const SNAP := 8.0

var undo_redo: EditorUndoRedoManager
var _status: Label
var _lock_button: CheckButton


func _ready() -> void:
	add_theme_constant_override(&"separation", 4)
	_build()


func _build() -> void:
	for c in get_children():
		c.queue_free()
	var tiles := HFlowContainer.new()
	add_child(tiles)
	for layer: String in ["Floor", "Decals", "Walls"]:
		var b := Button.new()
		b.text = "Paint " + layer
		b.tooltip_text = "Select the %s layer: its tiles open in the TileMap panel below" % layer
		b.pressed.connect(_select_layer.bind(layer))
		tiles.add_child(b)
	_lock_button = CheckButton.new()
	_lock_button.text = "Lock tiles"
	_lock_button.tooltip_text = "Lock Floor / Decals / Walls / Navigation so clicks in the view pick props"
	_lock_button.toggled.connect(_lock_layers)
	tiles.add_child(_lock_button)
	var tools := HFlowContainer.new()
	add_child(tools)
	for t: Array in [["Tidy tiles", &"tidy_tiles"], ["Bake navigation", &"bake_navigation"]]:
		var b := Button.new()
		b.text = t[0]
		b.pressed.connect(_call_level.bind(t[1]))
		tools.add_child(b)
	var guide := Button.new()
	guide.text = "Guide"
	guide.tooltip_text = "Open docs/map_building.md"
	guide.pressed.connect(func() -> void: OS.shell_open(ProjectSettings.globalize_path("res://docs/map_building.md")))
	tools.add_child(guide)
	var refresh := Button.new()
	refresh.text = "↻"
	refresh.tooltip_text = "Rescan the piece folders"
	refresh.pressed.connect(_build)
	tools.add_child(refresh)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD
	_status.text = "Click a piece to add it at the view centre."
	add_child(_status)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for cat: Array in MapKitCatalog.CATEGORIES:
		var scenes := MapKitCatalog.scan(cat[1])
		if scenes.is_empty():
			continue
		var head := Label.new()
		head.text = cat[0]
		head.add_theme_font_size_override(&"font_size", 15)
		list.add_child(head)
		var flow := HFlowContainer.new()
		list.add_child(flow)
		for path: String in scenes:
			flow.add_child(_piece_button(path))


func _piece_button(path: String) -> Button:
	var b := Button.new()
	b.text = path.get_file().get_basename().replace("_", " ")
	b.tooltip_text = path
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.expand_icon = false
	b.custom_minimum_size = Vector2(76, 76)
	var tp := MapKitCatalog.thumb_path(path)
	if ResourceLoader.exists(tp):
		b.icon = load(tp)
	else:
		EditorInterface.get_resource_previewer().queue_resource_preview(path, self, &"_on_preview", b)
	b.pressed.connect(_add_piece.bind(path))
	return b


func _on_preview(_path: String, preview: Texture2D, _thumb: Texture2D, button: Variant) -> void:
	if preview and is_instance_valid(button):
		(button as Button).icon = preview


func _level() -> Node:
	var root := EditorInterface.get_edited_scene_root()
	if root == null or not root.has_node(^"Floor"):
		_status.text = "Open a map first (scenes/park.tscn or scenes/dungeon.tscn)."
		return null
	return root


func _select_layer(layer: String) -> void:
	var root := _level()
	if root and root.has_node(layer):
		EditorInterface.edit_node(root.get_node(layer))
		_status.text = "%s selected: pick tiles in the TileMap panel at the bottom and paint." % layer


func _lock_layers(on: bool) -> void:
	var root := _level()
	if root == null:
		return
	for n in ["Floor", "Decals", "Walls", "Navigation"]:
		if root.has_node(n):
			var node := root.get_node(n)
			if on:
				node.set_meta(&"_edit_lock_", true)
			else:
				node.remove_meta(&"_edit_lock_")
	_status.text = "Tile layers locked: clicks in the view pick props." if on else "Tile layers unlocked."


func _call_level(method: StringName) -> void:
	var root := _level()
	if root and root.has_method(method):
		root.call(method)
		_status.text = "Done: %s." % method.replace("_", " ")


## Owner = the map for the node and (for local rooms) everything inside it that isn't part of another instance.
func _own_all(node: Node, root: Node) -> void:
	node.owner = root
	if node.scene_file_path.is_empty():
		for c in node.get_children():
			_own_all(c, root)


func _room_at(root: Node, p: Vector2) -> Room:
	for r in root.find_children("*", "Room", true, false):
		if (r as Room).contains(p):
			return r as Room
	return null


func _ancestor(n: Node, cls: String, root: Node) -> Node:
	while n != null and n != root:
		var sc: Script = n.get_script()
		if sc and sc.get_global_name() == cls:
			return n
		n = n.get_parent()
	return null


## Centre of the 2D editor view, in the map's coordinates (snapped).
func _view_centre(root: Node2D) -> Vector2:
	var vp := EditorInterface.get_editor_viewport_2d()
	var world := vp.global_canvas_transform.affine_inverse() * (Vector2(vp.size) * 0.5)
	return root.to_local(world).snapped(Vector2(SNAP, SNAP))


func _add_piece(path: String) -> void:
	var root := _level() as Node2D
	if root == null:
		return
	var scene: PackedScene = load(path)
	var node := scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	var parent: Node = null
	var index := -1
	var selected := EditorInterface.get_selection().get_selected_nodes()
	var sel: Node = selected[0] if selected.size() > 0 else null
	if node is CoasterPiece or node is SkyTower:     # ride parts go into the selected ride
		var ride_class := "CoasterTrack" if node is CoasterPiece else "SkyLine"
		parent = _ancestor(sel, ride_class, root)
		if parent == null:
			node.free()
			_status.text = "Select a %s (or one of its parts) first: the new part is added to it." % ride_class
			return
		if sel != parent and sel.get_parent() == parent:
			index = sel.get_index() + 1               # right after the selected part
	elif node is Room:                              # rooms: under Rooms, snapped to whole tiles
		parent = root.get_node_or_null(^"Rooms")
	else:                                           # inside the room under the view centre, if any
		var host := _room_at(root, root.to_global(_view_centre(root)))
		var group := "Doors" if node is Door else ("Spawns" if node is Marker2D else "Props")
		if host:
			parent = host.get_node_or_null(group)
			if parent == null:
				parent = host
		else:
			parent = root.get_node_or_null(group if group != "Doors" else "Props")
	if parent == null:
		parent = root
	node.name = path.get_file().get_basename().to_pascal_case()
	if node is Room:
		node.scene_file_path = ""                     # a local copy: paint it, copy-paste it, no "editable children"
		var at := (parent as Node2D).to_local(root.to_global(_view_centre(root))) if parent is Node2D else _view_centre(root)
		var half := Vector2((node as Room).size_cells * Room.T) * 0.5
		(node as Node2D).position = (at - half).snapped(Vector2(Room.T, Room.T))
	elif not (node is CoasterPiece):                 # the track places its pieces itself
		var at := (parent as Node2D).to_local(root.to_global(_view_centre(root))) if parent is Node2D else _view_centre(root)
		(node as Node2D).position = at.snapped(Vector2(SNAP, SNAP))
	undo_redo.create_action("Map Kit: add %s" % node.name)
	undo_redo.add_do_method(parent, &"add_child", node, true)
	if index >= 0:
		undo_redo.add_do_method(parent, &"move_child", node, index)
	undo_redo.add_do_method(self, &"_own_all", node, root)
	undo_redo.add_do_reference(node)
	undo_redo.add_undo_method(parent, &"remove_child", node)
	undo_redo.commit_action()
	var s := EditorInterface.get_selection()
	s.clear()
	s.add_node(node)
	_status.text = "Added %s to %s. Drag it into place (W = move tool)." % [node.name, parent.name]
