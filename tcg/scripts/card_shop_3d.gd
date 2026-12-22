extends Node3D

@onready var player: ThirdPersonController = $Player
@onready var inventory: Inventory3D = $Inventory
@onready var shelves_root: Node3D = $Shelves
@onready var checkouts_root: Node3D = $Checkouts
@onready var customer_spawn: Node3D = $CustomerSpawn
@onready var customers_root: Node3D = $Customers
@onready var cash_label: Label = $CashUI/CashLabel
@onready var clock_label: Label = $CashUI/ClockLabel
@onready var store_status_label: Label = $CashUI/StoreStatusLabel
@onready var center_reticle: CenterReticle = $CashUI/CenterReticle
@onready var cash_ui: CanvasLayer = $CashUI

@export var customer_spawn_interval := 0.1
@export var starting_cash := 200
@export var open_pack_cooldown := 0.22
@export var open_box_cooldown := 0.35

var card_scene := preload("res://scenes/card_3d.tscn")
var card_ui_scene := preload("res://scenes/card.tscn")
var customer_scene := preload("res://scenes/customer_3d.tscn")
var scan_card_scene := preload("res://scenes/scan_card_3d.tscn")
var checkout_scene := preload("res://scenes/checkout_counter_3d.tscn")
var pack_opening_ui_scene := preload("res://scenes/pack_opening_ui.tscn")
var duel_scene := preload("res://scenes/duel_scene.tscn")
var stats_ui_scene := preload("res://scenes/stats_ui.tscn")
var booster_pack_system: BoosterPack = null
var pack_opening_ui: PackOpeningUI = null
var customers_to_cleanup: Array[Customer3D] = []
var hovered_shelf: Shelf3D = null
var shelves: Array[Shelf3D] = []
var checkouts: Array[CheckoutCounter3D] = []
var active_customer: Customer3D = null
var spawn_timer := 0.0
var cash_balance := 0
var build_mode := false
var props_root: Node3D = null
var terminal_ui: ShopTerminalUI = null
var nav_grid := ShopGrid.new()
var owned_stock: Dictionary = {}     # catalog id -> count delivered
var pending_orders: Dictionary = {}  # catalog id -> count arriving next morning
var unlocked_tier := 0
var build_index := -1
var build_yaw := 0.0
var ghost: ShopProp = null
var ghost_key := ""
var ghost_valid := false
var is_opening_product := false
var celebration_layer: CanvasLayer = null
var celebration_flash: ColorRect = null
var celebration_title: Label = null
var celebration_subtitle: Label = null
var celebration_toast: Label = null
var celebration_card_container: ScrollContainer = null
var celebration_card_grid: Node = null
var card_display_index := 0
var celebration_cards: Array[CardData] = []
var celebration_tween: Tween = null
var toast_tween: Tween = null
var celebration_audio_player: AudioStreamPlayer = null
var celebration_audio_generator: AudioStreamGenerator = null
var celebration_audio_token := 0
var particle_system: GPUParticles3D = null
var particle_material: ParticleProcessMaterial = null
var shake_time_left := 0.0
var shake_strength := 0.0
var open_cooldown_left := 0.0
var hitstop_token := 0
var is_in_pack_selection := false
var pack_selection_enter_time := 0.0
var selected_pack_index := 0
var opened_box_packs: Array[CardData] = []
var prompt_label: Label = null
var is_showing_celebration := false
var duel_prompt_label: Label = null
var active_duel: DuelScene = null
var active_duel_customer: Customer3D = null
var spawned_customer_count := 0
var stats_ui: StatsUI = null

## Game state and UI
var daily_report_ui: DailyReportUI = null
var store_is_open := false
var waiting_for_day_end := false
var store_has_been_open := false  # Track if store was ever opened
var ui_initialized := false
var frame_counter := 0

func _ready() -> void:
	print("CardShop3D _ready starting")
	
	_collect_shelves()
	_collect_checkouts()
	_setup_build_world()
	cash_balance = starting_cash
	booster_pack_system = BoosterPack.new()
	_setup_carry()
	add_child(booster_pack_system)
	booster_pack_system.load_cards_from_directory(inventory.cards_path)
	_setup_celebration_ui()
	_setup_celebration_audio()
	_setup_particle_system()
	_setup_pack_opening_ui()
	_setup_duel_prompt_ui()
	_setup_stats_ui()
	
	if cash_label:
		_update_cash_label()
	
	print("CardShop3D _ready completed")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("duel_customer"):
		_try_start_customer_duel()

	if event.is_action_pressed("stats_screen"):
		_toggle_stats_screen()

	if event.is_action_pressed("build_mode"):
		_toggle_build_mode()
	if build_mode and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_X:
			build_yaw = fmod(build_yaw + 90.0, 360.0)
			ghost_key = ""
		elif event.keycode >= KEY_1 and event.keycode <= KEY_9:
			_select_build_index(event.keycode - KEY_1)
	if build_mode and event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_build_place()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_build_sell()

	if event.is_action_pressed("carry_take"):
		_try_take_products()
	if event.is_action_pressed("carry_drop"):
		_drop_carry()

	# Handle interact action for checking out customers
	if event.is_action_pressed("interact"):
		if _aimed_terminal() != null:
			_open_terminal()
		elif active_customer == null and _interact_counter():
			pass
		else:
			_try_checkout_customer()
	
	# Handle celebration UI dismissal
	if is_showing_celebration:
		# Exit celebration on F key press only
		if event.is_action_pressed("open_product"):
			_hide_celebration_ui()
	
	# Card grab functionality disabled for now - causes freeze
	# TODO: Fix and re-enable card grabbing





func _process(delta: float) -> void:
	# Process cleanup of customers from previous frame
	for customer in customers_to_cleanup:
		if customer and not customer.is_queued_for_deletion():
			customer.queue_free()
	customers_to_cleanup.clear()
	
	frame_counter += 1

	if open_cooldown_left > 0.0:
		open_cooldown_left = float(max(open_cooldown_left - delta, 0.0))
	
	_update_celebration_effects(delta)
	
	# Initialize UI on first frame (after _ready completes)
	if not ui_initialized:
		ui_initialized = true
		
		# Connect to game state signals
		GameStateManager.store_opened.connect(_on_store_opened)
		GameStateManager.store_closed.connect(_on_store_closed)
		GameStateManager.day_started.connect(_on_day_started)
		GameStateManager.time_updated.connect(_on_time_updated)
		
		# Find or create daily report UI
		daily_report_ui = get_tree().root.find_child("DailyReportUI", true, false)
		if not daily_report_ui:
			daily_report_ui = preload("res://scenes/daily_report_ui.tscn").instantiate()
			get_tree().root.add_child(daily_report_ui)
		
		# Update UI
		_update_time_display()
		_update_store_status_display()
	
	# Handle store toggle and end day (using Input instead of _input to not block player input)
	if not waiting_for_day_end and Input.is_action_just_pressed("toggle_store"):
		if store_is_open:
			GameStateManager.close_store()
		else:
			GameStateManager.open_store()
	
	if not waiting_for_day_end and Input.is_action_just_pressed("end_day"):
		_trigger_end_of_day()

	if is_in_pack_selection:
		if Input.is_action_just_pressed("move_left") or Input.is_action_just_pressed("move_back"):
			selected_pack_index = max(selected_pack_index - 1, 0)
			_update_pack_selection_display()
		if Input.is_action_just_pressed("move_right") or Input.is_action_just_pressed("move_forward"):
			selected_pack_index = min(selected_pack_index + 1, opened_box_packs.size() - 1)
			_update_pack_selection_display()
		# Only allow opening after 0.2s to avoid immediately re-triggering with the same input
		var time_in_selection = (Time.get_ticks_msec() - pack_selection_enter_time) / 1000.0
		if time_in_selection > 0.2 and Input.is_action_just_pressed("open_product"):
			_try_open_inventory_product()
	else:
		if not is_opening_product and open_cooldown_left <= 0.0 and InputMap.has_action("open_product") and Input.is_action_just_pressed("open_product"):
			_try_open_inventory_product()
	
	if not player:
		return
	
	if build_mode:
		_update_build_preview()
	
	_spawn_customer(delta)
	
	# Check if we should trigger end of day
	_check_end_of_day_condition()
	
	if not build_mode and InputMap.has_action("place_all") and Input.is_action_pressed("place_all"):
		_try_fill_shelf()
	if not build_mode and InputMap.has_action("pickup_all") and Input.is_action_pressed("pickup_all"):
		_try_pickup_shelf()
	var shelf = player.get_aimed_shelf()
	if shelf == hovered_shelf:
		pass
	else:
		if hovered_shelf:
			hovered_shelf.set_hovered(false)
			_reset_all_slot_hovers(hovered_shelf)
		if shelf:
			shelf.set_hovered(true)
		hovered_shelf = shelf

	_update_card_hovers()
	_update_reticle()
	_update_duel_prompt()

