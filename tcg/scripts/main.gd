extends Control

@onready var card_container: HBoxContainer = $VBoxContainer/ScrollContainer/CardContainer
@onready var open_pack_button: Button = $VBoxContainer/OpenPackButton
@onready var info_label: Label = $VBoxContainer/InfoLabel

var booster_pack: BoosterPack
var card_scene = preload("res://scenes/card.tscn")

func _ready() -> void:
	# Create booster pack system
	booster_pack = BoosterPack.new()
	add_child(booster_pack)
	
	# Load all cards from the resources directory
	booster_pack.load_cards_from_directory("res://resources/cards")
	
	# Connect button
	open_pack_button.pressed.connect(_on_open_pack_pressed)
	
	update_info_label("Click 'Open Booster Pack' to start!")

func _on_open_pack_pressed() -> void:
	# Clear previous cards
	for child in card_container.get_children():
		child.queue_free()
	
	# Open a new pack
	var cards = booster_pack.open_pack()
	
	if cards.size() == 0:
		update_info_label("No cards available! Make sure cards are loaded.")
		return
	
	# Display the cards
	for card_data in cards:
		var card_instance = card_scene.instantiate()
		card_container.add_child(card_instance)
		card_instance.card_data = card_data
	
	# Show pack summary
	var rarity_counts = count_rarities(cards)
	var summary = "Pack opened! Contents: "
	for rarity in rarity_counts:
		if rarity_counts[rarity] > 0:
			summary += "%s x%d, " % [rarity, rarity_counts[rarity]]
	summary = summary.trim_suffix(", ")
	update_info_label(summary)

func count_rarities(cards: Array[CardData]) -> Dictionary:
	var counts = {
		"Common": 0,
		"Uncommon": 0,
		"Rare": 0,
		"Double Rare": 0,
		"Art Rare": 0,
		"Secret Rare": 0,
		"Secret Art Rare": 0
	}
	
	for card in cards:
		var rarity_name = card.get_rarity_name()
		if not counts.has(rarity_name):
			counts[rarity_name] = 0
		counts[rarity_name] += 1
	
	return counts

func update_info_label(text: String) -> void:
	info_label.text = text
