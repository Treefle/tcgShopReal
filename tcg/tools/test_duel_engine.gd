extends SceneTree

## Headless checks for the duel rules (scripts/duel/). Run from the tcg folder:
##   godot --headless --path . -s tools/test_duel_engine.gd
## Exits with code 1 if any check fails.

var cards_by_name: Dictionary = {}
var all_cards: Array[CardData] = []
var failures := 0
var checks := 0

func _initialize() -> void:
	_load_cards()
	_test_every_card_parses()
	_test_def_reduces_combat_only()
	_test_taunt()
	_test_haste()
	_test_ward()
	_test_ward_blocks_whole_spell()
	_test_ward_and_buffs()
	_test_lifelink()
	_test_fortify()
	_test_paralyze()
	_test_equipment_and_temp_buffs()
	_test_death_trigger_returns_itself()
	_test_enter_trigger()
	_test_enemy_spell_trigger()
	_test_spell_discount()
	_test_tokens()
	_test_counters()
	_test_energy_and_draw()
	_test_planning_costs_and_hides()
	_test_reveal_order_and_initiative()
	_test_revealed_taunt_redirects()
	_test_attack_lost_when_target_gone()
	_test_planned_haste_attack()
	_test_clear_plan()
	_soak_ai_games(200)
	print("%d checks, %d failed." % [checks, failures])
	quit(1 if failures > 0 else 0)

# --- Helpers ---------------------------------------------------------------

func _load_cards() -> void:
	var dir := DirAccess.open("res://resources/cards")
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if file_name.ends_with(".tres"):
			var card := load("res://resources/cards/" + file_name) as CardData
			if card:
				all_cards.append(card)
				cards_by_name[card.card_name] = card
		file_name = dir.get_next()
	dir.list_dir_end()

func _card(card_name: String) -> CardData:
	var card: CardData = cards_by_name.get(card_name)
	assert(card != null, "missing card %s" % card_name)
	return card

func _vanilla(attack: int, hp: int, defense: int = 0, text: String = "") -> CardData:
	var card := CardData.new()
	card.card_name = "Test %d/%d/%d %s" % [attack, hp, defense, text]
	card.card_type = CardData.CardType.CHARACTER
	card.attack = attack
	card.hp = hp
	card.defense = defense
	card.description = text
	return card

## A fresh engine in turn 1's planning phase with filler decks and empty hands.
func _engine() -> DuelEngine:
	var filler: Array[CardData] = []
	for _i in range(30):
		filler.append(_vanilla(1, 1))
	var e := DuelEngine.new()
	e.setup(filler.duplicate(), filler.duplicate(), "A", "B", false, false, 0)
	e.start()
	for s in e.sides:
		s.hand.clear()
	(e.sides[0] as DuelEngine.DuelSide).energy = 99
	return e

## Resolves a card right away (skips planning).
func _play(e: DuelEngine, side: int, card: CardData, choices: Dictionary = {}) -> void:
	e.resolve_play_now(side, card, choices)

## Plans a card from hand during the planning phase.
func _plan(e: DuelEngine, side: int, card: CardData, choices: Dictionary = {}) -> bool:
	var s: DuelEngine.DuelSide = e.sides[side]
	s.hand.append(card)
	s.energy = maxi(s.energy, 99)
	return e.plan_play(side, s.hand.size() - 1, choices)

func _reveal(e: DuelEngine) -> void:
	e.lock_in(0)
	e.lock_in(1)

## Puts a character straight onto the board for a side (ready to attack).
func _put(e: DuelEngine, side: int, card: CardData) -> DuelEngine.Unit:
	_play(e, side, card)
	var u: DuelEngine.Unit = (e.sides[side] as DuelEngine.DuelSide).field.back()
	u.can_attack = true
	return u

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		print("FAIL: " + label)

# --- Tests -----------------------------------------------------------------

func _test_every_card_parses() -> void:
	for card in all_cards:
		var parsed := CardRules.parse_card(card)
		_check((parsed["unknown"] as Array).is_empty(), "%s text fully understood: %s" % [card.card_name, parsed["unknown"]])
		_check(card.card_type != CardData.CardType.ENERGY, "%s is not an energy card" % card.card_name)

func _test_def_reduces_combat_only() -> void:
	var e := _engine()
	var attacker := _put(e, 0, _vanilla(3, 5))
	var defender := _put(e, 1, _vanilla(1, 4, 1))
	e.resolve_attack_now(0, attacker.uid, defender.uid)
	_check(defender.hp() == 2, "DEF 1 turns a 3 ATK hit into 2 damage (hp %d)" % defender.hp())
	_check(attacker.hp() == 4, "defender strikes back for 1")
	# Spell damage ignores DEF (§39.6 #3).
	_play(e, 0, _card("Arcane Missile"), {"target": defender.uid})
	_check(not e._is_on_board(defender), "Arcane Missile's 2 damage ignores DEF and knocks it out")

