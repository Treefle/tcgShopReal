@tool
extends Control

const CARDS_PATH = "res://resources/cards"

# UI References
@onready var card_list: ItemList = $VBox/HSplit/LeftPanel/CardsPanel/VBox/CardList
@onready var card_name_input: LineEdit = $VBox/HSplit/RightPanel/PropertiesPanel/VBox/NameContainer/NameInput
@onready var card_id_input: LineEdit = $VBox/HSplit/RightPanel/PropertiesPanel/VBox/IDContainer/IDInput
@onready var card_type_option: OptionButton = $VBox/HSplit/RightPanel/PropertiesPanel/VBox/TypeContainer/TypeOption
@onready var card_rarity_option: OptionButton = $VBox/HSplit/RightPanel/PropertiesPanel/VBox/RarityContainer/RarityOption
@onready var description_input: TextEdit = $VBox/HSplit/RightPanel/DescriptionPanel/VBox/DescriptionInput
@onready var hp_spinner: SpinBox = $VBox/HSplit/RightPanel/StatsPanel/VBox/HPContainer/HPSpinner
@onready var attack_spinner: SpinBox = $VBox/HSplit/RightPanel/StatsPanel/VBox/AttackContainer/AttackSpinner
@onready var defense_spinner: SpinBox = $VBox/HSplit/RightPanel/StatsPanel/VBox/DefenseContainer/DefenseSpinner
@onready var cost_spinner: SpinBox = $VBox/HSplit/RightPanel/StatsPanel/VBox/CostContainer/CostSpinner
@onready var price_spinner: SpinBox = $VBox/HSplit/RightPanel/StatsPanel/VBox/PriceContainer/PriceSpinner
@onready var foil_check: CheckBox = $VBox/HSplit/RightPanel/PropertiesPanel/VBox/FoilContainer/FoilCheck
@onready var status_label: Label = $VBox/StatusPanel/StatusLabel
@onready var generate_btn: Button = $VBox/ActionsPanel/VBox/HBox1/GenerateButton
@onready var save_btn: Button = $VBox/ActionsPanel/VBox/HBox1/SaveButton
@onready var delete_btn: Button = $VBox/ActionsPanel/VBox/HBox1/DeleteButton
@onready var new_card_btn: Button = $VBox/ActionsPanel/VBox/HBox0/NewCardButton
@onready var include_art_check: CheckBox = $VBox/ActionsPanel/VBox/HBox0/IncludeArtCheck
@onready var ai_provider_option: OptionButton = $VBox/HSplit/RightPanel/AIPanel/VBox/ProviderContainer/ProviderOption
@onready var ai_prompt_input: TextEdit = $VBox/HSplit/RightPanel/AIPanel/VBox/PromptInput

# State
var all_cards: Array[CardData] = []
var current_card: CardData = null
var current_card_index: int = -1

enum AIProvider { OPENAI, LOCAL }
var current_ai_provider: AIProvider = AIProvider.OPENAI

func _ready() -> void:
	# Connect buttons
	new_card_btn.pressed.connect(_on_new_card_pressed)
	generate_btn.pressed.connect(_on_generate_pressed)
	save_btn.pressed.connect(_on_save_pressed)
	delete_btn.pressed.connect(_on_delete_pressed)
	card_list.item_selected.connect(_on_card_selected)
	ai_provider_option.item_selected.connect(_on_ai_provider_changed)
	
	# Setup type dropdown
	card_type_option.add_item("Character", CardData.CardType.CHARACTER)
	card_type_option.add_item("Spell", CardData.CardType.SPELL)
	card_type_option.add_item("Item", CardData.CardType.ITEM)
	card_type_option.add_item("Energy", CardData.CardType.ENERGY)
	card_type_option.add_item("Location", CardData.CardType.LOCATION)
	
	# Setup rarity dropdown
	card_rarity_option.add_item("Common", CardData.Rarity.COMMON)
	card_rarity_option.add_item("Uncommon", CardData.Rarity.UNCOMMON)
	card_rarity_option.add_item("Rare", CardData.Rarity.RARE)
	card_rarity_option.add_item("Holo Rare", CardData.Rarity.HOLO_RARE)
	card_rarity_option.add_item("Ultra Rare", CardData.Rarity.ULTRA_RARE)
	card_rarity_option.add_item("Secret Rare", CardData.Rarity.SECRET_RARE)
	
	# Setup AI provider dropdown
	ai_provider_option.add_item("OpenAI GPT-4", AIProvider.OPENAI)
	ai_provider_option.add_item("Local Generation", AIProvider.LOCAL)
	ai_provider_option.select(0)
	
	# Setup stat spinners
	hp_spinner.min_value = 0
	hp_spinner.max_value = 200
	attack_spinner.min_value = 0
	attack_spinner.max_value = 150
	defense_spinner.min_value = 0
	defense_spinner.max_value = 150
	cost_spinner.min_value = 1
	cost_spinner.max_value = 10
	price_spinner.min_value = 0
	price_spinner.max_value = 1000
	
	# Load existing cards
	refresh_card_list()
	update_ui_state()

