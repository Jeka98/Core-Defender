class_name BasicEnemy
extends CharacterBody2D

## Pooled enemy — paths toward the Core, deals contact damage, dies to Hero projectiles.


const DEFAULT_MAX_HP: int = 10
const DEFAULT_SPEED: float = 80.0
const DEFAULT_DAMAGE: int = 1
## Fallback melee reach when CoreTower is missing.
const DEFAULT_CORE_CONTACT_DISTANCE: float = 88.0
const DEFAULT_FLOATING_TEXT_OFFSET: float = 30.0

## Layer 3 (bit 2) — matches BasicProjectile collision_mask.
const COLLISION_LAYER_ENEMY: int = 4
## Core (2) + Hero (1) + Aux tower blockers (16).
const COLLISION_MASK_PHYSICS: int = 19

const ESSENCE_PICKUP_SCENE: PackedScene = preload("res://entities/loot/essence_pickup.tscn")
const DEFAULT_ESSENCE_PICKUP_DATA: EssencePickupData = preload(
	"res://resources/loot/default_essence_pickup.tres"
)

@export var enemy_data: EnemyData

var current_hp: int = DEFAULT_MAX_HP

var _is_active: bool = false
var _can_damage_core: bool = true
var _core_target: Node2D = null
var _spawned_children: int = 0
var _spawn_cooldown: float = 0.0
var _slow_until_msec: int = 0
var _slow_factor: float = 1.0

const ENEMY_SCENE: PackedScene = preload("res://entities/enemies/basic_enemy.tscn")

@onready var _navigation_agent: NavigationAgent2D = %NavigationAgent
@onready var _contact_damage_timer: Timer = %ContactDamageTimer
@onready var _sprite: Sprite2D = %EnemySprite


func _ready() -> void:
	collision_layer = COLLISION_LAYER_ENEMY
	collision_mask = COLLISION_MASK_PHYSICS
	_contact_damage_timer.timeout.connect(_on_contact_damage_timer_timeout)
	set_physics_process(false)


## Called by ObjectPoolManager when spawned into the scene.
func activate() -> void:
	_is_active = true
	add_to_group("enemy")
	current_hp = _get_max_hp()
	_can_damage_core = true
	_core_target = null
	_spawned_children = 0
	_spawn_cooldown = 0.0
	_slow_until_msec = 0
	_slow_factor = 1.0
	velocity = Vector2.ZERO
	visible = true
	_apply_enemy_type_physics()
	set_physics_process(true)
	_refresh_navigation_target()


## Called by ObjectPoolManager when returned to the pool.
func deactivate() -> void:
	_is_active = false
	remove_from_group("enemy")
	velocity = Vector2.ZERO
	_core_target = null
	if is_instance_valid(_contact_damage_timer):
		_contact_damage_timer.stop()
	set_physics_process(false)
	visible = false


## Optional pool setup before activate (EnemyData from ResourceManager).
func configure(data: EnemyData) -> void:
	enemy_data = data
	_apply_visual_from_data()


## World point above the enemy sprite for damage numbers.
func get_floating_text_anchor() -> Vector2:
	var offset_y: float = -DEFAULT_FLOATING_TEXT_OFFSET
	if _sprite != null and _sprite.texture != null:
		var tex_height: float = _sprite.texture.get_height() * absf(_sprite.scale.y)
		offset_y = -tex_height * 0.55 - 6.0
	return global_position + Vector2(0.0, offset_y)


## Applies damage from Hero projectiles or other sources.
func take_damage(amount: int, is_critical: bool = false) -> void:
	if not _is_active or amount <= 0:
		return

	var number_kind: StringName = (
		DamageNumber.KIND_CRITICAL if is_critical else DamageNumber.KIND_DAMAGE_TO_ENEMY
	)
	var jitter: Vector2 = Vector2(randf_range(-8.0, 8.0), randf_range(-6.0, -2.0))

	VfxSpawner.spawn_damage_number(get_floating_text_anchor(), amount, number_kind, jitter)
	var hit_sfx: StringName = &"critical_hit" if is_critical else &"enemy_hit"
	AudioManager.play_sfx(hit_sfx, randf_range(0.94, 1.06))
	if is_critical:
		ScreenShake.shake(3.5, 0.14, ScreenShake.SHAKE_LIGHT)

	current_hp = maxi(current_hp - amount, 0)
	if current_hp <= 0:
		_die()


