extends RefCounted
class_name DuelEngine

## Duel rules (DESIGN.md §17, §19, §20, §21, §39.6, §40), with no scene
## dependencies so it can run headless. DuelScene drives it and shows it.

signal logged(message: String)
signal state_changed
signal game_over(winner_index: int) ## -1 when both heroes fall at once.

const STARTING_LIFE := 30
const STARTING_HAND_SIZE := 5
const DECK_SIZE := 30
const MAX_FIELD_SIZE := 7
const FORTIFY_CAP := 10
const FATIGUE_DAMAGE := 1
## Attack target id that means the enemy hero. Unit ids start at 1.
const HERO := 0
## "ally" choice that means the character being played (it isn't on the board
## yet when the player picks).
const SELF := -2

class Unit:
	var uid := 0
	var card: CardData
	var owner := 0
	var is_token := false
	var keywords: Array = []
	var base_attack := 0
	var base_hp := 0
	var base_defense := 0
	var damage := 0
	## Equipment (§21): stays until the character leaves play.
	var perm_attack := 0
	var perm_hp := 0
	var equipment: Array = []
	## Until end of turn.
	var temp_attack := 0
	var temp_hp := 0
	var temp_defense := 0
	var counters := 0
	var fortify := 0
	var ward := false
	var can_attack := false
	var paralyzed_pending := false
	var paralyzed := false

	func max_hp() -> int:
		return base_hp + perm_hp + temp_hp + counters

	func hp() -> int:
		return max_hp() - damage

	func is_dead() -> bool:
		return hp() <= 0

	func defense() -> int:
		return maxi(0, base_defense + temp_defense + fortify)

	func has(keyword: String) -> bool:
		return keyword in keywords

	func display_name() -> String:
		return card.card_name if card else "Token"

# Not called Side: that is a built-in Godot enum, and the clash stops this script compiling.
class DuelSide:
	var index := 0
	var name := ""
	var is_ai := false
	var life := 0
	var deck: Array[CardData] = []
	var hand: Array[CardData] = []
	var discard: Array[CardData] = []
	var field: Array = []
	var energy := 0
	var max_energy := 0
	var turns_taken := 0
	var spell_discount := 0
	var location: CardData = null
	## This turn's planned plays and attacks (hidden from the other side).
	var plan: Array = []
	var locked := false
	var plan_snapshot: Dictionary = {}

enum Phase { PLAN, RESOLVE, OVER }

var sides: Array = []
## The side whose plays and attacks resolve first this turn. Alternates each turn.
var initiative := 0
var first_player := 0
var turn_number := 0
var phase := Phase.PLAN
var over := false
var winner := -1
var _next_uid := 1

# --- Setup -----------------------------------------------------------------

func setup(deck_a: Array[CardData], deck_b: Array[CardData], name_a: String, name_b: String, a_is_ai: bool, b_is_ai: bool, first: int = 0) -> void:
	sides.clear()
	sides.append(_make_side(0, name_a, a_is_ai, deck_a))
	sides.append(_make_side(1, name_b, b_is_ai, deck_b))
	first_player = first
	initiative = first
	turn_number = 0
	phase = Phase.PLAN
	over = false
	winner = -1
	_next_uid = 1

func _make_side(index: int, side_name: String, is_ai: bool, deck: Array[CardData]) -> DuelSide:
	var side := DuelSide.new()
	side.index = index
	side.name = side_name
	side.is_ai = is_ai
	side.life = STARTING_LIFE
	for card in deck:
		# Energy cards were removed (§39.6 #2); skip any old copies.
		if card != null and card.card_type != CardData.CardType.ENERGY:
			side.deck.append(card)
	side.deck.shuffle()
	return side

func start() -> void:
	for side in sides:
		_draw(side, STARTING_HAND_SIZE)
	_log("New duel. Each hero has %d life. Reduce the other hero to 0 to win." % STARTING_LIFE)
	_begin_round()

# --- Turn flow -------------------------------------------------------------
# Turns are simultaneous (§17), played as plan, then reveal (§40.4): both
# sides start the turn together, plan plays and attacks in secret, lock in,
# then everything resolves. Plays resolve first, then attacks, alternating
# between the sides, starting with the side that has initiative.

func _order() -> Array:
	return [initiative, 1 - initiative]

func _begin_round() -> void:
	if over:
		return
	turn_number += 1
	phase = Phase.PLAN
	_log("=== Turn %d. Plan in secret, then lock in to reveal. %s resolves first." % [turn_number, (sides[initiative] as DuelSide).name])
	for i in _order():
		var side: DuelSide = sides[i]
		side.turns_taken += 1
		# Energy: +1 per turn, no maximum (§17). The pool refills each turn.
		side.max_energy = side.turns_taken
		side.energy = side.max_energy
		side.plan.clear()
		side.locked = false
		for u in side.field:
			# Paralyze lasts for its controller's next turn (§21).
			u.paralyzed = u.paralyzed_pending
			u.paralyzed_pending = false
			u.can_attack = not u.paralyzed
			if u.paralyzed:
				_log("%s is paralyzed and can't attack this turn." % u.display_name())
			if u.has("Fortify") and u.fortify < FORTIFY_CAP:
				u.fortify += 1
				_log("%s fortifies to %d DEF." % [u.display_name(), u.defense()])
		_draw(side, 1)
	_process_deaths()
	_check_winner()
	for side in sides:
		side.plan_snapshot = {"hand": side.hand.duplicate(), "energy": side.energy, "discount": side.spell_discount}
	state_changed.emit()

