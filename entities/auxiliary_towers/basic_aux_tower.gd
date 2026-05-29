class_name BasicAuxTower
extends Node2D

## Pooled auxiliary turret — placed on the map, auto-attacks, can be picked up by the Hero.


const GROUP_NAME: String = "auxiliary_tower"

## Physics layer 5 (bit 4) — Hero + enemies collide; pathfinding obstacle when placed.
const COLLISION_LAYER_AUX_BLOCKER: int = 16

const DEFAULT_ATTACK_DAMAGE: int = 6
const DEFAULT_ATTACK_INTERVAL: float = 1.1
const DEFAULT_ATTACK_RANGE: float = 260.0

var tower_data: AuxiliaryTowerData

var _is_active: bool = false
var _is_placed: bool = false
var _is_carried: bool = false
var _attack_damage: int = DEFAULT_ATTACK_DAMAGE
var _attack_interval: float = DEFAULT_ATTACK_INTERVAL
var _attack_range: float = DEFAULT_ATTACK_RANGE

var _carrier: Node2D = null
var _carry_offset: Vector2 = Vector2(0.0, -36.0)

@onready var _attack_timer: Timer = %AttackTimer
@onready var _tower_sprite: Sprite2D = %TowerSprite
@onready var _tower_blocker: StaticBody2D = %TowerBlocker
@onready var _nav_obstacle: NavigationObstacle2D = %NavObstacle
@onready var _attack_range_indicator: AttackRangeIndicator = %AttackRangeIndicator

var _projectile_scene: PackedScene = preload("res://entities/projectiles/basic_projectile.tscn")


func _ready() -> void:
	_attack_timer.timeout.connect(_on_attack_timer_timeout)
	set_process(false)
	_set_world_blocker_enabled(false)


func _process(_delta: float) -> void:
	if not _is_carried or _carrier == null or not is_instance_valid(_carrier):
		return
	global_position = _carrier.global_position + _carry_offset


## Pool + Hero: apply blueprint before [method activate].
func configure(data: AuxiliaryTowerData) -> void:
	tower_data = data
	_apply_data_stats()


func activate() -> void:
	_is_active = true
	visible = true
	set_process(_is_carried)
	if _is_placed and not _is_carried:
		_start_attacking()


func deactivate() -> void:
	_is_active = false
	_is_placed = false
	_is_carried = false
	_carrier = null
	remove_from_group(GROUP_NAME)
	_attack_timer.stop()
	_set_world_blocker_enabled(false)
	set_process(false)
	visible = false


func get_tower_id() -> StringName:
	if tower_data != null:
		return tower_data.id
	return &""


func is_placed() -> bool:
	return _is_placed and not _is_carried


func is_carried() -> bool:
	return _is_carried


func can_be_picked_up() -> bool:
	return _is_active and _is_placed and not _is_carried


## Marks the tower as deployed on the map (already spawned at [param world_position]).
func finalize_placement(world_position: Vector2, parent: Node) -> void:
	_is_placed = true
	_is_carried = false
	_carrier = null
	_reparent_to(parent)
	global_position = world_position
	add_to_group(GROUP_NAME)
	set_process(false)
	_apply_placed_visual()
	_set_world_blocker_enabled(true)
	if _is_active:
		_start_attacking()


## Hero picks up this tower; stops attacking until placed again.
func begin_carry(carrier: Node2D, offset: Vector2) -> void:
	if carrier == null:
		return

	_is_carried = true
	_is_placed = false
	_carrier = carrier
	_carry_offset = offset
	remove_from_group(GROUP_NAME)
	_attack_timer.stop()
	set_process(true)
	_apply_carried_visual()
	_set_world_blocker_enabled(false)


## Hero drops the tower at [param world_position].
func end_carry(world_position: Vector2, parent: Node) -> void:
	finalize_placement(world_position, parent)


func _apply_data_stats() -> void:
	if tower_data == null:
		return

	_attack_damage = tower_data.attack_damage
	_attack_interval = tower_data.attack_interval
	_attack_range = tower_data.attack_range
	_refresh_attack_range_indicator()

	if tower_data.icon != null and _tower_sprite != null:
		_tower_sprite.texture = tower_data.icon
	if _tower_sprite != null:
		_tower_sprite.modulate = tower_data.tower_tint


func _apply_placed_visual() -> void:
	modulate = Color(1.0, 1.0, 1.0, 1.0)
	scale = Vector2.ONE


