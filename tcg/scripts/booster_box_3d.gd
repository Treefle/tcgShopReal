extends Node3D
class_name BoosterBox3D

@export var card_data: CardData:
	set(value):
		card_data = value
		if is_node_ready():
			_update_display()

@onready var box_mesh: MeshInstance3D = $BoxMesh
@onready var price_label: Label3D = $PriceLabel
@onready var info_label: Label3D = $InfoLabel

var card_base_scale := Vector3.ONE

func _ready() -> void:
	_update_display()
	card_base_scale = scale

func _process(_delta: float) -> void:
	if price_label and scale.length() > 0:
		var inverse_scale = card_base_scale / scale
		price_label.scale = inverse_scale

func set_card_data(data: CardData) -> void:
	card_data = data
	_update_display()

func get_card_data() -> CardData:
	return card_data

func _update_display() -> void:
	if not box_mesh:
		return

	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.85, 0.3, 1.0)
	material.roughness = 0.75
	material.metallic = 0.1
	box_mesh.material_override = material

	if price_label:
		if card_data:
			price_label.text = "$%d" % card_data.price
			price_label.visible = true
		else:
			price_label.visible = false

	if info_label:
		info_label.text = "%d Booster Packs\nRare Chances Inside" % Inventory3D.BOOSTER_BOX_PACK_COUNT
		info_label.visible = true
