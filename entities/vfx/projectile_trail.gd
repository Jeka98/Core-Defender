class_name ProjectileTrail
extends Line2D

## Gradient trail in world space ([member top_level]).


@export var max_points: int = 14
@export var point_spacing: float = 6.0
@export var trail_width: float = 5.0
@export var trail_color: Color = Color(0.55, 0.85, 1.0, 0.75)

var _world_points: Array[Vector2] = []
var _is_trailing: bool = false


func _ready() -> void:
	top_level = true
	width = trail_width
	default_color = trail_color
	gradient = _build_gradient()
	visible = false
	z_index = 5


func begin_trail(world_position: Vector2) -> void:
	_is_trailing = true
	visible = true
	_world_points.clear()
	_world_points.append(world_position)
	_rebuild_line()


func end_trail() -> void:
	_is_trailing = false
	visible = false
	_world_points.clear()
	clear_points()


func sample(world_position: Vector2) -> void:
	if not _is_trailing:
		return

	if not _world_points.is_empty():
		var last: Vector2 = _world_points[_world_points.size() - 1]
		if last.distance_squared_to(world_position) < point_spacing * point_spacing:
			return

	_world_points.append(world_position)
	while _world_points.size() > max_points:
		_world_points.remove_at(0)

	_rebuild_line()


func apply_trail_style(color: Color, line_width: float) -> void:
	trail_color = color
	trail_width = line_width
	width = trail_width
	default_color = trail_color
	gradient = _build_gradient()


func _rebuild_line() -> void:
	clear_points()
	for point: Vector2 in _world_points:
		add_point(point)


func _build_gradient() -> Gradient:
	var grad: Gradient = Gradient.new()
	grad.set_color(0, Color(trail_color.r, trail_color.g, trail_color.b, 0.0))
	grad.set_color(1, trail_color)
	return grad
