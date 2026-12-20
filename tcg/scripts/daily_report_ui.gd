extends CanvasLayer
class_name DailyReportUI

signal report_dismissed

@onready var panel: Panel = $Panel
@onready var title_label: Label = $Panel/VBoxContainer/TitleLabel
@onready var stats_label: Label = $Panel/VBoxContainer/StatsLabel
@onready var sales_label: Label = $Panel/VBoxContainer/SalesLabel
@onready var continue_label: Label = $Panel/VBoxContainer/ContinueLabel

var is_visible_report := false

func _ready() -> void:
	# Keep this UI and its tweens running while the game tree is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	if panel:
		panel.visible = false
	is_visible_report = false

func _input(event: InputEvent) -> void:
	if not is_visible_report:
		return
	if event is InputEventKey and event.pressed:
		hide_report()
		get_tree().root.set_input_as_handled()

func show_daily_report(report: Dictionary) -> void:
	if not panel:
		return
	
	is_visible_report = true
	panel.visible = true
	
	# Title
	if title_label:
		title_label.text = "DAY %d COMPLETE" % report["day"]
	
	# Main stats: revenue, then the day's customer activity
	if stats_label:
		var stats_text = "Total Revenue: $%d\n" % report["total_revenue"]
		stats_text += "Customers walked out: %d\n" % int(report.get("walkouts", 0))
		var haggled := int(report.get("negotiations_accepted", 0)) + int(report.get("negotiations_countered", 0))
		stats_text += "Haggles: %d (%d accepted)\n" % [haggled, int(report.get("negotiations_accepted", 0))]
		stats_text += "Condition disputes: %d (customer right: %d)" % [int(report.get("disputes", 0)), int(report.get("customer_right", 0))]
		stats_label.text = stats_text
	
	# Sales breakdown
	if sales_label:
		var sales_text = "Cards Sold:\n"
		if report["sales"].is_empty():
			sales_text += "No sales today"
		else:
			var sorted_cards = []
			for card_id in report["sales"].keys():
				sorted_cards.append({
					"id": card_id,
					"count": report["sales"][card_id]
				})
			sorted_cards.sort_custom(func(a, b): return a["count"] > b["count"])
			
			for item in sorted_cards:
				sales_text += "  %s: %d sold\n" % [item["id"], item["count"]]
		
		sales_label.text = sales_text
	
	if continue_label:
		continue_label.text = "Press any key to continue..."
	
	_play_entrance()
	get_tree().paused = true

## Stardew-style entrance: panel fades and slides up, then the sections count in.
func _play_entrance() -> void:
	if not panel:
		return
	var target_top := panel.position.y
	panel.modulate.a = 0.0
	panel.position.y = target_top + 24.0
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.set_parallel(true)
	tween.tween_property(panel, "modulate:a", 1.0, 0.35)
	tween.tween_property(panel, "position:y", target_top, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func hide_report() -> void:
	is_visible_report = false
	if panel:
		panel.visible = false
	get_tree().paused = false
	report_dismissed.emit()
