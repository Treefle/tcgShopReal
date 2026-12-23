extends Node

# Signals for UI updates
signal stats_changed

# Collection Stats
var total_cards_collected := 0
var unique_cards_collected: Dictionary = {}  # card_id -> count
var total_boosters_opened := 0
var total_boxes_opened := 0

# Duel Stats
var total_duels_won := 0
var total_duels_lost := 0
var total_duels_drawn := 0
var cards_earned_from_duels := 0
var total_duel_winstreak := 0
var current_duel_streak := 0  # Can be negative for losses

# Economy Stats
var total_cash_earned := 0
var total_cash_spent := 0

# Session Start
var session_start_time := 0

func _ready() -> void:
	session_start_time = Time.get_ticks_msec()

## Record card collection
func record_card_collected(card: CardData) -> void:
	if not card:
		return
	total_cards_collected += 1
	var count = int(unique_cards_collected.get(card.card_id, 0))
	unique_cards_collected[card.card_id] = count + 1
	stats_changed.emit()

## Record multiple cards collected
func record_cards_collected(cards: Array[CardData]) -> void:
	for card in cards:
		record_card_collected(card)

## Record booster pack opening. The cards are counted by record_cards_collected()
## when the player collects them, so they must not be added here too.
func record_booster_opened() -> void:
	total_boosters_opened += 1
	stats_changed.emit()

## Record booster box opening. Its packs are counted as each one is opened.
func record_box_opened() -> void:
	total_boxes_opened += 1
	stats_changed.emit()

## Record duel result
func record_duel_result(player_won: bool, cards_earned: int = 0) -> void:
	if player_won:
		total_duels_won += 1
		current_duel_streak += 1
		if current_duel_streak > total_duel_winstreak:
			total_duel_winstreak = current_duel_streak
		cards_earned_from_duels += cards_earned
		total_cards_collected += cards_earned
	else:
		total_duels_lost += 1
		current_duel_streak = 0
	stats_changed.emit()

## Record a duel where both heroes fell at once. It isn't a win or a loss,
## so the win streak is left as it was.
func record_duel_draw() -> void:
	total_duels_drawn += 1
	stats_changed.emit()

## Record shop transaction
func record_cash_earned(amount: int) -> void:
	if amount > 0:
		total_cash_earned += amount
		stats_changed.emit()

func record_cash_spent(amount: int) -> void:
	if amount > 0:
		total_cash_spent += amount
		stats_changed.emit()

## Get total duels played
func get_total_duels_played() -> int:
	return total_duels_won + total_duels_lost + total_duels_drawn

## Get duel win rate as percentage
func get_duel_win_rate() -> float:
	var total = get_total_duels_played()
	if total == 0:
		return 0.0
	return float(total_duels_won) / float(total) * 100.0

## Get session elapsed time in seconds
func get_session_elapsed_seconds() -> int:
	return int((Time.get_ticks_msec() - session_start_time) / 1000.0)

## Get formatted stats summary
func get_stats_summary() -> Dictionary:
	return {
		"total_cards_collected": total_cards_collected,
		"unique_cards": unique_cards_collected.size(),
		"total_boosters_opened": total_boosters_opened,
		"total_boxes_opened": total_boxes_opened,
		"total_duels_won": total_duels_won,
		"total_duels_lost": total_duels_lost,
		"total_duels_drawn": total_duels_drawn,
		"duel_win_rate": "%.1f%%" % get_duel_win_rate(),
		"cards_from_duels": cards_earned_from_duels,
		"best_streak": total_duel_winstreak,
		"total_cash_earned": total_cash_earned,
		"total_cash_spent": total_cash_spent,
		"net_cash": total_cash_earned - total_cash_spent,
		"session_time_seconds": get_session_elapsed_seconds()
	}

## Reset stats (for new game/session)
func reset_stats() -> void:
	total_cards_collected = 0
	unique_cards_collected.clear()
	total_boosters_opened = 0
	total_boxes_opened = 0
	total_duels_won = 0
	total_duels_lost = 0
	total_duels_drawn = 0
	cards_earned_from_duels = 0
	total_duel_winstreak = 0
	current_duel_streak = 0
	total_cash_earned = 0
	total_cash_spent = 0
	session_start_time = Time.get_ticks_msec()
	stats_changed.emit()
