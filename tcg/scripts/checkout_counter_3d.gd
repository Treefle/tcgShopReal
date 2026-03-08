extends Node3D
class_name CheckoutCounter3D

@export var self_checkout := false

@onready var type_label: Label3D = $TypeLabel
@onready var wait_point: Node3D = $WaitPoint
@onready var card_tray: Node3D = $CardTray

func _ready() -> void:
	add_to_group("buildable")
	add_to_group("checkout")
	_update_label()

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