## Ends the turn for both sides: end of turn triggers, then "until end of
## turn" effects end. Called after the reveal; tests call it directly.
func end_round() -> void:
	if over:
		return
	phase = Phase.RESOLVE
	for i in _order():
		for u in (sides[i] as DuelSide).field.duplicate():
			if _is_on_board(u) and not u.is_dead():
				_resolve(i, CardRules.effects_for(u.card, CardRules.TRIGGER_END_OF_TURN), u, {}, {})
	_process_deaths()
	_check_winner()
	if over:
		state_changed.emit()
		return
	for s in sides:
		for u in s.field:
			u.paralyzed = false
			u.temp_attack = 0
			u.temp_defense = 0
			if u.temp_hp > 0:
				u.temp_hp = 0
				u.damage = mini(u.damage, u.max_hp() - 1)
	initiative = 1 - initiative
	_begin_round()

func _draw(side: DuelSide, count: int) -> void:
	for _i in range(count):
		if side.deck.is_empty():
			side.life -= FATIGUE_DAMAGE
			_log("%s has no cards left and takes %d fatigue damage." % [side.name, FATIGUE_DAMAGE])
			continue
		side.hand.append(side.deck.pop_back())

# --- Planning --------------------------------------------------------------

func cost_of(side_index: int, card: CardData) -> int:
	var cost := card.energy_cost
	if card.card_type == CardData.CardType.SPELL:
		cost = maxi(0, cost - (sides[side_index] as DuelSide).spell_discount)
	return cost

func _plan_closed_reason(side_index: int) -> String:
	if over:
		return "The duel is over."
	if phase != Phase.PLAN:
		return "Wait for the reveal to finish."
	if (sides[side_index] as DuelSide).locked:
		return "You've already locked in this turn."
	return ""

func planned_character_count(side_index: int) -> int:
	var count := 0
	for entry in (sides[side_index] as DuelSide).plan:
		if entry["type"] == "play" and (entry["card"] as CardData).card_type == CardData.CardType.CHARACTER:
			count += 1
	return count

## Empty string if the card can be planned now, otherwise the reason.
func can_plan_play(side_index: int, hand_index: int) -> String:
	var closed := _plan_closed_reason(side_index)
	if not closed.is_empty():
		return closed
	var side: DuelSide = sides[side_index]
	if hand_index < 0 or hand_index >= side.hand.size():
		return "Select a card in your hand first."
	var card: CardData = side.hand[hand_index]
	if card.card_type == CardData.CardType.ENERGY:
		return "Energy cards aren't used in duels anymore."
	var cost := cost_of(side_index, card)
	if side.energy < cost:
		return "Not enough energy for %s (costs %d, you have %d left)." % [card.card_name, cost, side.energy]
	if card.card_type == CardData.CardType.CHARACTER and side.field.size() + planned_character_count(side_index) >= MAX_FIELD_SIZE:
		return "Your board would be full (%d characters)." % MAX_FIELD_SIZE
	return ""

## Plans a card: pays its energy now and takes it out of your hand. It
## resolves at the reveal. choices: {"target": uid, "ally": uid or SELF,
## "discard_card": CardData}. Missing choices are picked at the reveal.
func plan_play(side_index: int, hand_index: int, choices: Dictionary = {}) -> bool:
	var reason := can_plan_play(side_index, hand_index)
	if not reason.is_empty():
		_log_for(side_index, reason)
		return false
	var side: DuelSide = sides[side_index]
	var card: CardData = side.hand[hand_index]
	side.energy -= cost_of(side_index, card)
	if card.card_type == CardData.CardType.SPELL and side.spell_discount > 0:
		side.spell_discount = 0
	# "Reduce the cost of your next spell" counts as soon as it's planned, so
	# the next spell you plan gets it (§40.4).
	for effect in CardRules.effects_for(card, CardRules.TRIGGER_ON_PLAY):
		if effect["kind"] == CardRules.SPELL_DISCOUNT:
			side.spell_discount += int(effect["amount"])
	side.hand.remove_at(hand_index)
	var entry := {"type": "play", "card": card, "choices": choices.duplicate(), "uid": 0}
	if card.card_type == CardData.CardType.CHARACTER:
		entry["uid"] = _next_uid
		_next_uid += 1
	side.plan.append(entry)
	_log_for(side_index, "Planned: %s (%d energy left)." % [card.card_name, side.energy])
	state_changed.emit()
	return true

## Unit ids reserved for characters planned this turn that have Haste.
func planned_haste_uids(side_index: int) -> Array:
	var result: Array = []
	for entry in (sides[side_index] as DuelSide).plan:
		if entry["type"] == "play" and int(entry["uid"]) > 0 and CardRules.has_keyword(entry["card"], "Haste"):
			result.append(int(entry["uid"]))
	return result

