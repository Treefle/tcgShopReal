@tool
extends Resource
class_name CardData

## Card rarity levels (Pokemon TCG inspired)
enum Rarity {
	COMMON,
	UNCOMMON,
	RARE,
	DOUBLE_RARE,
	ART_RARE,
	SECRET_RARE,
	SECRET_ART_RARE,
	HOLO_RARE = DOUBLE_RARE,
	ULTRA_RARE = ART_RARE
}

## Card types (can be expanded)
enum CardType {
	CHARACTER,
	SPELL,
	ITEM,
	ENERGY
}

## Core card properties
@export var card_name: String = ""
@export var card_id: String = ""
@export_multiline var description: String = ""
@export var card_type: CardType = CardType.CHARACTER
@export var rarity: Rarity = Rarity.COMMON

## Character stats (for character cards)
@export var hp: int = 0
@export var attack: int = 0
@export var defense: int = 0
@export var energy_cost: int = 0

## Visual properties
@export var card_art: Texture2D
@export var background_color: Color = Color.WHITE
@export var frame_color: Color = Color.GOLD

## Pricing
@export var price: int = 1

## Set information
@export var set_name: String = "Base Set"
@export var set_number: String = "001"
@export var is_foil: bool = false

func get_rarity_name() -> String:
	match rarity:
		Rarity.COMMON:
			return "Common"
		Rarity.UNCOMMON:
			return "Uncommon"
		Rarity.RARE:
			return "Rare"
		Rarity.DOUBLE_RARE:
			return "Double Rare"
		Rarity.ART_RARE:
			return "Art Rare"
		Rarity.SECRET_RARE:
			return "Secret Rare"
		Rarity.SECRET_ART_RARE:
			return "Secret Art Rare"
	return "Unknown"

func get_type_name() -> String:
	match card_type:
		CardType.CHARACTER:
			return "Character"
		CardType.SPELL:
			return "Spell"
		CardType.ITEM:
			return "Item"
		CardType.ENERGY:
			return "Energy"
	return "Unknown"
