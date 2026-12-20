extends Control
class_name DuelScene

signal duel_finished(winner_name: String, loser_name: String, is_player_victory: bool)
signal duel_closed

const STARTING_LIFE := 20
const STARTING_HAND_SIZE := 5
const DECK_SIZE := 30
const MAX_FIELD_SIZE := 3
const MAX_COPIES_PER_CARD := 2

@onready var turn_label: Label = $Margin/VBox/TopRow/TurnLabel
@onready var phase_label: Label = $Margin/VBox/TopRow/PhaseLabel
@onready var player_summary: Label = $Margin/VBox/PlayersRow/PlayerPanel/PlayerSummary
@onready var opponent_summary: Label = $Margin/VBox/PlayersRow/OpponentPanel/OpponentSummary
@onready var hand_selector: OptionButton = $Margin/VBox/ActionsRow/HandSelector
@onready var attacker_selector: OptionButton = $Margin/VBox/ActionsRow/AttackerSelector
@onready var target_selector: OptionButton = $Margin/VBox/ActionsRow/TargetSelector
@onready var play_ink_button: Button = $Margin/VBox/ActionsRow/PlayInkButton
@onready var play_card_button: Button = $Margin/VBox/ActionsRow/PlayCardButton
@onready var attack_button: Button = $Margin/VBox/ActionsRow/AttackButton
@onready var end_turn_button: Button = $Margin/VBox/ActionsRow/EndTurnButton
@onready var new_duel_button: Button = $Margin/VBox/ActionsRow/NewDuelButton
@onready var log_text: RichTextLabel = $Margin/VBox/LogPanel/LogText
@onready var actions_row: HBoxContainer = $Margin/VBox/ActionsRow
@onready var player_deck_count_label: Label = $Margin/VBox/BoardRow/PlayerDeckPanel/PlayerDeckVBox/PlayerDeckCount
@onready var player_discard_count_label: Label = $Margin/VBox/BoardRow/PlayerDiscardPanel/PlayerDiscardVBox/PlayerDiscardCount
@onready var hand_preview_container: HBoxContainer = $Margin/VBox/BoardRow/PlayerHandPanel/PlayerHandMargin/PlayerHandVBox/PlayerHandScroll/HandPreviewContainer
@onready var deck_stack_front: Panel = $Margin/VBox/BoardRow/PlayerDeckPanel/PlayerDeckStackRoot/StackFront
@onready var deck_stack_mid: Panel = $Margin/VBox/BoardRow/PlayerDeckPanel/PlayerDeckStackRoot/StackMid
@onready var deck_stack_back: Panel = $Margin/VBox/BoardRow/PlayerDeckPanel/PlayerDeckStackRoot/StackBack
@onready var discard_stack_front: Panel = $Margin/VBox/BoardRow/PlayerDiscardPanel/PlayerDiscardStackRoot/StackFront
@onready var discard_stack_mid: Panel = $Margin/VBox/BoardRow/PlayerDiscardPanel/PlayerDiscardStackRoot/StackMid
@onready var discard_stack_back: Panel = $Margin/VBox/BoardRow/PlayerDiscardPanel/PlayerDiscardStackRoot/StackBack

var all_cards: Array[CardData] = []
var players: Array[Dictionary] = []
var current_player_index := 0
var turn_number := 1
var duel_over := false
var configured_player_name := "Player"
var configured_opponent_name := "AI Opponent"
var configured_opponent_style := ""
var configured_player_deck: Array[CardData] = []
var configured_opponent_deck: Array[CardData] = []
var close_button: Button = null

func _ready() -> void:
	randomize()
	play_ink_button.pressed.connect(_on_play_ink_pressed)
	play_card_button.pressed.connect(_on_play_card_pressed)
	attack_button.pressed.connect(_on_attack_pressed)
	end_turn_button.pressed.connect(_on_end_turn_pressed)
	new_duel_button.pressed.connect(_on_new_duel_pressed)
	_create_close_button()
	start_new_duel()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_close_duel()

