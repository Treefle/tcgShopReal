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

## A fresh engine on the first player's turn with filler decks and empty hands.
func _engine() -> DuelEngine:
	var filler: Array[CardData] = []
	for _i in range(30):
		filler.append(_vanilla(1, 1))
	var e := DuelEngine.new()
	e.setup(filler.duplicate(), filler.duplicate(), "A", "B", false, false, 0)
	e.start()
	for s in e.sides:
		s.hand.clear()
	(e.sides[0] as DuelEngine.Side).energy = 99
	return e

func _play(e: DuelEngine, side: int, card: CardData, choices: Dictionary = {}) -> bool:
	var s: DuelEngine.Side = e.sides[side]
	s.hand.append(card)
	s.energy = maxi(s.energy, 99)
	return e.play_card(side, s.hand.size() - 1, choices)

## Puts a character straight onto the board for a side (ready to attack).
func _put(e: DuelEngine, side: int, card: CardData) -> DuelEngine.Unit:
	var previous := e.active
	e.active = side
	_play(e, side, card)
	e.active = previous
	var u: DuelEngine.Unit = (e.sides[side] as DuelEngine.Side).field.back()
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
	e.attack(0, attacker.uid, defender.uid)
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
	_check(not e.can_attack_target(0, attacker.uid, DuelEngine.HERO).is_empty(), "Taunt blocks attacks on the hero")
	_check(not e.can_attack_target(0, attacker.uid, other.uid).is_empty(), "Taunt blocks attacks on other characters")
	_check(e.can_attack_target(0, attacker.uid, taunt.uid).is_empty(), "the Taunt character can be attacked")

func _test_haste() -> void:
	var e := _engine()
	_play(e, 0, _card("Flame Warrior"))
	var haste: DuelEngine.Unit = (e.sides[0] as DuelEngine.Side).field.back()
	_play(e, 0, _vanilla(2, 2))
	var plain: DuelEngine.Unit = (e.sides[0] as DuelEngine.Side).field.back()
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

func _test_lifelink() -> void:
	var e := _engine()
	var lifelinker := _put(e, 0, _card("Cursed Soul"))
	var life_before: int = (e.sides[0] as DuelEngine.Side).life
	e.attack(0, lifelinker.uid, DuelEngine.HERO)
	_check((e.sides[0] as DuelEngine.Side).life == life_before + 1, "Lifelink gains life equal to damage dealt")

func _test_fortify() -> void:
	var e := _engine()
	var golem := _put(e, 0, _card("Bronze Builder"))
	_check(golem.defense() == 0, "Fortify starts at +0")
	e.end_turn()
	e.end_turn()
	_check(golem.defense() == 1, "Fortify adds +1 DEF at the start of your turn")
	for _i in range(30):
		e.end_turn()
	_check(golem.fortify == DuelEngine.FORTIFY_CAP, "Fortify stops at +10")

func _test_paralyze() -> void:
	var e := _engine()
	var enemy := _put(e, 1, _vanilla(3, 3))
	_play(e, 0, _card("Glacial Prison"), {"target": enemy.uid})
	e.end_turn()
	_check(not enemy.can_attack and enemy.paralyzed, "paralyzed character can't attack on its controller's next turn")
	e.end_turn()
	e.end_turn()
	_check(enemy.can_attack, "it can attack again the turn after")

func _test_equipment_and_temp_buffs() -> void:
	var e := _engine()
	var hero := _put(e, 0, _vanilla(1, 2))
	_play(e, 0, _card("Sword of Fire"), {"ally": hero.uid})
	_play(e, 0, _card("Forest Fury"), {"ally": hero.uid})
	_check(e.attack_of(hero) == 7 and hero.hp() == 5, "equipment +3/+0 and +3/+3 until end of turn stack (%d/%d)" % [e.attack_of(hero), hero.hp()])
	e.end_turn()
	_check(e.attack_of(hero) == 4 and hero.hp() == 2, "temporary buff ends, equipment stays (%d/%d)" % [e.attack_of(hero), hero.hp()])
	_check((e.sides[0] as DuelEngine.Side).discard.has(_card("Sword of Fire")), "the equipment item card goes to the discard pile")

