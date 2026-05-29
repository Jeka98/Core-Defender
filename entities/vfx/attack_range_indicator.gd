class_name AttackRangeIndicator
extends Node2D

## Semi-transparent attack ring with dashed outline and radial tick marks.


@export var radius: float = 200.0
@export var ring_color: Color = Color(0.45, 0.75, 1.0, 0.38)
@export var fill_color: Color = Color(0.45, 0.75, 1.0, 0.07)
@export var tick_count: int = 48
@export var tick_length: float = 7.0
@export var line_width: float = 1.6
@export var dash_degrees: float = 5.0
@export var gap_degrees: float = 5.0
@export var ring_segments: int = 72
## Draw above [TileMapLayer] (0) but below tower/unit sprites (set higher on siblings).
@export var draw_z_index: int = 1

var _draw_enabled: bool = true


func _ready() -> void:
	z_index = draw_z_index
	z_as_relative = true
	queue_redraw()


func set_radius(value: float) -> void:
	radius = maxf(value, 1.0)
	queue_redraw()


func set_indicator_visible(show_indicator: bool) -> void:
	_draw_enabled = show_indicator
	visible = show_indicator
	queue_redraw()


func _draw() -> void:
	if not _draw_enabled or radius <= 0.0:
		return

	draw_circle(Vector2.ZERO, radius, fill_color)
	_draw_dashed_ring()
	_draw_tick_marks()


func _draw_dashed_ring() -> void:
	var dash_rad: float = deg_to_rad(dash_degrees)
	var gap_rad: float = deg_to_rad(gap_degrees)
	var angle: float = 0.0

	while angle < TAU:
		var end_angle: float = minf(angle + dash_rad, TAU)
		var start_point: Vector2 = Vector2.from_angle(angle) * radius
		var end_point: Vector2 = Vector2.from_angle(end_angle) * radius
		draw_line(start_point, end_point, ring_color, line_width, true)
		angle += dash_rad + gap_rad


func _draw_tick_marks() -> void:
	if tick_count <= 0:
		return

	for i: int in tick_count:
		var angle: float = TAU * float(i) / float(tick_count)
		var direction: Vector2 = Vector2.from_angle(angle)
		var outer: Vector2 = direction * radius
		var inner: Vector2 = direction * maxf(radius - tick_length, 0.0)
		draw_line(inner, outer, ring_color, line_width, true)
