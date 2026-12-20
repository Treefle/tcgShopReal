extends CanvasLayer
class_name CarryHUD

## Corner readout: set name and how many products the player is carrying.

var panel: PanelContainer
var title_label: Label
var count_label: Label

func _ready() -> void:
	layer = 5
	panel = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -280.0
	panel.offset_right = -16.0
	panel.offset_top = 16.0
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	panel.add_child(box)

	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 16)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(title_label)

	count_label = Label.new()
	count_label.add_theme_font_size_override("font_size", 28)
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(count_label)

	panel.visible = false

## Shows the set and count, or hides the panel when empty.
func show_stack(set_name: String, count: int, max_count: int) -> void:
	if count <= 0:
		panel.visible = false
		return
	panel.visible = true
	title_label.text = set_name.to_upper()
	count_label.text = "x%d / %d" % [count, max_count]