func refresh_card_list() -> void:
	card_list.clear()
	all_cards.clear()
	
	var dir = DirAccess.open(CARDS_PATH)
	if not dir:
		status_label.text = "Error: Cannot open cards directory"
		return
	
	dir.list_dir_begin()
	var file_name = dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".tres"):
			var card_path = CARDS_PATH + "/" + file_name
			var card = load(card_path) as CardData
			if card:
				all_cards.append(card)
				card_list.add_item("%s - %s (%s)" % [card.card_id, card.card_name, card.get_rarity_name()])
		file_name = dir.get_next()
	dir.list_dir_end()
	
	# Sort by card ID
	all_cards.sort_custom(func(a, b): return int(a.card_id) < int(b.card_id))
	
	status_label.text = "Loaded %d cards" % all_cards.size()

func _on_new_card_pressed() -> void:
	var dialog = ConfirmationDialog.new()
	dialog.title = "Create New Card"
	dialog.dialog_text = "Enter card name:"
	dialog.size = Vector2i(400, 200)
	
	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	
	var name_label = Label.new()
	name_label.text = "Card Name:"
	vbox.add_child(name_label)
	
	var name_input = LineEdit.new()
	name_input.placeholder_text = "e.g., Flame Dragon"
	vbox.add_child(name_input)
	
	var type_label = Label.new()
	type_label.text = "Type:"
	vbox.add_child(type_label)
	
	var type_option = OptionButton.new()
	type_option.add_item("Character", CardData.CardType.CHARACTER)
	type_option.add_item("Spell", CardData.CardType.SPELL)
	type_option.add_item("Item", CardData.CardType.ITEM)
	type_option.add_item("Energy", CardData.CardType.ENERGY)
	type_option.add_item("Location", CardData.CardType.LOCATION)
	vbox.add_child(type_option)
	
	var rarity_label = Label.new()
	rarity_label.text = "Rarity:"
	vbox.add_child(rarity_label)
	
	var rarity_option = OptionButton.new()
	rarity_option.add_item("Common", CardData.Rarity.COMMON)
	rarity_option.add_item("Uncommon", CardData.Rarity.UNCOMMON)
	rarity_option.add_item("Rare", CardData.Rarity.RARE)
	rarity_option.add_item("Holo Rare", CardData.Rarity.HOLO_RARE)
	rarity_option.add_item("Ultra Rare", CardData.Rarity.ULTRA_RARE)
	rarity_option.add_item("Secret Rare", CardData.Rarity.SECRET_RARE)
	vbox.add_child(rarity_option)
	
	var include_art = CheckBox.new()
	include_art.text = "Generate Art"
	include_art.button_pressed = include_art_check.button_pressed
	vbox.add_child(include_art)
	
	vbox.custom_minimum_size = Vector2(400, 300)
	dialog.add_child(vbox)
	dialog.confirmed.connect(func():
		_create_new_card(name_input.text, type_option.get_selected_id(), rarity_option.get_selected_id(), include_art.button_pressed)
	)
	get_tree().root.add_child(dialog)
	dialog.popup_centered()

func _create_new_card(name: String, card_type: int, rarity: int, include_art: bool) -> void:
	if name.is_empty():
		status_label.text = "Error: Card name cannot be empty"
		return
	
	# Find next card ID
	var next_id = 1
	for card in all_cards:
		var card_num = int(card.card_id)
		if card_num >= next_id:
			next_id = card_num + 1
	
	var card_id = str(next_id).pad_zeros(3)
	
	# Create new card resource
	var new_card = CardData.new()
	new_card.card_name = name
	new_card.card_id = card_id
	new_card.card_type = card_type
	new_card.rarity = rarity
	new_card.description = "New card - add description"
	new_card.hp = 50
	new_card.attack = 30
	new_card.defense = 20
	new_card.energy_cost = 2
	new_card.price = 5
	new_card.is_foil = false
	new_card.set_name = "Enchanted Realms"
	
	# Save the card resource
	var card_path = CARDS_PATH + "/" + card_id + "_" + name.to_snake_case() + ".tres"
	var error = ResourceSaver.save(new_card, card_path)
	
	if error == OK:
		status_label.text = "✓ Created: %s" % name
		refresh_card_list()
		# Select the newly created card
		for i in range(all_cards.size()):
			if all_cards[i].card_id == card_id:
				card_list.select(i)
				_on_card_selected(i)
				break
		
		# Generate art if requested
		if include_art:
			status_label.text = "✓ Created: %s (generating art...)" % name
			await get_tree().process_frame
			_on_generate_pressed()
	else:
		status_label.text = "Error: Failed to create card"

func _on_card_selected(index: int) -> void:
	if index < 0 or index >= all_cards.size():
		return
	
	current_card_index = index
	current_card = all_cards[index]
	
	# Populate fields
	card_name_input.text = current_card.card_name
	card_id_input.text = current_card.card_id
	card_type_option.select(current_card.card_type)
	card_rarity_option.select(current_card.rarity)
	description_input.text = current_card.description
	hp_spinner.value = current_card.hp
	attack_spinner.value = current_card.attack
	defense_spinner.value = current_card.defense
	cost_spinner.value = current_card.energy_cost
	price_spinner.value = current_card.price
	foil_check.button_pressed = current_card.is_foil
	
	status_label.text = "Editing: %s" % current_card.card_name
	update_ui_state()