func configure_match(player_deck: Array[CardData], opponent_deck: Array[CardData], opponent_name: String, opponent_style: String = "") -> void:
	configured_player_deck = player_deck.duplicate()
	configured_opponent_deck = opponent_deck.duplicate()
	if not opponent_name.is_empty():
		configured_opponent_name = opponent_name
	configured_opponent_style = opponent_style
	if is_node_ready():
		start_new_duel()

func start_new_duel() -> void:
	all_cards = _load_cards_from_directory("res://resources/cards")
	if all_cards.is_empty():
		push_warning("No cards found in res://resources/cards")

	players.clear()
	var player_deck = configured_player_deck if not configured_player_deck.is_empty() else _build_deck(all_cards)
	var ai_deck = configured_opponent_deck if not configured_opponent_deck.is_empty() else _build_deck(all_cards)
	players.append(_create_player_state(configured_player_name, false, player_deck.duplicate()))
	players.append(_create_player_state(configured_opponent_name, true, ai_deck.duplicate()))

	for player in players:
		_draw_cards(player, STARTING_HAND_SIZE)

	current_player_index = 0
	turn_number = 1
	duel_over = false
	log_text.clear()
	_log("New duel started. First to reduce opponent life to 0 wins.")
	if not configured_opponent_style.is_empty():
		_log("Opponent style: %s" % configured_opponent_style)
	_start_turn(false)

func _create_player_state(name: String, is_ai: bool, deck: Array[CardData]) -> Dictionary:
	return {
		"name": name,
		"is_ai": is_ai,
		"life": STARTING_LIFE,
		"deck": deck,
		"hand": [] as Array[CardData],
		"discard": [] as Array[CardData],
		"inkwell": [] as Array[CardData],
		"available_ink": 0,
		"field": [] as Array[Dictionary],
		"location": null,
		"has_inked_this_turn": false
	}

func _load_cards_from_directory(directory_path: String) -> Array[CardData]:
	var loaded_cards: Array[CardData] = []
	var dir := DirAccess.open(directory_path)
	if not dir:
		return loaded_cards

	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".tres"):
			var card = load(directory_path + "/" + file_name) as CardData
			if card:
				loaded_cards.append(card)
		file_name = dir.get_next()
	dir.list_dir_end()
	return loaded_cards

func _build_deck(card_pool: Array[CardData]) -> Array[CardData]:
	var creatures: Array[CardData] = []
	var support: Array[CardData] = []
	var locations: Array[CardData] = []

	for card in card_pool:
		match card.card_type:
			CardData.CardType.CHARACTER:
				creatures.append(card)
			CardData.CardType.LOCATION:
				locations.append(card)
			_:
				support.append(card)

	var deck: Array[CardData] = []
	var copy_count := {}

	deck.append_array(_pick_with_copy_limit(creatures, 20, copy_count))
	deck.append_array(_pick_with_copy_limit(support, 8, copy_count))
	deck.append_array(_pick_with_copy_limit(locations, 2, copy_count))

	if deck.size() < DECK_SIZE:
		deck.append_array(_pick_with_copy_limit(card_pool, DECK_SIZE - deck.size(), copy_count))

	deck.shuffle()
	if deck.size() > DECK_SIZE:
		deck.resize(DECK_SIZE)
	return deck

func _pick_with_copy_limit(source: Array[CardData], amount: int, copy_count: Dictionary) -> Array[CardData]:
	var picks: Array[CardData] = []
	if source.is_empty() or amount <= 0:
		return picks

	var attempts := 0
	while picks.size() < amount and attempts < 600:
		attempts += 1
		var candidate = source.pick_random()
		if candidate == null:
			continue
		var current_count = int(copy_count.get(candidate.card_id, 0))
		if current_count >= MAX_COPIES_PER_CARD:
			continue
		copy_count[candidate.card_id] = current_count + 1
		picks.append(candidate)
	return picks

func _draw_cards(player: Dictionary, count: int) -> void:
	for _i in range(count):
		var deck: Array[CardData] = player["deck"]
		if deck.is_empty():
			player["life"] = int(player["life"]) - 1
			_log("%s takes 1 fatigue damage." % player["name"])
			continue
		var card = deck.pop_back()
		(player["hand"] as Array[CardData]).append(card)