func planned_card_for_uid(side_index: int, uid: int) -> CardData:
	for entry in (sides[side_index] as DuelSide).plan:
		if entry["type"] == "play" and int(entry["uid"]) == uid:
			return entry["card"]
	return null

func _has_planned_attack(side_index: int, attacker_uid: int) -> bool:
	for entry in (sides[side_index] as DuelSide).plan:
		if entry["type"] == "attack" and int(entry["attacker"]) == attacker_uid:
			return true
	return false

## Empty string if the attack can be planned now, otherwise the reason.
## Only what's on the board now can be targeted; the enemy's plans are hidden.
func can_plan_attack(side_index: int, attacker_uid: int, target_uid: int) -> String:
	var closed := _plan_closed_reason(side_index)
	if not closed.is_empty():
		return closed
	if _has_planned_attack(side_index, attacker_uid):
		return "That character already has an attack planned."
	var attacker := unit_by_uid(attacker_uid)
	if attacker != null:
		if attacker.owner != side_index:
			return "Select one of your characters to attack with."
		if not attacker.can_attack:
			if attacker.paralyzed:
				return "%s is paralyzed this turn." % attacker.display_name()
			return "%s can't attack yet (it attacks once per turn, and not the turn it's played unless it has Haste)." % attacker.display_name()
	elif not attacker_uid in planned_haste_uids(side_index):
		return "Select one of your characters to attack with."
	var foe_index := 1 - side_index
	var taunts := taunt_units(foe_index)
	if target_uid == HERO:
		if not taunts.is_empty():
			return "You must attack a Taunt character first."
		return ""
	var defender := unit_by_uid(target_uid)
	if defender == null or defender.owner != foe_index:
		return "Pick the enemy hero or an enemy character."
	if not taunts.is_empty() and not defender.has("Taunt"):
		return "You must attack a Taunt character first."
	return ""

func plan_attack(side_index: int, attacker_uid: int, target_uid: int, choices: Dictionary = {}) -> bool:
	var reason := can_plan_attack(side_index, attacker_uid, target_uid)
	if not reason.is_empty():
		_log_for(side_index, reason)
		return false
	var side: DuelSide = sides[side_index]
	side.plan.append({"type": "attack", "attacker": attacker_uid, "target": target_uid, "choices": choices.duplicate()})
	var attacker := unit_by_uid(attacker_uid)
	var attacker_name: String = attacker.display_name() if attacker else planned_card_for_uid(side_index, attacker_uid).card_name
	var target_name: String = (sides[1 - side_index] as DuelSide).name if target_uid == HERO else unit_by_uid(target_uid).display_name()
	_log_for(side_index, "Planned: %s attacks %s." % [attacker_name, target_name])
	state_changed.emit()
	return true

## Takes back everything planned this turn: cards return to hand, energy and
## spell discount go back to where the turn started.
func clear_plan(side_index: int) -> void:
	if not _plan_closed_reason(side_index).is_empty():
		return
	var side: DuelSide = sides[side_index]
	if side.plan.is_empty():
		return
	side.hand.assign(side.plan_snapshot["hand"])
	side.energy = int(side.plan_snapshot["energy"])
	side.spell_discount = int(side.plan_snapshot["discount"])
	side.plan.clear()
	_log_for(side_index, "Plan cleared.")
	state_changed.emit()

## Locks in a side's plan. When both sides have locked in, the turn reveals.
func lock_in(side_index: int) -> void:
	if not _plan_closed_reason(side_index).is_empty():
		return
	var side: DuelSide = sides[side_index]
	side.locked = true
	_log("%s locks in." % side.name)
	if (sides[0] as DuelSide).locked and (sides[1] as DuelSide).locked:
		_reveal()
	else:
		state_changed.emit()

func _interleave(kind: String) -> Array:
	var a: Array = (sides[initiative] as DuelSide).plan.filter(func(e): return e["type"] == kind)
	var b: Array = (sides[1 - initiative] as DuelSide).plan.filter(func(e): return e["type"] == kind)
	var result: Array = []
	for i in range(maxi(a.size(), b.size())):
		if i < a.size():
			result.append([initiative, a[i]])
		if i < b.size():
			result.append([1 - initiative, b[i]])
	return result

func _reveal() -> void:
	phase = Phase.RESOLVE
	_log("--- Reveal: plays first, then attacks. %s goes first. ---" % (sides[initiative] as DuelSide).name)
	for pair in _interleave("play"):
		if over:
			break
		_resolve_planned_play(int(pair[0]), pair[1])
	for pair in _interleave("attack"):
		if over:
			break
		_resolve_planned_attack(int(pair[0]), pair[1])
	if over:
		phase = Phase.OVER
		state_changed.emit()
		return
	end_round()

