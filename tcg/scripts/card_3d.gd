extends Node3D
class_name Card3D

@export var card_data: CardData:
	set(value):
		card_data = value
		if is_node_ready():
			_update_material()

@onready var card_mesh: MeshInstance3D = $CardMesh
@onready var price_label: Label3D = $PriceLabel
@onready var card_body: MeshInstance3D = $CardBody

## Width / height of a real card face (63 x 89 mm).
const FACE_ASPECT := 63.0 / 89.0

var card_base_scale := Vector3.ONE

## World scale of a card object. 1.0 is the real 63 x 89 mm card. Lowered so the card
## reads smaller than real size in the shop; tune this one value.
const CARD_WORLD_SCALE := 1.0

func _ready() -> void:
	scale = Vector3.ONE * CARD_WORLD_SCALE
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

## The 3D face is the card art itself, filling the whole face. Text stays on the 2D
## card UI. Don't draw a card UI in a SubViewport here: with one per shelf card, a
## full shelf redraws 36 of them.
func _update_material() -> void:
	if not card_mesh:
		return

	var material := StandardMaterial3D.new()
	var texture: Texture2D = null
	if card_data:
		texture = card_data.card_art if card_data.card_art else _try_load_card_art(card_data)

	# Part of the art that is shown. Trims the longer side so the art isn't stretched.
	var shown := Vector2.ONE
	if texture:
		material.albedo_texture = texture
		var art_aspect := float(texture.get_width()) / float(texture.get_height())
		if art_aspect > FACE_ASPECT:
			shown.x = FACE_ASPECT / art_aspect
		else:
			shown.y = art_aspect / FACE_ASPECT
	else:
		material.albedo_color = Color(0.95, 0.92, 0.85)

	# Negative scale turns the art the right way round on this mesh.
	material.uv1_scale = Vector3(-shown.x, -shown.y, 1.0)
	material.uv1_offset = Vector3((1.0 + shown.x) * 0.5, (1.0 + shown.y) * 0.5, 0.0)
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
