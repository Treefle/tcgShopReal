extends CharacterBody3D
class_name Customer3D

signal checkout_complete(total_price: int)


@export var move_speed := 2.4
@export var max_items := 3
@export var scan_card_scene: PackedScene

@onready var status_label: Label3D = $StatusLabel
@onready var card_hold: Node3D = $CardHold
@onready var price_label: Label3D = $PriceLabel
@onready var credit_card_area: Area3D = $CreditCardArea

var shelves: Array[Shelf3D] = []
var checkout_point: CheckoutCounter3D = null
var target_shelf: Shelf3D = null
var selected_slots: Array[ShelfSlot3D] = []
var selected_cards: Array[CardData] = []
var scan_cards: Array[ScanCard3D] = []
var carry_cards: Array[ScanCard3D] = []
var current_status_text := ""

enum State { WALK_TO_SHELF, WALK_TO_CHECKOUT, WAITING, DONE }
var state := State.WALK_TO_SHELF

func setup(available_shelves: Array[Shelf3D], checkout: CheckoutCounter3D, scan_scene: PackedScene) -> bool:
	shelves = available_shelves
	checkout_point = checkout
	scan_card_scene = scan_scene
	return _select_shelf()

func _physics_process(delta: float) -> void:
	match state:
		State.WALK_TO_SHELF:
			_move_towards(_get_shelf_target(), delta)
		State.WALK_TO_CHECKOUT:
			_move_towards(_get_checkout_target(), delta)
		State.WAITING:
			velocity = Vector3.ZERO
		State.DONE:
			velocity = Vector3.ZERO

func _move_towards(target: Vector3, delta: float) -> void:
	var direction = target - global_position
	direction.y = 0
	if direction.length() < 2.0:
		_on_reached_target()
		return

	direction = direction.normalized()
	look_at(global_position + direction, Vector3.UP)
	rotation.x = 0.0
	rotation.z = 0.0
	velocity.x = direction.x * move_speed
	velocity.z = direction.z * move_speed
	move_and_slide()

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
			total_price += card.price
	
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
		total += card.price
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
