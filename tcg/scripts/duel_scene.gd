extends Control
class_name DuelScene

## Duel screen. The rules live in DuelEngine (scripts/duel/duel_engine.gd);
## this script shows the state, asks the player for choices and runs the AI.
## Turns are plan, then reveal: you plan cards and attacks, lock in, and both
## sides' plans resolve together (DESIGN.md §40.4).

signal duel_finished(winner_name: String, loser_name: String, is_player_victory: bool)
signal duel_closed
signal choice_made(index: int)

const MAX_COPIES_PER_CARD := 2
const PLAYER := 0
const OPPONENT := 1
const CHOICE_CANCELLED := -1

@onready var turn_label: Label = $Margin/VBox/TopRow/TurnLabel
@onready var phase_label: Label = $Margin/VBox/TopRow/PhaseLabel
@onready var player_summary: Label = $Margin/VBox/PlayersRow/PlayerPanel/PlayerSummary
@onready var opponent_summary: Label = $Margin/VBox/PlayersRow/OpponentPanel/OpponentSummary
@onready var hand_selector: OptionButton = $Margin/VBox/ActionsRow/HandSelector
@onready var attacker_selector: OptionButton = $Margin/VBox/ActionsRow/AttackerSelector
@onready var target_selector: OptionButton = $Margin/VBox/ActionsRow/TargetSelector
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

var engine: DuelEngine = null
var all_cards: Array[CardData] = []
var configured_player_name := "Player"
var configured_opponent_name := "AI Opponent"
var configured_opponent_style := ""
var configured_player_deck: Array[CardData] = []
var configured_opponent_deck: Array[CardData] = []
var close_button: Button = null
var clear_plan_button: Button = null

var _attacker_uids: Array[int] = []
var _target_uids: Array[int] = []
var _choosing := false
var _choice_overlay: Control = null
var _duel_serial := 0

func _ready() -> void:
	randomize()
	play_card_button.pressed.connect(_on_play_card_pressed)
	attack_button.pressed.connect(_on_attack_pressed)
	end_turn_button.pressed.connect(_on_end_turn_pressed)
	new_duel_button.pressed.connect(_on_new_duel_pressed)
	play_card_button.text = "Plan Card"
	attack_button.text = "Plan Attack"
	end_turn_button.text = "Lock In & Reveal"
	clear_plan_button = Button.new()
	clear_plan_button.text = "Clear Plan"
	clear_plan_button.pressed.connect(_on_clear_plan_pressed)
	actions_row.add_child(clear_plan_button)
	actions_row.move_child(clear_plan_button, end_turn_button.get_index())
	_create_close_button()
	start_new_duel()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _choosing:
			choice_made.emit(CHOICE_CANCELLED)
		else:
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
	if _choosing:
		choice_made.emit(CHOICE_CANCELLED)
	_duel_serial += 1
	all_cards = _load_cards_from_directory("res://resources/cards")
	if all_cards.is_empty():
		push_warning("No cards found in res://resources/cards")

	var player_deck: Array[CardData] = configured_player_deck if not configured_player_deck.is_empty() else _build_deck(all_cards)
	var ai_deck: Array[CardData] = configured_opponent_deck if not configured_opponent_deck.is_empty() else _build_deck(all_cards)

	if engine:
		engine.logged.disconnect(_log)
		engine.state_changed.disconnect(_update_ui)
		engine.game_over.disconnect(_on_game_over)
	engine = DuelEngine.new()
	engine.logged.connect(_log)
	engine.state_changed.connect(_update_ui)
	engine.game_over.connect(_on_game_over)
	engine.setup(player_deck.duplicate(), ai_deck.duplicate(), configured_player_name, configured_opponent_name, false, true, PLAYER)

	log_text.clear()
	if not configured_opponent_style.is_empty():
		_log("Opponent style: %s" % configured_opponent_style)
	engine.start()
	_maybe_ai_plan()