func _resolve_planned_play(side_index: int, entry: Dictionary) -> void:
	var side: DuelSide = sides[side_index]
	var card: CardData = entry["card"]
	if card.card_type == CardData.CardType.CHARACTER and side.field.size() >= MAX_FIELD_SIZE:
		side.hand.append(card)
		_log("%s's board is full, so %s goes back to hand." % [side.name, card.card_name])
		return
	resolve_play_now(side_index, card, entry["choices"], int(entry["uid"]), true)

func _resolve_planned_attack(side_index: int, entry: Dictionary) -> void:
	var foe_index := 1 - side_index
	var attacker := unit_by_uid(int(entry["attacker"]))
	if attacker == null or attacker.is_dead() or attacker.owner != side_index:
		_log("A planned attack from %s is lost: the attacker isn't in play." % (sides[side_index] as DuelSide).name)
		return
	if not attacker.can_attack:
		_log("%s can't attack now, so its planned attack is lost." % attacker.display_name())
		return
	var target_uid := int(entry["target"])
	var target_gone := false
	if target_uid != HERO:
		var defender := unit_by_uid(target_uid)
		target_gone = defender == null or defender.is_dead() or defender.owner != foe_index
	var taunts := taunt_units(foe_index)
	var target_is_taunt := not target_gone and target_uid != HERO and unit_by_uid(target_uid).has("Taunt")
	if not taunts.is_empty() and not target_is_taunt:
		# A Taunt character revealed this turn redirects the attack (§20).
		var weakest: Unit = taunts[0]
		for u in taunts:
			if u.hp() < weakest.hp():
				weakest = u
		_log("%s must attack %s (Taunt) instead." % [attacker.display_name(), weakest.display_name()])
		target_uid = weakest.uid
	elif target_gone:
		_log("%s's target is gone, so its planned attack is lost." % attacker.display_name())
		return
	resolve_attack_now(side_index, attacker.uid, target_uid, entry["choices"])

# --- Resolving -------------------------------------------------------------

## Resolves a card right away, with no cost. The reveal uses this; tests call
## it directly. discount_counted: the spell discount was added when planned.
func resolve_play_now(side_index: int, card: CardData, choices: Dictionary = {}, reserved_uid: int = 0, discount_counted: bool = false) -> void:
	var side: DuelSide = sides[side_index]
	var context := {"card": card, "discount_counted": discount_counted}
	match card.card_type:
		CardData.CardType.CHARACTER:
			var unit := _summon(side_index, card, false, reserved_uid)
			_log("%s plays %s (%d/%d, %d DEF)." % [side.name, card.card_name, attack_of(unit), unit.hp(), unit.defense()])
			_resolve(side_index, CardRules.effects_for(card, CardRules.TRIGGER_ON_PLAY), unit, choices, context)
			_fire_enter_triggers(unit)
		CardData.CardType.SPELL, CardData.CardType.ITEM:
			_log("%s plays %s %s." % [side.name, card.get_type_name().to_lower(), card.card_name])
			_resolve(side_index, CardRules.effects_for(card, CardRules.TRIGGER_ON_PLAY), null, choices, context)
			# Items and spells are one-time (§39.6 #1). They go to the discard
			# pile after resolving, so they can't return themselves.
			side.discard.append(card)
			if card.card_type == CardData.CardType.SPELL:
				_fire_enemy_spell_triggers(side_index)
		CardData.CardType.LOCATION:
			# Locations stay in play as persistent buffs (§39.6 #1). One per side.
			if side.location:
				side.discard.append(side.location)
				_log("%s replaces location %s." % [side.name, side.location.card_name])
			side.location = card
			_log("%s plays location %s." % [side.name, card.card_name])
		_:
			side.discard.append(card)
	_after_action()

func _summon(side_index: int, card: CardData, is_token: bool, reserved_uid: int = 0) -> Unit:
	var u := Unit.new()
	if reserved_uid > 0:
		u.uid = reserved_uid
	else:
		u.uid = _next_uid
		_next_uid += 1
	u.card = card
	u.owner = side_index
	u.is_token = is_token
	u.keywords = (CardRules.parse_card(card)["keywords"] as Array).duplicate()
	u.base_attack = card.attack
	u.base_hp = card.hp
	u.base_defense = card.defense
	u.ward = u.has("Ward")
	u.can_attack = u.has("Haste")
	(sides[side_index] as DuelSide).field.append(u)
	return u

func _create_token(side_index: int, attack: int, hp: int) -> void:
	var side: DuelSide = sides[side_index]
	if side.field.size() >= MAX_FIELD_SIZE:
		_log("%s's board is full, so no token is created." % side.name)
		return
	var token_card := CardData.new()
	token_card.card_name = "Token"
	token_card.card_id = "token"
	token_card.card_type = CardData.CardType.CHARACTER
	token_card.attack = attack
	token_card.hp = hp
	var u := _summon(side_index, token_card, true)
	_log("%s creates a %d/%d token." % [side.name, attack, hp])
	_fire_enter_triggers(u)

func _fire_enter_triggers(entering: Unit) -> void:
	if not _is_on_board(entering):
		return
	var foe: DuelSide = sides[1 - entering.owner]
	for u in foe.field.duplicate():
		if not _is_on_board(u) or u.is_dead() or not _is_on_board(entering) or entering.is_dead():
			continue
		var effects := CardRules.effects_for(u.card, CardRules.TRIGGER_ENEMY_ENTERS)
		if not effects.is_empty():
			_resolve(u.owner, effects, u, {}, {"entering": entering})

