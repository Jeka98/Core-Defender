class_name BasicProjectile
extends Area2D

## Pooled projectile — configure before spawn, then activate() via ObjectPoolManager.


const DEFAULT_DAMAGE: int = 5
const DEFAULT_SPEED: float = 500.0
const DEFAULT_LIFETIME: float = 2.0
const ARC_IMPACT_THRESHOLD: float = 18.0

## Collision: layer 8 (projectile), mask 4 (enemies).
const COLLISION_LAYER_PROJECTILE: int = 8
const COLLISION_MASK_ENEMIES: int = 4

@export var projectile_data: ProjectileData

var _velocity: Vector2 = Vector2.ZERO
var _direction: Vector2 = Vector2.RIGHT
var _target: Node2D = null
var _spawn_position: Vector2 = Vector2.ZERO
var _impact_point: Vector2 = Vector2.ZERO
var _arc_start: Vector2 = Vector2.ZERO
var _arc_progress: float = 0.0
var _arc_duration: float = 0.55
var _hits_remaining: int = 1
var _is_active: bool = false
var _is_arc_impact: bool = false
var _damage_override: int = -1
var _explode_radius_override: float = -1.0

@onready var _lifetime_timer: Timer = %LifetimeTimer
@onready var _trail: ProjectileTrail = %ProjectileTrail
@onready var _sprite: Sprite2D = %ProjectileSprite


func _ready() -> void:
	collision_layer = COLLISION_LAYER_PROJECTILE
	collision_mask = COLLISION_MASK_ENEMIES
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	_lifetime_timer.timeout.connect(_on_lifetime_timer_timeout)


func _physics_process(delta: float) -> void:
	if not _is_active:
		return

	if _is_arc_impact:
		_process_arc_impact(delta)
		return

	if _target != null:
		if not _is_valid_homing_target(_target):
			_target = null
		else:
			var desired: Vector2 = _target.global_position - global_position
			if desired.length_squared() > 0.0:
				_direction = desired.normalized()
				_velocity = _direction * _get_speed()
				rotation = _direction.angle()

	global_position += _velocity * delta
	if _trail != null:
		_trail.sample(global_position)
	_check_max_range()


## Call before ObjectPoolManager.activate() to set data and flight direction.
func configure(data: ProjectileData, direction: Vector2, damage_override: int = -1, target: Node2D = null) -> void:
	projectile_data = data
	_damage_override = damage_override
	_explode_radius_override = -1.0
	_target = target
	_is_arc_impact = data != null and data.motion_style == ProjectileData.MotionStyle.ARC_IMPACT
	_impact_point = Vector2.ZERO

	if _is_arc_impact and target != null and is_instance_valid(target):
		_impact_point = target.global_position
	elif direction.length_squared() > 0.0:
		_direction = direction.normalized()
	else:
		_direction = Vector2.RIGHT


func set_explode_radius_override(radius: float) -> void:
	_explode_radius_override = radius


func activate() -> void:
	_is_active = true
	visible = true
	_spawn_position = global_position
	_hits_remaining = _get_pierce_count()
	_apply_visual_from_data()

	if _is_arc_impact:
		set_deferred("monitoring", false)
		_arc_start = global_position
		_arc_progress = 0.0
		if _impact_point == Vector2.ZERO and _target != null and is_instance_valid(_target):
			_impact_point = _target.global_position
		var travel_distance: float = _arc_start.distance_to(_impact_point)
		_arc_duration = clampf(travel_distance / maxf(_get_speed(), 1.0), 0.35, 1.1)
		if _sprite != null:
			_sprite.scale = projectile_data.visual_scale * 0.65 if projectile_data != null else Vector2(0.65, 0.65)
	else:
		set_deferred("monitoring", true)
		_velocity = _direction * _get_speed()
		rotation = _direction.angle()

	_lifetime_timer.wait_time = _get_lifetime()
	_lifetime_timer.start()

	if _trail != null:
		_trail.begin_trail(global_position)


func deactivate() -> void:
	_is_active = false
	_is_arc_impact = false
	_velocity = Vector2.ZERO
	_damage_override = -1
	_target = null
	_impact_point = Vector2.ZERO
	_explode_radius_override = -1.0
	set_deferred("monitoring", false)
	if is_instance_valid(_lifetime_timer):
		_lifetime_timer.stop()

	if _trail != null:
		_trail.end_trail()


func _process_arc_impact(delta: float) -> void:
	if _impact_point == Vector2.ZERO:
		_recycle()
		return

	_arc_progress += delta / maxf(_arc_duration, 0.01)
	var t: float = clampf(_arc_progress, 0.0, 1.0)
	var flat: Vector2 = _arc_start.lerp(_impact_point, t)
	var arc_lift: float = sin(t * PI) * _get_arc_height()
	global_position = flat - Vector2(0.0, arc_lift)

	if _sprite != null and projectile_data != null:
		var scale_boost: float = lerpf(0.75, 1.25, sin(t * PI))
		_sprite.scale = projectile_data.visual_scale * scale_boost

	rotation = (_impact_point - _arc_start).angle()
	if _trail != null:
		_trail.sample(global_position)

	if t >= 1.0 or global_position.distance_to(_impact_point) <= ARC_IMPACT_THRESHOLD:
		global_position = _impact_point
		_detonate_aoe()


