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
	ENERGY,
	LOCATION
}

enum Element {
	NEUTRAL,
	FIRE,
	WATER,
	EARTH
}

## Core card properties
@export var card_name: String = ""
@export var card_id: String = ""
@export_multiline var description: String = ""
@export var card_type: CardType = CardType.CHARACTER
@export var rarity: Rarity = Rarity.COMMON
@export var element: Element = Element.NEUTRAL
@export var can_be_inked: bool = true

## Character stats (for character cards)
@export var hp: int = 0
@export var attack: int = 0
@export var defense: int = 0
@export var energy_cost: int = 0
@export var location_power_bonus: int = 0
@export var duel_text: String = ""

## Visual properties
@export var card_art: Texture2D
@export var background_color: Color = Color.WHITE
@export var frame_color: Color = Color.GOLD

## Pricing
@export var price: int = 1

## Per-instance condition (DESIGN.md §3). 0 = unassigned; set when a card is stocked.
@export var condition_score: int = 0
## Grade on a CGA slab, 1–10 in half steps. 0 = ungraded.
@export var grade: float = 0.0
## Written condition band chosen by the player on the sticker. -1 = not yet assessed.
@export var written_band: int = -1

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
		CardType.LOCATION:
			return "Location"
	return "Unknown"

func get_element_name() -> String:
	match element:
		Element.FIRE:
			return "Fire"
		Element.WATER:
			return "Water"
		Element.EARTH:
			return "Earth"
	return "Neutral"

static func element_from_string(element_name: String) -> Element:
	match element_name.to_lower():
		"fire":
			return Element.FIRE
		"water":
			return Element.WATER
		"earth":
			return Element.EARTH
		_:
			return Element.NEUTRAL

static func get_elemental_bonus(attack_element: Element, defend_element: Element) -> int:
	if attack_element == Element.NEUTRAL or defend_element == Element.NEUTRAL:
		return 0

	if (attack_element == Element.FIRE and defend_element == Element.EARTH) \
	or (attack_element == Element.EARTH and defend_element == Element.WATER) \
	or (attack_element == Element.WATER and defend_element == Element.FIRE):
		return 1

	if (attack_element == Element.EARTH and defend_element == Element.FIRE) \
	or (attack_element == Element.WATER and defend_element == Element.EARTH) \
	or (attack_element == Element.FIRE and defend_element == Element.WATER):
		return -1

	return 0