func _fire_enemy_spell_triggers(caster_index: int) -> void:
	var foe: DuelSide = sides[1 - caster_index]
	for u in foe.field.duplicate():
		if _is_on_board(u) and not u.is_dead():
			_resolve(u.owner, CardRules.effects_for(u.card, CardRules.TRIGGER_ENEMY_SPELL), u, {}, {})

# --- Effects ---------------------------------------------------------------

func _resolve(side_index: int, effects: Array, source: Unit, choices: Dictionary, context: Dictionary) -> void:
	if effects.is_empty():
		return
	var side: DuelSide = sides[side_index]
	var foe: DuelSide = sides[1 - side_index]
	var needs := CardRules.choices_needed(effects)
	var target: Unit = null
	var ally: Unit = null
	if "target" in needs:
		target = unit_by_uid(int(choices.get("target", -1)))
		if target == null:
			target = auto_target(side_index, effects)
	if "ally" in needs:
		if int(choices.get("ally", -1)) == SELF and source != null:
			ally = source
		else:
			ally = unit_by_uid(int(choices.get("ally", -1)))
		if ally == null:
			ally = auto_ally(side_index, effects, source)
	var card_name := ""
	if source:
		card_name = source.display_name()
	elif context.has("card"):
		card_name = (context["card"] as CardData).card_name
	# Ward blocks the first damage or spell that targets the character (§20).
	# Once it blocks one of this card's effects, it blocks the card's other
	# effects on that character too.
	var blocked := {}

	for effect in effects:
		if over:
			return
		var kind: String = effect["kind"]
		# Ward blocks the first spell that targets the character (§20). Only
		# its own side's buffs leave Ward alone (§40.2.5), so an enemy's "Give
		# a character" effect uses it up and is blocked.
		if kind in CardRules.ALLY_KINDS and _is_on_board(ally) and ally.owner != side_index:
			if blocked.has(ally.uid):
				_log("Ward already blocked %s for %s." % [card_name, ally.display_name()])
				continue
			if ally.ward:
				ally.ward = false
				blocked[ally.uid] = true
				_log("%s's Ward blocks %s." % [ally.display_name(), card_name])
				continue
		match kind:
			CardRules.HERO_DAMAGE:
				_damage_hero(foe, int(effect["amount"]), source, card_name)
			CardRules.TARGET_DAMAGE:
				if not _is_on_board(target):
					continue
				if blocked.has(target.uid):
					_log("Ward already blocked %s for %s." % [card_name, target.display_name()])
					continue
				if _damage_unit(target, int(effect["amount"]), source, card_name) < 0:
					blocked[target.uid] = true
			CardRules.ENTERING_DAMAGE:
				var entering: Unit = context.get("entering")
				if _is_on_board(entering) and not entering.is_dead():
					_damage_unit(entering, int(effect["amount"]), source, card_name)
			CardRules.PARALYZE:
				if not _is_on_board(target):
					continue
				if blocked.has(target.uid):
					_log("Ward already blocked %s for %s." % [card_name, target.display_name()])
				elif target.owner != side_index and target.ward:
					target.ward = false
					blocked[target.uid] = true
					_log("%s's Ward blocks the paralyze from %s." % [target.display_name(), card_name])
				else:
					target.paralyzed_pending = true
					_log("%s paralyzes %s. It can't attack during its controller's next turn." % [card_name, target.display_name()])
			CardRules.DRAW:
				var condition: String = effect.get("condition", "")
				if condition == "control_character" and side.field.is_empty():
					_log("%s draws nothing: no character in play." % side.name)
				elif condition == "hand_below" and side.hand.size() >= int(effect["amount"]):
					_log("%s draws nothing: %d or more cards in hand." % [side.name, int(effect["amount"])])
				else:
					_draw(side, 1)
					_log("%s draws a card." % side.name)
			CardRules.GAIN_LIFE:
				side.life += int(effect["amount"])
				_log("%s gains %d life (%d)." % [side.name, int(effect["amount"]), side.life])
			CardRules.BUFF_TEMP:
				if _is_on_board(ally):
					ally.temp_attack += int(effect["attack"])
					ally.temp_hp += int(effect["hp"])
					_log("%s gets +%d/+%d until end of turn." % [ally.display_name(), int(effect["attack"]), int(effect["hp"])])
			CardRules.BUFF_PERMANENT:
				if _is_on_board(ally):
					ally.perm_attack += int(effect["attack"])
					ally.perm_hp += int(effect["hp"])
					ally.equipment.append(card_name)
					_log("%s equips %s: +%d/+%d while it stays in play." % [ally.display_name(), card_name, int(effect["attack"]), int(effect["hp"])])
			CardRules.DEF_TEMP:
				if _is_on_board(ally):
					ally.temp_defense += int(effect["amount"])
					_log("%s gets +%d DEF until end of turn." % [ally.display_name(), int(effect["amount"])])
			CardRules.GIVE_WARD:
				if _is_on_board(ally):
					ally.ward = true
					_log("%s gains Ward." % ally.display_name())
			CardRules.TEAM_WARD:
				for u in side.field:
					if u != source:
						u.ward = true
				_log("%s gives %s's other characters Ward." % [card_name, side.name])
			CardRules.TOKEN:
				_create_token(side_index, int(effect["attack"]), int(effect["hp"]))
			CardRules.RETURN_FROM_DISCARD:
				var idx := -1
				if choices.get("discard_card") is CardData:
					idx = side.discard.find(choices["discard_card"])
				if idx < 0:
					idx = auto_discard(side_index)
				if idx < 0:
					_log("%s's discard pile is empty, so nothing returns." % side.name)
				else:
					var returned: CardData = side.discard[idx]
					side.discard.remove_at(idx)
					side.hand.append(returned)
					_log("%s returns %s from the discard pile to hand." % [side.name, returned.card_name])
			CardRules.SPELL_DISCOUNT:
				# A planned card already added its discount when it was planned.
				if not context.get("discount_counted", false):
					side.spell_discount += int(effect["amount"])
				_log("%s's next spell costs %d less." % [side.name, side.spell_discount])
			CardRules.COUNTER:
				if _is_on_board(source):
					source.counters += 1
					_log("%s gets a counter (+1/+1, now %d)." % [source.display_name(), source.counters])

