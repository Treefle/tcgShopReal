extends Control
class_name CenterReticle

@export var idle_color: Color = Color(1.0, 1.0, 1.0, 0.55)
@export var active_color: Color = Color(0.35, 1.0, 0.5, 0.9)
@export var radius := 7.0
@export var ring_width := 2.0
@export var hover_scale := 1.2
@export var anim_time := 0.12

var _is_active := false
var _tween: Tween = null

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_update_visual()

func set_active(active: bool) -> void:
	if _is_active == active:
		return
	_is_active = active
	_update_visual()

	if _tween:
		_tween.kill()
	_tween = create_tween()
	var target_scale = Vector2.ONE * (hover_scale if _is_active else 1.0)
	_tween.tween_property(self, "scale", target_scale, anim_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _update_visual() -> void:
	queue_redraw()

func _draw() -> void:
	var center = Vector2(radius, radius)
	var color = active_color if _is_active else idle_color
	draw_circle(center, radius, color)
	draw_circle(center, max(radius - ring_width, 0.0), Color(0, 0, 0, 0))
