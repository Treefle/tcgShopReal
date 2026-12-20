extends CanvasLayer
class_name PackOpeningUI

signal cards_collected

@onready var card_container: HBoxContainer = $UIPanel/MarginContainer/HBoxContainer/ScrollContainer/CardContainer
@onready var inventory_bag: Panel = $UIPanel/MarginContainer/HBoxContainer/InventoryBag
@onready var prompt_label: Label = $PromptLabel
@onready var scroll_container: ScrollContainer = $UIPanel/MarginContainer/HBoxContainer/ScrollContainer

var card_scene = preload("res://scenes/card.tscn")
var displayed_cards: Array[CardData] = []
var cards_to_collect: Array[Control] = []
var is_ready_to_collect := false
var previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED

const PACK_CARD_BASE_SIZE := Vector2(200, 320)
const PACK_CARD_FINAL_SCALE := 0.22
const PACK_CARD_HOVER_SCALE := 1.25
const PACK_CARD_SLOT_SIZE := Vector2(50, 80)
const PACK_ROW_SIDE_PADDING := 6.0
const PACK_CARD_VERTICAL_OFFSET := -10.0

func _ready() -> void:
	hide()
	prompt_label.visible = false
	# Reset card separation
	if card_container:
		card_container.add_theme_constant_override("separation", 8)
	if scroll_container:
		scroll_container.clip_contents = false

func show_pack_contents(cards: Array[CardData]) -> void:
	# Clear previous cards
	for child in card_container.get_children():
		child.queue_free()
	
	displayed_cards = cards
	cards_to_collect.clear()
	is_ready_to_collect = false
	
	if cards.is_empty():
		hide()
		return
	
	# Display the cards with animation
	previous_mouse_mode = Input.get_mouse_mode()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	show()
	var left_spacer := Control.new()
	left_spacer.custom_minimum_size = Vector2(PACK_ROW_SIDE_PADDING, 1)
	card_container.add_child(left_spacer)
	var delay := 0.0
	for card_data in cards:
		# Create a margin container to constrain the card's layout space
		var margin_container = MarginContainer.new()
		card_container.add_child(margin_container)
		margin_container.custom_minimum_size = PACK_CARD_SLOT_SIZE
		margin_container.clip_contents = false
		margin_container.mouse_filter = Control.MOUSE_FILTER_STOP
		margin_container.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		margin_container.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		
		var card_instance = card_scene.instantiate() as Card
		margin_container.add_child(card_instance)
		card_instance.card_data = card_data
		card_instance.hover_enabled = true
		card_instance.hover_magnification = 1.6
		card_instance.base_display_scale = 0.0
		card_instance.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin_container.mouse_entered.connect(func() -> void:
			margin_container.z_index = 100
			card_instance.is_hovered = true
			card_instance.target_scale = card_instance.hover_magnification
		)
		margin_container.mouse_exited.connect(func() -> void:
			margin_container.z_index = 0
			card_instance.is_hovered = false
			card_instance.target_scale = 1.0
		)
		# Position card in the center of the container - offset by half of scaled size difference
		card_instance.position = (PACK_CARD_SLOT_SIZE - PACK_CARD_BASE_SIZE) * 0.5
		card_instance.position.y += PACK_CARD_VERTICAL_OFFSET
		card_instance.pivot_offset = card_instance.size / 2
		# Start small and animate in
		card_instance.modulate.a = 0.0
		cards_to_collect.append(card_instance)
		
		# Animate card appearing to final pack scale (40x64 visual in 44x70 slot)
		var tween = create_tween()
		tween.tween_property(card_instance, "base_display_scale", PACK_CARD_FINAL_SCALE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(delay)
		tween.parallel().tween_property(card_instance, "modulate:a", 1.0, 0.3).set_delay(delay)
		delay += 0.08

	var right_spacer := Control.new()
	right_spacer.custom_minimum_size = Vector2(PACK_ROW_SIDE_PADDING, 1)
	card_container.add_child(right_spacer)
	
	# After all cards appear, show prompt
	await get_tree().create_timer(delay + 0.5).timeout
	is_ready_to_collect = true
	_show_prompt()

func _show_prompt() -> void:
	if prompt_label:
		prompt_label.text = "[F or Click to collect cards into inventory]"
		prompt_label.visible = true
		prompt_label.modulate.a = 0.0
		var tween = create_tween()
		tween.tween_property(prompt_label, "modulate:a", 1.0, 0.3)

func _unhandled_input(event: InputEvent) -> void:
	if not is_ready_to_collect or cards_to_collect.is_empty():
		return
	
	if event.is_action_pressed("open_product") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		_collect_all_cards()

func _collect_all_cards() -> void:
	if not is_ready_to_collect:
		return
	
	if not displayed_cards.is_empty():
		GameStats.record_cards_collected(displayed_cards)
	
	is_ready_to_collect = false
	prompt_label.visible = false
	
	# Animate each card flying to the bag
	var delay := 0.0
	for card in cards_to_collect:
		if is_instance_valid(card):
			_animate_card_to_bag(card, delay)
			delay += 0.06
	
	# After all cards are collected, hide the UI
	await get_tree().create_timer(delay + 0.8).timeout
	cards_collected.emit()
	hide()
	
	# Clear cards
	for child in card_container.get_children():
		child.queue_free()
	cards_to_collect.clear()
	displayed_cards.clear()
	Input.set_mouse_mode(previous_mouse_mode)

func _animate_card_to_bag(card: Control, delay: float) -> void:
	if not is_instance_valid(card) or not inventory_bag:
		return
	
	await get_tree().create_timer(delay).timeout
	
	# Check again after delay - card might have been freed
	if not is_instance_valid(card) or not inventory_bag:
		return
	
	# Pulse the bag
	_pulse_bag()
	
	# Get card's global position
	var bag_center = inventory_bag.global_position + inventory_bag.size / 2
	
	# Animate to bag
	var tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(card, "global_position", bag_center, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	if card is Card:
		tween.tween_property(card, "base_display_scale", 0.0, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	else:
		tween.tween_property(card, "scale", Vector2.ZERO, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(card, "rotation", randf_range(-PI, PI), 0.4)
	tween.tween_property(card, "modulate:a", 0.0, 0.3).set_delay(0.1)

func _pulse_bag() -> void:
	if not inventory_bag:
		return
	
	var tween = create_tween()
	tween.tween_property(inventory_bag, "scale", Vector2.ONE * 1.15, 0.1).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(inventory_bag, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
