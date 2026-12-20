@tool
extends RefCounted

## Local card data generator using templates

const CHARACTER_ABILITIES = [
	"Sing: Deal {0} damage to an opponent's character.",
	"Sing: Draw a card. You may discard a card.",
	"Sing: Give a character +{0}/+0 until the end of the turn.",
	"Sing: Create a 1/1 character token.",
	"Sing: Prevent the next {0} damage that would be dealt to you.",
	"Sing: Your characters can't be challenged this turn.",
	"Sing: Look at the top 3 cards of your deck. Put one into your hand.",
	"Sing: Choose a character. Exile it.",
	"Sing: Return a character from your graveyard to your hand.",
]

const SPELL_ABILITIES = [
	"Deal {0} damage to target character.",
	"Draw {0} cards.",
	"Target opponent sacrifices a character.",
	"Destroy all characters with {0} or less power.",
	"Target character gets -{0}/-{0} until the end of the turn.",
	"Create {0} 1/1 tokens.",
	"Exile target card from a graveyard.",
	"Return target card from your graveyard to your hand.",
]

const ITEM_ABILITIES = [
	"Equip: Equipped character has +{0}/+0.",
	"Equip: Equipped character has +0/+{0}.",
	"Equip: When equipped character deals damage, draw a card.",
	"Equip: Whenever equipped character is challenged, gain {0} life.",
	"Equip: Equipped character has ward {0}.",
]

const ENERGY_DESCRIPTIONS = [
	"Use this to cast spells of your color.",
	"Add this to your resources to power stronger cards.",
	"Essential for high-cost abilities.",
	"Fuel for your most powerful magic.",
]

const CHARACTER_TEMPLATES = [
	"{name} stands as a {element} guardian, ready to defend with {stat} resolve.",
	"A {element} {creature}, {name} brings {attribute} power to the battlefield.",
	"{name}, {element} {profession}, channels ancient magic for battle.",
	"Forged in {element} lands, {name} is a mighty {creature}.",
]

const SPELL_TEMPLATES = [
	"Harness {element} magic to {effect}.",
	"Cast this {element} spell to {effect}.",
	"The power of {element} {effect}.",
	"Draw upon {element} forces for {effect}.",
]

const ITEM_TEMPLATES = [
	"Equip your character with this {element} {item} for enhanced {attribute}.",
	"This legendary {element} {item} grants {attribute} to whoever wields it.",
	"A {element} {item} of great {attribute}.",
]

const ELEMENTS = ["fire", "ice", "lightning", "earth", "wind", "light", "shadow", "arcane", "nature", "cosmic"]
const CREATURES = ["dragon", "phoenix", "wolf", "spirit", "golem", "demon", "angel", "wraith", "beast", "creature"]
const PROFESSIONS = ["mage", "warrior", "rogue", "paladin", "druid", "sorcerer", "knight", "ranger", "bard", "sage"]
const ATTRIBUTES = ["power", "defense", "speed", "magic", "wisdom", "cunning", "strength", "grace"]
const ITEMS = ["blade", "staff", "bow", "shield", "amulet", "crystal", "orb", "tome", "artifact", "relic"]
const EFFECTS = ["deal massive damage", "draw extra cards", "weaken enemies", "strengthen allies", "change the tide"]

func generate_description(prompt: String, card_type: int) -> String:
	"""Generate a card description based on type"""
	match card_type:
		0:  # Character
			return _generate_character_description(prompt)
		1:  # Spell
			return _generate_spell_description(prompt)
		2:  # Item
			return _generate_item_description(prompt)
		3:  # Energy
			return _generate_energy_description(prompt)
		4:  # Location
			return _generate_location_description(prompt)
	return ""

func _generate_character_description(prompt: String) -> String:
	var element = ELEMENTS.pick_random()
	var creature = CREATURES.pick_random()
	var profession = PROFESSIONS.pick_random()
	var attribute = ATTRIBUTES.pick_random()
	var template = CHARACTER_TEMPLATES.pick_random()
	
	var base = template.format({
		"element": element,
		"creature": creature,
		"profession": profession,
		"attribute": attribute,
		"stat": ["unwavering", "fierce", "noble", "steadfast"].pick_random(),
		"name": _extract_name_from_prompt(prompt)
	})
	
	# Add ability
	var ability = CHARACTER_ABILITIES.pick_random()
	var damage = randi() % 5 + 1
	base += " " + ability.format([damage])
	
	return base

func _generate_spell_description(prompt: String) -> String:
	var element = ELEMENTS.pick_random()
	var effect = EFFECTS.pick_random()
	var template = SPELL_TEMPLATES.pick_random()
	
	var base = template.format({
		"element": element,
		"effect": effect
	})
	
	# Add ability
	var ability = SPELL_ABILITIES.pick_random()
	var power = randi() % 4 + 1
	base += " " + ability.format([power])
	
	return base

func _generate_item_description(prompt: String) -> String:
	var element = ELEMENTS.pick_random()
	var item = ITEMS.pick_random()
	var attribute = ATTRIBUTES.pick_random()
	var template = ITEM_TEMPLATES.pick_random()
	
	var base = template.format({
		"element": element,
		"item": item,
		"attribute": attribute
	})
	
	# Add ability
	var ability = ITEM_ABILITIES.pick_random()
	var bonus = randi() % 3 + 1
	base += " " + ability.format([bonus])
	
	return base

func _generate_energy_description(prompt: String) -> String:
	return ENERGY_DESCRIPTIONS.pick_random()

func _generate_location_description(prompt: String) -> String:
	var element = ["fire", "water", "earth"].pick_random()
	return "Location — Your %s characters gain +1 power while this location is active." % element

func _extract_name_from_prompt(prompt: String) -> String:
	# Try to extract card name from prompt
	var name_match = prompt.find("Name:")
	if name_match != -1:
		var start = name_match + 5
		var end = prompt.find("\n", start)
		if end == -1:
			end = prompt.length()
		return prompt.substr(start, end - start).strip_edges()
	return "Unknown"
