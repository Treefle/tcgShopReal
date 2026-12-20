extends CharacterBody3D
class_name Customer3D

signal checkout_complete(total_price: int)


@export var move_speed := 2.4

const GROUND_Y := 0.1      # top of the shop floor
const ARRIVE_DISTANCE := 0.3
const WAYPOINT_REACH := 0.35
const ROUTE_GIVE_UP := 4.0
static var nav_grid: ShopGrid = null
var _route: Array[Vector3] = []
var _route_target := Vector3.INF
var _route_version := -1
var _route_fail_time := 0.0
@export var max_items := 3
@export var scan_card_scene: PackedScene

@onready var status_label: Label3D = $StatusLabel
@onready var card_hold: Node3D = $CardHold
@onready var price_label: Label3D = $PriceLabel
@onready var model_root: Node3D = $ModelRoot

## Rigged customer models, chosen by customer index (see tools/customer_models).
const MODEL_PATHS := [
	"res://resources/customers/collector.glb",
	"res://resources/customers/kid.glb",
	"res://resources/customers/regular.glb",
]
var anim_player: AnimationPlayer = null
var current_anim := ""
@onready var credit_card_area: Area3D = $CreditCardArea

var shelves: Array[Shelf3D] = []
var checkout_point: CheckoutCounter3D = null
var target_shelf: Shelf3D = null
var selected_slots: Array[ShelfSlot3D] = []
var selected_cards: Array[CardData] = []
var scan_cards: Array[ScanCard3D] = []
var carry_cards: Array[ScanCard3D] = []
var current_status_text := ""
var duel_deck: Array[CardData] = []
var play_style_name := "Balanced"
var preferred_element: CardData.Element = CardData.Element.NEUTRAL
var duelist_name := "Customer"
var has_dueled_player := false

const DUEL_DECK_SIZE := 30
const MAX_DECK_COPIES := 2

enum State { WALK_TO_SHELF, WALK_TO_CHECKOUT, WAITING, DONE }
var state := State.WALK_TO_SHELF

func setup(available_shelves: Array[Shelf3D], checkout: CheckoutCounter3D, scan_scene: PackedScene, card_pool: Array[CardData] = [], customer_index: int = 0) -> bool:
	# Collision capsule sits above the feet so the origin is at floor level, like the model.
	var shape_node := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape_node:
		shape_node.position.y = 0.7
	shelves = available_shelves
	checkout_point = checkout
	scan_card_scene = scan_scene
	_configure_duelist_profile(card_pool, customer_index)
	_apply_model(customer_index)
	return _select_shelf()

func _apply_model(index: int) -> void:
	if not model_root:
		return
	var path: String = MODEL_PATHS[posmod(index, MODEL_PATHS.size())]
	var packed := load(path) as PackedScene
	if packed == null:
		push_warning("Customer model missing: " + path)
		return
	for child in model_root.get_children():
		child.queue_free()
	var model := packed.instantiate() as Node3D
	# Models are authored facing forward (+Z in glTF); the customer walks along -Z.
	model.rotation.y = PI
	model_root.add_child(model)
	anim_player = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	current_anim = ""
	_play_anim("idle")

func _play_anim(anim_name: String) -> void:
	if anim_player == null or current_anim == anim_name:
		return
	if not anim_player.has_animation(anim_name):
		return
	anim_player.play(anim_name)
	current_anim = anim_name

func can_initiate_duel() -> bool:
	return state == State.WAITING and not has_dueled_player and duel_deck.size() >= DUEL_DECK_SIZE

func get_duel_deck() -> Array[CardData]:
	return duel_deck.duplicate()

func get_duelist_name() -> String:
	return duelist_name

func get_play_style_name() -> String:
	return play_style_name

func mark_duel_complete() -> void:
	has_dueled_player = true

func _physics_process(delta: float) -> void:
	# Keep feet on the floor: no gravity, no drifting up or down.
	global_position.y = GROUND_Y
	velocity.y = 0.0
	match state:
		State.WALK_TO_SHELF:
			_move_towards(_get_shelf_target(), delta)
		State.WALK_TO_CHECKOUT:
			_move_towards(_get_checkout_target(), delta)
		State.WAITING:
			velocity = Vector3.ZERO
			_play_anim("idle")
		State.DONE:
			velocity = Vector3.ZERO
			_play_anim("idle")