func _load_cards_from_directory(directory_path: String) -> Array[CardData]:
	var loaded_cards: Array[CardData] = []
	var dir := DirAccess.open(directory_path)
	if not dir:
		return loaded_cards

	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and (file_name.ends_with(".tres") or file_name.ends_with(".tres.remap")):
			var card = load(directory_path + "/" + file_name.trim_suffix(".remap")) as CardData
			if card and card.card_type != CardData.CardType.ENERGY:
				loaded_cards.append(card)
		file_name = dir.get_next()
	dir.list_dir_end()
	return loaded_cards

func _build_deck(card_pool: Array[CardData]) -> Array[CardData]:
	var characters: Array[CardData] = []
	var support: Array[CardData] = []
	var locations: Array[CardData] = []

	for card in card_pool:
		match card.card_type:
			CardData.CardType.CHARACTER:
				characters.append(card)
			CardData.CardType.LOCATION:
				locations.append(card)
			CardData.CardType.ENERGY:
				pass
			_:
				support.append(card)

	var deck: Array[CardData] = []
	var copy_count := {}

	deck.append_array(_pick_with_copy_limit(characters, 20, copy_count))
	deck.append_array(_pick_with_copy_limit(support, 8, copy_count))
	deck.append_array(_pick_with_copy_limit(locations, 2, copy_count))

	if deck.size() < DuelEngine.DECK_SIZE:
		deck.append_array(_pick_with_copy_limit(card_pool, DuelEngine.DECK_SIZE - deck.size(), copy_count))

	deck.shuffle()
	if deck.size() > DuelEngine.DECK_SIZE:
		deck.resize(DuelEngine.DECK_SIZE)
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

# --- Player actions --------------------------------------------------------

func _on_play_card_pressed() -> void:
	if not _player_can_act():
		return
	var hand_index := hand_selector.selected
	var reason := engine.can_plan_play(PLAYER, hand_index)
	if not reason.is_empty():
		_log(reason)
		return
	var card: CardData = _side(PLAYER).hand[hand_index]
	var effects := CardRules.effects_for(card, CardRules.TRIGGER_ON_PLAY)
	var serial := _duel_serial
	var choices = await _ask_choices(effects, card)
	if serial != _duel_serial or choices == null:
		return
	engine.plan_play(PLAYER, hand_index, choices)

func _on_attack_pressed() -> void:
	if not _player_can_act():
		return
	var a_index := attacker_selector.selected
	var t_index := target_selector.selected
	if a_index < 0 or a_index >= _attacker_uids.size():
		_log("Select one of your characters to attack with.")
		return
	if t_index < 0 or t_index >= _target_uids.size():
		_log("Select a target.")
		return
	var attacker_uid := _attacker_uids[a_index]
	var target_uid := _target_uids[t_index]
	var reason := engine.can_plan_attack(PLAYER, attacker_uid, target_uid)
	if not reason.is_empty():
		_log(reason)
		return
	var attacker := engine.unit_by_uid(attacker_uid)
	var attacker_card: CardData = attacker.card if attacker else engine.planned_card_for_uid(PLAYER, attacker_uid)
	var effects := CardRules.effects_for(attacker_card, CardRules.TRIGGER_ON_ATTACK)
	var serial := _duel_serial
	var choices = await _ask_choices(effects, null)
	if serial != _duel_serial or choices == null:
		return
	engine.plan_attack(PLAYER, attacker_uid, target_uid, choices)

func _on_end_turn_pressed() -> void:
	if not _player_can_act():
		return
	engine.lock_in(PLAYER)
	_maybe_ai_plan()

func _on_clear_plan_pressed() -> void:
	if not _player_can_act():
		return
	engine.clear_plan(PLAYER)

func _on_new_duel_pressed() -> void:
	start_new_duel()

func _player_can_act() -> bool:
	return engine != null and not engine.over and engine.phase == DuelEngine.Phase.PLAN and not _side(PLAYER).locked and not _choosing