func _test_taunt() -> void:
	var e := _engine()
	var attacker := _put(e, 0, _vanilla(2, 2))
	var taunt := _put(e, 1, _card("Emerald Defender"))
	var other := _put(e, 1, _vanilla(1, 1))
	_check(not e.can_plan_attack(0, attacker.uid, DuelEngine.HERO).is_empty(), "Taunt blocks attacks on the hero")
	_check(not e.can_plan_attack(0, attacker.uid, other.uid).is_empty(), "Taunt blocks attacks on other characters")
	_check(e.can_plan_attack(0, attacker.uid, taunt.uid).is_empty(), "the Taunt character can be attacked")

func _test_haste() -> void:
	var e := _engine()
	_play(e, 0, _card("Flame Warrior"))
	var haste: DuelEngine.Unit = (e.sides[0] as DuelEngine.DuelSide).field.back()
	_play(e, 0, _vanilla(2, 2))
	var plain: DuelEngine.Unit = (e.sides[0] as DuelEngine.DuelSide).field.back()
	_check(haste.can_attack, "Haste character can attack the turn it's played")
	_check(not plain.can_attack, "a character without Haste can't attack the turn it's played")

func _test_ward() -> void:
	var e := _engine()
	var warded := _put(e, 1, _card("Holy Knight"))
	_play(e, 0, _card("Arcane Missile"), {"target": warded.uid})
	_check(warded.hp() == 2 and not warded.ward, "Ward blocks the first damage and is used up")
	_play(e, 0, _card("Arcane Missile"), {"target": warded.uid})
	_check(not e._is_on_board(warded), "the second damage goes through")

func _test_ward_blocks_whole_spell() -> void:
	var e := _engine()
	var warded := _put(e, 1, _card("Wind Spirit"))
	_play(e, 0, _card("Frostbolt"), {"target": warded.uid})
	_check(warded.hp() == 3 and not warded.paralyzed_pending and not warded.ward, "Ward blocks Frostbolt's damage and paralyze together")

func _test_ward_and_buffs() -> void:
	var e := _engine()
	var mine := _put(e, 0, _card("Holy Knight"))
	_play(e, 0, _card("Forest Fury"), {"ally": mine.uid})
	_check(mine.ward and e.attack_of(mine) == 4, "a buff from its own side doesn't use up Ward (§40.2.5)")
	var theirs := _put(e, 1, _card("Holy Knight"))
	_play(e, 0, _card("Cleric Mace"), {"ally": theirs.uid})
	_check(not theirs.ward and e.attack_of(theirs) == 1 and theirs.hp() == 2, "an enemy's buff uses up Ward and is blocked, with the rest of that card's buffs")

func _test_lifelink() -> void:
	var e := _engine()
	var lifelinker := _put(e, 0, _card("Cursed Soul"))
	var life_before: int = (e.sides[0] as DuelEngine.DuelSide).life
	e.resolve_attack_now(0, lifelinker.uid, DuelEngine.HERO)
	_check((e.sides[0] as DuelEngine.DuelSide).life == life_before + 1, "Lifelink gains life equal to damage dealt")

func _test_fortify() -> void:
	var e := _engine()
	var golem := _put(e, 0, _card("Bronze Builder"))
	_check(golem.defense() == 0, "Fortify starts at +0")
	e.end_round()
	_check(golem.defense() == 1, "Fortify adds +1 DEF at the start of your turn")
	for _i in range(30):
		e.end_round()
	_check(golem.fortify == DuelEngine.FORTIFY_CAP, "Fortify stops at +10")

func _test_paralyze() -> void:
	var e := _engine()
	var enemy := _put(e, 1, _vanilla(3, 3))
	_play(e, 0, _card("Glacial Prison"), {"target": enemy.uid})
	e.end_round()
	_check(not enemy.can_attack and enemy.paralyzed, "paralyzed character can't attack on its controller's next turn")
	e.end_round()
	_check(enemy.can_attack, "it can attack again the turn after")

func _test_equipment_and_temp_buffs() -> void:
	var e := _engine()
	var hero := _put(e, 0, _vanilla(1, 2))
	_play(e, 0, _card("Sword of Fire"), {"ally": hero.uid})
	_play(e, 0, _card("Forest Fury"), {"ally": hero.uid})
	_check(e.attack_of(hero) == 7 and hero.hp() == 5, "equipment +3/+0 and +3/+3 until end of turn stack (%d/%d)" % [e.attack_of(hero), hero.hp()])
	e.end_round()
	_check(e.attack_of(hero) == 4 and hero.hp() == 2, "temporary buff ends, equipment stays (%d/%d)" % [e.attack_of(hero), hero.hp()])
	_check((e.sides[0] as DuelEngine.DuelSide).discard.has(_card("Sword of Fire")), "the equipment item card goes to the discard pile")