func _apply_carried_visual() -> void:
	modulate = Color(0.85, 1.0, 0.9, 0.92)
	scale = Vector2(0.75, 0.75)


func _start_attacking() -> void:
	_attack_timer.wait_time = maxf(_attack_interval, 0.1)
	_attack_timer.start()


func _on_attack_timer_timeout() -> void:
	if not _is_active or not _is_placed or _is_carried:
		return

	if tower_data != null and tower_data.attack_style == AuxiliaryTowerData.AttackStyle.AOE_BURST:
		_shoot_mortar_shell()
		return

	var target: Node2D = _find_nearest_enemy()
	if target == null:
		return

	var direction: Vector2 = target.global_position - global_position
	_shoot(direction, target)


func _find_nearest_enemy() -> Node2D:
	var nearest_enemy: Node2D = null
	var nearest_distance_squared: float = _attack_range * _attack_range

	var enemies: Array[Node] = get_tree().get_nodes_in_group("enemy")
	for node: Node in enemies:
		if not node is Node2D:
			continue
		if not is_instance_valid(node):
			continue

		var enemy: Node2D = node as Node2D
		if enemy.has_method(&"is_active") and not enemy.call(&"is_active"):
			continue

		var distance_squared: float = global_position.distance_squared_to(enemy.global_position)
		if distance_squared <= nearest_distance_squared:
			nearest_distance_squared = distance_squared
			nearest_enemy = enemy

	return nearest_enemy


func _shoot(direction: Vector2, target: Node2D) -> void:
	if direction.length_squared() <= 0.0:
		return

	var projectile_data: ProjectileData = null
	if tower_data != null:
		projectile_data = tower_data.projectile_data

	var setup: Callable = func(node: Node) -> void:
		var bolt: BasicProjectile = node as BasicProjectile
		if bolt == null:
			return
		bolt.configure(projectile_data, direction, _attack_damage, target)

	ObjectPoolManager.spawn(_projectile_scene, global_position, setup)
	_play_tower_shot_sfx()


func _shoot_mortar_shell() -> void:
	var target: Node2D = _find_nearest_enemy()
	if target == null:
		return

	var projectile_data: ProjectileData = tower_data.projectile_data if tower_data != null else null
	if projectile_data == null:
		return

	var setup: Callable = func(node: Node) -> void:
		var bolt: BasicProjectile = node as BasicProjectile
		if bolt == null:
			return
		bolt.configure(projectile_data, Vector2.ZERO, _attack_damage, target)
		if tower_data != null:
			bolt.set_explode_radius_override(tower_data.aoe_radius)

	ObjectPoolManager.spawn(_projectile_scene, global_position, setup)
	AudioManager.play_sfx(&"core_shot", randf_range(0.78, 0.92), -8.0)


func _play_tower_shot_sfx() -> void:
	if tower_data == null:
		AudioManager.play_sfx(&"hero_shot", randf_range(0.9, 1.05), -4.0)
		return
	match tower_data.attack_style:
		AuxiliaryTowerData.AttackStyle.SLOWING_SHOT:
			AudioManager.play_sfx(&"hero_shot", randf_range(0.85, 0.98), -6.0)
		AuxiliaryTowerData.AttackStyle.SINGLE_PROJECTILE:
			if tower_data.attack_damage >= 12:
				AudioManager.play_sfx(&"hero_shot", randf_range(1.05, 1.2), -2.0)
			else:
				AudioManager.play_sfx(&"hero_shot", randf_range(0.9, 1.05), -4.0)
		_:
			AudioManager.play_sfx(&"hero_shot", randf_range(0.9, 1.05), -4.0)


func _set_world_blocker_enabled(enabled: bool) -> void:
	if _tower_blocker != null:
		_tower_blocker.collision_layer = COLLISION_LAYER_AUX_BLOCKER if enabled else 0
		_tower_blocker.collision_mask = 0
	if _nav_obstacle != null:
		_nav_obstacle.radius = 26.0 if enabled else 0.0
	if _attack_range_indicator != null:
		_attack_range_indicator.set_indicator_visible(enabled)
		if enabled:
			_refresh_attack_range_indicator()


func _refresh_attack_range_indicator() -> void:
	if _attack_range_indicator == null:
		return
	_attack_range_indicator.set_radius(_attack_range)


func _reparent_to(parent: Node) -> void:
	if get_parent() == parent:
		return
	if get_parent() != null:
		get_parent().remove_child(self)
	parent.add_child(self)
