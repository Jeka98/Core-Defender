class_name Hero
extends CharacterBody2D

## Mobile support unit — WASD movement, auto-attack, death penalty respawn at the Core.


const DEFAULT_MAX_HP: int = 100
const DEFAULT_MOVE_SPEED: float = 300.0
const RESPAWN_DELAY_SECONDS: float = 3.0
## Slightly inside the painted arena radius (14 tiles × 32 px).
const ARENA_RADIUS_PX: float = 14.0 * 32.0 - 24.0

const AUX_TOWER_GROUP: String = "auxiliary_tower"
## Always available in the deploy picker — no meta unlock required.
const ALWAYS_AVAILABLE_AUX_TOWER_IDS: Array[StringName] = [&"basic_aux", &"test_basic_aux"]

## Physics layer 1 — hero body.
const COLLISION_LAYER_HERO: int = 1

const _DEFAULT_AUX_CATALOG: Array[AuxiliaryTowerData] = [
	preload("res://resources/towers/test_basic_aux.tres"),
	preload("res://resources/towers/aux_cryo_turret.tres"),
	preload("res://resources/towers/aux_mortar_pod.tres"),
	preload("res://resources/towers/aux_sniper_node.tres"),
]
## Core blocker (2) + enemies (4) + placed aux towers (16).
const COLLISION_MASK_PHYSICS: int = 22

const STAT_HERO_DAMAGE: StringName = &"hero_damage"
const STAT_HERO_ATTACK_SPEED: StringName = &"hero_attack_speed"

@export var max_hp: int = DEFAULT_MAX_HP
@export var move_speed: float = DEFAULT_MOVE_SPEED

## Seconds between auto-attack shots.
@export var attack_speed: float = 0.8

## Damage applied per shot (overrides ProjectileData.damage when shooting).
@export var attack_damage: int = 8

## Optional projectile blueprint (speed, lifetime, pierce). Damage uses [member attack_damage].
@export var projectile_data: ProjectileData

## Assign in the editor (e.g. Main's %CoreSpawn). Falls back to group "core_spawn".
@export var core_spawn_marker: Node2D

@export_group("Auxiliary Towers")
## Max towers on the map at once (carried tower does not count).
@export var max_auxiliary_towers: int = 3
@export var aux_tower_scene: PackedScene
@export var default_aux_tower_data: AuxiliaryTowerData = preload("res://resources/towers/test_basic_aux.tres")
## Optional catalog — deploy cycles through unlocked entries (falls back to [member default_aux_tower_data]).
@export var aux_tower_catalog: Array[AuxiliaryTowerData] = []
@export var aux_interact_radius: float = 72.0
@export var aux_carry_offset: Vector2 = Vector2(0.0, -36.0)

var current_hp: int = DEFAULT_MAX_HP

var _is_dead: bool = false

var _base_attack_speed: float = 0.8
var _base_attack_damage: int = 8
var _base_move_speed: float = DEFAULT_MOVE_SPEED

var _carried_aux_tower: BasicAuxTower = null

@onready var _respawn_timer: Timer = %RespawnTimer
@onready var _attack_timer: Timer = %AttackTimer
@onready var _pickup_area: Area2D = %PickupArea
@onready var projectile_scene: PackedScene = preload("res://entities/projectiles/basic_projectile.tscn")


func _ready() -> void:
	if aux_tower_catalog.is_empty():
		aux_tower_catalog = _DEFAULT_AUX_CATALOG.duplicate()

	collision_layer = COLLISION_LAYER_HERO
	collision_mask = COLLISION_MASK_PHYSICS
	motion_mode = MOTION_MODE_FLOATING
	_cache_base_combat_stats()
	current_hp = max_hp
	_resolve_core_spawn_marker()
	_setup_timers()
	_setup_loot_pickup()
	EventBus.core_upgraded.connect(_on_combat_modifiers_changed)
	EventBus.module_removed.connect(_on_combat_modifiers_changed)
	EventBus.run_started.connect(_on_run_started_clear_aux_towers)
	EventBus.run_started.connect(_on_run_started_clear_loot)
	EventBus.upgrade_choices_offered.connect(_on_auto_attack_suspended)
	EventBus.upgrade_selected.connect(_on_auto_attack_resumed)
	EventBus.wave_started.connect(_on_auto_attack_resumed)
	EventBus.run_started.connect(_on_run_started_refresh_stats)
	_refresh_combat_stats()


func _physics_process(_delta: float) -> void:
	if _is_dead:
		return

	velocity = _get_movement_input() * move_speed
	move_and_slide()
	_clamp_to_arena_bounds()


## Applies damage; triggers death flow when HP reaches zero.
func take_damage(amount: int) -> void:
	if _is_dead or amount <= 0:
		return

	current_hp = maxi(current_hp - amount, 0)
	if current_hp <= 0:
		_handle_death()


