extends Node3D
class_name CheckoutCounter3D

@export var self_checkout := false

@onready var type_label: Label3D = $TypeLabel
@onready var wait_point: Node3D = $WaitPoint
@onready var card_tray: Node3D = $CardTray

const BASE_COLOR := Color(0.16, 0.19, 0.27)
const TRIM_COLOR := Color(0.79, 0.6, 0.18)
const GLASS_COLOR := Color(0.75, 0.9, 0.95, 0.22)
const SOCKET_X := [-0.85, 0.0, 0.85]
const CASE_WIDTH := 2.6
const CASE_DEPTH := 0.8
const BASE_HEIGHT := 0.5
const CASE_TOP := 0.95
## Real trading card size: 63 x 89 mm.
const CARD_WIDTH := 0.063
const CARD_HEIGHT := 0.089

## Grail stands inside the glass case. Each holds one graded card, or null.
var slot_cards: Array = [null, null, null]
var _slot_pivots: Array[Node3D] = []
var _slot_visuals: Array = [null, null, null]

func _ready() -> void:
	add_to_group("buildable")
	add_to_group("checkout")
	_build_showcase()
	_update_label()

## Navy base, glass case with brass frame, and three grail stands.
func _build_showcase() -> void:
	var base_mesh := get_node_or_null("Body/Mesh") as MeshInstance3D
	if base_mesh:
		var base_box := BoxMesh.new()
		base_box.size = Vector3(CASE_WIDTH, BASE_HEIGHT, CASE_DEPTH)
		base_mesh.mesh = base_box
		base_mesh.position = Vector3(0.0, BASE_HEIGHT * 0.5, 0.0)
		base_mesh.material_override = _solid_mat(BASE_COLOR)

	var glass_h := CASE_TOP - BASE_HEIGHT
	var glass := _box(Vector3(CASE_WIDTH, glass_h, CASE_DEPTH), Vector3(0.0, BASE_HEIGHT + glass_h * 0.5, 0.0), _glass_mat())
	glass.name = "Glass"

	# Brass frame: top rim and corner posts.
	var trim := _solid_mat(TRIM_COLOR)
	var rim_t := 0.04
	var y_top := CASE_TOP
	_box(Vector3(CASE_WIDTH, rim_t, rim_t), Vector3(0.0, y_top, CASE_DEPTH * 0.5), trim)
	_box(Vector3(CASE_WIDTH, rim_t, rim_t), Vector3(0.0, y_top, -CASE_DEPTH * 0.5), trim)
	_box(Vector3(rim_t, rim_t, CASE_DEPTH), Vector3(CASE_WIDTH * 0.5, y_top, 0.0), trim)
	_box(Vector3(rim_t, rim_t, CASE_DEPTH), Vector3(-CASE_WIDTH * 0.5, y_top, 0.0), trim)
	for x in [-CASE_WIDTH * 0.5, CASE_WIDTH * 0.5]:
		for z in [-CASE_DEPTH * 0.5, CASE_DEPTH * 0.5]:
			_box(Vector3(rim_t, glass_h, rim_t), Vector3(x, BASE_HEIGHT + glass_h * 0.5, z), trim)

	for i in range(SOCKET_X.size()):
		var pivot := Node3D.new()
		pivot.position = Vector3(SOCKET_X[i], BASE_HEIGHT, 0.0)
		add_child(pivot)
		_slot_pivots.append(pivot)
		# Plinth and a dark back brace so the card stands upright.
		_box(Vector3(0.09, 0.04, 0.09), Vector3(0.0, 0.02, 0.0), trim, pivot)
		_box(Vector3(0.07, CARD_HEIGHT + 0.02, 0.01), Vector3(0.0, 0.04 + CARD_HEIGHT * 0.5, -0.02), _solid_mat(BASE_COLOR), pivot)

func _box(size: Vector3, pos: Vector3, mat: Material, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	(parent if parent else self).add_child(mi)
	return mi

func _solid_mat(col: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.8
	return mat

func _glass_mat() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = GLASS_COLOR
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.05
	mat.metallic_specular = 0.8
	return mat

## Called when the player presses E aimed at this counter. Returns a message for the player.
func interact_at(world_point: Vector3, inventory_ref: Inventory3D) -> String:
	var local := to_local(world_point)
	var best := -1
	var best_d := 0.45
	for i in range(SOCKET_X.size()):
		var d: float = absf(local.x - SOCKET_X[i])
		if d < best_d:
			best_d = d
			best = i
	if best < 0:
		return "Aim at a grail stand inside the case"

	var placed: CardData = slot_cards[best]
	if placed != null:
		if inventory_ref.add_card(placed):
			slot_cards[best] = null
			_clear_slot_visual(best)
			return "Took %s back to inventory" % placed.card_name
		return "Inventory is full"

	var graded := inventory_ref.take_graded_card()
	if graded == null:
		return "No graded cards in inventory"
	slot_cards[best] = graded
	_show_slot_card(best, graded)
	return "Placed %s on a stand" % graded.card_name

func _show_slot_card(index: int, card: CardData) -> void:
	_clear_slot_visual(index)
	var quad := QuadMesh.new()
	quad.size = Vector2(CARD_WIDTH, CARD_HEIGHT)
	var mat := StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if card.card_art:
		mat.albedo_texture = card.card_art
	else:
		mat.albedo_color = Color(0.95, 0.92, 0.85)
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = mat
	mi.position = Vector3(0.0, 0.04 + CARD_HEIGHT * 0.5, 0.0)
	_slot_pivots[index].add_child(mi)
	_slot_visuals[index] = mi

func _clear_slot_visual(index: int) -> void:
	var old = _slot_visuals[index]
	if old:
		old.queue_free()
	_slot_visuals[index] = null

func set_self_checkout(active: bool) -> void:
	self_checkout = active
	_update_label()

func get_wait_position() -> Vector3:
	if wait_point:
		return wait_point.global_position
	return global_position

func get_card_tray() -> Node3D:
	if card_tray:
		return card_tray
	return self

func _update_label() -> void:
	if not type_label:
		return
	if self_checkout:
		type_label.text = "Self Checkout"
	else:
		type_label.text = "Checkout"