## Asks the player for each choice the effects need. Returns null if cancelled.
## Choices with one option are taken without asking.
func _ask_choices(effects: Array, playing_card: CardData) -> Variant:
	var choices := {}
	var playing_character := playing_card != null and playing_card.card_type == CardData.CardType.CHARACTER
	for need in CardRules.choices_needed(effects):
		var labels: Array[String] = []
		var values: Array[int] = []
		var title := ""
		match need:
			"target":
				title = "Choose a target character (%s). If it's gone at the reveal, one is picked for you." % _effect_summary(effects, CardRules.TARGET_KINDS)
				for u in _side(OPPONENT).field:
					labels.append("Enemy: %s" % engine.describe_unit(u))
					values.append(u.uid)
				for u in _side(PLAYER).field:
					labels.append("Yours: %s" % engine.describe_unit(u))
					values.append(u.uid)
			"ally":
				title = "Choose a character to %s" % _effect_summary(effects, CardRules.ALLY_KINDS)
				if playing_character:
					labels.append("This character: %s" % playing_card.card_name)
					values.append(DuelEngine.SELF)
				for u in _side(PLAYER).field:
					labels.append("Yours: %s" % engine.describe_unit(u))
					values.append(u.uid)
				for u in _side(OPPONENT).field:
					labels.append("Enemy: %s" % engine.describe_unit(u))
					values.append(u.uid)
			"discard":
				title = "Choose a card to return from your discard pile"
				var discard: Array[CardData] = _side(PLAYER).discard
				for i in range(discard.size()):
					labels.append("%s [%s] C%d" % [discard[i].card_name, discard[i].get_type_name(), discard[i].energy_cost])
					values.append(i)
		if values.is_empty():
			continue
		var picked := 0
		if values.size() > 1:
			picked = await _choose(title, labels)
		if picked == CHOICE_CANCELLED:
			_log("Cancelled.")
			return null
		if need == "discard":
			choices["discard_card"] = _side(PLAYER).discard[values[picked]]
		else:
			choices[need] = values[picked]
	return choices

func _effect_summary(effects: Array, kinds: Array) -> String:
	var parts: Array[String] = []
	for effect in effects:
		if effect["kind"] in kinds:
			parts.append(CardRules.describe_effect(effect))
	return ", ".join(parts)

func _choose(title: String, labels: Array[String]) -> int:
	_choosing = true
	_update_ui()
	_choice_overlay = PanelContainer.new()
	_choice_overlay.set_anchors_preset(Control.PRESET_CENTER)
	_choice_overlay.custom_minimum_size = Vector2(520, 0)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_choice_overlay.add_child(vbox)
	var heading := Label.new()
	heading.text = title
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(heading)
	for i in range(labels.size()):
		var button := Button.new()
		button.text = labels[i]
		button.pressed.connect(func(): choice_made.emit(i))
		vbox.add_child(button)
	var cancel := Button.new()
	cancel.text = "Cancel"
	cancel.pressed.connect(func(): choice_made.emit(CHOICE_CANCELLED))
	vbox.add_child(cancel)
	add_child(_choice_overlay)
	_choice_overlay.position = (size - _choice_overlay.get_combined_minimum_size()) * 0.5

	var picked: int = await choice_made
	if is_instance_valid(_choice_overlay):
		_choice_overlay.queue_free()
	_choice_overlay = null
	_choosing = false
	_update_ui()
	return picked

# --- AI --------------------------------------------------------------------

## The AI plans its whole turn as soon as the turn starts, from what it can
## see then. Its plan stays hidden until the reveal.
func _maybe_ai_plan() -> void:
	if engine == null or engine.over or engine.phase != DuelEngine.Phase.PLAN:
		return
	for i in range(engine.sides.size()):
		if _side(i).is_ai and not _side(i).locked:
			engine.ai_plan(i)

# --- Results ---------------------------------------------------------------

func _on_game_over(winner_index: int) -> void:
	if winner_index < 0:
		duel_finished.emit("", "", false)
		return
	var winner_side := _side(winner_index)
	var loser_side := _side(1 - winner_index)
	duel_finished.emit(winner_side.name, loser_side.name, winner_index == PLAYER)

func _create_close_button() -> void:
	close_button = Button.new()
	close_button.text = "Close Duel"
	close_button.pressed.connect(_close_duel)
	actions_row.add_child(close_button)

