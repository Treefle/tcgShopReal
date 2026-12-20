extends Area3D
class_name ShelfSlot3D

@export var move_duration := 0.35
@export var card_hover_scale := 4.5
@export var card_hover_time := 0.12
@export var hover_falloff_distance := 0.8  # Distance at which hover effect is zero (extended range)
@export var hover_lift_amount := 0.08  # How much to move up on hover
@export var hover_forward_amount := 0.15  # How much to move forward on hover

@onready var card_anchor: Node3D = $CardAnchor

var occupied := false
var placed_card: Node3D = null
var ghost_mesh: MeshInstance3D = null
var hovered := false
var current_hover_amount := 0.0
var card_base_scale := Vector3.ONE
var card_base_position := Vector3.ZERO
var card_base_rotation := Vector3.ZERO
var hover_tween: Tween = null
var camera_reference: Camera3D = null

const GHOST_SIZE := Vector2(0.064, 0.089)

func is_occupied() -> bool:
	return occupied

func _ready() -> void:
	add_to_group("shelf_slots")
	_setup_ghost()

func set_hovered(active: bool) -> void:
	hovered = active
	_update_ghost_visibility()

func set_hover_amount(amount: float) -> void:
	if not occupied or not is_instance_valid(placed_card):
		current_hover_amount = 0.0
		return
	amount = clamp(amount, 0.0, 1.0)
	if abs(current_hover_amount - amount) < 0.01:
		return
	current_hover_amount = amount
	_apply_card_hover_amount(amount)

func set_camera_reference(cam: Camera3D) -> void:
	camera_reference = cam

func get_card_center_position() -> Vector3:
	if card_anchor:
		return card_anchor.global_position
	return global_position

