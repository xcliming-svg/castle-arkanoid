class_name Arena
extends Node2D

# Logical UI-space allocation for this temporary field, independent of its world size.
const FIELD_VIEW := Rect2(32, 52, 568, 472)
@export var field_size := Vector2(480, 360):
	set(value):
		if not value.is_finite() or value.x <= 0.0 or value.y <= 0.0:
			return
		field_size = value
		if is_node_ready():
			_fit_camera()
			queue_redraw()

func _ready() -> void:
	get_viewport().size_changed.connect(_fit_camera)
	_fit_camera()

func _fit_camera() -> void:
	var camera: Camera2D = $Camera2D
	var scale_factor := minf(FIELD_VIEW.size.x / field_size.x, FIELD_VIEW.size.y / field_size.y)
	camera.zoom = Vector2.ONE * scale_factor
	camera.position = field_size / 2.0 + (get_viewport_rect().size / 2.0 - FIELD_VIEW.get_center()) / scale_factor
	camera.force_update_scroll()

func viewport_to_field(viewport_point: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * viewport_point

func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, field_size)
	draw_rect(rect, Color("#1b2931"))
	draw_rect(rect, Color("#647c7a"), false, 2.0)
