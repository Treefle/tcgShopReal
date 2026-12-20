@tool
extends RefCounted

## Local card data generator using templates

## Ability templates use the allowed trigger and effect list (DESIGN.md §21).
const CHARACTER_ABILITIES = [
	"On play: Deal {0} damage to opponent's hero.",
	"On play: Draw a card.",
	"On play: Give a character +{0}/+0 until end of turn.",
	"On play: Create a 1/1 token.",
	"On play: Gain {0} life.",
	"On play: Return a card from your discard pile to your hand.",
	"On play: Reduce the cost of your next spell by 1.",
	"On attack: Deal {0} damage to target character.",
	"On attack: Paralyze target character.",
	"At end of turn: Draw a card if you control a character.",
	"Whenever an opponent's character enters: Deal {0} damage to that character.",
	"Whenever an opponent plays a spell: Deal {0} damage to opponent's hero.",
	"Put a counter on this card.",
]

const SPELL_ABILITIES = [
	"Deal {0} damage to target character.",
	"Draw {0} cards.",
	"Gain {0} life.",
	"Give a character +{0}/+{0} until end of turn.",
	"Create {0} 1/1 tokens.",
	"Return a card from your discard pile to your hand.",
	"Paralyze target character.",
]

const ITEM_ABILITIES = [
	"Ward.",
	"Taunt.",
	"Fortify.",
	"Lifelink.",
	"Put a counter on this card.",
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
