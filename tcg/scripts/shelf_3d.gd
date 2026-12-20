extends Node3D
class_name Shelf3D

var slots: Array[ShelfSlot3D] = []

const STAGGER_DELAY := 0.07
var hovered := false

@onready var summary_label: Label3D = $SummaryLabel

func _ready() -> void:
	add_to_group("buildable")
	slots.clear()
	_collect_slots(self)

func set_hovered(active: bool) -> void:
	hovered = active
	for slot in slots:
		slot.set_hovered(active)
	_update_summary()

func get_card_count() -> int:
	var count := 0
	for slot in slots:
		if slot.is_occupied():
			count += 1
	return count

func is_full() -> bool:
	if slots.is_empty():
		return false
	for slot in slots:
		if not slot.is_occupied():
			return false
	return true

func get_ordered_cards() -> Array[CardData]:
	var cards: Array[CardData] = []
	for slot in _get_ordered_slots():
		var card = slot.peek_card_data()
		if card:
			cards.append(card)
	return cards

func get_filled_slots() -> Array[ShelfSlot3D]:
	var filled: Array[ShelfSlot3D] = []
	for slot in _get_ordered_slots():
		if slot.is_occupied():
			filled.append(slot)
	return filled

func get_interaction_position() -> Vector3:
	return global_transform.origin + global_transform.basis.z * 1.1

func _update_summary() -> void:
	# Summary label disabled
	if summary_label:
		summary_label.visible = false

func fill_from_inventory(inventory: Inventory3D, card_scene: PackedScene, spawn_transform: Transform3D, parent: Node) -> void:
	if inventory == null or card_scene == null or parent == null:
		return

	# Preload product scenes
	var booster_box_scene = preload("res://scenes/booster_box_3d.tscn")
	var booster_pack_scene = preload("res://scenes/booster_pack_3d.tscn")

	var step := 0
	for slot in _get_ordered_slots():
		if slot.is_occupied():
			continue
		var card_data = inventory.pop_next_card()
		if card_data == null:
			return
		
		var item_instance: Node3D = null
		
		# Check if this is a booster product and use the right scene
		if inventory.is_booster_box(card_data):
			item_instance = booster_box_scene.instantiate() as BoosterBox3D
			if item_instance:
				item_instance.set_card_data(card_data)
		elif inventory.is_booster_pack(card_data):
			item_instance = booster_pack_scene.instantiate() as BoosterPack3D
			if item_instance:
				item_instance.set_card_data(card_data)
		else:
			# Regular card
			item_instance = card_scene.instantiate() as Card3D
			if item_instance:
				item_instance.set_card_data(_instance_card(card_data))
		
		if item_instance:
			parent.add_child(item_instance)
			item_instance.global_transform = spawn_transform
			slot.place_card(item_instance, float(step) * STAGGER_DELAY)
			step += 1

## Carried products go onto the shelf, one per empty slot, staggered.
func fill_from_carry(carry: CarryStack, card_scene: PackedScene, spawn_transform: Transform3D, parent: Node) -> void:
	if carry == null or card_scene == null or parent == null:
		return
	var step := 0
	for slot in _get_ordered_slots():
		if carry.is_empty():
			break
		if slot.is_occupied():
			continue
		var card_data := carry.pop()
		var item_instance := _make_item(card_data, card_scene)
		if item_instance == null:
			continue
		parent.add_child(item_instance)
		item_instance.global_transform = spawn_transform
		slot.place_card(item_instance, float(step) * STAGGER_DELAY)
		step += 1

func _make_item(card_data: CardData, card_scene: PackedScene) -> Node3D:
	if card_data.card_id == Inventory3D.PRODUCT_BOOSTER_BOX_ID:
		var box := preload("res://scenes/booster_box_3d.tscn").instantiate() as BoosterBox3D
		if box:
			box.set_card_data(card_data)
		return box
	if card_data.card_id == Inventory3D.PRODUCT_BOOSTER_PACK_ID:
		var pack := preload("res://scenes/booster_pack_3d.tscn").instantiate() as BoosterPack3D
		if pack:
			pack.set_card_data(card_data)
		return pack
	var card := card_scene.instantiate() as Card3D
	if card:
		card.set_card_data(_instance_card(card_data))
	return card

## Gives a stocked card its own copy with a hidden condition score (DESIGN.md §3).
## The shared resource is never mutated.
func _instance_card(card_data: CardData) -> CardData:
	if card_data == null or card_data.condition_score > 0:
		return card_data
	var copy := card_data.duplicate() as CardData
	copy.condition_score = randi_range(1, 100)
	return copy

## Unloads shelf stock into inventory, one slot at a time, staggered.
func collect_all(inventory: Inventory3D) -> void:
	if inventory == null:
		return
	var step := 0
	for slot in _get_ordered_slots():
		if not slot.is_occupied():
			continue
		if not inventory.can_add():
			return
		var card_data := slot.take_card_animated(float(step) * STAGGER_DELAY)
		if card_data:
			inventory.add_card(card_data)
			step += 1

func _get_ordered_slots() -> Array[ShelfSlot3D]:
	var ordered: Array[ShelfSlot3D] = slots.duplicate()
	ordered.sort_custom(Callable(self, "_sort_slots"))
	return ordered

func _sort_slots(a: ShelfSlot3D, b: ShelfSlot3D) -> bool:
	if a.position.y == b.position.y:
		return a.position.x < b.position.x
	return a.position.y > b.position.y

func _collect_slots(node: Node) -> void:
	for child in node.get_children():
		if child is ShelfSlot3D:
			slots.append(child)
		_collect_slots(child)
