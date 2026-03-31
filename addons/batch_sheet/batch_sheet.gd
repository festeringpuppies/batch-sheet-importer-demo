@tool
extends EditorPlugin

const MainPanel := preload("res://addons/batch_sheet/bsi_gui.tscn")

var main_panel_instance:Node

func _enter_tree() -> void:
	main_panel_instance = MainPanel.instantiate()
	# Add the main panel to the editor's main viewport.
	EditorInterface.get_editor_main_screen().add_child(main_panel_instance)
	# Hide the main panel. Very much required.
	_make_visible(false)


func _exit_tree() -> void:
	if main_panel_instance:
		main_panel_instance.queue_free()


func _has_main_screen() -> bool:
	return true


func _make_visible(visible) -> void:
	if main_panel_instance:
		main_panel_instance.visible = visible


func _get_plugin_name() -> String:
	return "BSI"


func _get_plugin_icon():
	return load("res://addons/batch_sheet/bsi_logo.svg")