func _update_card_hovers() -> void:
	if not player or not hovered_shelf:
		_reset_all_slot_hovers(hovered_shelf) if hovered_shelf else null
		return
	
	# Use camera raycast to get hit position on shelf
	var camera = player.camera
	if not camera:
		_reset_all_slot_hovers(hovered_shelf)
		return
	
	# Pass camera reference to all slots for rotation calculation
	for slot in hovered_shelf.slots:
		slot.set_camera_reference(camera)
	
	var origin = camera.global_transform.origin
	var direction = -camera.global_transform.basis.z
	var query = PhysicsRayQueryParameters3D.create(origin, origin + direction * 4.5)
	query.collision_mask = 4  # Shelf detector layer
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var result = get_world_3d().direct_space_state.intersect_ray(query)
	
	if result.is_empty():
		_reset_all_slot_hovers(hovered_shelf)
		return
	
	var hit_pos: Vector3 = result.get("position", Vector3.ZERO)
	if hit_pos == Vector3.ZERO:
		_reset_all_slot_hovers(hovered_shelf)
		return
	
	# Find closest slot and calculate hover amounts
	var closest_slot: ShelfSlot3D = null
	var closest_distance := INF
	
	for slot in hovered_shelf.slots:
		if not is_instance_valid(slot) or not slot.is_occupied():
			continue
		var card_center = slot.get_card_center_position()
		var distance = hit_pos.distance_to(card_center)
		if distance < closest_distance:
			closest_distance = distance
			closest_slot = slot
	
	# Apply hover amount based on distance for closest slot only
	for slot in hovered_shelf.slots:
		if not is_instance_valid(slot):
			continue
		if slot == closest_slot and closest_slot:
			var distance = closest_distance
			var hover_amount = _calculate_hover_falloff(distance, slot.hover_falloff_distance)
			slot.set_hover_amount(hover_amount)
		else:
			slot.set_hover_amount(0.0)

func _calculate_hover_falloff(distance: float, max_distance: float) -> float:
	if distance >= max_distance:
		return 0.0
	# Smooth cubic falloff
	var t = 1.0 - (distance / max_distance)
	return t * t * (3.0 - 2.0 * t)  # Smoothstep

func _reset_all_slot_hovers(shelf: Shelf3D) -> void:
	if not shelf:
		return
	for slot in shelf.slots:
		slot.set_hover_amount(0.0)

func _update_reticle() -> void:
	if not center_reticle or not player:
		return
	# Check if any slot is being hovered
	if hovered_shelf:
		for slot in hovered_shelf.slots:
			if slot.current_hover_amount > 0.0:
				center_reticle.set_active(true)
				return
	var collider = player.get_ray_collider()
	center_reticle.set_active(_is_interactable(collider))

func _is_interactable(collider: Object) -> bool:
	if collider == null:
		return false
	# Don't interact with queued-for-deletion nodes
	if collider is Node and collider.is_queued_for_deletion():
		return false
	if collider is ShelfSlot3D:
		return true
	if collider is Area3D and collider.get_parent() is Shelf3D:
		return true
	if collider is Shelf3D:
		return true
	if collider is ScanCard3D:
		return true
	if collider is CreditCard3D:
		return true
	if collider is Customer3D:
		return true
	return false

func _try_place_card() -> void:
	if not player or not inventory:
		return

	var shelf = player.get_aimed_shelf()
	if shelf == null:
		return

	shelf.fill_from_inventory(inventory, card_scene, player.get_card_spawn_transform(), self)

func _try_fill_shelf() -> void:
	if not player or not inventory:
		return
	var shelf = player.get_aimed_shelf()
	if shelf == null:
		return
	if not carry.is_empty():
		shelf.fill_from_carry(carry, card_scene, player.get_card_spawn_transform(), self)
		return
	shelf.fill_from_inventory(inventory, card_scene, player.get_card_spawn_transform(), self)

## Carry: setup, HUD and model, take/drop products.
var carry := CarryStack.new()
var carry_hud: CarryHUD = null
var carry_model_root: Node3D = null

func _setup_carry() -> void:
	carry_hud = CarryHUD.new()
	add_child(carry_hud)
	carry_model_root = Node3D.new()
	carry_model_root.position = Vector3(0.30, -0.26, -0.55)
	carry_model_root.rotation_degrees = Vector3(-8.0, -16.0, 6.0)
	player.camera.add_child(carry_model_root)
	carry.changed.connect(_refresh_carry)
	_refresh_carry()

func _refresh_carry() -> void:
	if carry_hud:
		carry_hud.show_stack(carry.set_name_text(), carry.count(), CarryStack.MAX_CARRY)
	if carry_model_root:
		for child in carry_model_root.get_children():
			child.queue_free()
		if not carry.is_empty():
			var model := _make_carry_model(carry.items[0])
			if model:
				model.scale = Vector3.ONE * 0.5
				carry_model_root.add_child(model)

func _make_carry_model(card: CardData) -> Node3D:
	if card.card_id == Inventory3D.PRODUCT_BOOSTER_BOX_ID:
		var box := preload("res://scenes/booster_box_3d.tscn").instantiate() as BoosterBox3D
		if box:
			box.set_card_data(card)
		return box
	var pack := preload("res://scenes/booster_pack_3d.tscn").instantiate() as BoosterPack3D
	if pack:
		pack.set_card_data(card)
	return pack

## Takes products from inventory into the carry, up to MAX_CARRY, one set at a time.
func _try_take_products() -> void:
	if not inventory:
		return
	var taken := 0
	while not carry.is_full():
		var product := inventory.pop_product_for_set(carry.set_name_text())
		if product == null:
			break
		carry.take(product)
		taken += 1
	if taken == 0:
		_show_toast("No products to carry")

## Returns everything in the carry to inventory.
func _drop_carry() -> void:
	if not inventory:
		return
	while not carry.is_empty():
		inventory.add_card(carry.pop())

func _try_pickup_shelf() -> void:
	if not player or not inventory:
		return
	var shelf = player.get_aimed_shelf()
	if shelf == null:
		return
	shelf.collect_all(inventory)

func _try_scan_card() -> bool:
	if not player:
		return false
	var scan_card = player.get_aimed_scan_card()
	if scan_card:
		scan_card.scan()
		return true
	return false

func _try_checkout_with_card() -> bool:
	if not player:
		return false
	var credit_card = player.get_aimed_credit_card()
	if credit_card and active_customer:
		var customer = credit_card.get_parent() as Customer3D
		if customer == active_customer:
			customer.scan_all()
			return true
	return false

# DISABLED - Card grab functionality (was causing freezes)
# func _try_grab_card() -> bool:
# 	if not hovered_shelf or grabbed_card:
# 		return false
# 	
# 	# Find the slot with  highest hover amount (the one being hovered)
# 	var target_slot: ShelfSlot3D = null
# 	var max_hover := 0.0
# 	for slot in hovered_shelf.slots:
# 		if not is_instance_valid(slot):
# 			continue
# 		if slot.current_hover_amount > max_hover:
# 			max_hover = slot.current_hover_amount
# 			target_slot = slot
# 	
# 	# Only grab if significantly hovered (at least 50% hover)
# 	if target_slot and max_hover > 0.5 and is_instance_valid(target_slot.placed_card):
# 		grabbed_card = target_slot.placed_card
# 		grabbed_card_slot = target_slot
# 		# Reparent to shop root to move independently
# 		grabbed_card.reparent(self, true)
# 		return true
# 	
# 	return false
# 
# func _release_grabbed_card() -> void:
# 	if not grabbed_card or not grabbed_card_slot:
# 		grabbed_card = null
# 		grabbed_card_slot = null
# 		return
# 	
# 	# Verify slot's card_anchor exists
# 	if not is_instance_valid(grabbed_card_slot) or not grabbed_card_slot.card_anchor:
# 		grabbed_card = null
# 		grabbed_card_slot = null
# 		return
# 	
# 	# Immediately return card to shelf without animation
# 	grabbed_card.reparent(grabbed_card_slot.card_anchor, true)
# 	grabbed_card.position = Vector3.ZERO
# 	grabbed_card.rotation = grabbed_card_slot.card_base_rotation
# 	grabbed_card.scale = grabbed_card_slot.card_base_scale
# 	
# 	# Reset slot state
# 	grabbed_card_slot.occupied = true
# 	grabbed_card_slot.placed_card = grabbed_card
# 	grabbed_card_slot.current_hover_amount = 0.0
# 	
# 	grabbed_card = null
# 	grabbed_card_slot = null
# 
# func _update_grabbed_card_position() -> void:
# 	if not is_instance_valid(grabbed_card) or not player or not player.camera:
# 		grabbed_card = null
# 		grabbed_card_slot = null
# 		return
# 	
# 	# Position card in front of camera for examination
# 	var camera = player.camera
# 	var camera_forward = -camera.global_transform.basis.z
# 	var camera_up = camera.global_transform.basis.y
# 	
# 	# Place card 0.5 units in front, slightly down from center
# 	var target_pos = camera.global_position + camera_forward * 0.5 - camera_up * 0.1
# 	grabbed_card.global_position = target_pos
# 	
# 	# Simply face card toward camera using camera's rotation
# 	grabbed_card.global_rotation = camera.global_rotation