func _setup_timers() -> void:
	_respawn_timer.wait_time = RESPAWN_DELAY_SECONDS
	_respawn_timer.timeout.connect(_on_respawn_timer_timeout)
	_attack_timer.timeout.connect(_on_attack_timer_timeout)


func _setup_loot_pickup() -> void:
	if _pickup_area == null:
		push_warning("Hero: %PickupArea is missing.")
		return
	_pickup_area.area_entered.connect(_on_pickup_area_entered)


func _on_pickup_area_entered(area: Area2D) -> void:
	if _is_dead:
		return
	if area is EssencePickup:
		(area as EssencePickup).try_collect(self)


func _cache_base_combat_stats() -> void:
	_base_attack_speed = attack_speed
	_base_attack_damage = attack_damage
	_base_move_speed = move_speed


func get_base_attack_damage() -> int:
	return _base_attack_damage


func get_base_attack_speed() -> float:
	return _base_attack_speed


## Re-reads stats from ModifierManager (modules, run upgrades, skills).
func refresh_combat_stats() -> void:
	_refresh_combat_stats()


func _refresh_combat_stats() -> void:
	move_speed = ModifierManager.get_modified_stat(_base_move_speed, &"hero_move_speed")
	attack_damage = _get_effective_attack_damage()
	attack_speed = ModifierManager.get_modified_attack_interval(
		_base_attack_speed,
		STAT_HERO_ATTACK_SPEED,
	)

	if not _is_dead:
		_start_attack_timer()


func _on_run_started_refresh_stats() -> void:
	_refresh_combat_stats()


func _get_effective_attack_damage() -> int:
	var modified: float = ModifierManager.get_modified_stat(
		float(_base_attack_damage),
		STAT_HERO_DAMAGE,
	)
	return maxi(1, int(round(modified)))


func _on_combat_modifiers_changed(_arg_a: Variant = null, _arg_b: Variant = null) -> void:
	_refresh_combat_stats()


func _start_attack_timer() -> void:
	if _attack_timer == null or _is_auto_attack_suspended():
		return
	_attack_timer.wait_time = attack_speed
	_attack_timer.start()


func _pause_auto_attack_timer() -> void:
	if _attack_timer != null:
		_attack_timer.stop()


func _is_auto_attack_suspended() -> bool:
	return WaveManager.is_waiting_for_choice() or WaveManager.is_intermission_active()


func _on_auto_attack_suspended(_arg_a: Variant = null, _arg_b: Variant = null) -> void:
	_pause_auto_attack_timer()


func _on_auto_attack_resumed(_arg_a: Variant = null, _arg_b: Variant = null) -> void:
	if not _is_dead:
		_start_attack_timer()


func _on_attack_timer_timeout() -> void:
	if _is_dead or _is_auto_attack_suspended():
		return

	var target: Node2D = _find_nearest_enemy()
	if target == null:
		return

	var direction: Vector2 = target.global_position - global_position
	_shoot(direction, target)


## Returns the closest living enemy in group "enemy", or null.
func _find_nearest_enemy() -> Node2D:
	var nearest_enemy: Node2D = null
	var nearest_distance_squared: float = INF

	var enemies: Array[Node] = get_tree().get_nodes_in_group("enemy")
	for node: Node in enemies:
		if not node is Node2D:
			continue
		if not is_instance_valid(node):
			continue

		var enemy: Node2D = node as Node2D
		if enemy is BasicEnemy and not (enemy as BasicEnemy).is_active():
			continue
		var distance_squared: float = global_position.distance_squared_to(enemy.global_position)
		if distance_squared < nearest_distance_squared:
			nearest_distance_squared = distance_squared
			nearest_enemy = enemy

	return nearest_enemy


## Spawns a pooled projectile toward [param direction].
func _shoot(direction: Vector2, target: Node2D) -> void:
	if direction.length_squared() <= 0.0:
		return

	var setup: Callable = func(node: Node) -> void:
		var bolt: BasicProjectile = node as BasicProjectile
		if bolt == null:
			return
		bolt.configure(projectile_data, direction, _get_effective_attack_damage(), target)

	ObjectPoolManager.spawn(projectile_scene, global_position, setup)
	AudioManager.play_sfx(&"hero_shot", randf_range(0.92, 1.08))


func _get_movement_input() -> Vector2:
	return Input.get_vector("move_left", "move_right", "move_up", "move_down")


func _handle_death() -> void:
	if _is_dead:
		return

	_is_dead = true
	velocity = Vector2.ZERO
	_attack_timer.stop()
	EventBus.hero_died.emit(self)
	_respawn_timer.start()


func _on_respawn_timer_timeout() -> void:
	_respawn_at_core()