## Returns damage dealt, or -1 if Ward blocked it. DEF is applied by the caller
## for combat only (§39.6 #3).
func _damage_unit(target: Unit, amount: int, source: Unit, source_name: String) -> int:
	if amount <= 0:
		return 0
	if target.ward:
		target.ward = false
		_log("%s's Ward blocks %d damage from %s." % [target.display_name(), amount, source_name])
		return -1
	target.damage += amount
	_log("%s deals %d damage to %s (%d HP left)." % [source_name, amount, target.display_name(), target.hp()])
	_apply_lifelink(source, amount)
	return amount

func _damage_hero(side: DuelSide, amount: int, source: Unit, source_name: String) -> void:
	if amount <= 0:
		return
	side.life -= amount
	_log("%s deals %d damage to %s (%d life left)." % [source_name, amount, side.name, side.life])
	_apply_lifelink(source, amount)

func _apply_lifelink(source: Unit, amount: int) -> void:
	if source == null or amount <= 0 or not source.has("Lifelink"):
		return
	var owner: DuelSide = sides[source.owner]
	owner.life += amount
	_log("Lifelink: %s gains %d life (%d)." % [owner.name, amount, owner.life])

# --- Combat ----------------------------------------------------------------

func attack_of(u: Unit) -> int:
	var power := u.base_attack + u.perm_attack + u.temp_attack + u.counters
	var location: CardData = (sides[u.owner] as DuelSide).location
	if location:
		power += location.location_power_bonus
	return maxi(0, power)

func taunt_units(side_index: int) -> Array:
	var result: Array = []
	for u in (sides[side_index] as DuelSide).field:
		if u.has("Taunt") and not u.is_dead():
			result.append(u)
	return result

## Resolves an attack right away. The reveal uses this after checking Taunt
## and that the target is still there; tests call it directly.
func resolve_attack_now(side_index: int, attacker_uid: int, target_uid: int, choices: Dictionary = {}) -> bool:
	var check := unit_by_uid(attacker_uid)
	if over or check == null or check.owner != side_index or not check.can_attack:
		return false
	if target_uid != HERO:
		var check_target := unit_by_uid(target_uid)
		if check_target == null or check_target.owner == side_index:
			return false
	var attacker := unit_by_uid(attacker_uid)
	var foe_index := 1 - side_index
	var foe: DuelSide = sides[foe_index]
	var defender: Unit = null if target_uid == HERO else unit_by_uid(target_uid)
	attacker.can_attack = false
	_log("%s attacks %s." % [attacker.display_name(), foe.name if defender == null else defender.display_name()])

	_resolve(side_index, CardRules.effects_for(attacker.card, CardRules.TRIGGER_ON_ATTACK), attacker, choices, {})
	if over or not _is_on_board(attacker) or attacker.is_dead():
		_after_action()
		return true

	if defender == null:
		_damage_hero(foe, attack_of(attacker), attacker, attacker.display_name())
	elif _is_on_board(defender) and not defender.is_dead():
		# The attacker picks the target and the defender strikes back (§17).
		# Damage = max(0, ATK - DEF), combat only (§39.6 #3).
		var to_defender := maxi(0, attack_of(attacker) - defender.defense())
		var to_attacker := maxi(0, attack_of(defender) - attacker.defense())
		_damage_unit(defender, to_defender, attacker, attacker.display_name())
		_damage_unit(attacker, to_attacker, defender, defender.display_name())
	else:
		_log("The target is gone, so the attack ends.")
	_after_action()
	return true

# --- Deaths and winning ----------------------------------------------------