func _physics_process(delta: float) -> void:
	if not _is_active:
		return

	_move_toward_core()
	_process_core_contact_damage()
	_tick_spawner(delta)


## Applies a movement slow from auxiliary towers or status effects.
func apply_slow(duration: float, factor: float) -> void:
	if duration <= 0.0:
		return
	_slow_until_msec = Time.get_ticks_msec() + int(duration * 1000.0)
	_slow_factor = clampf(factor, 0.15, 1.0)


func _move_toward_core() -> void:
	var core: CoreTower = _get_core_tower()
	if core == null:
		return

	var approach_position: Vector2 = core.global_position
	if not _is_flying():
		approach_position = core.get_approach_point(global_position)
	_navigation_agent.target_position = approach_position

	var dist_to_core: float = global_position.distance_to(core.global_position)
	var stop_radius: float = core.get_approach_radius()

	if dist_to_core <= stop_radius:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	var direction: Vector2 = approach_position - global_position

	if not _navigation_agent.is_navigation_finished():
		var next_path_position: Vector2 = _navigation_agent.get_next_path_position()
		var to_next: Vector2 = next_path_position - global_position
		if to_next.length_squared() > 1.0:
			direction = to_next

	if direction.length_squared() > 0.0:
		velocity = direction.normalized() * _get_speed()
	else:
		velocity = Vector2.ZERO

	move_and_slide()
	_apply_slide_avoidance()


func _process_core_contact_damage() -> void:
	var core: CoreTower = _get_core_tower()
	if core == null:
		return

	var hit_distance: float = _get_core_contact_distance()
	if global_position.distance_to(core.global_position) > hit_distance:
		return

	_deal_core_damage(core)


func _deal_core_damage(core: CoreTower) -> void:
	if not _can_damage_core:
		return

	core.take_damage(_get_damage())
	_can_damage_core = false
	_contact_damage_timer.wait_time = _get_contact_damage_interval()
	_contact_damage_timer.start()


func _die() -> void:
	if not _is_active:
		return

	_is_active = false
	remove_from_group("enemy")
	var death_position: Vector2 = global_position
	AudioManager.play_sfx(&"enemy_death", randf_range(0.88, 1.12))
	VfxSpawner.spawn_enemy_death_effect(death_position, enemy_data)
	var shake_type: StringName = ScreenShake.SHAKE_LIGHT
	if enemy_data != null and enemy_data.enemy_type == &"BOSS":
		shake_type = ScreenShake.SHAKE_HEAVY
	ScreenShake.shake(4.0, 0.2, shake_type)
	EventBus.enemy_died.emit(self, death_position)
	_spawn_essence_pickup(death_position)

	if has_meta(&"pool_key"):
		ObjectPoolManager.recycle(self)
	else:
		queue_free()


func _on_contact_damage_timer_timeout() -> void:
	_can_damage_core = true


## Nudge along obstacles (aux towers, core) when move_and_slide hits a wall.
func _apply_slide_avoidance() -> void:
	var slide_count: int = get_slide_collision_count()
	if slide_count <= 0:
		return

	var tangent: Vector2 = Vector2.ZERO
	for i: int in slide_count:
		var collision: KinematicCollision2D = get_slide_collision(i)
		var normal: Vector2 = collision.get_normal()
		tangent += Vector2(-normal.y, normal.x)

	if tangent.length_squared() < 0.01:
		return

	velocity = tangent.normalized() * _get_speed() * 0.85
	move_and_slide()


func _refresh_navigation_target() -> void:
	var core: CoreTower = _get_core_tower()
	if core == null:
		return
	_navigation_agent.target_position = core.get_approach_point(global_position)