func _test_death_trigger_returns_itself() -> void:
	var e := _engine()
	var phoenix := _put(e, 1, _card("Phoenix King"))
	_play(e, 0, _card("Thunder Rage"), {"target": phoenix.uid})
	_play(e, 0, _card("Arcane Missile"), {"target": phoenix.uid})
	var side: DuelEngine.Side = e.sides[1]
	_check(not e._is_on_board(phoenix), "Phoenix King is knocked out")
	_check(side.hand.has(_card("Phoenix King")), "When this dies returns Phoenix King itself to hand")

func _test_enter_trigger() -> void:
	var e := _engine()
	_put(e, 1, _card("Pure Mirror"))
	_play(e, 0, _vanilla(1, 1))
	_check((e.sides[0] as DuelEngine.Side).field.is_empty(), "Pure Mirror pings an entering 1/1 to death")
	_play(e, 0, _card("Holy Knight"))
	var knight: DuelEngine.Unit = (e.sides[0] as DuelEngine.Side).field.back()
	_check(knight.hp() == 2 and not knight.ward, "Ward blocks the entry ping")

func _test_enemy_spell_trigger() -> void:
	var e := _engine()
	_put(e, 1, _card("Obsidian Oath"))
	var before: int = (e.sides[0] as DuelEngine.Side).life
	_play(e, 0, _card("Renewal"))
	_check((e.sides[0] as DuelEngine.Side).life == before + 2 - 1, "enemy spell trigger deals 1 to the caster's hero")
	before = (e.sides[0] as DuelEngine.Side).life
	_play(e, 0, _card("Soul Gem"))
	_check((e.sides[0] as DuelEngine.Side).life == before + 1, "items don't set off the spell trigger")

func _test_spell_discount() -> void:
	var e := _engine()
	var side: DuelEngine.Side = e.sides[0]
	_play(e, 0, _card("Energy Boost"))
	_check(e.cost_of(0, _card("Earthquake")) == 2, "next spell costs 1 less")
	_check(e.cost_of(0, _card("Dagger of Shadow")) == 4, "items don't get the spell discount")
	_play(e, 0, _card("Tornado"))
	_check(side.spell_discount == 0 and e.cost_of(0, _card("Earthquake")) == 3, "the discount is used up by the next spell")

func _test_tokens() -> void:
	var e := _engine()
	_play(e, 0, _card("Portal Open"))
	var side: DuelEngine.Side = e.sides[0]
	_check(side.field.size() == 2, "Portal Open makes two tokens")
	var token: DuelEngine.Unit = side.field[0]
	_check(e.attack_of(token) == 1 and token.hp() == 1 and token.is_token, "tokens are 1/1")
	var discard_before := side.discard.size()
	_play(e, 0, _card("Arcane Missile"), {"target": token.uid})
	_check(side.discard.size() == discard_before + 1, "a dead token doesn't go to the discard pile (only the spell does)")

func _test_counters() -> void:
	var e := _engine()
	var guardian := _put(e, 0, _card("Forest Guardian"))
	e.end_turn()
	_check(guardian.counters == 1 and e.attack_of(guardian) == 2 and guardian.hp() == 3, "end of turn counter adds +1/+1")

func _test_energy_and_draw() -> void:
	var filler: Array[CardData] = []
	for _i in range(30):
		filler.append(_vanilla(1, 1))
	var e := DuelEngine.new()
	e.setup(filler.duplicate(), filler.duplicate(), "A", "B", false, false, 0)
	e.start()
	var a: DuelEngine.Side = e.sides[0]
	var b: DuelEngine.Side = e.sides[1]
	_check(a.life == 30 and b.life == 30, "heroes start at 30 life")
	_check(a.hand.size() == 6 and b.hand.size() == 5, "opening hand of 5, plus the first turn's draw")
	_check(a.energy == 1, "turn 1 has 1 energy")
	e.end_turn()
	e.end_turn()
	_check(a.energy == 2 and a.max_energy == 2, "energy goes up by 1 each turn")

func _soak_ai_games(count: int) -> void:
	var finished := 0
	var bad_states := 0
	for game in range(count):
		var deck_a := _random_deck()
		var deck_b := _random_deck()
		var e := DuelEngine.new()
		e.setup(deck_a, deck_b, "AI A", "AI B", true, true, game % 2)
		e.start()
		for _step in range(3000):
			if e.over:
				break
			var action := e.ai_next_action(e.active)
			match action["type"]:
				"play":
					if not e.play_card(e.active, int(action["hand_index"])):
						e.end_turn()
				"attack":
					if not e.attack(e.active, int(action["attacker"]), int(action["target"])):
						e.end_turn()
				_:
					e.end_turn()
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