func _try_checkout_customer() -> void:
	if active_duel:
		return
	if not player:
		return
	var customer = player.get_aimed_customer()
	if customer and customer == active_customer and not customer.is_queued_for_deletion():
		customer.scan_all()

func _try_start_customer_duel() -> void:
	if active_duel or not player:
		return

	var customer = _get_duel_target_customer()
	if not customer:
		return

	var player_deck = _build_player_duel_deck()
	if player_deck.size() < 30:
		_show_toast("Need at least 30 playable cards in inventory to duel.")
		return

	active_duel = duel_scene.instantiate() as DuelScene
	if not active_duel:
		return

	active_duel_customer = customer
	get_tree().root.add_child(active_duel)
	active_duel.configure_match(player_deck, customer.get_duel_deck(), customer.get_duelist_name(), customer.get_play_style_name())
	active_duel.duel_finished.connect(_on_duel_finished)
	active_duel.duel_closed.connect(_on_duel_closed)

	player.set_physics_process(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_show_toast("Duel started vs %s" % customer.get_duelist_name())

func _on_duel_finished(winner_name: String, loser_name: String, is_player_victory: bool) -> void:
	if active_duel_customer and not active_duel_customer.is_queued_for_deletion():
		active_duel_customer.mark_duel_complete()
	if winner_name.is_empty():
		_show_toast("Duel Result: draw")
	else:
		_show_toast("Duel Result: %s defeated %s" % [winner_name, loser_name])
	
	if is_player_victory:
		var reward_cards = _generate_duel_victory_reward()
		if reward_cards and not reward_cards.is_empty():
			var added = inventory.add_cards(reward_cards) if inventory else 0
			if added > 0:
				GameStats.record_duel_result(true, added)
				_show_toast("Victory! Earned %d card(s)!" % added)
			else:
				GameStats.record_duel_result(true, 0)
				_show_toast("Victory! (Inventory full)")
		else:
			GameStats.record_duel_result(true, 0)
	else:
		GameStats.record_duel_result(false, 0)

func _on_duel_closed() -> void:
	if player:
		player.set_physics_process(true)
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	active_duel = null
	active_duel_customer = null
	if duel_prompt_label:
		duel_prompt_label.visible = false

func _setup_stats_ui() -> void:
	if not stats_ui_scene:
		return
	stats_ui = stats_ui_scene.instantiate() as StatsUI
	if stats_ui:
		add_child(stats_ui)
		stats_ui.closed.connect(_on_stats_closed)

func _toggle_stats_screen() -> void:
	if not stats_ui:
		return
	if stats_ui.visible:
		stats_ui._close()
	else:
		stats_ui.show_stats()

func _on_stats_closed() -> void:
	pass

func _setup_duel_prompt_ui() -> void:
	if not cash_ui:
		return
	duel_prompt_label = Label.new()
	duel_prompt_label.name = "DuelPromptLabel"
	duel_prompt_label.anchor_left = 0.5
	duel_prompt_label.anchor_top = 0.86
	duel_prompt_label.anchor_right = 0.5
	duel_prompt_label.anchor_bottom = 0.86
	duel_prompt_label.offset_left = -420
	duel_prompt_label.offset_right = 420
	duel_prompt_label.offset_top = -24
	duel_prompt_label.offset_bottom = 24
	duel_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	duel_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	duel_prompt_label.add_theme_font_size_override("font_size", 18)
	duel_prompt_label.add_theme_color_override("font_color", Color(0.95, 0.85, 0.5, 1.0))
	duel_prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	duel_prompt_label.visible = false
	cash_ui.add_child(duel_prompt_label)

func _update_duel_prompt() -> void:
	if not duel_prompt_label:
		return
	if active_duel or is_showing_celebration or is_in_pack_selection:
		duel_prompt_label.visible = false
		return

	var duel_target = _get_duel_target_customer()
	if not duel_target:
		duel_prompt_label.visible = false
		return

	duel_prompt_label.visible = true
	duel_prompt_label.text = "[G] Duel %s (%s Deck)" % [duel_target.get_duelist_name(), duel_target.get_play_style_name()]

func _get_duel_target_customer() -> Customer3D:
	if not player:
		return null

	var aimed = player.get_aimed_customer()
	if _can_duel_customer(aimed):
		return aimed

	var nearest: Customer3D = null
	var nearest_distance := INF
	for child in customers_root.get_children():
		var customer = child as Customer3D
		if not _can_duel_customer(customer):
			continue
		var distance = player.global_position.distance_to(customer.global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = customer

	if nearest and nearest_distance <= 3.2:
		return nearest
	return null

func _can_duel_customer(customer: Customer3D) -> bool:
	if customer == null:
		return false
	if customer.is_queued_for_deletion():
		return false
	if customer != active_customer:
		return false
	if player.global_position.distance_to(customer.global_position) > 4.2:
		return false
	if active_duel:
		return false
	return customer.can_initiate_duel()

func _build_player_duel_deck() -> Array[CardData]:
	if not inventory:
		return []

	var candidates: Array[CardData] = []
	var copy_count := {}

	for card in inventory.cards:
		if not _is_duel_playable_card(card):
			continue
		var count = int(copy_count.get(card.card_id, 0))
		if count >= 2:
			continue
		copy_count[card.card_id] = count + 1
		candidates.append(card)
		if candidates.size() >= 30:
			return candidates

	for card in inventory.card_pool:
		if candidates.size() >= 30:
			break
		if not _is_duel_playable_card(card):
			continue
		var count = int(copy_count.get(card.card_id, 0))
		if count >= 2:
			continue
		copy_count[card.card_id] = count + 1
		candidates.append(card)

	return candidates

func _is_duel_playable_card(card: CardData) -> bool:
	if not card:
		return false
	if card.card_id.begins_with("product_"):
		return false
	return card.card_type != CardData.CardType.ENERGY

func _generate_duel_victory_reward() -> Array[CardData]:
	var reward: Array[CardData] = []
	if not inventory or inventory.card_pool.is_empty():
		return reward
	
	var roll = randf()
	var card_pool = inventory.card_pool
	
	if roll < 0.65:
		var card_count = randi_range(3, 5)
		for i in range(card_count):
			if card_pool.size() > 0:
				reward.append(card_pool.pick_random())
				if reward.size() >= card_count:
					break
	else:
		var pack = inventory._create_booster_pack_product()
		if pack:
			reward.append(pack)
	
	return reward

func _try_open_inventory_product() -> void:
	if not inventory:
		return
	if not booster_pack_system:
		return
	if is_opening_product:
		return
	if open_cooldown_left > 0.0:
		_show_toast("Give it a beat...")
		return

	# If in pack selection mode, open the selected pack
	if is_in_pack_selection:
		_open_selected_pack()
		return

	is_opening_product = true

	var product = inventory.pop_next_openable_product()
	if not product:
		print("No booster products in inventory to open.")
		_show_toast("No booster packs or boxes in inventory")
		is_opening_product = false
		return

	if inventory.is_booster_box(product):
		open_cooldown_left = open_box_cooldown
		# The packs the player doesn't open go back to inventory, so they must fit.
		if inventory.free_space() < Inventory3D.BOOSTER_BOX_PACK_COUNT - 1:
			inventory.add_card(product)
			_show_toast("Not enough inventory space to open a booster box")
			is_opening_product = false
			return

		opened_box_packs.clear()
		for i in range(Inventory3D.BOOSTER_BOX_PACK_COUNT):
			var pack: CardData = CardData.new()
			pack.card_name = "Booster Pack #%d" % (i + 1)
			pack.card_id = "booster_pack_%d" % i
			pack.price = 5
			pack.rarity = CardData.Rarity.UNCOMMON
			opened_box_packs.append(pack)
		
		is_in_pack_selection = true
		pack_selection_enter_time = Time.get_ticks_msec()
		selected_pack_index = 0
		_show_prompt("Select a Booster Pack | [Arrow Keys: Select] [F: Open]", true)
		_show_toast("📦 Box opened! Choose a pack to rip...")
		print("Opened Booster Box: showing %d packs for selection." % opened_box_packs.size())
		is_opening_product = false
		return

	if inventory.is_booster_pack(product):
		open_cooldown_left = open_pack_cooldown
		var pulled_cards = booster_pack_system.open_pack()
		GameStats.record_booster_opened()
		# Show cards in the pack opening UI instead of immediately adding to inventory
		_show_pack_opening_interface(pulled_cards)
		print("Opened Booster Pack: showing %d cards." % pulled_cards.size())
		is_opening_product = false
		return

	is_opening_product = false

func _open_selected_pack() -> void:
	if opened_box_packs.is_empty() or selected_pack_index < 0 or selected_pack_index >= opened_box_packs.size():
		is_in_pack_selection = false
		_hide_prompt()
		return

	open_cooldown_left = open_pack_cooldown
	var unopened_packs := inventory.add_booster_pack_products(opened_box_packs.size() - 1)
	_show_toast("%d unopened packs added to inventory" % unopened_packs)
	var pulled_cards = booster_pack_system.open_pack()
	GameStats.record_booster_opened()
	# Show cards in the pack opening UI
	_show_pack_opening_interface(pulled_cards)
	print("Opened Pack #%d: showing %d cards." % [selected_pack_index + 1, pulled_cards.size()])
	
	is_in_pack_selection = false
	opened_box_packs.clear()
	selected_pack_index = 0
	_hide_prompt()

func _setup_celebration_ui() -> void:
	celebration_layer = CanvasLayer.new()
	celebration_layer.name = "CelebrationUI"
	celebration_layer.layer = 30
	add_child(celebration_layer)

	celebration_flash = ColorRect.new()
	celebration_flash.name = "CelebrationFlash"
	celebration_flash.anchor_left = 0.0
	celebration_flash.anchor_top = 0.0
	celebration_flash.anchor_right = 1.0
	celebration_flash.anchor_bottom = 1.0
	celebration_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	celebration_flash.color = Color(1, 1, 1, 0)
	celebration_layer.add_child(celebration_flash)

	celebration_title = Label.new()
	celebration_title.name = "CelebrationTitle"
	celebration_title.anchor_left = 0.5
	celebration_title.anchor_top = 0.28
	celebration_title.anchor_right = 0.5
	celebration_title.anchor_bottom = 0.28
	celebration_title.offset_left = -420
	celebration_title.offset_right = 420
	celebration_title.offset_top = -40
	celebration_title.offset_bottom = 40
	celebration_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	celebration_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	celebration_title.add_theme_font_size_override("font_size", 56)
	celebration_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	celebration_title.visible = false
	celebration_layer.add_child(celebration_title)

	celebration_subtitle = Label.new()
	celebration_subtitle.name = "CelebrationSubtitle"
	celebration_subtitle.anchor_left = 0.5
	celebration_subtitle.anchor_top = 0.36
	celebration_subtitle.anchor_right = 0.5
	celebration_subtitle.anchor_bottom = 0.36
	celebration_subtitle.offset_left = -520
	celebration_subtitle.offset_right = 520
	celebration_subtitle.offset_top = -26
	celebration_subtitle.offset_bottom = 26
	celebration_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	celebration_subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	celebration_subtitle.add_theme_font_size_override("font_size", 28)
	celebration_subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	celebration_subtitle.visible = false
	celebration_layer.add_child(celebration_subtitle)

	celebration_toast = Label.new()
	celebration_toast.name = "CelebrationToast"
	celebration_toast.anchor_left = 0.5
	celebration_toast.anchor_top = 0.82
	celebration_toast.anchor_right = 0.5
	celebration_toast.anchor_bottom = 0.82
	celebration_toast.offset_left = -380
	celebration_toast.offset_right = 380
	celebration_toast.offset_top = -22
	celebration_toast.offset_bottom = 22
	celebration_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	celebration_toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	celebration_toast.add_theme_font_size_override("font_size", 24)
	celebration_toast.add_theme_color_override("font_color", Color(0.95, 0.95, 0.95, 1.0))
	celebration_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	celebration_toast.visible = false
	celebration_layer.add_child(celebration_toast)

	celebration_card_container = ScrollContainer.new()
	celebration_card_container.name = "CelebrationCardContainer"
	celebration_card_container.anchor_left = 0.5
	celebration_card_container.anchor_top = 0.5
	celebration_card_container.anchor_right = 0.5
	celebration_card_container.anchor_bottom = 0.5
	celebration_card_container.offset_left = -400
	celebration_card_container.offset_right = 400
	celebration_card_container.offset_top = -200
	celebration_card_container.offset_bottom = 100
	celebration_card_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	celebration_card_container.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	celebration_card_container.mouse_filter = Control.MOUSE_FILTER_PASS
	celebration_card_container.visible = false
	celebration_layer.add_child(celebration_card_container)
	
	# Create HBoxContainer inside the ScrollContainer
	var card_list = HBoxContainer.new()
	card_list.name = "CardList"
	card_list.add_theme_constant_override("separation", 20)
	card_list.alignment = BoxContainer.ALIGNMENT_CENTER
	celebration_card_container.add_child(card_list)

	prompt_label = Label.new()
	prompt_label.name = "PromptLabel"
	prompt_label.anchor_left = 0.5
	prompt_label.anchor_top = 0.92
	prompt_label.anchor_right = 0.5
	prompt_label.anchor_bottom = 0.92
	prompt_label.offset_left = -480
	prompt_label.offset_right = 480
	prompt_label.offset_top = -30
	prompt_label.offset_bottom = 30
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt_label.add_theme_font_size_override("font_size", 20)
	prompt_label.add_theme_color_override("font_color", Color(0.7, 0.9, 1.0, 1.0))
	prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_label.visible = false
	celebration_layer.add_child(prompt_label)

func _setup_celebration_audio() -> void:
	celebration_audio_player = AudioStreamPlayer.new()
	celebration_audio_player.name = "CelebrationSFX"
	celebration_audio_player.bus = "Master"

	celebration_audio_generator = AudioStreamGenerator.new()
	celebration_audio_generator.mix_rate = 44100.0
	celebration_audio_generator.buffer_length = 1.8
	celebration_audio_player.stream = celebration_audio_generator

	add_child(celebration_audio_player)

func _setup_particle_system() -> void:
	particle_system = GPUParticles3D.new()
	particle_system.name = "CelebrationParticles"
	particle_system.amount_ratio = 0.5
	particle_system.lifetime = 1.0
	add_child(particle_system)
	
	particle_material = ParticleProcessMaterial.new()
	particle_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	particle_material.emission_sphere_radius = 2.0
	particle_material.direction = Vector3.FORWARD
	particle_material.spread = 45.0
	particle_material.initial_velocity_min = 3.0
	particle_material.initial_velocity_max = 6.0
	particle_material.gravity = Vector3.ZERO
	particle_material.lifetime_randomness = 0.3
	particle_material.scale_max = 0.3
	particle_material.color = Color.WHITE
	
	particle_system.process_material = particle_material
	
	# Create a simple sphere mesh for particles
	var sphere_mesh = SphereMesh.new()
	sphere_mesh.radius = 0.05
	sphere_mesh.height = 0.1
	particle_system.draw_pass_1 = sphere_mesh
	
	particle_system.emitting = false

func _setup_pack_opening_ui() -> void:
	if not pack_opening_ui_scene:
		push_error("Pack opening UI scene not loaded")
		return
	
	pack_opening_ui = pack_opening_ui_scene.instantiate() as PackOpeningUI
	if pack_opening_ui:
		add_child(pack_opening_ui)
		pack_opening_ui.cards_collected.connect(_on_pack_cards_collected)
		pack_opening_ui.hide()

func _show_pack_opening_interface(pulled_cards: Array[CardData]) -> void:
	if not pack_opening_ui:
		# Fallback to old system if UI not available
		var added_cards := inventory.add_cards(pulled_cards)
		_trigger_pack_open_celebration(pulled_cards, added_cards)
		return
	
	# First show the celebration for the best card
	var best_card: CardData = null
	var best_rank := -1
	for card in pulled_cards:
		if not card:
			continue
		var rarity_rank = _rarity_celebration_rank(card.rarity)
		if rarity_rank > best_rank:
			best_rank = rarity_rank
			best_card = card
	
	# Show celebration for all cards in the pack
	if best_card:
		var title := _get_celebration_title(best_rank)
		var color := _get_celebration_color(best_rank)
		var intensity: int = max(best_rank + 1, 2)  # Minimum intensity of 2
		_show_celebration_banner(title, "Check out your pulls!", color, intensity)
		_show_prompt("[F to continue]", false)
	
	# Then show the pack opening UI for all cards
	pack_opening_ui.show_pack_contents(pulled_cards)

func _on_pack_cards_collected() -> void:
	# Add cards to inventory (they're already in displayed_cards)
	if pack_opening_ui and not pack_opening_ui.displayed_cards.is_empty():
		var added_cards := inventory.add_cards(pack_opening_ui.displayed_cards)
		if added_cards > 0:
			_show_toast("Added %d cards to inventory!" % added_cards)
		if added_cards < pack_opening_ui.displayed_cards.size():
			_show_toast("Inventory full! %d cards couldn't be added." % (pack_opening_ui.displayed_cards.size() - added_cards))

func _get_celebration_title(rank: int) -> String:
	match rank:
		2: return "⭐ RARE HIT! ⭐"
		3: return "✨ DOUBLE RARE PULL! ✨"
		4: return "🎨 ART RARE!! 🎨"
		5: return "💎 SECRET RARE!!! 💎"
		6: return "🌈👑 SECRET ART RARE!!! 👑🌈"
		_: return "🎴 PACK OPENED! 🎴"

func _get_celebration_color(rank: int) -> Color:
	match rank:
		2: return Color(0.55, 0.78, 1.0, 1.0)
		3: return Color(0.75, 0.45, 1.0, 1.0)
		4: return Color(1.0, 0.78, 0.3, 1.0)
		5: return Color(1.0, 0.45, 0.25, 1.0)
		6: return Color(1.0, 0.35, 0.8, 1.0)
		_: return Color(0.75, 0.9, 1.0, 1.0)

func _trigger_box_open_celebration(added_packs: int) -> void:
	var subtitle := "Cracked open a booster box! %d packs added." % added_packs
	if added_packs < Inventory3D.BOOSTER_BOX_PACK_COUNT:
		subtitle += " Inventory is full, so some packs could not fit."
	_show_celebration_banner("📦 BOX BREAK! 📦", subtitle, Color(0.4, 0.7, 1.0, 1.0), 3)

func _trigger_pack_open_celebration(pulled_cards: Array[CardData], added_cards: int) -> void:
	if pulled_cards.is_empty():
		_show_celebration_banner("Pack Opened", "No cards were pulled.", Color(0.9, 0.9, 0.9, 1.0), 1)
		return

	var best_card: CardData = null
	var best_rank := -1
	var rare_or_better_count := 0
	for card in pulled_cards:
		if not card:
			continue
		var rarity_rank = _rarity_celebration_rank(card.rarity)
		if rarity_rank >= 2:
			rare_or_better_count += 1
		if rarity_rank > best_rank:
			best_rank = rarity_rank
			best_card = card

	var title := "🎴 PACK OPENED! 🎴"
	var subtitle := "Added %d/%d cards to inventory." % [added_cards, pulled_cards.size()]
	var color := Color(0.75, 0.9, 1.0, 1.0)
	var intensity := 2

	match best_rank:
		2:
			title = "⭐ RARE HIT! ⭐"
			subtitle = "%s showed up in the rare slot! %d rare-or-better in this pack." % [_safe_card_name(best_card), rare_or_better_count]
			color = Color(0.55, 0.78, 1.0, 1.0)
			intensity = 3
		3:
			title = "✨ DOUBLE RARE PULL! ✨"
			subtitle = "%s is shining bright. Keep ripping packs!" % _safe_card_name(best_card)
			color = Color(0.75, 0.45, 1.0, 1.0)
			intensity = 4
		4:
			title = "🎨 ART RARE!! 🎨"
			subtitle = "%s is a showcase pull. Big hit!" % _safe_card_name(best_card)
			color = Color(1.0, 0.78, 0.3, 1.0)
			intensity = 5
		5:
			title = "💎 SECRET RARE!!! 💎"
			subtitle = "%s just exploded out of the pack!" % _safe_card_name(best_card)
			color = Color(1.0, 0.45, 0.25, 1.0)
			intensity = 6
		6:
			title = "🌈👑 SECRET ART RARE!!! 👑🌈"
			subtitle = "%s is an ultra-chase pull. Absolute fireworks!" % _safe_card_name(best_card)
			color = Color(1.0, 0.35, 0.8, 1.0)
			intensity = 8

	if added_cards < pulled_cards.size():
		subtitle += " Inventory is full, so some cards were not added."

	_show_celebration_banner(title, subtitle, color, intensity)
	if best_card:
		_display_card_image(pulled_cards, best_card, intensity)
	
	# Prompt is shown by _display_card_image if there are multiple cards
	
	if intensity >= 5:
		_apply_hitstop(0.05 + (float(intensity - 5) * 0.015), 0.08 + (float(intensity - 5) * 0.02))

func _rarity_celebration_rank(rarity_value: int) -> int:
	if rarity_value == CardData.Rarity.COMMON:
		return 0
	if rarity_value == CardData.Rarity.UNCOMMON:
		return 1
	if rarity_value == CardData.Rarity.RARE:
		return 2
	if rarity_value == CardData.Rarity.DOUBLE_RARE:
		return 3
	if rarity_value == CardData.Rarity.ART_RARE:
		return 4
	if rarity_value == CardData.Rarity.SECRET_RARE:
		return 5
	if rarity_value == CardData.Rarity.SECRET_ART_RARE:
		return 6
	return 0

func _safe_card_name(card: CardData) -> String:
	if not card:
		return "A mystery card"
	if card.card_name.strip_edges().is_empty():
		return "An unknown card"
	return card.card_name

func _show_celebration_banner(title_text: String, subtitle_text: String, color: Color, intensity: int) -> void:
	if not celebration_title or not celebration_subtitle or not celebration_flash:
		return

	if celebration_tween:
		celebration_tween.kill()

	is_showing_celebration = true

	celebration_title.visible = true
	celebration_subtitle.visible = true
	celebration_title.text = title_text
	celebration_subtitle.text = subtitle_text
	celebration_title.modulate = Color(1, 1, 1, 0)
	celebration_subtitle.modulate = Color(1, 1, 1, 0)
	celebration_title.scale = Vector2.ONE * (1.0 + (float(intensity) * 0.07))
	celebration_subtitle.scale = Vector2.ONE
	celebration_title.add_theme_color_override("font_color", color.lightened(0.25))
	celebration_subtitle.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	celebration_flash.color = Color(color.r, color.g, color.b, 0.0)

	var flash_peak: float = float(clamp(0.12 + (float(intensity) * 0.06), 0.2, 0.78))

	celebration_tween = create_tween()
	celebration_tween.set_parallel(true)
	celebration_tween.tween_property(celebration_flash, "color:a", flash_peak, 0.12)
	celebration_tween.tween_property(celebration_title, "modulate:a", 1.0, 0.12)
	celebration_tween.tween_property(celebration_subtitle, "modulate:a", 1.0, 0.16)
	celebration_tween.tween_property(celebration_title, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	# Hold indefinitely - user will dismiss with F or click
	# No fade out callback

	shake_strength = max(shake_strength, 0.01 * float(intensity))
	shake_time_left = max(shake_time_left, 0.12 + (float(intensity) * 0.09))
	_play_celebration_sfx(intensity)

func _show_toast(text: String) -> void:
	if not celebration_toast:
		return
	if toast_tween:
		toast_tween.kill()

	celebration_toast.visible = true
	celebration_toast.text = text
	celebration_toast.modulate = Color(1, 1, 1, 0)
	celebration_toast.scale = Vector2.ONE * 1.05

	toast_tween = create_tween()
	toast_tween.set_parallel(true)
	toast_tween.tween_property(celebration_toast, "modulate:a", 1.0, 0.1)
	toast_tween.tween_property(celebration_toast, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	toast_tween.set_parallel(false)
	toast_tween.tween_interval(0.75)
	toast_tween.set_parallel(true)
	toast_tween.tween_property(celebration_toast, "modulate:a", 0.0, 0.25)
	toast_tween.tween_callback(Callable(self, "_hide_toast"))

func _hide_toast() -> void:
	if celebration_toast:
		celebration_toast.visible = false

func _display_all_cards(pulled_cards: Array[CardData]) -> void:
	if not celebration_card_container or pulled_cards.is_empty():
		return
	
	celebration_cards = pulled_cards
	
	# Get the card list container
	var card_list = celebration_card_container.get_node("CardList") as HBoxContainer
	if not card_list:
		return
	
	# Clear previous cards
	for child in card_list.get_children():
		child.queue_free()
	
	# Add all cards to the list
	var delay := 0.0
	for card_data in pulled_cards:
		if not card_data:
			continue
		
		var card_instance = card_ui_scene.instantiate() as Card
		if not card_instance:
			continue
		
		card_list.add_child(card_instance)
		card_instance.card_data = card_data
		
		# Get the CardPanel node
		var card_panel = card_instance.get_node_or_null("CardPanel")
		if not card_panel:
			continue
		
		# Start small and animate in the CardPanel
		card_panel.scale = Vector2.ZERO
		card_instance.modulate.a = 0.0
		
		# Create tween after node is in tree
		var tween = get_tree().create_tween()
		if tween:
			tween.tween_property(card_panel, "scale", Vector2.ONE * 0.1, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(delay)
			tween.parallel().tween_property(card_instance, "modulate:a", 1.0, 0.3).set_delay(delay)
		delay += 0.08
	
	celebration_card_container.visible = true
	
	# Trigger particles for the best card
	var best_card = pulled_cards[0]
	var best_rank := -1
	for card in pulled_cards:
		if not card:
			continue
		var rarity_rank = _rarity_celebration_rank(card.rarity)
		if rarity_rank > best_rank:
			best_rank = rarity_rank
			best_card = card
	
	if best_card and best_card.card_art:
		var colors = _extract_dominant_colors(best_card.card_art)
		_apply_particle_colors(colors, best_rank)
		_emit_particles.call_deferred()

func _display_card_image(pulled_cards: Array[CardData], best_card: CardData, intensity: int) -> void:
	# This function is no longer used but kept for compatibility
	_display_all_cards(pulled_cards)

func _show_card(card: CardData) -> void:
	if not card or not celebration_card_container:
		return
	
	# Clear previous card if any
	for child in celebration_card_container.get_children():
		child.queue_free()
	
	# Create a new Card UI instance
	var card_instance = card_ui_scene.instantiate() as Card
	if not card_instance:
		return
	
	celebration_card_container.add_child(card_instance)
	card_instance.card_data = card
	
	# Center the card within the container (container is 300x480, card is 200x320)
	card_instance.position = Vector2(50, 80)
	celebration_card_container.visible = true
	
	# Start small and animate in
	card_instance.scale = Vector2.ONE * 0.4
	card_instance.modulate = Color.WHITE
	card_instance.rotation = 0.0

	# Animate the card with scale - keep it at 1.0x to fit nicely
	var card_tween = create_tween()
	card_tween.set_parallel(true)
	card_tween.tween_property(card_instance, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	card_tween.tween_property(card_instance, "rotation", sin(float(Time.get_ticks_msec()) * 0.002) * 0.05, 0.4)
	
	# Extract colors from card art and update particles
	if card.card_art:
		var colors = _extract_dominant_colors(card.card_art)
		_apply_particle_colors(colors, _rarity_celebration_rank(card.rarity))
		_emit_particles.call_deferred()

func _hide_card_image() -> void:
	if celebration_card_container:
		celebration_card_container.visible = false
		var card_list = celebration_card_container.get_node_or_null("CardList")
		if card_list:
			for child in card_list.get_children():
				child.queue_free()

func _hide_celebration_ui() -> void:
	is_showing_celebration = false
	celebration_cards.clear()
	card_display_index = 0
	
	if celebration_tween:
		celebration_tween.kill()
	
	# Fade out all celebration elements
	var fade_tween = create_tween()
	fade_tween.set_parallel(true)
	
	if celebration_flash:
		fade_tween.tween_property(celebration_flash, "color:a", 0.0, 0.3)
	if celebration_title:
		fade_tween.tween_property(celebration_title, "modulate:a", 0.0, 0.3)
	if celebration_subtitle:
		fade_tween.tween_property(celebration_subtitle, "modulate:a", 0.0, 0.3)
	if celebration_card_container:
		fade_tween.tween_property(celebration_card_container, "modulate:a", 0.0, 0.3)
	
	fade_tween.tween_callback(Callable(self, "_hide_celebration_labels"))
	fade_tween.tween_callback(Callable(self, "_hide_card_image"))

func _extract_dominant_colors(texture: Texture2D) -> Array[Color]:
	var colors: Array[Color] = []
	if not texture:
		return colors
	
	var image = texture.get_image()
	if not image:
		return colors
	
	var width = image.get_width()
	var height = image.get_height()
	
	# Sample colors from different regions of the image
	var sample_points = [
		Vector2(0.25, 0.25),
		Vector2(0.75, 0.25),
		Vector2(0.25, 0.75),
		Vector2(0.75, 0.75),
		Vector2(0.5, 0.5)
	]
	
	for point in sample_points:
		var x = int(point.x * float(width)) % width
		var y = int(point.y * float(height)) % height
		var color = image.get_pixel(x, y)
		if color.a > 0.5:  # Only use non-transparent colors
			colors.append(color)
	
	return colors

func _apply_particle_colors(colors: Array[Color], rarity: int) -> void:
	if not particle_material or not particle_system or colors.is_empty():
		return
	
	# Use the first color for the main particle color
	particle_material.color = colors[0]
	
	# Adjust particle speed based on rarity (higher rarity = faster)
	var speed_multiplier = 1.0 + (float(rarity) * 0.3)
	particle_material.initial_velocity_min = 3.0 * speed_multiplier
	particle_material.initial_velocity_max = 6.0 * speed_multiplier
	
	# Adjust lifetime based on speed
	var lifetime = 1.0 / speed_multiplier
	particle_system.lifetime = lifetime

func _emit_particles(count: int = 50) -> void:
	if not particle_system or not player or not player.camera:
		return
	
	# Position particle system at camera location
	particle_system.global_position = player.camera.global_position
	particle_system.global_rotation = player.camera.global_rotation
	
	# Reset and emit particles
	particle_system.restart()
	particle_system.emitting = true
	
	# Stop emitting after a brief moment
	await get_tree().create_timer(0.3, false, true).timeout
	particle_system.emitting = false

func _apply_hitstop(slow_amount: float, duration: float) -> void:
	hitstop_token += 1
	var token := hitstop_token
	var original_time_scale := Engine.time_scale
	Engine.time_scale = clamp(1.0 - slow_amount, 0.78, 1.0)
	await get_tree().create_timer(max(duration, 0.02), true, true).timeout
	if token == hitstop_token:
		Engine.time_scale = original_time_scale

func _hide_celebration_labels() -> void:
	if celebration_title:
		celebration_title.visible = false
	if celebration_subtitle:
		celebration_subtitle.visible = false

func _show_prompt(text: String, show_pack_list: bool = false) -> void:
	if not prompt_label:
		return
	prompt_label.visible = true
	prompt_label.text = text
	if show_pack_list and not opened_box_packs.is_empty():
		prompt_label.text += "\nPack %d / %d" % [selected_pack_index + 1, opened_box_packs.size()]

func _hide_prompt() -> void:
	if prompt_label:
		prompt_label.visible = false

func _update_card_counter_prompt() -> void:
	if celebration_cards.size() > 1:
		var counter_text = "Card %d/%d | [Arrow Keys: Browse] [F or Click to continue]" % [card_display_index + 1, celebration_cards.size()]
		_show_prompt(counter_text, false)

func _update_pack_selection_display() -> void:
	if is_in_pack_selection:
		_show_prompt("Select a Booster Pack | [Arrow Keys: Select] [F: Open]", true)

func _play_celebration_sfx(intensity: int) -> void:
	if not celebration_audio_player or not celebration_audio_generator:
		return
	celebration_audio_token += 1
	_run_celebration_sfx(intensity, celebration_audio_token)

func _run_celebration_sfx(intensity: int, token: int) -> void:
	var pattern = _build_sfx_pattern(intensity)
	if pattern.is_empty():
		return

	celebration_audio_player.stop()
	celebration_audio_player.play()
	if intensity >= 6:
		_queue_low_thump(0.17 + (float(intensity - 6) * 0.02), 0.11)

	for note in pattern:
		if token != celebration_audio_token:
			return
		var freq := float(note.get("freq", 440.0))
		var duration := float(note.get("dur", 0.08))
		var volume := float(note.get("vol", 0.12))
		var wobble := float(note.get("wobble", 0.002))
		var gap := float(note.get("gap", 0.05))
		_queue_synth_tone(freq, duration, volume, wobble)
		await get_tree().create_timer(gap).timeout

func _build_sfx_pattern(intensity: int) -> Array[Dictionary]:
	var pattern: Array[Dictionary] = [
		{"freq": 392.0, "dur": 0.07, "vol": 0.12, "gap": 0.06, "wobble": 0.0015},
		{"freq": 523.25, "dur": 0.09, "vol": 0.13, "gap": 0.08, "wobble": 0.0015}
	]

	if intensity >= 3:
		pattern.append({"freq": 659.25, "dur": 0.12, "vol": 0.15, "gap": 0.08, "wobble": 0.002})
	if intensity >= 4:
		pattern.append({"freq": 783.99, "dur": 0.12, "vol": 0.16, "gap": 0.08, "wobble": 0.0025})
	if intensity >= 5:
		pattern.append({"freq": 987.77, "dur": 0.16, "vol": 0.18, "gap": 0.09, "wobble": 0.003})
	if intensity >= 6:
		pattern.append({"freq": 1174.66, "dur": 0.2, "vol": 0.19, "gap": 0.1, "wobble": 0.0035})
	if intensity >= 8:
		pattern.append({"freq": 1318.51, "dur": 0.12, "vol": 0.2, "gap": 0.06, "wobble": 0.004})
		pattern.append({"freq": 1567.98, "dur": 0.24, "vol": 0.22, "gap": 0.08, "wobble": 0.0045})

	return pattern

func _queue_synth_tone(freq: float, duration: float, volume: float, wobble: float) -> void:
	if not celebration_audio_player or not celebration_audio_generator:
		return
	var playback = celebration_audio_player.get_stream_playback() as AudioStreamGeneratorPlayback
	if not playback:
		return

	var sample_rate: float = float(celebration_audio_generator.mix_rate)
	var sample_count := int(max(duration, 0.02) * sample_rate)
	var attack: float = float(min(0.01, duration * 0.4))
	var release: float = float(min(0.04, duration * 0.6))

	for i in range(sample_count):
		if playback.get_frames_available() <= 0:
			break
		var t := float(i) / sample_rate
		var env := 1.0
		if t < attack and attack > 0.0:
			env = t / attack
		elif t > duration - release and release > 0.0:
			env = max((duration - t) / release, 0.0)

		var pitch_mod := 1.0 + sin(TAU * 5.0 * t) * wobble
		var fundamental := sin(TAU * freq * pitch_mod * t)
		var second_harmonic := sin(TAU * freq * 2.0 * t) * 0.22
		var third_harmonic := sin(TAU * freq * 3.0 * t) * 0.08
		var sparkle := sin(TAU * (freq + 90.0) * t) * 0.12
		var sample := (fundamental + second_harmonic + sparkle) * volume * env
		sample += third_harmonic * volume * 0.45 * env
		playback.push_frame(Vector2(sample, sample))

func _queue_low_thump(volume: float, duration: float) -> void:
	if not celebration_audio_player or not celebration_audio_generator:
		return
	var playback = celebration_audio_player.get_stream_playback() as AudioStreamGeneratorPlayback
	if not playback:
		return

	var sample_rate := celebration_audio_generator.mix_rate
	var sample_count := int(max(duration, 0.04) * sample_rate)
	var base_freq := 65.0

	for i in range(sample_count):
		if playback.get_frames_available() <= 0:
			break
		var t := float(i) / sample_rate
		var decay := exp(-12.0 * t)
		var body := sin(TAU * (base_freq + (22.0 * decay)) * t)
		var sub := sin(TAU * (base_freq * 0.5) * t) * 0.45
		var sample := (body + sub) * volume * decay
		playback.push_frame(Vector2(sample, sample))

func _update_celebration_effects(delta: float) -> void:
	if not player or not player.camera:
		return
	if celebration_title and celebration_title.visible:
		var t: float = float(Time.get_ticks_msec()) * 0.001
		celebration_title.rotation = sin(t * 5.5) * 0.012
	if celebration_subtitle and celebration_subtitle.visible:
		var t2: float = float(Time.get_ticks_msec()) * 0.001
		celebration_subtitle.rotation = sin(t2 * 4.2) * 0.006
	if shake_time_left > 0.0:
		shake_time_left = max(shake_time_left - delta, 0.0)
		var remaining_ratio := 0.0
		if shake_time_left > 0.0:
			remaining_ratio = clamp(shake_time_left / (0.12 + (shake_strength * 10.0)), 0.0, 1.0)
		var current_strength = shake_strength * max(remaining_ratio, 0.35)
		player.camera.h_offset = randf_range(-current_strength, current_strength)
		player.camera.v_offset = randf_range(-current_strength, current_strength)
		if shake_time_left <= 0.0:
			shake_strength = 0.0
	else:
		if abs(player.camera.h_offset) > 0.0001:
			player.camera.h_offset = lerp(player.camera.h_offset, 0.0, min(1.0, delta * 20.0))
		else:
			player.camera.h_offset = 0.0
		if abs(player.camera.v_offset) > 0.0001:
			player.camera.v_offset = lerp(player.camera.v_offset, 0.0, min(1.0, delta * 20.0))
		else:
			player.camera.v_offset = 0.0

func _spawn_customer(delta: float) -> void:
	# Don't spawn if store is closed or after closing time
	if not store_is_open or GameStateManager.should_stop_customer_spawning():
		return
	
	if active_customer:
		return
	spawn_timer += delta
	if spawn_timer < customer_spawn_interval:
		return
	spawn_timer = 0.0

	if customer_scene == null or customer_spawn == null:
		return
	if shelves.is_empty():
		return
	if checkouts.is_empty():
		return

	var customer = customer_scene.instantiate() as Customer3D
	customers_root.add_child(customer)
	customer.global_position = customer_spawn.global_position
	var checkout = _pick_checkout()
	if checkout == null:
		customer.queue_free()
		return
	var card_pool_for_duels: Array[CardData] = []
	if inventory:
		card_pool_for_duels = inventory.card_pool
	var ok = customer.setup(shelves, checkout, scan_card_scene, card_pool_for_duels, spawned_customer_count)
	if not ok:
		customer.queue_free()
		return
	spawned_customer_count += 1
	customer.checkout_complete.connect(_on_customer_checkout)
	active_customer = customer

func _on_customer_checkout(total_price: int) -> void:
	print("_on_customer_checkout called, price: ", total_price)
	cash_balance += total_price
	GameStats.record_cash_earned(total_price)
	print("  Updated cash balance")
	_update_cash_label()
	print("  Updated cash label")
	
	var customer = active_customer
	active_customer = null
	if not customer:
		print("  No active customer")
		return
	
	print("  Recording sales...")
	# Get the first card from the checkout transaction
	# For now, we'll record it generically
	for card in customer.selected_cards:
		if card:
			GameStateManager.record_sale(card.card_id, SalePricing.sale_price(card))
	print("  Sales recorded")
	
	# Disconnect signals and disable processing before freeing
	print("  Cleaning up customer...")
	if customer.checkout_complete.is_connected(_on_customer_checkout):
		customer.checkout_complete.disconnect(_on_customer_checkout)
	customer.set_physics_process(false)
	customer.set_process(false)
	customer.visible = false
	
	# Disable collision to remove from physics queries
	customer.collision_layer = 0
	customer.collision_mask = 0
	
	# Force cleanup of customer internals
	print("  Clearing customer arrays...")
	customer.scan_cards.clear()
	customer.carry_cards.clear()
	customer.selected_cards.clear()
	customer.selected_slots.clear()
	
	# Free all child nodes explicitly
	print("  Freeing customer children...")
	for child in customer.get_children():
		child.queue_free()
	
	# Queue cleanup for next frame to avoid physics deadlocks
	print("  Queuing customer for cleanup...")
	customers_to_cleanup.append(customer)
	print("_on_customer_checkout completed")

func _collect_shelves() -> void:
	shelves.clear()
	if not shelves_root:
		return
	for child in shelves_root.get_children():
		if child is Shelf3D:
			shelves.append(child)

func _collect_checkouts() -> void:
	checkouts.clear()
	if not checkouts_root:
		return
	for child in checkouts_root.get_children():
		if child is CheckoutCounter3D:
			checkouts.append(child)

func _pick_checkout() -> CheckoutCounter3D:
	if checkouts.is_empty():
		return null
	return checkouts[0]

## ---- World setup ----

func _setup_build_world() -> void:
	props_root = Node3D.new()
	props_root.name = "Props"
	add_child(props_root)
	_apply_shop_style()
	_spawn_terminal()
	terminal_ui = ShopTerminalUI.new()
	add_child(terminal_ui)
	terminal_ui.unlock_requested.connect(_on_unlock_requested)
	terminal_ui.order_requested.connect(_on_order_requested)
	terminal_ui.closed.connect(_close_terminal)
	Customer3D.nav_grid = nav_grid
	_rebuild_nav()

func _apply_shop_style() -> void:
	_tint_mesh(get_node_or_null("Floor/Mesh") as MeshInstance3D, ShopCatalog.WOOD_FLOOR)
	_tint_mesh(get_node_or_null("BackWall/Mesh") as MeshInstance3D, ShopCatalog.WALL)
	_tint_mesh(get_node_or_null("FrontWall/Mesh") as MeshInstance3D, ShopCatalog.WALL)

func _tint_mesh(mesh_node: MeshInstance3D, col: Color) -> void:
	if mesh_node == null:
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.9
	mesh_node.material_override = mat

func _spawn_terminal() -> void:
	var terminal := ShopProp.create(ShopCatalog.entry("terminal"))
	props_root.add_child(terminal)
	terminal.position = Vector3(-8.0, 0.0, -10.2)

## Walkable map: every shelf, counter and blocking prop.
func _nav_footprints() -> Array:
	var list: Array = []
	for shelf in shelves:
		if is_instance_valid(shelf):
			list.append([shelf.global_transform, ShopCatalog.SHELF_SIZE, true])
	for checkout in checkouts:
		if is_instance_valid(checkout):
			list.append([checkout.global_transform, ShopCatalog.CHECKOUT_SIZE, true])
	for child in props_root.get_children():
		if child is ShopProp:
			list.append([child.global_transform, child.footprint(), child.blocks])
	return list

func _rebuild_nav() -> void:
	nav_grid.rebuild(_nav_footprints())

## ---- Build mode ----

func _toggle_build_mode() -> void:
	build_mode = not build_mode
	if build_mode:
		_show_toast("Build mode: 1-9 pick, LMB place, RMB sell, X rotate")
	else:
		_clear_ghost()

func _select_build_index(index: int) -> void:
	if index < 0 or index >= ShopCatalog.HOTBAR.size():
		return
	build_index = index
	build_yaw = 0.0
	_clear_ghost_node()
	var item_id: String = ShopCatalog.HOTBAR[index]
	ghost = ShopProp.create(ShopCatalog.entry(item_id))
	ghost.make_ghost()
	add_child(ghost)
	ghost_key = ""

func _clear_ghost_node() -> void:
	if ghost:
		ghost.queue_free()
		ghost = null
	ghost_key = ""

func _clear_ghost() -> void:
	_clear_ghost_node()
	build_index = -1

func _update_build_preview() -> void:
	if not ghost or build_index < 0 or not player:
		return
	var hit := player.get_ray_position()
	if hit == Vector3.ZERO:
		ghost.visible = false
		return
	ghost.visible = true
	var pos := Vector3(snappedf(hit.x, ShopGrid.CELL), 0.0, snappedf(hit.z, ShopGrid.CELL))
	var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(build_yaw)), pos)
	var item_id: String = ShopCatalog.HOTBAR[build_index]
	var key := "%s|%s|%s" % [item_id, pos, build_yaw]
	ghost.global_transform = xf
	if key != ghost_key:
		ghost_key = key
		ghost_valid = _placement_valid(item_id, xf)
		ghost.set_ghost_tint(ghost_valid)

func _can_afford(item_id: String) -> bool:
	var e := ShopCatalog.entry(item_id)
	var kind: String = e["kind"]
	if kind == "shelf" or kind == "checkout":
		return cash_balance >= int(e["cost"])
	return int(owned_stock.get(item_id, 0)) > 0

func _placement_valid(item_id: String, xf: Transform3D) -> bool:
	var e := ShopCatalog.entry(item_id)
	var size: Vector2 = e["size"]
	if absf(xf.origin.x) > ShopCatalog.BUILD_LIMIT or absf(xf.origin.z) > ShopCatalog.BUILD_LIMIT:
		return false
	if not _can_afford(item_id):
		return false
	if nav_grid.overlaps_occupied(xf, size):
		return false
	if not bool(e["blocks"]):
		return true
	# Blocking pieces must leave every shelf, counter and the terminal reachable from the door.
	var footprints := _nav_footprints()
	footprints.append([xf, size, true])
	nav_grid.rebuild(footprints)
	var ok := _all_entrances_reachable(xf * Vector3(0.0, 0.0, 1.2))
	nav_grid.rebuild(_nav_footprints())
	return ok

func _all_entrances_reachable(candidate_entrance: Vector3) -> bool:
	var start: Vector3 = customer_spawn.global_position
	var targets: Array[Vector3] = [candidate_entrance]
	for shelf in shelves:
		if is_instance_valid(shelf):
			targets.append(shelf.get_interaction_position())
	for checkout in checkouts:
		if is_instance_valid(checkout):
			targets.append(checkout.get_wait_position())
	for target in targets:
		if nav_grid.find_path(start, target).is_empty():
			return false
	return true

func _build_place() -> void:
	if not build_mode or build_index < 0 or not ghost:
		return
	if not ghost_valid:
		_show_toast("Can't place that there")
		return
	var item_id: String = ShopCatalog.HOTBAR[build_index]
	var e := ShopCatalog.entry(item_id)
	var xf := ghost.global_transform
	var kind: String = e["kind"]
	if kind == "shelf":
		if not _spend_cash(int(e["cost"])):
			return
		var shelf := preload("res://scenes/shelf_3d.tscn").instantiate() as Shelf3D
		shelves_root.add_child(shelf)
		shelf.global_transform = xf
		shelves.append(shelf)
	elif kind == "checkout":
		if not _spend_cash(int(e["cost"])):
			return
		var checkout := checkout_scene.instantiate() as CheckoutCounter3D
		checkouts_root.add_child(checkout)
		checkout.global_transform = xf
		checkout.set_self_checkout(item_id == "self_checkout")
		checkouts.append(checkout)
	else:
		owned_stock[item_id] = int(owned_stock.get(item_id, 0)) - 1
		var prop := ShopProp.create(e)
		props_root.add_child(prop)
		prop.global_transform = xf
	_rebuild_nav()
	ghost_key = ""

func _build_sell() -> void:
	var root := _buildable_root(player.get_ray_collider() if player else null)
	if root == null:
		return
	if root.get_parent() == shelves_root:
		var shelf := root as Shelf3D
		shelf.collect_all(inventory)
		cash_balance += int(ShopCatalog.entry("shelf")["cost"]) / 2
		_update_cash_label()
		shelves.erase(shelf)
		shelves_root.remove_child(shelf)
		shelf.queue_free()
	elif root.get_parent() == checkouts_root:
		var checkout := root as CheckoutCounter3D
		var id := "self_checkout" if checkout.self_checkout else "checkout"
		cash_balance += ShopCatalog.refund(id)
		_update_cash_label()
		checkouts.erase(checkout)
		checkouts_root.remove_child(checkout)
		checkout.queue_free()
	elif root.get_parent() == props_root:
		var prop := root as ShopProp
		if prop.get_meta("catalog_id") == "terminal":
			_show_toast("The terminal can't be sold")
			return
		cash_balance += ShopCatalog.refund(str(prop.get_meta("catalog_id")))
		_update_cash_label()
		props_root.remove_child(prop)
		prop.queue_free()
	_rebuild_nav()

## Walks up from a collider to the direct child of one of the buildable roots.
func _buildable_root(collider: Object) -> Node:
	var node := collider as Node
	while node and node.get_parent():
		var parent := node.get_parent()
		if parent == shelves_root or parent == checkouts_root or parent == props_root:
			return node
		node = parent
	return null

func _aimed_terminal() -> ShopProp:
	if not player:
		return null
	var root := _buildable_root(player.get_ray_collider())
	if root is ShopProp and root.get_meta("catalog_id", "") == "terminal":
		return root as ShopProp
	return null

## ---- Glass counter ----

## Aimed at a counter with no customer waiting: put a graded card on a stand or take one back.
func _interact_counter() -> bool:
	if not player:
		return false
	var root := _buildable_root(player.get_ray_collider())
	if not (root is CheckoutCounter3D):
		return false
	var counter := root as CheckoutCounter3D
	_show_toast(counter.interact_at(player.get_ray_position(), inventory))
	return true

## ---- Supply terminal ----

func _terminal_data() -> Dictionary:
	var items: Array = []
	for id in ShopCatalog.HOTBAR:
		var e := ShopCatalog.entry(id)
		if e["kind"] != "prop":
			continue
		items.append({
			"id": id,
			"name": e["name"],
			"price": e["cost"],
			"tier": e["tier"],
			"owned": int(owned_stock.get(id, 0)),
			"pending": int(pending_orders.get(id, 0)),
		})
	return {
		"cash": cash_balance,
		"unlocked_tier": unlocked_tier,
		"unlock_cost": int(ShopCatalog.TIER_UNLOCK_COST.get(unlocked_tier + 1, -1)),
		"items": items,
	}

func _open_terminal() -> void:
	if terminal_ui.visible:
		return
	terminal_ui.show_with(_terminal_data())
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _close_terminal() -> void:
	terminal_ui.visible = false
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _refresh_terminal() -> void:
	terminal_ui.refresh(_terminal_data())

func _on_unlock_requested(tier: int) -> void:
	var cost: int = int(ShopCatalog.TIER_UNLOCK_COST.get(tier, -1))
	if cost < 0 or tier != unlocked_tier + 1:
		return
	if not _spend_cash(cost):
		_show_toast("Not enough cash")
		return
	unlocked_tier = tier
	_refresh_terminal()
	_show_toast("Tier %d unlocked" % tier)

func _on_order_requested(item_id: String) -> void:
	var e := ShopCatalog.entry(item_id)
	if int(e["tier"]) > unlocked_tier:
		return
	if not _spend_cash(int(e["cost"])):
		_show_toast("Not enough cash")
		return
	pending_orders[item_id] = int(pending_orders.get(item_id, 0)) + 1
	_refresh_terminal()
	_show_toast("Ordered %s, arrives tomorrow" % e["name"])

func _receive_deliveries() -> void:
	if pending_orders.is_empty():
		return
	for id in pending_orders.keys():
		owned_stock[id] = int(owned_stock.get(id, 0)) + int(pending_orders[id])
	pending_orders.clear()
	_show_toast("Deliveries arrived")

func _spend_cash(amount: int) -> bool:
	if cash_balance < amount:
		return false
	cash_balance -= amount
	_update_cash_label()
	return true

func _update_cash_label() -> void:
	if cash_label:
		cash_label.text = "Cash: $%d" % cash_balance
## Game state callbacks
func _on_store_opened() -> void:
	print("_on_store_opened called")
	store_is_open = true
	store_has_been_open = true  # Mark that store has been opened
	_update_store_status_display()
	print("_on_store_opened completed")

func _on_store_closed() -> void:
	print("_on_store_closed called")
	store_is_open = false
	_update_store_status_display()
	print("_on_store_closed completed")

func _on_day_started() -> void:
	spawn_timer = 0.0
	waiting_for_day_end = false
	store_has_been_open = false  # Reset for new day
	_receive_deliveries()

## Trigger the end of day and show daily report
func _trigger_end_of_day() -> void:
	if not daily_report_ui:
		return
	
	waiting_for_day_end = true
	var report = GameStateManager.get_daily_report()
	daily_report_ui.show_daily_report(report)
	# Wait for UI to be dismissed
	await daily_report_ui.report_dismissed
	GameStateManager.end_day()
	waiting_for_day_end = false

## Update time display on screen
func _on_time_updated(time_string: String) -> void:
	_update_time_display()

func _update_time_display() -> void:
	if clock_label:
		clock_label.text = "Time: %s" % GameStateManager.get_time_string()

func _update_store_status_display() -> void:
	if not store_status_label:
		return
	
	if store_is_open:
		store_status_label.text = "Status: OPEN (Press O to close)"
		store_status_label.modulate = Color.GREEN
	else:
		store_status_label.text = "Status: CLOSED (Press O to open)"
		store_status_label.modulate = Color(1, 0.2, 0.2, 1)

## Check if end of day conditions are met
func _check_end_of_day_condition() -> void:
	# Only trigger end-of-day if it's past closing time and all customers are gone
	if waiting_for_day_end or store_is_open:
		return
	# Never end the day on a day the store hasn't opened yet (e.g. the clock is already past close).
	if not store_has_been_open:
		return
	
	# Must be after store close hour to end the day
	if GameStateManager.current_hour < GameStateManager.store_close_hour:
		return
	
	# Check if all customers have left
	if active_customer == null and customers_root.get_child_count() == 0:
		_trigger_end_of_day()