func _on_save_pressed() -> void:
	if not current_card:
		status_label.text = "No card selected to save"
		return
	
	# Update card data from inputs
	current_card.card_name = card_name_input.text
	current_card.card_id = card_id_input.text
	current_card.card_type = card_type_option.get_selected_id()
	current_card.rarity = card_rarity_option.get_selected_id()
	current_card.description = description_input.text
	current_card.hp = int(hp_spinner.value)
	current_card.attack = int(attack_spinner.value)
	current_card.defense = int(defense_spinner.value)
	current_card.energy_cost = int(cost_spinner.value)
	current_card.price = int(price_spinner.value)
	current_card.is_foil = foil_check.button_pressed
	
	# Find and save the resource
	var dir = DirAccess.open(CARDS_PATH)
	if dir:
		dir.list_dir_begin()
		var file_name = dir.get_next()
		while file_name != "":
			if not dir.current_is_dir() and file_name.ends_with(".tres"):
				var card_path = CARDS_PATH + "/" + file_name
				var test_card = load(card_path) as CardData
				if test_card == current_card:
					ResourceSaver.save(current_card, card_path)
					status_label.text = "✓ Saved: %s" % current_card.card_name
					refresh_card_list()
					return
			file_name = dir.get_next()
	
	status_label.text = "Error: Could not find card resource to save"

func _on_delete_pressed() -> void:
	if not current_card or current_card_index < 0:
		status_label.text = "No card selected to delete"
		return
	
	var dialog = ConfirmationDialog.new()
	dialog.title = "Delete Card"
	dialog.dialog_text = "Delete card '%s'? This cannot be undone." % current_card.card_name
	dialog.ok_button_text = "Delete"
	dialog.cancel_button_text = "Cancel"
	dialog.confirmed.connect(func(): _do_delete_card())
	add_child(dialog)
	dialog.popup_centered()

func _do_delete_card() -> void:
	if not current_card:
		return
	
	# Find and delete the file
	var dir = DirAccess.open(CARDS_PATH)
	if dir:
		dir.list_dir_begin()
		var file_name = dir.get_next()
		while file_name != "":
			if not dir.current_is_dir() and file_name.ends_with(".tres"):
				var card_path = CARDS_PATH + "/" + file_name
				var test_card = load(card_path) as CardData
				if test_card == current_card:
					DirAccess.remove_absolute(card_path)
					DirAccess.remove_absolute(card_path + ".uid")
					status_label.text = "✓ Deleted: %s" % current_card.card_name
					current_card = null
					current_card_index = -1
					refresh_card_list()
					return
			file_name = dir.get_next()

func _on_generate_pressed() -> void:
	if card_name_input.text.is_empty():
		status_label.text = "Error: Enter a card name"
		return
	
	status_label.text = "Generating card description..."
	var prompt = ai_prompt_input.text if not ai_prompt_input.text.is_empty() else _build_default_prompt()
	
	match current_ai_provider:
		AIProvider.OPENAI:
			await _generate_with_openai(prompt)
		AIProvider.LOCAL:
			await _generate_with_local(prompt)
	
	status_label.text = "Generation complete!"

func _build_default_prompt() -> String:
	var card_type_name = card_type_option.get_item_text(card_type_option.get_selected())
	var rarity_name = card_rarity_option.get_item_text(card_rarity_option.get_selected())
	
	var prompt = """Generate a card description for a TCG card with these properties:
- Name: %s
- Type: %s
- Rarity: %s
- Cost: %d

Create an interesting ability or effect that fits Lorcana-style mechanics (once per turn activation). Keep it concise (1-2 sentences). No JSON, just the description text.""" % [
		card_name_input.text,
		card_type_name,
		rarity_name,
		int(cost_spinner.value)
	]
	
	return prompt

func _generate_with_openai(prompt: String) -> void:
	# Placeholder for OpenAI API integration
	status_label.text = "OpenAI integration coming soon"
	push_warning("OpenAI integration not yet implemented")

func _generate_with_local(prompt: String) -> void:
	# Use the local card generation templates
	var generator = load("res://addons/card_data_generator/card_generator.gd").new()
	var result = await generator.generate_description(prompt, card_type_option.get_selected_id())
	if result:
		description_input.text = result
		status_label.text = "✓ Description generated"
	else:
		status_label.text = "Error generating description"

func _on_ai_provider_changed(index: int) -> void:
	current_ai_provider = index
	if index == AIProvider.OPENAI:
		status_label.text = "OpenAI provider selected (API key required)"

func update_ui_state() -> void:
	var has_selection = current_card_index >= 0
	save_btn.disabled = not has_selection
	delete_btn.disabled = not has_selection
	generate_btn.disabled = card_name_input.text.is_empty()
