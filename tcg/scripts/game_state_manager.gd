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

## Get all daily sales data
func get_daily_report() -> Dictionary:
	return {
		"day": day_number,
		"sales": daily_sales.duplicate(),
		"total_revenue": total_daily_revenue,
		"store_opened_at": store_open_hour,
		"store_closed_at": store_close_hour
	}

## Check if customers should stop spawning (6 PM or later)
func should_stop_customer_spawning() -> bool:
	return current_hour >= store_close_hour

## Open the store
func open_store() -> void:
	if store_is_open:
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
	if current_hour == store_close_hour and current_minute == 0:
		close_store()

func _format_time() -> String:
	var hour_str = "%02d" % current_hour
	var minute_str = "%02d" % current_minute
	return "%s:%s" % [hour_str, minute_str]
