extends Node
class_name Inventory3D

@export var cards_path := "res://resources/cards"
@export var max_capacity := 1000
@export var fill_on_start := true
@export var starting_booster_packs := 6
@export var starting_booster_boxes := 2
@export var booster_pack_price := 5
## Bulk discount on a box, compared with buying its packs one by one.
@export_range(0.0, 1.0, 0.01) var booster_box_discount := 0.05

var cards: Array[CardData] = []
var card_pool: Array[CardData] = []

const PRODUCT_BOOSTER_PACK_ID := "product_booster_pack"
const PRODUCT_BOOSTER_BOX_ID := "product_booster_box"
const BOOSTER_BOX_PACK_COUNT := 20 # DESIGN.md §25

func _ready() -> void:
	_load_cards(cards_path)
	card_pool.shuffle()
	cards.clear()

	if fill_on_start:
		_fill_with_starting_inventory()
	else:
		_add_starting_products()

func _load_cards(directory_path: String) -> void:
	var dir = DirAccess.open(directory_path)
	if not dir:
		push_error("Failed to open cards directory: " + directory_path)
		return

	dir.list_dir_begin()
	var file_name = dir.get_next()
	while file_name != "":
		# Exported builds list each card as "name.tres.remap".
		var resource_name = file_name.trim_suffix(".remap")
		if not dir.current_is_dir() and resource_name.ends_with(".tres"):
			var card_path = directory_path + "/" + resource_name
			var card = load(card_path) as CardData
			if card:
				card_pool.append(card)
		file_name = dir.get_next()
	dir.list_dir_end()

func pop_next_card() -> CardData:
	if cards.is_empty():
		return null
	return cards.pop_front()

func pop_next_openable_product() -> CardData:
	for i in range(cards.size()):
		var card = cards[i]
		if is_booster_pack(card) or is_booster_box(card):
			cards.remove_at(i)
			return card
	return null

## Pops the first booster pack or box matching set_name ("" matches any set).
func pop_product_for_set(set_name: String) -> CardData:
	for i in range(cards.size()):
		var card = cards[i]
		var is_product := is_booster_pack(card) or is_booster_box(card)
		if is_product and (set_name == "" or card.set_name == set_name):
			cards.remove_at(i)
			return card
	return null

## Removes and returns the first graded single (not a product), or null.
func take_graded_card() -> CardData:
	for i in range(cards.size()):
		var c := cards[i]
		if c.grade > 0.0 and not is_booster_pack(c) and not is_booster_box(c):
			cards.remove_at(i)
			return c
	return null

func add_card(card: CardData) -> bool:
	if card == null:
		return false
	if not can_add():
		return false
	cards.append(card)
	return true

func can_add() -> bool:
	return cards.size() < max_capacity

func free_space() -> int:
	return max_capacity - cards.size()

func remaining_count() -> int:
	return cards.size()

func add_cards(new_cards: Array[CardData]) -> int:
	var added := 0
	for card in new_cards:
		if not can_add():
			break
		if add_card(card):
			added += 1
	return added

func add_booster_pack_products(count: int) -> int:
	var added := 0
	for i in range(max(count, 0)):
		if not can_add():
			break
		if add_card(_create_booster_pack_product()):
			added += 1
	return added

func is_booster_pack(card: CardData) -> bool:
	return card != null and card.card_id == PRODUCT_BOOSTER_PACK_ID

func is_booster_box(card: CardData) -> bool:
	return card != null and card.card_id == PRODUCT_BOOSTER_BOX_ID

func _fill_with_starting_inventory() -> void:
	var reserved_product_slots: int = starting_booster_packs + starting_booster_boxes
	var card_slots: int = max(max_capacity - reserved_product_slots, 0)
	if card_pool.is_empty():
		_add_starting_products()
		return

	var target_card_count: int = min(card_slots, card_pool.size())
	for i in range(target_card_count):
		cards.append(card_pool[i])

	_add_starting_products()

func _add_starting_products() -> void:
	for i in range(max(starting_booster_boxes, 0)):
		if not can_add():
			return
		cards.append(_create_booster_box_product())
	for i in range(max(starting_booster_packs, 0)):
		if not can_add():
			return
		cards.append(_create_booster_pack_product())

func _create_booster_pack_product() -> CardData:
	var product := CardData.new()
	product.card_name = "Booster Pack"
	product.card_id = PRODUCT_BOOSTER_PACK_ID
	product.description = "Open to pull 10 cards. Rare pulls are usually toward the back of the pack."
	product.card_type = CardData.CardType.ITEM
	product.rarity = CardData.Rarity.UNCOMMON
	product.price = booster_pack_price
	product.set_name = "Store Product"
	product.set_number = "PK"
	return product

func _create_booster_box_product() -> CardData:
	var product := CardData.new()
	product.card_name = "Booster Box"
	product.card_id = PRODUCT_BOOSTER_BOX_ID
	product.description = "Contains %d booster packs. Open again to open packs into cards." % BOOSTER_BOX_PACK_COUNT
	product.card_type = CardData.CardType.ITEM
	product.rarity = CardData.Rarity.RARE
	product.price = roundi(booster_pack_price * BOOSTER_BOX_PACK_COUNT * (1.0 - booster_box_discount))
	product.set_name = "Store Product"
	product.set_number = "BX"
	return product