func _start_turn(should_draw: bool = true) -> void:
	if duel_over:
		return

	var player = players[current_player_index]
	player["available_ink"] = (player["inkwell"] as Array[CardData]).size()
	player["has_inked_this_turn"] = false
	for creature in player["field"]:
		creature["can_attack"] = not bool(creature.get("summoning_sick", false))
		creature["summoning_sick"] = false

	if should_draw:
		_draw_cards(player, 1)

	_log("%s starts turn %d." % [player["name"], turn_number])
	_update_ui()

	if bool(player["is_ai"]):
		_run_ai_turn()

func _on_play_ink_pressed() -> void:
	if duel_over or _is_ai_turn():
		return
	_play_selected_card_as_ink(players[current_player_index])

func _on_play_card_pressed() -> void:
	if duel_over or _is_ai_turn():
		return
	_play_selected_card(players[current_player_index], players[1 - current_player_index])

func _on_attack_pressed() -> void:
	if duel_over or _is_ai_turn():
		return
	_attack_selected(players[current_player_index], players[1 - current_player_index])

func _on_end_turn_pressed() -> void:
	if duel_over or _is_ai_turn():
		return
	_end_turn()

func _on_new_duel_pressed() -> void:
	start_new_duel()

func _create_close_button() -> void:
	close_button = Button.new()
	close_button.text = "Close Duel"
	close_button.pressed.connect(_close_duel)
	actions_row.add_child(close_button)

func _close_duel() -> void:
	duel_closed.emit()
	queue_free()

func _play_selected_card_as_ink(player: Dictionary) -> void:
	if bool(player["has_inked_this_turn"]):
		_log("You can only ink once per turn.")
		return

	var hand: Array[CardData] = player["hand"]
	var hand_index := hand_selector.selected
	if hand_index < 0 or hand_index >= hand.size():
		_log("Select a hand card first.")
		return

	var card = hand[hand_index]
	if not card.can_be_inked:
		_log("%s cannot be placed into the inkwell." % card.card_name)
		return

	hand.remove_at(hand_index)
	(player["inkwell"] as Array[CardData]).append(card)
	player["has_inked_this_turn"] = true
	player["available_ink"] = int(player["available_ink"]) + 1
	_log("%s inks %s." % [player["name"], card.card_name])
	_update_ui()

func _play_selected_card(active_player: Dictionary, opposing_player: Dictionary) -> void:
	var hand: Array[CardData] = active_player["hand"]
	var hand_index := hand_selector.selected
	if hand_index < 0 or hand_index >= hand.size():
		_log("Select a hand card first.")
		return

	var card = hand[hand_index]
	if int(active_player["available_ink"]) < card.energy_cost:
		_log("Not enough ink to play %s." % card.card_name)
		return

	if card.card_type == CardData.CardType.CHARACTER and (active_player["field"] as Array).size() >= MAX_FIELD_SIZE:
		_log("Field is full. Max %d creatures." % MAX_FIELD_SIZE)
		return

	hand.remove_at(hand_index)
	active_player["available_ink"] = int(active_player["available_ink"]) - card.energy_cost

	if card.card_type == CardData.CardType.CHARACTER:
		(active_player["field"] as Array).append({
			"card": card,
			"current_hp": card.hp,
			"bonus_attack": 0,
			"can_attack": false,
			"summoning_sick": true
		})
		_log("%s plays creature %s." % [active_player["name"], card.card_name])
	elif card.card_type == CardData.CardType.LOCATION:
		var existing_location: CardData = active_player["location"]
		if existing_location:
			_send_to_discard(active_player, existing_location)
		active_player["location"] = card
		_log("%s establishes location %s." % [active_player["name"], card.card_name])
	else:
		_resolve_support_card(active_player, opposing_player, card)
		_send_to_discard(active_player, card)

	_cleanup_dead_creatures(active_player)
	_cleanup_dead_creatures(opposing_player)
	_check_for_winner()
	_update_ui()