func place_card(card: Node3D, delay: float = 0.0) -> void:
	if occupied or card == null:
		return

	occupied = true
	placed_card = card
	card_base_scale = card.scale
	card_base_position = Vector3.ZERO  # Will be set in _finalize_card
	_update_ghost_visibility()

	var tween = create_tween()
	if delay > 0.0:
		tween.tween_interval(delay)
	tween.tween_property(card, "global_position", card_anchor.global_position, move_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(card, "global_rotation", card_anchor.global_rotation, move_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_callback(Callable(self, "_finalize_card").bind(card))

## Frees the slot now and shrinks the card away after a stagger delay.
## Returns the card data immediately so the caller can bank it.
func take_card_animated(delay: float = 0.0) -> CardData:
	if not occupied or not is_instance_valid(placed_card):
		return null
	var card_data: CardData = null
	if placed_card.has_method("get_card_data"):
		card_data = placed_card.get_card_data()
	var leaving := placed_card
	placed_card = null
	occupied = false
	current_hover_amount = 0.0
	card_base_position = Vector3.ZERO
	card_base_rotation = Vector3.ZERO
	_update_ghost_visibility()
	var tween = create_tween()
	if delay > 0.0:
		tween.tween_interval(delay)
	tween.tween_property(leaving, "scale", Vector3.ZERO, move_duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_callback(leaving.queue_free)
	return card_data

func _finalize_card(card: Node3D) -> void:
	if not is_instance_valid(card):
		return
	card_base_rotation = card.rotation
	card.reparent(card_anchor, true)
	card.global_transform = card_anchor.global_transform
	card_base_position = card.position
	_apply_card_hover_amount(current_hover_amount)

func take_card() -> CardData:
	if not occupied or not is_instance_valid(placed_card):
		card_base_rotation = Vector3.ZERO
		_update_ghost_visibility()
		return null

	var card_data: CardData = null
	if placed_card.has_method("get_card_data"):
		card_data = placed_card.get_card_data()
	placed_card.queue_free()
	placed_card = null
	occupied = false
	current_hover_amount = 0.0
	card_base_position = Vector3.ZERO
	card_base_rotation = Vector3.ZERO
	_update_ghost_visibility()
	return card_data

func peek_card_data() -> CardData:
	if not occupied or not is_instance_valid(placed_card):
		return null
	if placed_card.has_method("get_card_data"):
		return placed_card.get_card_data()
	return null

func _setup_ghost() -> void:
	if not card_anchor:
		return

	ghost_mesh = MeshInstance3D.new()
	ghost_mesh.name = "GhostCard"
	var mesh := PlaneMesh.new()
	mesh.size = GHOST_SIZE
	ghost_mesh.mesh = mesh
	ghost_mesh.rotation_degrees = Vector3(-90, 0, 0)
	ghost_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.25, 0.7, 1.0, 0.35)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 1.0
	ghost_mesh.material_override = material

	card_anchor.add_child(ghost_mesh)
	ghost_mesh.position = Vector3(0, 0, 0.002)
	ghost_mesh.visible = false

func _update_ghost_visibility() -> void:
	if not ghost_mesh:
		return
	ghost_mesh.visible = hovered and not occupied

func _set_render_priority(node: Node, active: bool) -> void:
	var geom = node as GeometryInstance3D
	if not geom:
		return
	if active:
		if not geom.has_meta("base_sorting_offset"):
			geom.set_meta("base_sorting_offset", geom.sorting_offset)
		geom.sorting_offset = 3.0
		return
	if geom.has_meta("base_sorting_offset"):
		geom.sorting_offset = float(geom.get_meta("base_sorting_offset"))
	else:
		geom.sorting_offset = 1.0

func _update_hover_render_priority(amount: float) -> void:
	if not is_instance_valid(placed_card):
		return
	var active = amount > 1.0
	var card_mesh = placed_card.get_node_or_null("CardMesh")
	if card_mesh:
		_set_render_priority(card_mesh, active)
	var price_label = placed_card.get_node_or_null("PriceLabel")
	if price_label:
		_set_render_priority(price_label, active)

func _apply_card_hover_amount(amount: float) -> void:
	if not occupied or not is_instance_valid(placed_card):
		return
	if hover_tween:
		hover_tween.kill()
	
	# Calculate target position (move towards camera)
	var target_position = card_base_position
	if amount > 0.0 and camera_reference:
		# Calculate point directly in front of camera, slightly down and centered
		#var camera_forward = -camera_reference.global_transform.basis.z
		#var camera_down = -camera_reference.global_transform.basis.y
		var camera_target_global = camera_reference.global_position# + camera_forward #* 0.15 #+ camera_down * 0.15
		
		# Get card's current base position in global space
		var card_base_global = card_anchor.global_transform * Transform3D(Basis(), card_base_position)
		var card_base_global_pos = card_base_global.origin
		
		# Lerp towards camera target based on hover amount
		var hover_global_pos = card_base_global_pos.lerp(camera_target_global, amount * 0.3)
		
		# Convert back to local space
		var global_to_local = card_anchor.global_transform.affine_inverse()
		target_position = global_to_local * hover_global_pos
	
	# Calculate target scale
	var target_scale = card_base_scale * lerp(1.0, card_hover_scale, amount)
	_update_hover_render_priority(amount)
	
	# Calculate target rotation (face camera when hovering)
	var target_rotation = card_base_rotation
	if amount > 0.0 and camera_reference:
		var card_global_pos = placed_card.global_position
		var camera_pos = camera_reference.global_position
		var direction_to_camera = (camera_pos - card_global_pos).normalized()
		
		# Calculate Y rotation to face camera - always face camera fully when hovering
		var angle_to_camera = atan2(direction_to_camera.x, direction_to_camera.z)
		target_rotation.y = angle_to_camera
	
	# Animate position first, then rotation and scale together
	hover_tween = create_tween()
	hover_tween.set_parallel(false)
	hover_tween.tween_property(placed_card, "position", target_position, card_hover_time * 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	hover_tween.set_parallel(true)
	hover_tween.tween_property(placed_card, "rotation", target_rotation, card_hover_time * 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	hover_tween.tween_property(placed_card, "scale", target_scale, card_hover_time * 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
