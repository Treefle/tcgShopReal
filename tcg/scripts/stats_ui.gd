extends CanvasLayer
class_name StatsUI

signal closed

@onready var panel: Panel = $Panel
@onready var root_vbox: VBoxContainer = $Panel/RootVBoxContainer

var stat_labels: Dictionary = {}

func _ready() -> void:
	hide()
	if has_node("Panel"):
		panel.mouse_filter = Control.MOUSE_FILTER_STOP
	if has_node("BG"):
		get_node("BG").gui_input.connect(_on_bg_input)
	_setup_ui()
	GameStats.stats_changed.connect(_on_stats_changed)

func _setup_ui() -> void:
	if not root_vbox:
		return
	
	# Title
	var title = Label.new()
	title.text = "STATS"
	title.add_theme_font_size_override("font_size", 32)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color(0.9, 0.9, 1.0, 1.0))
	root_vbox.add_child(title)
	
	var separator = HSeparator.new()
	separator.custom_minimum_size = Vector2(0, 8)
	root_vbox.add_child(separator)
	
	# Two-column grid for stats
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 40)
	grid.add_theme_constant_override("v_separation", 12)
	
	# Stat pairs: label, value_label
	var stat_pairs = [
		["Collection", null],
		["  Total Cards", "total_cards_label"],
		["  Unique Cards", "unique_cards_label"],
		["  Boosters Opened", "boosters_label"],
		["  Boxes Opened", "boxes_label"],
		["", null],
		["Duels", null],
		["  Won", "duels_won_label"],
		["  Lost", "duels_lost_label"],
		["  Drawn", "duels_drawn_label"],
		["  Win Rate", "win_rate_label"],
		["  Best Streak", "best_streak_label"],
		["  Cards Earned", "duel_cards_label"],
		["", null],
		["Economy", null],
		["  Cash Earned", "cash_earned_label"],
		["  Cash Spent", "cash_spent_label"],
		["  Net Cash", "net_cash_label"],
		["", null],
		["Session", null],
		["  Time Elapsed", "elapsed_time_label"],
	]
	
	for pair in stat_pairs:
		var label_text = pair[0]
		var label_name = pair[1]
		
		var label = Label.new()
		label.text = label_text
		label.add_theme_font_size_override("font_size", 14 if label_text.begins_with("  ") else 16)
		if label_text.begins_with("  "):
			label.add_theme_color_override("font_color", Color(0.8, 0.8, 0.9, 1.0))
		else:
			label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.7, 1.0))
		grid.add_child(label)
		
		if label_name:
			var value_label = Label.new()
			value_label.name = label_name
			value_label.text = "0"
			value_label.add_theme_font_size_override("font_size", 14)
			value_label.add_theme_color_override("font_color", Color(0.7, 1.0, 0.8, 1.0))
			value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(value_label)
			stat_labels[label_name] = value_label
		else:
			var empty = Label.new()
			grid.add_child(empty)
	
	root_vbox.add_child(grid)
	
	# Bottom separator and close hint
	var bottom_sep = HSeparator.new()
	bottom_sep.custom_minimum_size = Vector2(0, 12)
	root_vbox.add_child(bottom_sep)
	
	var close_hint = Label.new()
	close_hint.text = "Press S to close"
	close_hint.add_theme_font_size_override("font_size", 12)
	close_hint.add_theme_color_override("font_color", Color(0.6, 0.6, 0.7, 0.8))
	close_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root_vbox.add_child(close_hint)
	
	_update_display()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("stats_screen"):
		_close()
		get_tree().root.set_input_as_handled()

func _on_bg_input(event: InputEvent) -> void:
	if visible and event is InputEventMouseButton and event.pressed:
		_close()
		get_tree().root.set_input_as_handled()

func show_stats() -> void:
	show()
	process_mode = PROCESS_MODE_INHERIT
	_update_display()

func _close() -> void:
	hide()
	process_mode = PROCESS_MODE_DISABLED
	closed.emit()

func _on_stats_changed() -> void:
	if visible:
		_update_display()

func _update_display() -> void:
	var stats = GameStats.get_stats_summary()
	
	if stat_labels.has("total_cards_label"):
		stat_labels["total_cards_label"].text = str(stats["total_cards_collected"])
	
	if stat_labels.has("unique_cards_label"):
		stat_labels["unique_cards_label"].text = str(stats["unique_cards"])
	
	if stat_labels.has("boosters_label"):
		stat_labels["boosters_label"].text = str(stats["total_boosters_opened"])
	
	if stat_labels.has("boxes_label"):
		stat_labels["boxes_label"].text = str(stats["total_boxes_opened"])
	
	if stat_labels.has("duels_won_label"):
		stat_labels["duels_won_label"].text = str(stats["total_duels_won"])
	
	if stat_labels.has("duels_lost_label"):
		stat_labels["duels_lost_label"].text = str(stats["total_duels_lost"])

	if stat_labels.has("duels_drawn_label"):
		stat_labels["duels_drawn_label"].text = str(stats["total_duels_drawn"])
	
	if stat_labels.has("win_rate_label"):
		stat_labels["win_rate_label"].text = str(stats["duel_win_rate"])
	
	if stat_labels.has("best_streak_label"):
		stat_labels["best_streak_label"].text = str(stats["best_streak"])
	
	if stat_labels.has("duel_cards_label"):
		stat_labels["duel_cards_label"].text = str(stats["cards_from_duels"])
	
	if stat_labels.has("cash_earned_label"):
		stat_labels["cash_earned_label"].text = "$%d" % stats["total_cash_earned"]
	
	if stat_labels.has("cash_spent_label"):
		stat_labels["cash_spent_label"].text = "$%d" % stats["total_cash_spent"]
	
	if stat_labels.has("net_cash_label"):
		var net = stats["net_cash"]
		stat_labels["net_cash_label"].text = "$%d" % net
		stat_labels["net_cash_label"].add_theme_color_override("font_color", Color(0.5, 1.0, 0.5, 1.0) if net >= 0 else Color(1.0, 0.5, 0.5, 1.0))
	
	if stat_labels.has("elapsed_time_label"):
		var seconds = stats["session_time_seconds"]
		var minutes = seconds / 60
		var secs = seconds % 60
		var hours = minutes / 60
		var mins = minutes % 60
		var time_str = "%02d:%02d:%02d" % [hours, mins, secs]
		stat_labels["elapsed_time_label"].text = time_str

func _make_stat_label(key: String) -> Label:
	var label = Label.new()
	label.name = key
	label.text = "0"
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color(0.7, 1.0, 0.8, 1.0))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return label