func _detonate_aoe() -> void:
	var radius: float = _get_explode_radius()
	var damage: int = _get_damage()
	var effect_type: StringName = _get_explode_effect_type()

	VfxSpawner.spawn_hit_effect(global_position, effect_type)
	ScreenShake.shake(5.0, 0.18, ScreenShake.SHAKE_LIGHT)
	AudioManager.play_sfx(&"core_shot", randf_range(0.82, 0.95), -6.0)

	if radius <= 0.0:
		_recycle()
		return

	var radius_sq: float = radius * radius
	for node: Node in get_tree().get_nodes_in_group("enemy"):
		if not node is Node2D:
			continue
		var enemy: Node2D = node as Node2D
		if not _is_valid_homing_target(enemy):
			continue
		if global_position.distance_squared_to(enemy.global_position) > radius_sq:
			continue
		_apply_hit_to_target(enemy, damage, false)

	_recycle()


func _apply_visual_from_data() -> void:
	if projectile_data == null:
		return
	if _sprite != null:
		if projectile_data.visual_texture != null:
			_sprite.texture = projectile_data.visual_texture
		_sprite.modulate = projectile_data.visual_modulate
		_sprite.scale = projectile_data.visual_scale
	if _trail != null:
		_trail.apply_trail_style(projectile_data.trail_color, projectile_data.trail_width)


func _on_body_entered(body: Node2D) -> void:
	_try_hit_target(body)


func _on_area_entered(area: Area2D) -> void:
	_try_hit_target(area)


func _try_hit_target(target: Node) -> void:
	if not _is_active or _is_arc_impact:
		return

	if not target.is_in_group("enemy"):
		return

	if not _is_valid_homing_target(target):
		if _target == target:
			_target = null
		return

	var damage: int = _get_damage()
	var is_critical: bool = _roll_critical_hit()
	if damage > 0 and is_critical:
		damage = maxi(int(roundf(float(damage) * 1.5)), damage + 1)

	_apply_hit_to_target(target as Node2D, damage, is_critical)

	_hits_remaining -= 1
	if _hits_remaining <= 0:
		_recycle()


func _apply_hit_to_target(target: Node2D, damage: int, is_critical: bool) -> void:
	if target == null:
		return

	VfxSpawner.spawn_hit_effect(target.global_position, _get_hit_effect_type(is_critical))

	if target.has_method(&"take_damage"):
		target.call(&"take_damage", damage, is_critical)

	if projectile_data != null and projectile_data.apply_slow_duration > 0.0:
		if target.has_method(&"apply_slow"):
			target.call(&"apply_slow", projectile_data.apply_slow_duration, projectile_data.apply_slow_factor)

	if is_critical:
		ScreenShake.shake(2.5, 0.1, ScreenShake.SHAKE_LIGHT)


func _on_lifetime_timer_timeout() -> void:
	_recycle()


func _check_max_range() -> void:
	if projectile_data == null or projectile_data.max_range <= 0.0:
		return

	if global_position.distance_squared_to(_spawn_position) >= projectile_data.max_range * projectile_data.max_range:
		_recycle()


func _is_valid_homing_target(target: Node2D) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	if not target.is_in_group("enemy"):
		return false
	if target.has_method(&"is_active"):
		return target.call(&"is_active")
	return true


func _recycle() -> void:
	if not _is_active:
		return

	_is_active = false
	_is_arc_impact = false
	_target = null
	visible = false
	set_deferred("monitoring", false)

	if is_instance_valid(_lifetime_timer):
		_lifetime_timer.stop()

	if _trail != null:
		_trail.end_trail()

	if has_meta(&"pool_key"):
		ObjectPoolManager.recycle(self)
	else:
		queue_free()


func _get_damage() -> int:
	if _damage_override >= 0:
		return _damage_override
	if projectile_data != null:
		return projectile_data.damage
	return DEFAULT_DAMAGE


func _get_speed() -> float:
	if projectile_data != null:
		return projectile_data.speed
	return DEFAULT_SPEED


func _get_lifetime() -> float:
	if projectile_data != null:
		return projectile_data.lifetime
	return DEFAULT_LIFETIME


func _get_pierce_count() -> int:
	if projectile_data != null:
		return maxi(projectile_data.pierce_count, 1)
	return 1


func _get_arc_height() -> float:
	if projectile_data != null:
		return projectile_data.arc_height
	return 72.0


func _get_explode_radius() -> float:
	if _explode_radius_override >= 0.0:
		return _explode_radius_override
	if projectile_data != null:
		return projectile_data.explode_radius
	return 0.0


func _get_hit_effect_type(is_critical: bool) -> StringName:
	if is_critical:
		return HitEffect.TYPE_CRITICAL_HIT
	if projectile_data != null and projectile_data.hit_effect_type != &"":
		return projectile_data.hit_effect_type
	return HitEffect.TYPE_ENERGY_HIT


func _get_explode_effect_type() -> StringName:
	if projectile_data != null and projectile_data.explode_effect_type != &"":
		return projectile_data.explode_effect_type
	return HitEffect.TYPE_MORTAR_EXPLOSION


func _roll_critical_hit() -> bool:
	return randf() < 0.08