func _test_death_trigger_returns_itself() -> void:
	var e := _engine()
	var phoenix := _put(e, 1, _card("Phoenix King"))
	_play(e, 0, _card("Thunder Rage"), {"target": phoenix.uid})
	_play(e, 0, _card("Arcane Missile"), {"target": phoenix.uid})
	var side: DuelEngine.DuelSide = e.sides[1]
	_check(not e._is_on_board(phoenix), "Phoenix King is knocked out")
	_check(side.hand.has(_card("Phoenix King")), "When this dies returns Phoenix King itself to hand")

func _test_enter_trigger() -> void:
	var e := _engine()
	_put(e, 1, _card("Pure Mirror"))
	_play(e, 0, _vanilla(1, 1))
	_check((e.sides[0] as DuelEngine.DuelSide).field.is_empty(), "Pure Mirror pings an entering 1/1 to death")
	_play(e, 0, _card("Holy Knight"))
	var knight: DuelEngine.Unit = (e.sides[0] as DuelEngine.DuelSide).field.back()
	_check(knight.hp() == 2 and not knight.ward, "Ward blocks the entry ping")

func _test_enemy_spell_trigger() -> void:
	var e := _engine()
	_put(e, 1, _card("Obsidian Oath"))
	var before: int = (e.sides[0] as DuelEngine.DuelSide).life
	_play(e, 0, _card("Renewal"))
	_check((e.sides[0] as DuelEngine.DuelSide).life == before + 2 - 1, "enemy spell trigger deals 1 to the caster's hero")
	before = (e.sides[0] as DuelEngine.DuelSide).life
	_play(e, 0, _card("Soul Gem"))
	_check((e.sides[0] as DuelEngine.DuelSide).life == before + 1, "items don't set off the spell trigger")

func _test_spell_discount() -> void:
	var e := _engine()
	var side: DuelEngine.DuelSide = e.sides[0]
	_plan(e, 0, _card("Energy Boost"))
	_check(e.cost_of(0, _card("Earthquake")) == 2, "a planned discount makes the next planned spell cost 1 less")
	_check(e.cost_of(0, _card("Dagger of Shadow")) == 4, "items don't get the spell discount")
	_plan(e, 0, _card("Tornado"))
	_check(side.spell_discount == 0 and e.cost_of(0, _card("Earthquake")) == 3, "the discount is used up by the next spell")
	_reveal(e)
	_check(side.spell_discount == 0, "the reveal doesn't add the discount a second time")

func _test_tokens() -> void:
	var e := _engine()
	_play(e, 0, _card("Portal Open"))
	var side: DuelEngine.DuelSide = e.sides[0]
	_check(side.field.size() == 2, "Portal Open makes two tokens")
	var token: DuelEngine.Unit = side.field[0]
	_check(e.attack_of(token) == 1 and token.hp() == 1 and token.is_token, "tokens are 1/1")
	var discard_before := side.discard.size()
	_play(e, 0, _card("Arcane Missile"), {"target": token.uid})
	_check(side.discard.size() == discard_before + 1, "a dead token doesn't go to the discard pile (only the spell does)")

func _test_counters() -> void:
	var e := _engine()
	var guardian := _put(e, 0, _card("Forest Guardian"))
	e.end_round()
	_check(guardian.counters == 1 and e.attack_of(guardian) == 2 and guardian.hp() == 3, "end of turn counter adds +1/+1")

func _test_energy_and_draw() -> void:
	var filler: Array[CardData] = []
	for _i in range(30):
		filler.append(_vanilla(1, 1))
	var e := DuelEngine.new()
	e.setup(filler.duplicate(), filler.duplicate(), "A", "B", false, false, 0)
	e.start()
	var a: DuelEngine.DuelSide = e.sides[0]
	var b: DuelEngine.DuelSide = e.sides[1]
	_check(a.life == 30 and b.life == 30, "heroes start at 30 life")
	_check(a.hand.size() == 6 and b.hand.size() == 6, "opening hand of 5, plus each side's turn 1 draw")
	_check(a.energy == 1 and b.energy == 1, "turn 1 has 1 energy for both sides")
	e.end_round()
	_check(a.energy == 2 and b.max_energy == 2, "energy goes up by 1 each turn")

