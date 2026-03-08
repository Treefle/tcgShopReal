@tool
extends EditorPlugin

var dock: Control
var floating_window: Window

func _enter_tree() -> void:
	dock = preload("res://addons/card_art_generator/card_art_dock.tscn").instantiate()
	
	# Create floating window instead of docking
	floating_window = Window.new()
	floating_window.title = "Card Art Generator"
	floating_window.size = Vector2i(900, 1000)
	floating_window.add_child(dock)
	dock.anchors_preset = Control.PRESET_FULL_RECT
	get_tree().root.add_child(floating_window)
	floating_window.popup_centered()

func _exit_tree() -> void:
	if floating_window:
		floating_window.queue_free()