func _respawn_at_core() -> void:
	var spawn_position: Vector2 = Vector2.ZERO
	if core_spawn_marker != null:
		spawn_position = core_spawn_marker.global_position

	global_position = spawn_position
	current_hp = max_hp
	_is_dead = false
	_start_attack_timer()
	EventBus.hero_respawned.emit(self)


func _resolve_core_spawn_marker() -> void:
	if core_spawn_marker != null:
		return

	var marker: Node = get_tree().get_first_node_in_group("core_spawn")
	if marker is Node2D:
		core_spawn_marker = marker as Node2D


func _clamp_to_arena_bounds() -> void:
	var max_radius_squared: float = ARENA_RADIUS_PX * ARENA_RADIUS_PX
	if global_position.length_squared() > max_radius_squared:
		global_position = global_position.normalized() * ARENA_RADIUS_PX


## E — pick up nearest tower or place the one you are carrying.
func try_aux_tower_interact() -> void:
	if _is_dead:
		return

	if _carried_aux_tower != null:
		_try_place_carried_aux_tower()
		return

	var tower: BasicAuxTower = _find_nearest_aux_tower_in_range()
	if tower != null:
		_pickup_aux_tower(tower)
		return

	print("[Hero] Нет турели рядом. B — поставить новую.")


## B — open tower picker (placement at hero position after card click).
func try_deploy_aux_tower() -> void:
	if not can_open_aux_tower_picker():
		return

	var screen_node: Node = get_tree().get_first_node_in_group(&"aux_tower_pick_screen")
	if screen_node != null and screen_node.has_method(&"open_for_hero"):
		screen_node.call(&"open_for_hero", self)
		return

	push_warning("Hero: AuxTowerPickScreen not found in scene tree.")


## Pre-check before opening the deploy picker.
func can_open_aux_tower_picker() -> bool:
	if _is_dead:
		return false
	if _carried_aux_tower != null:
		print("[Hero] Сначала поставьте поднятую турель (E).")
		return false
	if _count_placed_aux_towers() >= max_auxiliary_towers:
		print("[Hero] Лимит турелей: %d." % max_auxiliary_towers)
		return false
	if aux_tower_scene == null:
		push_warning("Hero: aux_tower_scene is not set.")
		return false
	if get_unlocked_aux_tower_options().is_empty():
		print("[Hero] Нет разблокированных турелей.")
		return false
	return true


## Unlocked auxiliary tower blueprints from [member aux_tower_catalog].
func get_unlocked_aux_tower_options() -> Array[AuxiliaryTowerData]:
	var unlocked: Array[AuxiliaryTowerData] = []
	var seen_ids: Dictionary = {}

	for data: AuxiliaryTowerData in aux_tower_catalog:
		if data == null or data.id == &"":
			continue
		if not _is_aux_tower_available_for_deploy(data.id):
			continue
		if seen_ids.has(data.id):
			continue
		seen_ids[data.id] = true
		unlocked.append(data)

	if (
		default_aux_tower_data != null
		and default_aux_tower_data.id != &""
		and not seen_ids.has(default_aux_tower_data.id)
		and _is_aux_tower_available_for_deploy(default_aux_tower_data.id)
	):
		unlocked.insert(0, default_aux_tower_data)

	_sort_basic_aux_first(unlocked)
	return unlocked


func _is_aux_tower_available_for_deploy(tower_id: StringName) -> bool:
	if tower_id in ALWAYS_AVAILABLE_AUX_TOWER_IDS:
		return true
	return MetaProgressionManager.is_aux_tower_unlocked(tower_id)


func _sort_basic_aux_first(options: Array[AuxiliaryTowerData]) -> void:
	for i: int in options.size():
		if options[i] != null and options[i].id == &"basic_aux":
			if i > 0:
				var basic: AuxiliaryTowerData = options[i]
				options.remove_at(i)
				options.insert(0, basic)
			return


## Called by [AuxTowerPickScreen] after the player picks a card.
func try_finish_aux_tower_deploy(tower_data: AuxiliaryTowerData) -> bool:
	if tower_data == null or aux_tower_scene == null:
		return false

	var place_position: Vector2 = global_position
	if not can_place_aux_tower_at_deploy_position(tower_data):
		print("[Hero] Здесь нельзя поставить турель.")
		return false

	var cost: int = tower_data.essence_cost
	if cost > 0 and not GameManager.try_spend_essence(cost, &"aux_tower_deploy"):
		print("[Hero] Не хватает Essence (%d)." % cost)
		return false

	_spawn_aux_tower_at(place_position, tower_data)
	return true


## Whether [param tower_data] can be placed at the hero's current position.
func can_place_aux_tower_at_deploy_position(tower_data: AuxiliaryTowerData) -> bool:
	return _can_place_aux_tower_at(global_position, tower_data)


