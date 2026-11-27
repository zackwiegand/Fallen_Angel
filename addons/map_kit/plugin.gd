@tool
extends EditorPlugin
## Map Kit: a dock with every placeable map piece (click = add to the open map at the view centre) and
## shortcuts for painting tiles. See docs/map_building.md.

var dock: Control


func _enter_tree() -> void:
	dock = preload("res://addons/map_kit/map_kit_dock.gd").new()
	dock.name = "Map Kit"
	dock.undo_redo = get_undo_redo()
	add_control_to_dock(DOCK_SLOT_RIGHT_UL, dock)


func _exit_tree() -> void:
	if dock:
		remove_control_from_docks(dock)
		dock.queue_free()