func _resolve_support_card(active_player: Dictionary, opposing_player: Dictionary, card: CardData) -> void:
	var enemy_field: Array[Dictionary] = opposing_player["field"]
	var ally_field: Array[Dictionary] = active_player["field"]

	if card.card_type == CardData.CardType.ITEM:
		if ally_field.is_empty():
			active_player["life"] = int(active_player["life"]) + 1
			_log("%s plays %s and gains 1 life." % [active_player["name"], card.card_name])
			return
		var target: Dictionary = ally_field[0]
		target["bonus_attack"] = int(target.get("bonus_attack", 0)) + 1
		target["current_hp"] = int(target["current_hp"]) + 1
		_log("%s equips %s: %s gets +1/+1." % [active_player["name"], card.card_name, target["card"].card_name])
		return

	if enemy_field.is_empty():
		opposing_player["life"] = int(opposing_player["life"]) - 2
		_log("%s uses %s for 2 direct damage." % [active_player["name"], card.card_name])
		return

	var enemy_target: Dictionary = enemy_field[0]
	enemy_target["current_hp"] = int(enemy_target["current_hp"]) - 2
	_log("%s casts %s dealing 2 damage to %s." % [active_player["name"], card.card_name, enemy_target["card"].card_name])

func _attack_selected(active_player: Dictionary, opposing_player: Dictionary) -> void:
	var attacker_idx := attacker_selector.selected
	var target_idx := target_selector.selected

	var attackers: Array[Dictionary] = active_player["field"]
	if attacker_idx < 0 or attacker_idx >= attackers.size():
		_log("Select an attacker.")
		return

	var attacker: Dictionary = attackers[attacker_idx]
	if not bool(attacker.get("can_attack", false)):
		_log("Selected creature cannot attack this turn.")
		return

	if target_idx <= 0:
		var face_damage = max(1, _calculate_attack_power(active_player, attacker))
		opposing_player["life"] = int(opposing_player["life"]) - face_damage
		attacker["can_attack"] = false
		_log("%s attacks directly for %d." % [attacker["card"].card_name, face_damage])
		_check_for_winner()
		_update_ui()
		return

	var defenders: Array[Dictionary] = opposing_player["field"]
	var defender_idx := target_idx - 1
	if defender_idx < 0 or defender_idx >= defenders.size():
		_log("Invalid target selected.")
		return

	var defender: Dictionary = defenders[defender_idx]
	var attacker_card: CardData = attacker["card"]
	var defender_card: CardData = defender["card"]

	var attacker_advantage = CardData.get_elemental_bonus(attacker_card.element, defender_card.element)
	var defender_advantage = CardData.get_elemental_bonus(defender_card.element, attacker_card.element)

	var damage_to_defender = max(0, _calculate_attack_power(active_player, attacker) + attacker_advantage)
	var damage_to_attacker = max(0, _calculate_attack_power(opposing_player, defender) + defender_advantage)

	defender["current_hp"] = int(defender["current_hp"]) - damage_to_defender
	attacker["current_hp"] = int(attacker["current_hp"]) - damage_to_attacker
	attacker["can_attack"] = false

	_log("%s (%s) attacks %s (%s): %d dealt, %d received." % [
		attacker_card.card_name,
		attacker_card.get_element_name(),
		defender_card.card_name,
		defender_card.get_element_name(),
		damage_to_defender,
		damage_to_attacker
	])

	_cleanup_dead_creatures(active_player)
	_cleanup_dead_creatures(opposing_player)
	_check_for_winner()
	_update_ui()

func _calculate_attack_power(player: Dictionary, creature: Dictionary) -> int:
	var card: CardData = creature["card"]
	var power = card.attack + int(creature.get("bonus_attack", 0))
	var location: CardData = player["location"]
	if location and location.element == card.element:
		power += max(1, location.location_power_bonus)
	return max(0, power)

func _cleanup_dead_creatures(player: Dictionary) -> void:
	var field: Array[Dictionary] = player["field"]
	for i in range(field.size() - 1, -1, -1):
		if int(field[i]["current_hp"]) <= 0:
			_log("%s is knocked out." % field[i]["card"].card_name)
			_send_to_discard(player, field[i]["card"])
			field.remove_at(i)

func _send_to_discard(player: Dictionary, card: CardData) -> void:
	if card == null:
		return
	(player["discard"] as Array[CardData]).append(card)