func _process_deaths() -> void:
	for _guard in range(64):
		var dead: Array = []
		for s in _order():
			for u in (sides[s] as DuelSide).field:
				if u.is_dead():
					dead.append(u)
		if dead.is_empty():
			return
		for u in dead:
			var owner: DuelSide = sides[u.owner]
			owner.field.erase(u)
			_log("%s is knocked out." % u.display_name())
			# Tokens aren't cards, so they don't go to the discard pile.
			if not u.is_token:
				owner.discard.append(u.card)
		# Death triggers resolve after the card is in the discard pile (§21).
		for u in dead:
			var effects := CardRules.effects_for(u.card, CardRules.TRIGGER_DIES)
			if not effects.is_empty() and not over:
				_resolve(u.owner, effects, u, {}, {})

func _check_winner() -> void:
	if over:
		return
	var a_down := (sides[0] as DuelSide).life <= 0
	var b_down := (sides[1] as DuelSide).life <= 0
	if not a_down and not b_down:
		return
	over = true
	phase = Phase.OVER
	if a_down and b_down:
		winner = -1
		_log("Both heroes fall at once. The duel is a draw.")
	else:
		winner = 1 if a_down else 0
		_log("%s wins the duel!" % (sides[winner] as DuelSide).name)
	game_over.emit(winner)

func _after_action() -> void:
	_process_deaths()
	_check_winner()
	state_changed.emit()

# --- Lookups ---------------------------------------------------------------

func unit_by_uid(uid: int) -> Unit:
	if uid <= 0:
		return null
	for s in sides:
		for u in (s as DuelSide).field:
			if u.uid == uid:
				return u
	return null

func all_units() -> Array:
	var result: Array = []
	for s in sides:
		result.append_array((s as DuelSide).field)
	return result

func _is_on_board(u: Unit) -> bool:
	return u != null and u in (sides[u.owner] as DuelSide).field

func describe_unit(u: Unit) -> String:
	var tags: Array[String] = []
	for k in ["Taunt", "Haste", "Lifelink"]:
		if u.has(k):
			tags.append(k)
	if u.ward:
		tags.append("Ward")
	if u.has("Fortify"):
		tags.append("Fortify +%d" % u.fortify)
	if u.counters > 0:
		tags.append("%d counter%s" % [u.counters, "" if u.counters == 1 else "s"])
	for e in u.equipment:
		tags.append("Equip: %s" % e)
	if u.paralyzed:
		tags.append("Paralyzed")
	elif u.paralyzed_pending:
		tags.append("Paralyzed next turn")
	if phase == Phase.PLAN and u.can_attack:
		tags.append("Ready")
	var text := "%s %d/%d DEF %d" % [u.display_name(), attack_of(u), u.hp(), u.defense()]
	if not tags.is_empty():
		text += " [%s]" % ", ".join(tags)
	return text

func _log(message: String) -> void:
	logged.emit(message)

## Logs only for a side that isn't the AI, so planning stays hidden.
func _log_for(side_index: int, message: String) -> void:
	if not (sides[side_index] as DuelSide).is_ai:
		logged.emit(message)

# --- Automatic choices (AI, and choices the player wasn't asked for) -------

func auto_target(side_index: int, effects: Array) -> Unit:
	var enemies: Array = (sides[1 - side_index] as DuelSide).field.filter(func(u): return not u.is_dead())
	if enemies.is_empty():
		return null
	var damage := 0
	for effect in effects:
		if effect["kind"] == CardRules.TARGET_DAMAGE:
			damage += int(effect["amount"])
	var best: Unit = null
	var best_score := -INF
	for u in enemies:
		var score := float(attack_of(u))
		if damage > 0:
			if not u.ward and u.hp() <= damage:
				score += 100.0 + u.hp()
			elif u.ward:
				score += 20.0
		else:
			if u.ward:
				score -= 50.0
			if u.paralyzed_pending:
				score -= 100.0
		if score > best_score:
			best_score = score
			best = u
	return best

func auto_ally(side_index: int, effects: Array, _source: Unit) -> Unit:
	var own: Array = (sides[side_index] as DuelSide).field.filter(func(u): return not u.is_dead())
	if own.is_empty():
		return null
	var kinds: Array = effects.map(func(e): return e["kind"])
	var best: Unit = null
	var best_score := -INF
	for u in own:
		var score := float(attack_of(u) + u.hp())
		if CardRules.BUFF_TEMP in kinds and u.can_attack:
			score += 10.0
		if CardRules.GIVE_WARD in kinds and not u.ward:
			score += 5.0
		if CardRules.DEF_TEMP in kinds and u.has("Taunt"):
			score += 3.0
		if score > best_score:
			best_score = score
			best = u
	return best

func auto_discard(side_index: int) -> int:
	var discard: Array[CardData] = (sides[side_index] as DuelSide).discard
	var best := -1
	var best_score := -1.0
	for i in range(discard.size()):
		var card := discard[i]
		var score := float(card.energy_cost) + (0.5 if card.card_type == CardData.CardType.CHARACTER else 0.0)
		if score > best_score:
			best_score = score
			best = i
	return best