func _pickup_aux_tower(tower: BasicAuxTower) -> void:
	if tower == null or not tower.can_be_picked_up():
		return

	_carried_aux_tower = tower
	tower.begin_carry(self, aux_carry_offset)
	EventBus.auxiliary_tower_picked_up.emit(tower.get_tower_id())
	print("[Hero] Турель '%s' поднята." % tower.get_tower_id())


func _try_place_carried_aux_tower() -> void:
	if _carried_aux_tower == null:
		return

	var place_position: Vector2 = global_position
	if not _can_place_aux_tower_at(place_position, _carried_aux_tower.tower_data):
		print("[Hero] Здесь нельзя поставить турель.")
		return

	var parent: Node = _get_aux_tower_parent()
	_carried_aux_tower.end_carry(place_position, parent)
	EventBus.auxiliary_tower_placed.emit(_carried_aux_tower, place_position)
	print("[Hero] Турель '%s' установлена." % _carried_aux_tower.get_tower_id())
	_carried_aux_tower = null


func _spawn_aux_tower_at(world_position: Vector2, tower_data: AuxiliaryTowerData) -> void:
	var setup: Callable = func(node: Node) -> void:
		var tower: BasicAuxTower = node as BasicAuxTower
		if tower == null:
			return
		tower.configure(tower_data)

	var spawned: Node = ObjectPoolManager.spawn(aux_tower_scene, world_position, setup)
	var tower: BasicAuxTower = spawned as BasicAuxTower
	if tower == null:
		return

	tower.finalize_placement(world_position, _get_aux_tower_parent())
	EventBus.auxiliary_tower_placed.emit(tower, world_position)
	print("[Hero] Турель '%s' развёрнута." % tower.get_tower_id())


func _find_nearest_aux_tower_in_range() -> BasicAuxTower:
	var nearest: BasicAuxTower = null
	var nearest_distance_squared: float = aux_interact_radius * aux_interact_radius

	for node: Node in get_tree().get_nodes_in_group(AUX_TOWER_GROUP):
		if not node is BasicAuxTower:
			continue
		var tower: BasicAuxTower = node as BasicAuxTower
		if not tower.can_be_picked_up():
			continue

		var distance_squared: float = global_position.distance_squared_to(tower.global_position)
		if distance_squared <= nearest_distance_squared:
			nearest_distance_squared = distance_squared
			nearest = tower

	return nearest


## Placed auxiliary towers on the map (excludes carried tower).
func get_placed_auxiliary_tower_count() -> int:
	return _count_placed_aux_towers()


func _count_placed_aux_towers() -> int:
	var count: int = 0
	for node: Node in get_tree().get_nodes_in_group(AUX_TOWER_GROUP):
		if node is BasicAuxTower and (node as BasicAuxTower).is_placed():
			count += 1
	return count


func _can_place_aux_tower_at(
	world_position: Vector2,
	tower_data: AuxiliaryTowerData = null,
) -> bool:
	if world_position.length_squared() > ARENA_RADIUS_PX * ARENA_RADIUS_PX:
		return false

	var min_from_core: float = 140.0
	var min_from_tower: float = 56.0
	var data: AuxiliaryTowerData = tower_data if tower_data != null else default_aux_tower_data
	if data != null:
		min_from_core = data.min_distance_from_core
		min_from_tower = data.min_distance_from_tower

	var core: CoreTower = _get_core_tower_for_aux()
	if core != null:
		if world_position.distance_to(core.global_position) < min_from_core:
			return false

	for node: Node in get_tree().get_nodes_in_group(AUX_TOWER_GROUP):
		if not node is BasicAuxTower:
			continue
		var tower: BasicAuxTower = node as BasicAuxTower
		if not tower.is_placed():
			continue
		if world_position.distance_to(tower.global_position) < min_from_tower:
			return false

	return true


func _get_core_tower_for_aux() -> CoreTower:
	var core_node: Node = get_tree().get_first_node_in_group("core_tower")
	if core_node is CoreTower:
		return core_node as CoreTower
	return null


func _get_aux_tower_parent() -> Node:
	var tree: SceneTree = get_tree()
	if tree.current_scene != null:
		return tree.current_scene
	return get_parent()


func _on_run_started_clear_loot() -> void:
	for node: Node in get_tree().get_nodes_in_group("essence_pickup"):
		if node is EssencePickup and is_instance_valid(node):
			ObjectPoolManager.recycle(node as EssencePickup)


func _on_run_started_clear_aux_towers() -> void:
	if _carried_aux_tower != null and is_instance_valid(_carried_aux_tower):
		ObjectPoolManager.recycle(_carried_aux_tower)
	_carried_aux_tower = null

	for node: Node in get_tree().get_nodes_in_group(AUX_TOWER_GROUP):
		if node is BasicAuxTower and is_instance_valid(node):
			ObjectPoolManager.recycle(node as BasicAuxTower)
