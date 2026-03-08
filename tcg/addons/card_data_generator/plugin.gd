@tool
extends EditorPlugin

var card_data_dock: Control
var floating_window: Window

func _enter_tree() -> void:
	card_data_dock = preload("res://addons/card_data_generator/card_data_dock.tscn").instantiate()
	
	# Create floating window instead of docking
	floating_window = Window.new()
	floating_window.title = "Card Data Generator"
	floating_window.size = Vector2i(1200, 800)
	floating_window.add_child(card_data_dock)
	card_data_dock.anchors_preset = Control.PRESET_FULL_RECT
	get_tree().root.add_child(floating_window)
	floating_window.popup_centered()

func _exit_tree() -> void:
	if floating_window:
		floating_window.queue_free()
