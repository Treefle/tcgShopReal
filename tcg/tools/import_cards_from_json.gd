@tool
extends EditorScript

const JSON_PATH = "res://card_data_generated.json"
const OUTPUT_DIR = "res://resources/cards"
const OVERWRITE_EXISTING = false
const DEFAULT_SET_NAME = "Generated Set"

func _run() -> void:
	var json_file = FileAccess.open(JSON_PATH, FileAccess.READ)
	if json_file == null:
		push_error("Could not open JSON: %s" % JSON_PATH)
		return
	var json_text = json_file.get_as_text()
	json_file.close()

	var parsed = JSON.parse_string(json_text)
	if typeof(parsed) != TYPE_ARRAY:
		push_error("JSON root is not an array.")
		return

	var created_count = 0
	var skipped_count = 0
	var failed_count = 0

	for card in parsed:
		if typeof(card) != TYPE_DICTIONARY:
			failed_count += 1
			continue

		var card_id = str(card.get("id", ""))
		var card_name = str(card.get("name", ""))
		if card_id.is_empty() or card_name.is_empty():
			failed_count += 1
			continue

		var file_name = "%s_%s.tres" % [card_id, card_name.to_snake_case()]
		var card_path = OUTPUT_DIR + "/" + file_name
		if not OVERWRITE_EXISTING and ResourceLoader.exists(card_path):
			skipped_count += 1
			continue

		var new_card := CardData.new()
		new_card.card_name = card_name
		new_card.card_id = card_id
		new_card.description = str(card.get("desc", ""))
		new_card.card_type = int(card.get("type", 0))
		new_card.rarity = int(card.get("rarity", 0))
		new_card.element = CardData.element_from_string(str(card.get("element", "neutral")))
		new_card.can_be_inked = bool(card.get("can_be_inked", true))
		new_card.hp = int(card.get("hp", 0))
		new_card.attack = int(card.get("atk", 0))
		new_card.defense = int(card.get("def", 0))
		new_card.energy_cost = int(card.get("cost", 0))
		new_card.location_power_bonus = int(card.get("location_power_bonus", 0))
		new_card.duel_text = str(card.get("duel_text", ""))
		new_card.price = int(card.get("price", 1))
		new_card.background_color = _to_color(card.get("bg_color", [1, 1, 1]))
		new_card.frame_color = _to_color(card.get("frame_color", [0.7, 0.7, 0.7]))
		new_card.set_name = DEFAULT_SET_NAME
		new_card.set_number = card_id
		new_card.is_foil = new_card.rarity >= CardData.Rarity.HOLO_RARE

		var err = ResourceSaver.save(new_card, card_path)
		if err == OK:
			created_count += 1
		else:
			failed_count += 1

	print("Import complete. Created: %d, Skipped: %d, Failed: %d" % [created_count, skipped_count, failed_count])

func _to_color(value) -> Color:
	if typeof(value) == TYPE_ARRAY and value.size() >= 3:
		var r = float(value[0])
		var g = float(value[1])
		var b = float(value[2])
		var a = 1.0
		if value.size() >= 4:
			a = float(value[3])
		return Color(r, g, b, a)
	return Color(1, 1, 1, 1)