## Plans the AI's whole turn from what it can see now, then locks in.
func ai_plan(side_index: int) -> void:
	if not _plan_closed_reason(side_index).is_empty():
		return
	var side: DuelSide = sides[side_index]
	for _i in range(40):
		var best_index := -1
		var best_score := 0.0
		for i in range(side.hand.size()):
			if not can_plan_play(side_index, i).is_empty():
				continue
			var score := _ai_card_score(side_index, side.hand[i])
			if score > best_score:
				best_score = score
				best_index = i
		if best_index < 0:
			break
		plan_play(side_index, best_index, _ai_choices(side_index, side.hand[best_index]))
	var foe_index := 1 - side_index
	for u in side.field:
		if u.can_attack:
			var target := _ai_attack_target(side_index, u)
			plan_attack(side_index, u.uid, target, _ai_attack_choices(side_index, u.card))
	for uid in planned_haste_uids(side_index):
		var taunts := taunt_units(foe_index)
		var target_uid := HERO
		if not taunts.is_empty():
			target_uid = (taunts[0] as Unit).uid
		plan_attack(side_index, uid, target_uid, _ai_attack_choices(side_index, planned_card_for_uid(side_index, uid)))
	lock_in(side_index)

## The AI picks its targets when it plans, from what it can see then.
func _ai_choices(side_index: int, card: CardData) -> Dictionary:
	var effects := CardRules.effects_for(card, CardRules.TRIGGER_ON_PLAY)
	var needs := CardRules.choices_needed(effects)
	var choices := {}
	if "target" in needs:
		var t := auto_target(side_index, effects)
		if t:
			choices["target"] = t.uid
	if "ally" in needs:
		var a := auto_ally(side_index, effects, null)
		if a:
			choices["ally"] = a.uid
		elif card.card_type == CardData.CardType.CHARACTER:
			choices["ally"] = SELF
	if "discard" in needs:
		var d := auto_discard(side_index)
		if d >= 0:
			choices["discard_card"] = (sides[side_index] as DuelSide).discard[d]
	return choices

func _ai_attack_choices(side_index: int, card: CardData) -> Dictionary:
	var effects := CardRules.effects_for(card, CardRules.TRIGGER_ON_ATTACK)
	var choices := {}
	if "target" in CardRules.choices_needed(effects):
		var t := auto_target(side_index, effects)
		if t:
			choices["target"] = t.uid
	return choices

func _ai_card_score(side_index: int, card: CardData) -> float:
	var cost := float(card.energy_cost)
	if card.card_type == CardData.CardType.CHARACTER:
		return 10.0 + cost * 2.0
	if card.card_type == CardData.CardType.LOCATION:
		return 4.0 + cost
	var effects := CardRules.effects_for(card, CardRules.TRIGGER_ON_PLAY)
	var useful := false
	for effect in effects:
		if _ai_effect_useful(side_index, effect):
			useful = true
			break
	return 5.0 + cost * 2.0 if useful else 0.0

func _ai_effect_useful(side_index: int, effect: Dictionary) -> bool:
	var side: DuelSide = sides[side_index]
	var foe: DuelSide = sides[1 - side_index]
	match effect["kind"]:
		CardRules.TARGET_DAMAGE, CardRules.PARALYZE:
			return not foe.field.is_empty()
		CardRules.BUFF_TEMP, CardRules.BUFF_PERMANENT, CardRules.DEF_TEMP, CardRules.GIVE_WARD, CardRules.TEAM_WARD:
			return not side.field.is_empty()
		CardRules.RETURN_FROM_DISCARD:
			return not side.discard.is_empty()
		CardRules.TOKEN:
			return side.field.size() < MAX_FIELD_SIZE
	return true

func _ai_attack_target(side_index: int, attacker: Unit) -> int:
	var foe_index := 1 - side_index
	var foe: DuelSide = sides[foe_index]
	var atk := attack_of(attacker)
	var taunts := taunt_units(foe_index)
	var candidates: Array = taunts if not taunts.is_empty() else foe.field
	if taunts.is_empty():
		var ready_attack := 0
		for u in (sides[side_index] as DuelSide).field:
			if u.can_attack:
				ready_attack += attack_of(u)
		if ready_attack >= foe.life:
			return HERO
	var best_uid: int = HERO if taunts.is_empty() else (taunts[0] as Unit).uid
	var best_score: float = 0.0 if taunts.is_empty() else -INF
	for u in candidates:
		var to_target := maxi(0, atk - u.defense())
		var to_me := maxi(0, attack_of(u) - attacker.defense())
		var kills: bool = not u.ward and to_target >= u.hp()
		var survives: bool = attacker.ward or to_me < attacker.hp()
		var their_value := float(attack_of(u) + u.hp() + 2 * u.defense())
		var my_value := float(atk + attacker.hp() + 2 * attacker.defense())
		var score := -1.0
		if kills and survives:
			score = their_value + 5.0
		elif kills and their_value >= my_value:
			score = their_value - my_value + 1.0
		elif not taunts.is_empty():
			score = -float(u.hp())
		if score > best_score:
			best_score = score
			best_uid = u.uid
	return best_uid