func _close_duel() -> void:
	_duel_serial += 1
	duel_closed.emit()
	queue_free()

# --- UI --------------------------------------------------------------------

func _side(index: int) -> DuelEngine.DuelSide:
	return engine.sides[index]

func _update_ui() -> void:
	if engine == null or engine.sides.size() < 2:
		return
	turn_label.text = "Turn %d" % engine.turn_number
	if engine.over:
		phase_label.text = "Duel over"
	elif _side(PLAYER).locked:
		phase_label.text = "Locked in. Waiting for the reveal."
	else:
		phase_label.text = "Plan your cards and attacks, then lock in"

	player_summary.text = _build_player_summary(PLAYER)
	opponent_summary.text = _build_player_summary(OPPONENT)

	var human := _side(PLAYER)
	var previous_hand := hand_selector.selected
	hand_selector.clear()
	for i in range(human.hand.size()):
		var card: CardData = human.hand[i]
		hand_selector.add_item("%d) %s [%s] C%d" % [i + 1, card.card_name, card.get_type_name(), engine.cost_of(PLAYER, card)])
	if hand_selector.item_count > 0:
		hand_selector.select(clampi(previous_hand, 0, hand_selector.item_count - 1))

	attacker_selector.clear()
	_attacker_uids.clear()
	var planned_attackers := _planned_attackers()
	for u in human.field:
		var state := "Ready"
		if u.uid in planned_attackers:
			state = "Attack planned"
		elif u.paralyzed:
			state = "Paralyzed"
		elif not u.can_attack:
			state = "Resting"
		attacker_selector.add_item("%s %d/%d (%s)" % [u.display_name(), engine.attack_of(u), u.hp(), state])
		_attacker_uids.append(u.uid)
	for uid in engine.planned_haste_uids(PLAYER):
		var card := engine.planned_card_for_uid(PLAYER, uid)
		var haste_state: String = "Attack planned" if uid in planned_attackers else "Planned, Haste"
		attacker_selector.add_item("%s %d/%d (%s)" % [card.card_name, card.attack, card.hp, haste_state])
		_attacker_uids.append(uid)
	if attacker_selector.item_count > 0:
		attacker_selector.select(0)

	target_selector.clear()
	_target_uids.clear()
	var taunts := engine.taunt_units(OPPONENT)
	if taunts.is_empty():
		target_selector.add_item("Enemy hero (%d life)" % _side(OPPONENT).life)
		_target_uids.append(DuelEngine.HERO)
	for u in _side(OPPONENT).field:
		if not taunts.is_empty() and not u.has("Taunt"):
			continue
		target_selector.add_item("%s %d/%d DEF %d%s" % [u.display_name(), engine.attack_of(u), u.hp(), u.defense(), " (Taunt)" if u.has("Taunt") else ""])
		_target_uids.append(u.uid)
	if target_selector.item_count > 0:
		target_selector.select(0)

	var allow_input := _player_can_act()
	play_card_button.disabled = not allow_input
	attack_button.disabled = not allow_input
	end_turn_button.disabled = not allow_input
	clear_plan_button.disabled = not allow_input or human.plan.is_empty()
	hand_selector.disabled = _choosing
	attacker_selector.disabled = _choosing
	target_selector.disabled = _choosing

	var deck_count := human.deck.size()
	var discard_count := human.discard.size()
	player_deck_count_label.text = str(deck_count)
	player_discard_count_label.text = str(discard_count)
	_update_stack_visual(deck_count, deck_stack_front, deck_stack_mid, deck_stack_back)
	_update_stack_visual(discard_count, discard_stack_front, discard_stack_mid, discard_stack_back)
	_refresh_hand_preview(human, allow_input)

func _planned_attackers() -> Array:
	var result: Array = []
	for entry in _side(PLAYER).plan:
		if entry["type"] == "attack":
			result.append(int(entry["attacker"]))
	return result

