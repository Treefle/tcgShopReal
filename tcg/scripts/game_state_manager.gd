extends Node

## Signals for day/store state changes
signal store_opened
signal store_closed
signal day_started
signal day_ended
signal time_updated(time_string: String)
signal time_changed(hour: int, minute: int)

## Time and clock settings
@export var game_minutes_per_real_second := 1.0  # Adjust for faster/slower time
@export var store_open_hour := 9  # 9 AM
@export var store_close_hour := 18  # 6 PM (18:00)
@export var starting_hour := 6  # Start at 6 AM (closed)

## Daily sales tracking
var daily_sales: Dictionary = {}  # card_id -> quantity_sold
var total_daily_revenue := 0
var day_number := 0

## Negotiation, dispute, and walk-out tallies for the end-of-day screen (DESIGN.md §25, §29)
var daily_negotiations_accepted := 0
var daily_negotiations_countered := 0
var daily_disputes := 0
var daily_customer_right := 0
var daily_walkouts := 0

## State variables
var current_hour := 0
var current_minute := 0
var store_is_open := false
var accumulated_time := 0.0

func _ready() -> void:
	print("GameStateManager ready")
	day_number = 1
	current_hour = starting_hour
	current_minute = 0
	store_is_open = false
	daily_sales.clear()
	total_daily_revenue = 0
	# Don't emit signal here - wait until everything is connected

func _process(delta: float) -> void:
	accumulated_time += delta * game_minutes_per_real_second
	
	# Each real minute represents game_minutes_per_real_second game minutes
	if accumulated_time >= 1.0:
		var minutes_to_add = int(accumulated_time)
		accumulated_time -= minutes_to_add
		
		for _i in range(minutes_to_add):
			_advance_time()

## Track a card sale for daily statistics
func record_sale(card_id: String, price: int) -> void:
	if not daily_sales.has(card_id):
		daily_sales[card_id] = 0
	daily_sales[card_id] += 1
	total_daily_revenue += price

## Record a negotiation outcome. accepted = the sale closed at the offer.
func record_negotiation(accepted: bool) -> void:
	if accepted:
		daily_negotiations_accepted += 1
	else:
		daily_negotiations_countered += 1

## Record a condition dispute. customer_right = the shop's rating was shown wrong.
func record_dispute(customer_right: bool) -> void:
	daily_disputes += 1
	if customer_right:
		daily_customer_right += 1

## Record a customer leaving without buying.
func record_walkout() -> void:
	daily_walkouts += 1

## Get all daily sales data
func get_daily_report() -> Dictionary:
	return {
		"day": day_number,
		"sales": daily_sales.duplicate(),
		"total_revenue": total_daily_revenue,
		"store_opened_at": store_open_hour,
		"store_closed_at": store_close_hour,
		"negotiations_accepted": daily_negotiations_accepted,
		"negotiations_countered": daily_negotiations_countered,
		"disputes": daily_disputes,
		"customer_right": daily_customer_right,
		"walkouts": daily_walkouts,
	}

## Check if customers should stop spawning (6 PM or later)
func should_stop_customer_spawning() -> bool:
	return current_hour >= store_close_hour

## Open the store
func open_store() -> void:
	if store_is_open:
		return
	# Opening after closing time would leave the store open with no spawns and no close event.
	if should_stop_customer_spawning():
		return
	store_is_open = true
	store_opened.emit()

## Close the store
func close_store() -> void:
	if not store_is_open:
		return
	store_is_open = false
	store_closed.emit()

## End the day and reset for next day
func end_day() -> void:
	close_store()
	day_number += 1
	current_hour = starting_hour
	current_minute = 0
	daily_sales.clear()
	total_daily_revenue = 0
	daily_negotiations_accepted = 0
	daily_negotiations_countered = 0
	daily_disputes = 0
	daily_customer_right = 0
	daily_walkouts = 0
	day_started.emit()
	emit_signal("time_updated", _format_time())

func get_time_string() -> String:
	return _format_time()

func _advance_time() -> void:
	current_minute += 1
	if current_minute >= 60:
		current_minute = 0
		current_hour += 1
		if current_hour >= 24:
			current_hour = 0
	
	time_updated.emit(_format_time())
	time_changed.emit(current_hour, current_minute)
	
	# Auto-close store at closing time
	if current_hour >= store_close_hour and store_is_open:
		close_store()

func _format_time() -> String:
	var hour_str = "%02d" % current_hour
	var minute_str = "%02d" % current_minute
	return "%s:%s" % [hour_str, minute_str]