func _test_planning_costs_and_hides() -> void:
	var e := _engine()
	var a: DuelEngine.DuelSide = e.sides[0]
	a.hand.append(_card("Flame Warrior"))
	a.energy = 3
	_check(e.plan_play(0, 0), "a 3-cost card can be planned with 3 energy")
	_check(a.energy == 0 and a.hand.is_empty() and a.field.is_empty(), "planning pays now, leaves hand and doesn't enter play yet")
	a.hand.append(_card("Lost Wanderer"))
	_check(not e.plan_play(0, 0), "planning can't spend energy you don't have")
	e.lock_in(0)
	_check(not e.plan_play(0, 0), "no more planning after locking in")
	e.lock_in(1)
	_check(a.field.size() == 1 and a.field[0].card == _card("Flame Warrior"), "the planned card enters at the reveal")

func _test_reveal_order_and_initiative() -> void:
	var e := _engine()
	_check(e.initiative == 0, "the first player resolves first on turn 1")
	_plan(e, 0, _vanilla(1, 1, 0, "A"))
	_plan(e, 1, _vanilla(1, 1, 0, "B"))
	var log_lines: Array[String] = []
	e.logged.connect(func(m): log_lines.append(m))
	_reveal(e)
	var a_line := -1
	var b_line := -1
	for i in range(log_lines.size()):
		if a_line < 0 and log_lines[i].contains("plays Test 1/1/0 A"):
			a_line = i
		if b_line < 0 and log_lines[i].contains("plays Test 1/1/0 B"):
			b_line = i
	_check(a_line >= 0 and b_line > a_line, "plays resolve in initiative order")
	_check(e.initiative == 1 and e.turn_number == 2, "initiative passes to the other side next turn")

func _test_revealed_taunt_redirects() -> void:
	var e := _engine()
	var attacker := _put(e, 0, _vanilla(3, 5))
	var b: DuelEngine.DuelSide = e.sides[1]
	e.plan_attack(0, attacker.uid, DuelEngine.HERO)
	_plan(e, 1, _card("Emerald Defender"))
	_reveal(e)
	_check(b.life == 30, "a Taunt character revealed this turn takes the attack instead of the hero")
	_check(b.field.is_empty(), "the 1/2 Taunt is knocked out by the 3 ATK attack")

func _test_attack_lost_when_target_gone() -> void:
	var e := _engine()
	var attacker := _put(e, 0, _vanilla(3, 5))
	var target := _put(e, 1, _vanilla(1, 1))
	e.plan_attack(0, attacker.uid, target.uid)
	_plan(e, 0, _card("Arcane Missile"), {"target": target.uid})
	_reveal(e)
	_check((e.sides[1] as DuelEngine.DuelSide).life == 30, "the attack is lost when its target died earlier in the reveal")
	_check(attacker.hp() == 5, "the attacker takes no damage from a lost attack")

func _test_planned_haste_attack() -> void:
	var e := _engine()
	_plan(e, 0, _card("Flame Warrior"))
	var uids := e.planned_haste_uids(0)
	_check(uids.size() == 1, "a planned Haste character can be given an attack")
	_check(e.plan_attack(0, int(uids[0]), DuelEngine.HERO), "planning the Haste attack works")
	_reveal(e)
	_check((e.sides[1] as DuelEngine.DuelSide).life == 26, "the Haste character enters and attacks the same reveal")

func _test_clear_plan() -> void:
	var e := _engine()
	var a: DuelEngine.DuelSide = e.sides[0]
	a.hand.append(_card("Energy Boost"))
	a.hand.append(_card("Tornado"))
	a.energy = 2
	a.plan_snapshot = {"hand": a.hand.duplicate(), "energy": a.energy, "discount": a.spell_discount}
	e.plan_play(0, 0)
	e.plan_play(0, 0)
	e.clear_plan(0)
	_check(a.hand.size() == 2 and a.energy == 2 and a.spell_discount == 0 and a.plan.is_empty(), "Clear Plan returns cards, energy and discount")

func _soak_ai_games(count: int) -> void:
	var finished := 0
	var bad_states := 0
	for game in range(count):
		var deck_a := _random_deck()
		var deck_b := _random_deck()
		var e := DuelEngine.new()
		e.setup(deck_a, deck_b, "AI A", "AI B", true, true, game % 2)
		e.start()
		for _round in range(400):
			if e.over:
				break
			e.ai_plan(0)
			e.ai_plan(1)
			for u in e.all_units():
				if u.is_dead():
					bad_states += 1
			for s in e.sides:
				if s.field.size() > DuelEngine.MAX_FIELD_SIZE:
					bad_states += 1
		if e.over:
			finished += 1
	_check(bad_states == 0, "no dead characters left on the board and no board over 7 (%d bad states)" % bad_states)
	_check(finished == count, "%d of %d AI games finished" % [finished, count])

func _random_deck() -> Array[CardData]:
	var deck: Array[CardData] = []
	while deck.size() < DuelEngine.DECK_SIZE:
		deck.append(all_cards.pick_random())
	return deck