func _get_core_tower() -> CoreTower:
	if _core_target is CoreTower and is_instance_valid(_core_target):
		return _core_target as CoreTower

	var core_node: Node = get_tree().get_first_node_in_group("core_tower")
	if core_node is CoreTower:
		_core_target = core_node as Node2D
		return core_node as CoreTower

	return null


func _get_core_contact_distance() -> float:
	if enemy_data != null and enemy_data.attack_range > 0.0:
		return enemy_data.attack_range

	var core: CoreTower = _get_core_tower()
	if core != null:
		return core.get_approach_radius() + 4.0

	return DEFAULT_CORE_CONTACT_DISTANCE


func _get_max_hp() -> int:
	if enemy_data != null:
		return enemy_data.health
	return DEFAULT_MAX_HP


func _get_speed() -> float:
	var base_speed: float = DEFAULT_SPEED
	if enemy_data != null:
		base_speed = enemy_data.speed

	if Time.get_ticks_msec() < _slow_until_msec:
		return base_speed * _slow_factor
	return base_speed


func _is_flying() -> bool:
	return enemy_data != null and enemy_data.enemy_type == &"FLYING"


func _apply_visual_from_data() -> void:
	if _sprite == null or enemy_data == null:
		return
	_sprite.modulate = enemy_data.visual_modulate
	var scale_factor: float = maxf(enemy_data.visual_scale, 0.35)
	_sprite.scale = Vector2(scale_factor, scale_factor)


func _apply_enemy_type_physics() -> void:
	collision_layer = COLLISION_LAYER_ENEMY
	if _is_flying():
		# Hero + aux blockers only — passes through Core solid collider.
		collision_mask = 17
	else:
		collision_mask = COLLISION_MASK_PHYSICS


func _tick_spawner(delta: float) -> void:
	if enemy_data == null or enemy_data.enemy_type != &"SPAWNER":
		return
	if _spawned_children >= enemy_data.spawn_limit:
		return

	_spawn_cooldown -= delta
	if _spawn_cooldown > 0.0:
		return

	_spawn_cooldown = maxf(enemy_data.spawn_interval, 0.5)
	_spawn_child_enemy()


func _spawn_child_enemy() -> void:
	var child_id: StringName = enemy_data.spawn_child_enemy_id
	if child_id == &"" or not ResourceManager.preloaded_enemies.has(child_id):
		return

	var child_data: EnemyData = ResourceManager.preloaded_enemies[child_id].duplicate() as EnemyData
	child_data.health = maxi(int(float(child_data.health) * 0.45), 1)

	var offset: Vector2 = Vector2(randf_range(-24.0, 24.0), randf_range(-24.0, 24.0))
	var setup: Callable = func(node: Node) -> void:
		var child: BasicEnemy = node as BasicEnemy
		if child == null:
			return
		child.configure(child_data)

	ObjectPoolManager.spawn(ENEMY_SCENE, global_position + offset, setup)
	_spawned_children += 1


func _get_damage() -> int:
	if enemy_data != null:
		return enemy_data.damage
	return DEFAULT_DAMAGE


func _get_contact_damage_interval() -> float:
	if enemy_data != null:
		return maxf(enemy_data.contact_damage_interval, 0.1)
	return 1.0


func _spawn_essence_pickup(world_position: Vector2) -> void:
	var essence_amount: int = _get_essence_value()
	if essence_amount <= 0:
		return

	var source: StringName = &"enemy"
	if enemy_data != null and enemy_data.id != &"":
		source = enemy_data.id

	var setup: Callable = func(node: Node) -> void:
		var pickup: EssencePickup = node as EssencePickup
		if pickup == null:
			return
		pickup.configure(essence_amount, source, DEFAULT_ESSENCE_PICKUP_DATA)

	ObjectPoolManager.spawn(ESSENCE_PICKUP_SCENE, world_position, setup)


func _get_essence_value() -> int:
	if enemy_data != null:
		return enemy_data.essence_value
	return 0


## Used by targeting systems (Hero auto-attack) to ignore pooled enemies.
func is_active() -> bool:
	return _is_active