func _move_towards(target: Vector3, delta: float) -> void:
	var grid_version := nav_grid.version if nav_grid else -1
	if target != _route_target or grid_version != _route_version:
		_route_target = target
		_route_version = grid_version
		_route = _build_route(target)
	if _route.is_empty():
		# No way through yet (e.g. the player just blocked the aisle). Wait, then give up.
		velocity.x = 0.0
		velocity.z = 0.0
		_route_fail_time += delta
		if _route_fail_time > ROUTE_GIVE_UP:
			_route_fail_time = 0.0
			_on_reached_target()
		return
	_route_fail_time = 0.0

	while _route.size() > 1 and _flat_distance(global_position, _route[0]) < WAYPOINT_REACH:
		_route.pop_front()
	var goal: Vector3 = _route[0]
	var is_final := _route.size() == 1
	if _flat_distance(global_position, goal) < (ARRIVE_DISTANCE if is_final else WAYPOINT_REACH):
		if is_final:
			_on_reached_target()
		else:
			_route.pop_front()
		return

	var direction := goal - global_position
	direction.y = 0.0
	direction = direction.normalized()
	_play_anim("walk")
	look_at(global_position + direction, Vector3.UP)
	rotation.x = 0.0
	rotation.z = 0.0
	velocity.x = direction.x * move_speed
	velocity.z = direction.z * move_speed
	move_and_slide()

func _build_route(target: Vector3) -> Array[Vector3]:
	if nav_grid == null:
		var direct: Array[Vector3] = [target]
		return direct
	return nav_grid.find_path(global_position, target)

func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _get_shelf_target() -> Vector3:
	if target_shelf:
		return target_shelf.get_interaction_position()
	return global_position

func _get_checkout_target() -> Vector3:
	if checkout_point:
		return checkout_point.get_wait_position()
	return global_position

func _on_reached_target() -> void:
	if state == State.WALK_TO_SHELF:
		_play_anim("browse")
		_pick_cards()
		state = State.WALK_TO_CHECKOUT
		_update_status("Heading to checkout")
		return
	if state == State.WALK_TO_CHECKOUT:
		_spawn_scan_cards()
		if checkout_point and checkout_point.self_checkout:
			scan_all()
			_update_status("Self Checkout")
			return
		state = State.WAITING
		_show_credit_card()
		_update_status("Ready to pay")
		return

func _select_shelf() -> bool:
	var best: Shelf3D = null
	var best_count := 0
	for shelf in shelves:
		var count = shelf.get_card_count()
		if count > best_count:
			best = shelf
			best_count = count
	if best_count == 0:
		return false

	target_shelf = best
	state = State.WALK_TO_SHELF
	_update_status("Browsing")
	return true

func _pick_cards() -> void:
	selected_slots.clear()
	selected_cards.clear()
	for child in card_hold.get_children():
		child.queue_free()
	carry_cards.clear()
	if not target_shelf:
		return

	for slot in target_shelf.get_filled_slots():
		if selected_slots.size() >= max_items:
			break
		var card = slot.take_card()
		if card:
			selected_slots.append(slot)
			selected_cards.append(card)
			if scan_card_scene:
				var carry = scan_card_scene.instantiate() as ScanCard3D
				card_hold.add_child(carry)
				var offset = float(carry_cards.size()) - (float(max_items - 1) * 0.5)
				carry.position = Vector3(offset * 0.22, 0.0, 0.0)
				carry.set_card_data(card)
				carry_cards.append(carry)

func _spawn_scan_cards() -> void:
	if not scan_card_scene:
		return
	var tray_parent: Node3D = card_hold
	if checkout_point and checkout_point.has_method("get_card_tray"):
		tray_parent = checkout_point.get_card_tray()
	for child in card_hold.get_children():
		child.queue_free()
	carry_cards.clear()
	for child in tray_parent.get_children():
		child.queue_free()
	scan_cards.clear()

	var total := selected_cards.size()
	for i in range(total):
		var scan_card = scan_card_scene.instantiate() as ScanCard3D
		tray_parent.add_child(scan_card)
		var offset = float(i) - (float(total - 1) * 0.5)
		scan_card.position = Vector3(offset * 0.28, 0.0, 0.0)
		scan_card.set_card_data(selected_cards[i])
		scan_card.scanned.connect(_on_scan_card)
		scan_cards.append(scan_card)

func scan_all() -> void:
	print("Customer3D.scan_all() called, cards to scan: ", scan_cards.size())
	for scan_card in scan_cards.duplicate():
		print("  Scanning card: ", scan_card)
		scan_card.scan()
	print("Customer3D.scan_all() completed")

func _on_scan_card(scan_card: ScanCard3D) -> void:
	print("_on_scan_card called")
	if not scan_cards.has(scan_card):
		return
	scan_cards.erase(scan_card)
	scan_card.queue_free()
	if scan_cards.is_empty():
		print("  All cards scanned, completing sale")
		_complete_sale()

func _complete_sale() -> void:
	print("_complete_sale called")
	_hide_credit_card()
	_update_status("Leaving")
	var total_price := 0
	for card in selected_cards:
		if card:
			total_price += SalePricing.sale_price(card)
	
	print("_complete_sale about to emit signal directly")
	# Try emitting immediately without deferring
	checkout_complete.emit(total_price)
	print("_complete_sale emitted signal")
	state = State.DONE

func _emit_checkout_complete(total_price: int) -> void:
	print("_emit_checkout_complete called")
	checkout_complete.emit(total_price)
	print("_emit_checkout_complete finished")

