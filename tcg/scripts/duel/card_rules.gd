extends RefCounted
class_name CardRules

## Reads a card's rules text (DESIGN.md §20, §21, §39.3) into keywords and
## triggered abilities the duel engine can run.
##
## Text format: keywords first ("Taunt. Fortify."), then "Trigger: Effect."
## A sentence with no trigger belongs to the last trigger seen. On spells and
## items a sentence with no trigger at all is an On play effect (§39.3).

const KEYWORDS := ["Taunt", "Haste", "Ward", "Lifelink", "Fortify"]

const TRIGGER_ON_PLAY := "on_play"
const TRIGGER_ON_ATTACK := "on_attack"
const TRIGGER_END_OF_TURN := "end_of_turn"
const TRIGGER_ENEMY_ENTERS := "enemy_enters"
const TRIGGER_ENEMY_SPELL := "enemy_spell"
const TRIGGER_DIES := "dies"

const TRIGGER_PREFIXES := {
	"On play": TRIGGER_ON_PLAY,
	"On attack": TRIGGER_ON_ATTACK,
	"At end of turn": TRIGGER_END_OF_TURN,
	"Whenever an opponent's character enters": TRIGGER_ENEMY_ENTERS,
	"Whenever an opponent plays a spell": TRIGGER_ENEMY_SPELL,
	"When this dies": TRIGGER_DIES,
}

## Effect kinds. "target" effects share one chosen target per card (§39.6 #4);
## "ally" effects ("Give a character ...") share one chosen character per card.
const HERO_DAMAGE := "hero_damage"
const TARGET_DAMAGE := "target_damage"
const ENTERING_DAMAGE := "entering_damage"
const PARALYZE := "paralyze"
const DRAW := "draw"
const GAIN_LIFE := "gain_life"
const BUFF_TEMP := "buff_temp"
const BUFF_PERMANENT := "buff_permanent"
const DEF_TEMP := "def_temp"
const TOKEN := "token"
const RETURN_FROM_DISCARD := "return_from_discard"
const SPELL_DISCOUNT := "spell_discount"
const GIVE_WARD := "give_ward"
const TEAM_WARD := "team_ward"
const COUNTER := "counter"

const TARGET_KINDS := [TARGET_DAMAGE, PARALYZE]
const ALLY_KINDS := [BUFF_TEMP, BUFF_PERMANENT, DEF_TEMP, GIVE_WARD]

static var _cache: Dictionary = {}
static var _patterns: Array = []

## Returns {"keywords": Array[String], "abilities": Array[{trigger, effects}], "unknown": Array[String]}.
static func parse_card(card: CardData) -> Dictionary:
	if card == null:
		return {"keywords": [], "abilities": [], "unknown": []}
	var text: String = card.duel_text if not card.duel_text.is_empty() else card.description
	var key := "%d|%s" % [card.card_type, text]
	if _cache.has(key):
		return _cache[key]
	var is_character := card.card_type == CardData.CardType.CHARACTER
	var parsed := parse_text(text, is_character)
	_cache[key] = parsed
	return parsed

static func parse_text(text: String, is_character: bool) -> Dictionary:
	var keywords: Array[String] = []
	var abilities: Array = []
	var unknown: Array[String] = []
	var current_trigger: String = "" if is_character else TRIGGER_ON_PLAY
	var current_effects: Array = []

	for raw in _split_sentences(text):
		var sentence := raw
		if sentence in KEYWORDS:
			keywords.append(sentence)
			continue
		var colon := sentence.find(":")
		if colon > 0:
			var prefix := sentence.substr(0, colon).strip_edges()
			if TRIGGER_PREFIXES.has(prefix):
				if not current_trigger.is_empty() and not current_effects.is_empty():
					abilities.append({"trigger": current_trigger, "effects": current_effects})
				current_trigger = TRIGGER_PREFIXES[prefix]
				current_effects = []
				sentence = sentence.substr(colon + 1).strip_edges()
		var effect := parse_effect(sentence)
		if effect.is_empty() or current_trigger.is_empty():
			# Flavor lines (§39.3) and anything the rules don't define.
			unknown.append(raw)
			continue
		current_effects.append(effect)

	if not current_trigger.is_empty() and not current_effects.is_empty():
		abilities.append({"trigger": current_trigger, "effects": current_effects})
	return {"keywords": keywords, "abilities": abilities, "unknown": unknown}

