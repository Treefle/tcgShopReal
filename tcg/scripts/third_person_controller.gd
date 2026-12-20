extends CharacterBody3D
class_name ThirdPersonController

@export var move_speed := 4.0
@export var sprint_speed := 6.5
@export var jump_velocity := 4.5
@export var mouse_sensitivity := 0.004
@export var max_pitch := 1.1

@onready var pivot: Node3D = $Pivot
@onready var camera: Camera3D = $Pivot/Camera3D
@onready var interact_ray: RayCast3D = $Pivot/Camera3D/InteractRay
@onready var card_spawn: Node3D = $CardSpawn

var pitch := 0.0
var yaw := 0.0

func _ready() -> void:
	_ensure_input_map()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * mouse_sensitivity
		pitch -= event.relative.y * mouse_sensitivity
		pitch = clamp(pitch, -max_pitch, max_pitch)
		pivot.rotation.y = yaw
		camera.rotation.x = pitch
		return

	if event.is_action_pressed("ui_cancel"):
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		else:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _physics_process(delta: float) -> void:
	var input_vector = Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
	)

	var forward = -pivot.global_transform.basis.z
	var right = pivot.global_transform.basis.x
	var move_dir = (right * input_vector.x + forward * input_vector.y).normalized()

	var target_speed = move_speed
	if Input.is_action_pressed("sprint"):
		target_speed = sprint_speed

	velocity.x = move_dir.x * target_speed
	velocity.z = move_dir.z * target_speed

	var gravity = ProjectSettings.get_setting("physics/3d/default_gravity") as float
	if not is_on_floor():
		velocity.y -= gravity * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = jump_velocity

	move_and_slide()

func get_aimed_shelf() -> Shelf3D:
	if not interact_ray:
		return null
	if interact_ray.is_colliding():
		var collider = interact_ray.get_collider()
		if collider is Area3D and collider.get_parent() is Shelf3D:
			return collider.get_parent() as Shelf3D
	return null

func get_aimed_shelf_slot() -> ShelfSlot3D:
	if not camera:
		return null
	var origin = camera.global_transform.origin
	var direction = -camera.global_transform.basis.z
	var max_distance = _get_interact_range()
	var query = PhysicsRayQueryParameters3D.create(origin, origin + direction * max_distance)
	query.collision_mask = 2
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var result = get_world_3d().direct_space_state.intersect_ray(query)
	if result and result.collider is ShelfSlot3D:
		return result.collider
	return null

func _get_interact_range() -> float:
	if interact_ray:
		return interact_ray.target_position.length()
	return 4.5

func get_aimed_customer() -> Customer3D:
	if not interact_ray:
		return null
	if interact_ray.is_colliding():
		var collider = interact_ray.get_collider()
		if collider is Customer3D:
			return collider
		# Check if parent is Customer3D (e.g., hitting CreditCardArea)
		if collider.get_parent() is Customer3D:
			return collider.get_parent() as Customer3D
	return null

func get_aimed_scan_card() -> ScanCard3D:
	if not interact_ray:
		return null
	if interact_ray.is_colliding():
		var collider = interact_ray.get_collider()
		if collider is ScanCard3D:
			return collider
	return null

func get_aimed_credit_card():
	if not interact_ray:
		return null
	if interact_ray.is_colliding():
		var collider = interact_ray.get_collider()
		if collider is CreditCard3D:
			return collider
	return null

func get_card_spawn_transform() -> Transform3D:
	return card_spawn.global_transform

func get_ray_collider() -> Object:
	if not interact_ray or not interact_ray.is_colliding():
		return null
	return interact_ray.get_collider()

func get_ray_position() -> Vector3:
	if not interact_ray or not interact_ray.is_colliding():
		return Vector3.ZERO
	return interact_ray.get_collision_point()

func _ensure_input_map() -> void:
	_add_action("move_forward", [KEY_W, KEY_UP])
	_add_action("move_back", [KEY_S, KEY_DOWN])
	_add_action("move_left", [KEY_A, KEY_LEFT])
	_add_action("move_right", [KEY_D, KEY_RIGHT])
	_add_action("jump", [KEY_SPACE])
	_add_action("sprint", [KEY_SHIFT])
	_add_action("interact", [KEY_E])
	_add_action("duel_customer", [KEY_G])
	_add_action("open_product", [KEY_F])
	_add_action("stats_screen", [KEY_TAB])
	_add_action("build_mode", [KEY_B])
	_add_action("build_shelf", [KEY_1])
	_add_action("build_checkout", [KEY_2])
	_add_action("build_self_checkout", [KEY_3])
	_add_action("carry_take", [KEY_Q])
	_add_action("carry_drop", [KEY_R])
	_add_mouse_action("place_all", MOUSE_BUTTON_LEFT)
	_add_mouse_action("pickup_all", MOUSE_BUTTON_RIGHT)

func _add_action(action_name: String, keys: Array) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for key in keys:
		var event := InputEventKey.new()
		event.keycode = key
		if not InputMap.action_has_event(action_name, event):
			InputMap.action_add_event(action_name, event)

func _add_mouse_action(action_name: String, button: MouseButton) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	var event := InputEventMouseButton.new()
	event.button_index = button
	if not InputMap.action_has_event(action_name, event):
		InputMap.action_add_event(action_name, event)