func _update_status(text: String = "") -> void:
	if text != "":
		current_status_text = text
	
	if not status_label:
		return
	
	var total_price := _calculate_total_price()
	var display_text = current_status_text
	if display_text != "":
		display_text += " - "
	status_label.text = display_text + "$%d" % total_price
	
	if price_label:
		price_label.text = "$%d" % total_price

func _calculate_total_price() -> int:
	var total := 0
	for card in selected_cards:
		if card:
			total += SalePricing.sale_price(card)
	return total

func _show_credit_card() -> void:
	if not credit_card_area:
		return
	credit_card_area.visible = true
	credit_card_area.monitoring = true

func _hide_credit_card() -> void:
	if not credit_card_area:
		return
	credit_card_area.visible = false
	credit_card_area.monitoring = false

func _configure_duelist_profile(card_pool: Array[CardData], customer_index: int) -> void:
	var style_cycle = [
		{"name": "Aggro Rush", "element": CardData.Element.FIRE, "creatures": 22, "support": 6, "locations": 2, "prefer_low": true},
		{"name": "Tidal Tempo", "element": CardData.Element.WATER, "creatures": 20, "support": 8, "locations": 2, "prefer_low": false},
		{"name": "Stone Control", "element": CardData.Element.EARTH, "creatures": 18, "support": 10, "locations": 2, "prefer_low": false},
		{"name": "Balanced Midrange", "element": CardData.Element.NEUTRAL, "creatures": 20, "support": 8, "locations": 2, "prefer_low": false}
	]

	var style = style_cycle[customer_index % style_cycle.size()]
	play_style_name = str(style["name"])
	preferred_element = style["element"] as CardData.Element
	duelist_name = "%s #%02d" % [play_style_name, customer_index + 1]
	has_dueled_player = false

	duel_deck = _build_style_deck(
		card_pool,
		int(style["creatures"]),
		int(style["support"]),
		int(style["locations"]),
		bool(style["prefer_low"]),
		customer_index
	)

func _build_style_deck(card_pool: Array[CardData], creature_target: int, support_target: int, location_target: int, prefer_low_curve: bool, customer_index: int) -> Array[CardData]:
	var result: Array[CardData] = []
	if card_pool.is_empty():
		return result

	var creatures: Array[CardData] = []
	var support: Array[CardData] = []
	var locations: Array[CardData] = []

	for card in card_pool:
		if card == null or card.card_id.begins_with("product_"):
			continue
		match card.card_type:
			CardData.CardType.CHARACTER:
				creatures.append(card)
			CardData.CardType.LOCATION:
				locations.append(card)
			_:
				support.append(card)

	var copy_count := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = int(98731 + customer_index * 421)

	result.append_array(_pick_cards_weighted(creatures, creature_target, copy_count, rng, prefer_low_curve, true))
	result.append_array(_pick_cards_weighted(support, support_target, copy_count, rng, false, true))
	result.append_array(_pick_cards_weighted(locations, location_target, copy_count, rng, false, true))

	if result.size() < DUEL_DECK_SIZE:
		result.append_array(_pick_cards_weighted(card_pool, DUEL_DECK_SIZE - result.size(), copy_count, rng, prefer_low_curve, false))

	result.shuffle()
	if result.size() > DUEL_DECK_SIZE:
		result.resize(DUEL_DECK_SIZE)
	return result

func _pick_cards_weighted(source: Array[CardData], amount: int, copy_count: Dictionary, rng: RandomNumberGenerator, prefer_low_curve: bool, prioritize_element: bool) -> Array[CardData]:
	var picks: Array[CardData] = []
	if source.is_empty() or amount <= 0:
		return picks

	# Score each card once, then sort on the stored scores. Scoring inside the sort
	# comparator would re-roll the random tie-break on every comparison.
	var scored: Array = []
	for card in source:
		scored.append({"card": card, "weight": _deck_weight(card, rng, prefer_low_curve, prioritize_element)})
	scored.sort_custom(func(a, b): return a["weight"] > b["weight"])

	for entry in scored:
		var card: CardData = entry["card"]
		if picks.size() >= amount:
			break
		if card == null or card.card_id.begins_with("product_"):
			continue
		var current_count = int(copy_count.get(card.card_id, 0))
		if current_count >= MAX_DECK_COPIES:
			continue
		copy_count[card.card_id] = current_count + 1
		picks.append(card)

	return picks

func _deck_weight(card: CardData, rng: RandomNumberGenerator, prefer_low_curve: bool, prioritize_element: bool) -> float:
	var weight := 0.0
	if prioritize_element and preferred_element != CardData.Element.NEUTRAL and card.element == preferred_element:
		weight += 6.0

	if prefer_low_curve:
		weight += max(0.0, 5.0 - float(card.energy_cost))
	else:
		weight += min(4.0, float(card.energy_cost) * 0.75)

	if card.card_type == CardData.CardType.CHARACTER:
		weight += 1.5
	if card.card_type == CardData.CardType.LOCATION and preferred_element != CardData.Element.NEUTRAL and card.element == preferred_element:
		weight += 2.0

	weight += rng.randf_range(0.0, 1.0)
	return weight
