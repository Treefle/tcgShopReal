extends Control
class_name Card

## Standard TCG aspect ratio (2.5" × 3.5" = 5:7)
## Maintained through fixed custom_minimum_size: Vector2(200, 280)
## Generated images: 640×896 to match exact ratio
const TCG_ASPECT_RATIO = 5.0 / 7.0  # Reference: 0.714...

## The card data this card displays
@export var card_data: CardData:
	set(value):
		card_data = value
		if is_node_ready():
			update_card_display()

## Node references (will be assigned in the scene)
@onready var card_name_label: Label = $CardPanel/VBoxContainer/CardName
@onready var card_art_rect: TextureRect = $CardPanel/VBoxContainer/ArtContainer/CardArt
@onready var type_label: Label = $CardPanel/VBoxContainer/InfoContainer/TypeLabel
@onready var rarity_label: Label = $CardPanel/VBoxContainer/InfoContainer/RarityLabel
@onready var description_label: Label = $CardPanel/VBoxContainer/DescriptionLabel
@onready var stats_container: HBoxContainer = $CardPanel/VBoxContainer/StatsContainer
@onready var hp_value_label: Label = $CardPanel/VBoxContainer/StatsContainer/HPContainer/HPValue
@onready var attack_value_label: Label = $CardPanel/VBoxContainer/StatsContainer/AttackContainer/AttackValue
@onready var defense_value_label: Label = $CardPanel/VBoxContainer/StatsContainer/DefenseContainer/DefenseValue
@onready var card_panel: Panel = $CardPanel
@onready var foil_effect: ColorRect = $CardPanel/FoilEffect

## Hover animation
var is_hovered: bool = false
var hover_scale: float = 1.0
var target_scale: float = 1.0
var base_display_scale: float = 1.0
var hover_enabled: bool = true
var hover_magnification: float = 1.25

func _ready() -> void:
	update_card_display()
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)

func _process(delta: float) -> void:
	# Smooth hover animation
	hover_scale = lerp(hover_scale, target_scale, delta * 10.0)
	scale = Vector2.ONE * hover_scale * base_display_scale
	
	# Foil shimmer effect
	if card_data and card_data.is_foil and foil_effect and foil_effect.material:
		var time = Time.get_ticks_msec() / 1000.0
		foil_effect.material.set_shader_parameter("shimmer_offset", time)

func update_card_display() -> void:
	if not card_data:
		return
	
	if not is_node_ready():
		return
	
	# Update text fields
	if card_name_label:
		card_name_label.text = card_data.card_name
	
	if type_label:
		type_label.text = card_data.get_type_name()
	
	if rarity_label:
		rarity_label.text = card_data.get_rarity_name()
		# Color code by rarity
		match card_data.rarity:
			CardData.Rarity.COMMON:
				rarity_label.modulate = Color.GRAY
			CardData.Rarity.UNCOMMON:
				rarity_label.modulate = Color.LIME_GREEN
			CardData.Rarity.RARE:
				rarity_label.modulate = Color.DODGER_BLUE
			CardData.Rarity.DOUBLE_RARE:
				rarity_label.modulate = Color.PURPLE
			CardData.Rarity.ART_RARE:
				rarity_label.modulate = Color.GOLD
			CardData.Rarity.SECRET_RARE:
				rarity_label.modulate = Color.ORANGE_RED
			CardData.Rarity.SECRET_ART_RARE:
				rarity_label.modulate = Color(1.0, 0.35, 0.75, 1.0)
	
	if description_label:
		description_label.text = card_data.description
	
	# Update art
	if card_art_rect:
		if card_data.card_art:
			card_art_rect.texture = card_data.card_art
		else:
			# Fallback: try to load dynamically based on card ID
			var art_path = load_card_art(card_data)
			if art_path:
				card_art_rect.texture = art_path
				# Also update the card resource for next time
				card_data.card_art = art_path
			else:
				card_art_rect.texture = null
	
	# Update stats (only show for character cards)
	if stats_container:
		stats_container.visible = (card_data.card_type == CardData.CardType.CHARACTER)
		if stats_container.visible:
			if hp_value_label:
				hp_value_label.text = "%d" % card_data.hp
			if attack_value_label:
				attack_value_label.text = "%d" % card_data.attack
			if defense_value_label:
				defense_value_label.text = "%d" % card_data.defense
	
	# Apply visual styling
	if card_panel:
		var style = card_panel.get_theme_stylebox("panel").duplicate()
		if style is StyleBoxFlat:
			style.bg_color = card_data.background_color
			style.border_color = card_data.frame_color
			card_panel.add_theme_stylebox_override("panel", style)
	
	# Show foil effect
	if foil_effect:
		foil_effect.visible = card_data.is_foil

func _on_mouse_entered() -> void:
	if not hover_enabled:
		return
	is_hovered = true
	z_index = 100
	target_scale = hover_magnification

func _on_mouse_exited() -> void:
	if not hover_enabled:
		return
	is_hovered = false
	z_index = 0
	target_scale = 1.0
## Try to load card art file from disk if not stored in resource
func load_card_art(card: CardData) -> Texture2D:
	# Try exact naming convention: ID_name.png
	var art_path = "res://resources/card_art/%s_%s.png" % [card.card_id, card.card_name.to_snake_case()]
	var texture = load(art_path)
	if texture:
		return texture
	
	# Try name only: name.png
	art_path = "res://resources/card_art/%s.png" % card.card_name.to_snake_case()
	texture = load(art_path)
	if texture:
		return texture
	
	# Search directory for any matching PNG
	var dir = DirAccess.open("res://resources/card_art")
	if dir:
		dir.list_dir_begin()
		var file_name = dir.get_next()
		while file_name != "":
			if file_name.ends_with(".png") and not file_name.ends_with(".import"):
				# Check if filename contains the card name or ID
				if card.card_name.to_snake_case() in file_name.to_lower() or card.card_id in file_name:
					return load("res://resources/card_art/" + file_name)
			file_name = dir.get_next()
	
	return null
