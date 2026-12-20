class_name ShopTerminalUI
extends CanvasLayer

## Supply terminal screen: unlock tiers and order stock for next morning's delivery.
## Pauses the game while open (the parent handles pausing and mouse mode).

signal unlock_requested(tier: int)
signal order_requested(item_id: String)
signal closed

var _list: VBoxContainer
var _cash_label: Label


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(580, 520)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)

	var title := Label.new()
	title.text = "SUPPLY TERMINAL"
	title.add_theme_font_size_override("font_size", 26)
	vb.add_child(title)

	_cash_label = Label.new()
	vb.add_child(_cash_label)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(540, 380)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)

	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)

	var close_btn := Button.new()
	close_btn.text = "Close (Esc)"
	close_btn.pressed.connect(_on_close_pressed)
	vb.add_child(close_btn)


func show_with(data: Dictionary) -> void:
	refresh(data)
	visible = true


func refresh(data: Dictionary) -> void:
	var cash: int = int(data["cash"])
	var unlocked: int = int(data["unlocked_tier"])
	_cash_label.text = "Cash: $%d    Unlocked tier: %d" % [cash, unlocked]

	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()

	var unlock_cost: int = int(data["unlock_cost"])
	if unlock_cost > 0:
		var next_tier: int = unlocked + 1
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.text = "Unlock tier %d: more fixtures and decor" % next_tier
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)
		var btn := Button.new()
		btn.text = "Unlock $%d" % unlock_cost
		btn.disabled = cash < unlock_cost
		btn.pressed.connect(func() -> void: unlock_requested.emit(next_tier))
		row.add_child(btn)
		_list.add_child(row)

	for item in data["items"]:
		var item_id: String = item["id"]
		var tier: int = int(item["tier"])
		var price: int = int(item["price"])
		var locked: bool = tier > unlocked

		var row2 := HBoxContainer.new()
		var name_lbl := Label.new()
		name_lbl.text = str(item["name"])
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row2.add_child(name_lbl)

		var status := Label.new()
		if locked:
			status.text = "Locked (tier %d)" % tier
		else:
			status.text = "Stock %d  |  arriving tomorrow %d" % [int(item["owned"]), int(item["pending"])]
		row2.add_child(status)

		var order_btn := Button.new()
		order_btn.text = "Order $%d" % price
		order_btn.disabled = locked or cash < price
		order_btn.pressed.connect(func() -> void: order_requested.emit(item_id))
		row2.add_child(order_btn)
		_list.add_child(row2)


func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_on_close_pressed()
		get_viewport().set_input_as_handled()


func _on_close_pressed() -> void:
	visible = false
	closed.emit()