func _end_turn() -> void:
	if duel_over:
		return
	current_player_index = 1 - current_player_index
	if current_player_index == 0:
		turn_number += 1
	_start_turn(true)

func _run_ai_turn() -> void:
	await get_tree().create_timer(0.25).timeout
	if duel_over:
		return

	var ai = players[current_player_index]
	var enemy = players[1 - current_player_index]

	_play_first_inkable(ai)
	await get_tree().create_timer(0.2).timeout

	while _play_best_affordable_card(ai, enemy):
		await get_tree().create_timer(0.2).timeout
		if duel_over:
			return

	_ai_attack_phase(ai, enemy)
	await get_tree().create_timer(0.2).timeout
	if not duel_over:
		_end_turn()

func _play_first_inkable(player: Dictionary) -> void:
	if bool(player["has_inked_this_turn"]):
		return
	var hand: Array[CardData] = player["hand"]
	for i in range(hand.size()):
		var card = hand[i]
		if card.can_be_inked:
			hand.remove_at(i)
			(player["inkwell"] as Array[CardData]).append(card)
			player["has_inked_this_turn"] = true
			player["available_ink"] = int(player["available_ink"]) + 1
			_log("%s inks %s." % [player["name"], card.card_name])
			_update_ui()
			return

func _play_best_affordable_card(player: Dictionary, opponent: Dictionary) -> bool:
	var hand: Array[CardData] = player["hand"]
	var playable_index := -1
	var highest_cost := -1

	for i in range(hand.size()):
		var card = hand[i]
		if card.energy_cost > int(player["available_ink"]):
			continue
		if card.card_type == CardData.CardType.CHARACTER and (player["field"] as Array).size() >= MAX_FIELD_SIZE:
			continue
		if card.energy_cost > highest_cost:
			highest_cost = card.energy_cost
			playable_index = i

	if playable_index == -1:
		return false

	hand_selector.select(playable_index)
	_play_selected_card(player, opponent)
	return true

func _ai_attack_phase(ai: Dictionary, enemy: Dictionary) -> void:
	var field: Array[Dictionary] = ai["field"]
	for i in range(field.size()):
		if duel_over:
			return
		if not bool(field[i].get("can_attack", false)):
			continue
		attacker_selector.select(i)
		if (enemy["field"] as Array).is_empty():
			target_selector.select(0)
			_attack_selected(ai, enemy)
			continue
		var weakest_idx := _find_weakest_enemy(enemy)
		target_selector.select(weakest_idx + 1)
		_attack_selected(ai, enemy)

func _find_weakest_enemy(player: Dictionary) -> int:
	var field: Array[Dictionary] = player["field"]
	var lowest_hp := 99999
	var lowest_idx := 0
	for i in range(field.size()):
		var hp = int(field[i]["current_hp"])
		if hp < lowest_hp:
			lowest_hp = hp
			lowest_idx = i
	return lowest_idx

func _check_for_winner() -> void:
	if duel_over:
		return
	for player in players:
		if int(player["life"]) <= 0:
			duel_over = true
			var loser_index = players.find(player)
			var winner_index = 1 - loser_index
			var winner = players[winner_index]
			var is_player_win = (winner_index == 0)
			_log("%s wins the duel!" % winner["name"])
			duel_finished.emit(str(winner["name"]), str(player["name"]), is_player_win)
			_update_ui()
			return

func _is_ai_turn() -> bool:
	return bool(players[current_player_index]["is_ai"])