func _build_player_summary(index: int) -> String:
	var side := _side(index)
	var lines: Array[String] = []
	var status := ""
	if not engine.over:
		status = "  (locked in)" if side.locked else "  (planning)"
	lines.append("%s%s" % [side.name, status])
	if side.is_ai:
		# The AI's plan is hidden, so its energy left would give it away.
		lines.append("Life: %d    Energy: %d" % [side.life, side.max_energy])
	else:
		lines.append("Life: %d    Energy: %d/%d" % [side.life, side.energy, side.max_energy])
	# While the AI plans, show its hand and spell discount as they were at the
	# start of the turn, so its hidden plan doesn't show (DESIGN.md §40.4).
	var hand_count := side.hand.size()
	var discount := side.spell_discount
	if side.is_ai and engine.phase == DuelEngine.Phase.PLAN and not side.plan_snapshot.is_empty():
		hand_count = (side.plan_snapshot["hand"] as Array).size()
		discount = int(side.plan_snapshot["discount"])
	lines.append("Deck: %d  Hand: %d  Discard: %d" % [side.deck.size(), hand_count, side.discard.size()])
	if discount > 0:
		lines.append("Next spell costs %d less" % discount)
	if side.location:
		lines.append("Location: %s" % side.location.card_name)
	lines.append("Board (%d/%d):" % [side.field.size(), DuelEngine.MAX_FIELD_SIZE])
	if side.field.is_empty():
		lines.append("  (empty)")
	for u in side.field:
		lines.append("  %s" % engine.describe_unit(u))
	if not side.is_ai and not side.plan.is_empty():
		lines.append("Your plan (resolves at the reveal):")
		for entry in side.plan:
			lines.append("  %s" % _describe_plan_entry(entry))
	return "\n".join(lines)

func _describe_plan_entry(entry: Dictionary) -> String:
	if entry["type"] == "play":
		return "Play %s" % (entry["card"] as CardData).card_name
	var attacker := engine.unit_by_uid(int(entry["attacker"]))
	var attacker_name: String = attacker.display_name() if attacker else engine.planned_card_for_uid(PLAYER, int(entry["attacker"])).card_name
	var target_name := "the enemy hero"
	if int(entry["target"]) != DuelEngine.HERO:
		var target := engine.unit_by_uid(int(entry["target"]))
		target_name = target.display_name() if target else "a character that's gone"
	return "%s attacks %s" % [attacker_name, target_name]

func _refresh_hand_preview(side: DuelEngine.DuelSide, can_interact: bool) -> void:
	for child in hand_preview_container.get_children():
		child.queue_free()

	if side.hand.is_empty():
		var empty_label := Label.new()
		empty_label.text = "No cards in hand"
		empty_label.add_theme_color_override("font_color", Color(0.7, 0.7, 0.78, 1.0))
		hand_preview_container.add_child(empty_label)
		return

	for i in range(side.hand.size()):
		var card: CardData = side.hand[i]
		var card_button := Button.new()
		card_button.custom_minimum_size = Vector2(170, 78)
		card_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var stats := ""
		if card.card_type == CardData.CardType.CHARACTER:
			stats = " • %d/%d DEF %d" % [card.attack, card.hp, card.defense]
		card_button.text = "%s\n%s • C%d%s" % [card.card_name, card.get_type_name(), engine.cost_of(PLAYER, card), stats]
		card_button.tooltip_text = card.description
		card_button.disabled = not can_interact
		card_button.pressed.connect(_on_hand_preview_pressed.bind(i))
		hand_preview_container.add_child(card_button)

func _on_hand_preview_pressed(hand_index: int) -> void:
	if not _player_can_act():
		return
	if hand_index < 0 or hand_index >= hand_selector.item_count:
		return
	hand_selector.select(hand_index)
	_log("%s: %s" % [_side(PLAYER).hand[hand_index].card_name, _side(PLAYER).hand[hand_index].description])

func _update_stack_visual(count: int, front: CanvasItem, mid: CanvasItem, back: CanvasItem) -> void:
	front.visible = count > 0
	mid.visible = count > 5
	back.visible = count > 12

func _log(message: String) -> void:
	log_text.append_text(message + "\n")
	log_text.scroll_to_line(log_text.get_line_count())
