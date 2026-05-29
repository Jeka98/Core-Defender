class_name EssencePickup
extends Area2D

## Pooled Essence orb — magnetizes toward the Hero, collected on overlap or touch.


const GROUP_NAME: String = "essence_pickup"

## Physics layer 6 (bit 5) — must match Hero [PickupArea] collision_mask.
const COLLISION_LAYER_LOOT: int = 32

const DEFAULT_MAGNET_RADIUS: float = 140.0
const DEFAULT_MAGNET_SPEED: float = 420.0
const DEFAULT_COLLECT_RADIUS: float = 32.0
const DEFAULT_LIFETIME: float = 20.0

var _pickup_data: EssencePickupData
var _amount: int = 1
var _source: StringName = &"enemy"
var _is_active: bool = false
var _is_collected: bool = false

var _magnet_radius: float = DEFAULT_MAGNET_RADIUS
var _magnet_speed: float = DEFAULT_MAGNET_SPEED
var _collect_radius: float = DEFAULT_COLLECT_RADIUS

var _hero: Node2D = null
var _magnet_spark_cooldown: float = 0.0

@onready var _sprite: Sprite2D = %PickupSprite
@onready var _lifetime_timer: Timer = %LifetimeTimer


func _ready() -> void:
	collision_layer = COLLISION_LAYER_LOOT
	collision_mask = 0
	monitoring = false
	monitorable = true
	_lifetime_timer.timeout.connect(_on_lifetime_timer_timeout)
	set_physics_process(false)


## Call before [method activate] (e.g. from ObjectPoolManager spawn callback).
func configure(
	amount: int,
	source: StringName = &"enemy",
	data: EssencePickupData = null,
) -> void:
	_amount = maxi(amount, 1)
	_source = source
	_apply_data(data if data != null else _pickup_data)


func _apply_data(data: EssencePickupData) -> void:
	if data == null:
		return
	_pickup_data = data
	_magnet_radius = data.magnet_radius
	_magnet_speed = data.magnet_speed
	_collect_radius = data.collect_radius

	if data.icon != null and _sprite != null:
		_sprite.texture = data.icon
		_sprite.modulate = Color.WHITE
	elif _sprite != null:
		_sprite.modulate = data.tint


func activate() -> void:
	_is_active = true
	_is_collected = false
	_hero = null
	_magnet_spark_cooldown = 0.0
	add_to_group(GROUP_NAME)
	visible = true
	set_physics_process(true)

	if _pickup_data != null and _pickup_data.lifetime_seconds > 0.0:
		_lifetime_timer.wait_time = _pickup_data.lifetime_seconds
		_lifetime_timer.start()
	elif DEFAULT_LIFETIME > 0.0:
		_lifetime_timer.wait_time = DEFAULT_LIFETIME
		_lifetime_timer.start()


func deactivate() -> void:
	_is_active = false
	_is_collected = false
	_hero = null
	AudioManager.stop_loop_sfx(&"essence_magnet_loop", 0.05)
	remove_from_group(GROUP_NAME)
	_lifetime_timer.stop()
	set_physics_process(false)
	visible = false


## Called by Hero [PickupArea] or internal magnet/touch logic.
func try_collect(collector: Node2D) -> void:
	if not _is_active or _is_collected:
		return
	if collector == null or not is_instance_valid(collector):
		return
	if not collector.is_in_group("hero"):
		return

	_is_collected = true
	set_physics_process(false)
	_lifetime_timer.stop()

	VfxSpawner.spawn_essence_collect_effect(global_position)
	AudioManager.stop_loop_sfx(&"essence_magnet_loop", 0.08)
	AudioManager.play_sfx(&"essence_pickup", randf_range(0.95, 1.15))

	GameManager.add_essence(_amount, _source)
	EventBus.loot_collected.emit(&"essence", _amount, global_position)

	if has_meta(&"pool_key"):
		ObjectPoolManager.recycle(self)
	else:
		queue_free()


func _try_spawn_magnet_spark() -> void:
	if _magnet_spark_cooldown > 0.0:
		return
	_magnet_spark_cooldown = 0.12
	VfxSpawner.spawn_hit_effect(global_position, HitEffect.TYPE_ESSENCE_COLLECT)
	if not AudioManager.is_loop_playing(&"essence_magnet_loop"):
		AudioManager.start_loop_sfx(&"essence_magnet_loop", randf_range(0.98, 1.02), -14.0)


func _physics_process(delta: float) -> void:
	if _magnet_spark_cooldown > 0.0:
		_magnet_spark_cooldown = maxf(_magnet_spark_cooldown - delta, 0.0)

	if not _is_active or _is_collected:
		return

	if _hero == null or not is_instance_valid(_hero):
		_hero = _find_hero()

	if _hero == null:
		return

	var to_hero: Vector2 = _hero.global_position - global_position
	var distance: float = to_hero.length()

	if distance <= _collect_radius:
		try_collect(_hero)
		return

	if distance <= _magnet_radius and distance > 0.0:
		if distance <= _magnet_radius * 0.55:
			_try_spawn_magnet_spark()
		global_position += to_hero.normalized() * _magnet_speed * delta


func _find_hero() -> Node2D:
	var node: Node = get_tree().get_first_node_in_group("hero")
	if node is Node2D:
		return node as Node2D
	return null


func _on_lifetime_timer_timeout() -> void:
	if not _is_active or _is_collected:
		return
	if has_meta(&"pool_key"):
		ObjectPoolManager.recycle(self)
	else:
		queue_free()