## Parses one effect sentence (no trailing period). Returns {} if not an allowed effect.
static func parse_effect(sentence: String) -> Dictionary:
	if _patterns.is_empty():
		_build_patterns()
	var s := sentence.strip_edges().trim_suffix(".")
	for entry in _patterns:
		var m: RegExMatch = (entry["regex"] as RegEx).search(s)
		if m == null:
			continue
		var effect := {"kind": entry["kind"]}
		match entry["kind"]:
			HERO_DAMAGE, TARGET_DAMAGE, ENTERING_DAMAGE, GAIN_LIFE, DEF_TEMP, SPELL_DISCOUNT:
				effect["amount"] = int(m.get_string(1))
			BUFF_TEMP, BUFF_PERMANENT, TOKEN:
				effect["attack"] = int(m.get_string(1))
				effect["hp"] = int(m.get_string(2))
			DRAW:
				effect["condition"] = entry.get("condition", "")
				if entry.get("condition", "") == "hand_below":
					effect["amount"] = int(m.get_string(1))
		return effect
	return {}

static func _build_patterns() -> void:
	var defs := [
		[HERO_DAMAGE, "^Deal (\\d+) damage to opponent's hero$"],
		[TARGET_DAMAGE, "^Deal (\\d+) damage to target character$"],
		[ENTERING_DAMAGE, "^Deal (\\d+) damage to that character$"],
		[PARALYZE, "^Paralyze target character$"],
		[DRAW, "^Draw a card if you control a character$", "control_character"],
		[DRAW, "^Draw a card if you have less than (\\d+) cards$", "hand_below"],
		[DRAW, "^Draw a card$", ""],
		[GAIN_LIFE, "^Gain (\\d+) life$"],
		[BUFF_TEMP, "^Give a character \\+(\\d+)/\\+(\\d+) until end of turn$"],
		[BUFF_PERMANENT, "^Give a character \\+(\\d+)/\\+(\\d+) permanently$"],
		[DEF_TEMP, "^Give a character \\+(\\d+) DEF until end of turn$"],
		[TOKEN, "^Create a (\\d+)/(\\d+) token$"],
		[RETURN_FROM_DISCARD, "^Return a card from your discard pile to your hand$"],
		[SPELL_DISCOUNT, "^Reduce the cost of your next spell by (\\d+)$"],
		[GIVE_WARD, "^Give a character Ward$"],
		[TEAM_WARD, "^Give your other characters Ward$"],
		[COUNTER, "^Put a counter on this card$"],
	]
	for d in defs:
		var regex := RegEx.new()
		regex.compile(d[1])
		var entry := {"kind": d[0], "regex": regex}
		if d.size() > 2:
			entry["condition"] = d[2]
		_patterns.append(entry)

static func _split_sentences(text: String) -> Array[String]:
	var out: Array[String] = []
	var flat := text.replace("\n", " ").strip_edges()
	for part in flat.split(". ", false):
		var s := part.strip_edges().trim_suffix(".").strip_edges()
		if not s.is_empty():
			out.append(s)
	return out

static func has_keyword(card: CardData, keyword: String) -> bool:
	return keyword in (parse_card(card)["keywords"] as Array)

static func abilities_for(card: CardData, trigger: String) -> Array:
	var result: Array = []
	for ability in parse_card(card)["abilities"]:
		if ability["trigger"] == trigger:
			result.append(ability)
	return result

static func effects_for(card: CardData, trigger: String) -> Array:
	var result: Array = []
	for ability in abilities_for(card, trigger):
		result.append_array(ability["effects"])
	return result

## Which choices playing this card (or attacking with it) asks for:
## "target" (target character), "ally" (a character), "discard" (a card to return).
static func choices_needed(effects: Array) -> Array[String]:
	var needs: Array[String] = []
	for effect in effects:
		var kind: String = effect["kind"]
		if kind in TARGET_KINDS and not "target" in needs:
			needs.append("target")
		elif kind in ALLY_KINDS and not "ally" in needs:
			needs.append("ally")
		elif kind == RETURN_FROM_DISCARD and not "discard" in needs:
			needs.append("discard")
	return needs

static func describe_effect(effect: Dictionary) -> String:
	match effect["kind"]:
		HERO_DAMAGE:
			return "deal %d to the enemy hero" % effect["amount"]
		TARGET_DAMAGE:
			return "deal %d to a character" % effect["amount"]
		PARALYZE:
			return "paralyze a character"
		BUFF_TEMP, BUFF_PERMANENT:
			return "give +%d/+%d" % [effect["attack"], effect["hp"]]
		DEF_TEMP:
			return "give +%d DEF" % effect["amount"]
		GIVE_WARD:
			return "give Ward"
		RETURN_FROM_DISCARD:
			return "return a card from your discard pile"
	return str(effect["kind"])