func _update_ui() -> void:
	var active = players[current_player_index]
	var waiting = players[1 - current_player_index]

	turn_label.text = "Turn %d" % turn_number
	phase_label.text = "%s turn" % active["name"]

	var human = players[0]
	var ai = players[1]
	player_summary.text = _build_player_summary(human)
	opponent_summary.text = _build_player_summary(ai)

	hand_selector.clear()
	var hand: Array[CardData] = active["hand"]
	for i in range(hand.size()):
		var card = hand[i]
		hand_selector.add_item("%d) %s [%s] C%d" % [i + 1, card.card_name, card.get_type_name(), card.energy_cost])
	if hand_selector.item_count > 0:
		hand_selector.select(0)

	attacker_selector.clear()
	var field: Array[Dictionary] = active["field"]
	for i in range(field.size()):
		var creature: Dictionary = field[i]
		var card: CardData = creature["card"]
		var can_attack = "Ready" if bool(creature.get("can_attack", false)) else "Resting"
		attacker_selector.add_item("%d) %s %dHP (%s)" % [i + 1, card.card_name, int(creature["current_hp"]), can_attack])
	if attacker_selector.item_count > 0:
		attacker_selector.select(0)

	target_selector.clear()
	target_selector.add_item("Opponent Core")
	var enemy_field: Array[Dictionary] = waiting["field"]
	for i in range(enemy_field.size()):
		var enemy_creature: Dictionary = enemy_field[i]
		var enemy_card: CardData = enemy_creature["card"]
		target_selector.add_item("%d) %s %dHP" % [i + 1, enemy_card.card_name, int(enemy_creature["current_hp"])])
	target_selector.select(0)

	var allow_input = not duel_over and not _is_ai_turn()
	play_ink_button.disabled = not allow_input
	play_card_button.disabled = not allow_input
	attack_button.disabled = not allow_input
	end_turn_button.disabled = not allow_input

	if players.size() >= 1:
		var human_player = players[0]
		var deck_count = (human_player["deck"] as Array).size()
		var discard_count = (human_player["discard"] as Array).size()
		player_deck_count_label.text = str(deck_count)
		player_discard_count_label.text = str(discard_count)
		_update_stack_visual(deck_count, deck_stack_front, deck_stack_mid, deck_stack_back)
		_update_stack_visual(discard_count, discard_stack_front, discard_stack_mid, discard_stack_back)
		_refresh_hand_preview(human_player, allow_input and current_player_index == 0)

func _build_player_summary(player: Dictionary) -> String:
	var location_text = "None"
	var location: CardData = player["location"]
	if location:
		location_text = "%s (%s +%d)" % [location.card_name, location.get_element_name(), max(1, location.location_power_bonus)]
	return "%s\nLife: %d\nDeck: %d  Hand: %d  Discard: %d\nInk: %d/%d\nField: %d/%d\nLocation: %s" % [
		player["name"],
		int(player["life"]),
		(player["deck"] as Array).size(),
		(player["hand"] as Array).size(),
		(player["discard"] as Array).size(),
		int(player["available_ink"]),
		(player["inkwell"] as Array).size(),
		(player["field"] as Array).size(),
		MAX_FIELD_SIZE,
		location_text
	]

func _refresh_hand_preview(player: Dictionary, can_interact: bool) -> void:
	for child in hand_preview_container.get_children():
		child.queue_free()

	var hand: Array[CardData] = player["hand"]
	if hand.is_empty():
		var empty_label := Label.new()
		empty_label.text = "No cards in hand"
		empty_label.add_theme_color_override("font_color", Color(0.7, 0.7, 0.78, 1.0))
		hand_preview_container.add_child(empty_label)
		return

	for i in range(hand.size()):
		var card = hand[i]
		var card_button := Button.new()
		card_button.custom_minimum_size = Vector2(170, 78)
		card_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card_button.text = "%s\n%s %s • C%d" % [
			card.card_name,
			card.get_element_name(),
			card.get_type_name(),
			card.energy_cost
		]
		card_button.disabled = not can_interact
		card_button.pressed.connect(_on_hand_preview_pressed.bind(i))
		hand_preview_container.add_child(card_button)

func _on_hand_preview_pressed(hand_index: int) -> void:
	if duel_over or _is_ai_turn():
		return
	if hand_index < 0 or hand_index >= hand_selector.item_count:
		return
	hand_selector.select(hand_index)

func _update_stack_visual(count: int, front: CanvasItem, mid: CanvasItem, back: CanvasItem) -> void:
	front.visible = count > 0
	mid.visible = count > 5
	back.visible = count > 12

func _log(message: String) -> void:
	log_text.append_text(message + "\n")
	log_text.scroll_to_line(log_text.get_line_count())
