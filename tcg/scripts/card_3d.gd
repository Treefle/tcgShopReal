extends Node3D
class_name Card3D

@export var card_data: CardData:
	set(value):
		card_data = value
		if is_node_ready():
			_update_material()

@onready var card_mesh: MeshInstance3D = $CardMesh
@onready var price_label: Label3D = $PriceLabel
@onready var card_viewport: SubViewport = $CardViewport
@onready var card_body: MeshInstance3D = $CardBody

const CARD_UI_SCENE := preload("res://scenes/card.tscn")
## Face aspect of a real card: 63 / 89 of width to height, so 200 x 283 px.
const CARD_UI_BASE_SIZE := Vector2(200, 283)
const CARD_UI_SCALE := 4.0

var card_ui: Card = null
var card_base_scale := Vector3.ONE

## World scale of a card object. 1.0 is the real 63 x 89 mm card. Lowered so the card
## reads smaller than real size in the shop; tune this one value.
const CARD_WORLD_SCALE := 1.0

func _ready() -> void:
	scale = Vector3.ONE * CARD_WORLD_SCALE
	_ensure_card_ui()
	_update_material()
	_setup_body()
	card_base_scale = scale

func _process(_delta: float) -> void:
	# Counter-scale the price label to keep it constant size
	if price_label and scale.length() > 0:
		var inverse_scale = card_base_scale / scale
		price_label.scale = inverse_scale

## Card body: 3 mm stock behind the printed face. Edges read as card stock.
func _setup_body() -> void:
	if card_body:
		var body_mat := StandardMaterial3D.new()
		body_mat.albedo_color = Color(0.93, 0.89, 0.8, 1)
		body_mat.roughness = 0.9
		card_body.material_override = body_mat

func set_card_data(data: CardData) -> void:
	card_data = data
	_update_material()

func get_card_data() -> CardData:
	return card_data

func _update_material() -> void:
	if not card_mesh:
		return

	var material := StandardMaterial3D.new()
	var texture: Texture2D = null

	if card_viewport and card_ui and card_data:
		card_ui.card_data = card_data
		# card.gd's update_card_display() re-shows the stats row and other text, so re-hide them after every data update.
		_apply_full_art_layout()
		texture = card_viewport.get_texture()
	elif card_data and card_data.card_art:
		texture = card_data.card_art
	elif card_data:
		texture = _try_load_card_art(card_data)

	if texture:
		material.albedo_texture = texture
	else:
		material.albedo_color = Color(0.95, 0.92, 0.85)

	material.uv1_scale = Vector3(-1.0, -1.0, 1.0)
	material.uv1_offset = Vector3(1.0, 1.0, 0.0)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.8
	material.metallic = 0.0
	card_mesh.material_override = material

	if price_label:
		if card_data:
			price_label.text = "$%d" % card_data.price
			price_label.visible = true
		else:
			price_label.visible = false

func _try_load_card_art(card: CardData) -> Texture2D:
	var art_path = "res://resources/card_art/%s_%s.png" % [card.card_id, card.card_name.to_snake_case()]
	var texture = load(art_path)
	if texture:
		return texture

	art_path = "res://resources/card_art/%s.png" % card.card_name.to_snake_case()
	texture = load(art_path)
	if texture:
		return texture

	return null

## The 3D face shows only the art, filling the whole card face. Text stays on the
## 2D card UI (inspect panel). Hides everything except the art and stretches the face.
func _apply_full_art_layout() -> void:
	var panel := card_ui.get_node_or_null("CardPanel") as Control
	if panel == null:
		return
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	panel.position = Vector2.ZERO
	panel.size = CARD_UI_BASE_SIZE
	var vb := panel.get_node_or_null("VBoxContainer") as Control
	if vb == null:
		return
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for child in vb.get_children():
		if child.name != "ArtContainer":
			child.visible = false
	var art := vb.get_node_or_null("ArtContainer") as Control
	if art:
		art.custom_minimum_size = Vector2.ZERO
		art.size_flags_vertical = Control.SIZE_EXPAND_FILL
		art.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _ensure_card_ui() -> void:
	if not card_viewport:
		return
	if not card_ui:
		card_ui = CARD_UI_SCENE.instantiate()
		card_ui.position = Vector2.ZERO
		card_ui.scale = Vector2.ONE * CARD_UI_SCALE
		card_viewport.add_child(card_ui)
		_apply_full_art_layout()
	card_viewport.size = (CARD_UI_BASE_SIZE * CARD_UI_SCALE).round()
	card_viewport.transparent_bg = true
	card_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
