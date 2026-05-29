class_name CoreTower
extends Area2D

## The static Central Core Tower — game over when HP reaches zero.
## Does not move; modules and combat logic attach via child nodes and Events.


const DEFAULT_MAX_HP: int = 1000

const DEFAULT_SLOT_TYPES: Array[StringName] = [&"ATTACK", &"DEFENSE", &"UTILITY", &"SPECIAL", &"LEGENDARY"]

const STAT_CORE_DAMAGE: StringName = &"core_damage"

const STAT_CORE_ATTACK_SPEED: StringName = &"core_attack_speed"
const STAT_CORE_DEFENSE: StringName = &"core_defense"
const STAT_CORE_MAX_HP: StringName = &"core_max_hp"

const GENERIC_MODULE_VISUAL: PackedScene = preload(
	"res://entities/core_tower/visual_modules/generic_module_visual.tscn"
)
const CORE_ABILITY_CONTROLLER_SCRIPT: Script = preload(
	"res://entities/core_tower/core_ability_controller.gd"
)

## Optional module blueprint for the installed core module (Phase 2+).
@export var core_data: CoreModuleData

@export var max_hp: int = DEFAULT_MAX_HP

## Number of module slots available on the Core.
@export var max_slots: int = 5

## Base seconds between shots (modified at runtime via ModifierManager).
@export var attack_speed: float = 1.2

## Base damage per shot (modified at runtime; overrides ProjectileData.damage when shooting).
@export var attack_damage: int = 15

## Optional projectile blueprint (speed, lifetime, pierce). Damage uses [member attack_damage].
@export var projectile_data: ProjectileData

## Max targeting distance in pixels (also shown by [AttackRangeIndicator]).
@export var attack_range: float = 420.0

@export_group("Perimeter")
## Physical blocker radius — enemies collide here (matches tower art, not map center).
@export var blocker_radius: float = 62.0
## Extra space beyond [member blocker_radius] for enemy body + melee reach.
@export var approach_padding: float = 26.0

## Prefab scenes whose root is [CoreVisualModule] (module_id + visual_scene set in editor).
@export var visual_module_prefabs: Array[PackedScene] = []

var current_hp: int = DEFAULT_MAX_HP

## Runtime slots (created in _ready).
var slots: Array[CoreModuleSlot] = []

var _is_destroyed: bool = false

var _base_attack_speed: float = 1.2
var _base_attack_damage: int = 15
var _base_max_hp: int = DEFAULT_MAX_HP

## Installed module visuals keyed by [CoreModuleData.id].
var _visual_modules: Dictionary[StringName, CoreVisualModule] = {}

## PackedScene lookup built from [member visual_module_prefabs] in _ready.
var _visual_prefab_by_id: Dictionary[StringName, PackedScene] = {}

@onready var visual_container: Node2D = %VisualContainer
@onready var _core_attack_timer: Timer = %CoreAttackTimer
@onready var _attack_range_indicator: AttackRangeIndicator = %AttackRangeIndicator
@onready var projectile_scene: PackedScene = preload("res://entities/projectiles/basic_projectile.tscn")


func _ready() -> void:
	_cache_base_combat_stats()
	current_hp = max_hp
	_build_visual_prefab_lookup()
	_ensure_ability_controller()
	_create_slots()
	_setup_core_attack_timer()
	EventBus.run_started.connect(_on_run_started_refresh_stats)
	_refresh_combat_stats()
	_refresh_attack_range_indicator()


func _on_run_started_refresh_stats() -> void:
	refresh_combat_stats()


## Radius of the solid tower footprint (StaticBody2D).
func get_blocker_radius() -> float:
	return maxf(blocker_radius, 8.0)


## Distance from tower center where enemies should stop and attack.
func get_approach_radius() -> float:
	return get_blocker_radius() + approach_padding


## Effective attack radius for targeting and UI ring.
func get_attack_range() -> float:
	if projectile_data != null and projectile_data.max_range > 0.0:
		return projectile_data.max_range
	return maxf(attack_range, 1.0)


## Point on the approach ring facing [param from_world] (keeps enemies around the tower).
func get_approach_point(from_world: Vector2) -> Vector2:
	var offset: Vector2 = from_world - global_position
	if offset.length_squared() < 1.0:
		offset = Vector2.RIGHT
	return global_position + offset.normalized() * get_approach_radius()


## World position for floating damage text above the tower sprite.
func get_floating_text_anchor() -> Vector2:
	return global_position + Vector2(0.0, -get_blocker_radius() - 18.0)


## Returns the slot at [param slot_index], or null if out of range.
func get_slot(slot_index: int) -> CoreModuleSlot:
	if slot_index < 0 or slot_index >= slots.size():
		return null
	return slots[slot_index]


## Installs a module into a specific slot. Returns false on invalid index or occupied slot.
func install_module_to_slot(module: CoreModuleData, slot_index: int) -> bool:
	if not can_install_module(module, slot_index):
		return false

	var slot: CoreModuleSlot = get_slot(slot_index)
	assert(slot != null, "install_module_to_slot: slot must exist after can_install_module.")

	if not slot.install_module(module):
		return false

	_apply_visual_module(module, slot_index)
	_on_module_installed_vfx(module, slot_index)
	EventBus.core_upgraded.emit(slot_index, module.id)
	SynergyManager.check_synergies()
	return true


## Validates that a module can be installed into a slot (index, compatibility, uniqueness, emptiness).
func can_install_module(module: CoreModuleData, slot_index: int) -> bool:
	if module == null:
		return false

	var slot: CoreModuleSlot = get_slot(slot_index)
	if slot == null:
		return false
	if slot.current_module != null:
		return false
	if not slot.can_accept_module(module):
		return false

	if module.is_unique and _has_module_id_installed(module.id):
		return false

	return true


## Removes the module from a slot. Returns the removed module, or null.
func remove_module_from_slot(slot_index: int) -> CoreModuleData:
	var slot: CoreModuleSlot = get_slot(slot_index)
	if slot == null:
		return null

	var removed: CoreModuleData = slot.remove_module()
	if removed != null:
		_remove_visual_module(removed)
		EventBus.module_removed.emit(slot_index, removed.id)
		SynergyManager.check_synergies()

	return removed


## Replaces a module in a slot (remove old if present, then install new).
func replace_module(slot_index: int, new_module: CoreModuleData) -> bool:
	if new_module == null:
		return false

	var slot: CoreModuleSlot = get_slot(slot_index)
	if slot == null:
		return false

	# Uniqueness check must ignore the module already in this slot.
	if new_module.is_unique and _has_module_id_installed(new_module.id, slot_index):
		return false
	if not slot.can_accept_module(new_module):
		return false

	var old_module: CoreModuleData = null
	if slot.current_module != null:
		old_module = slot.remove_module()
		if old_module != null:
			_remove_visual_module(old_module)
			EventBus.module_removed.emit(slot_index, old_module.id)
			SynergyManager.check_synergies()

	# Slot is empty now; install must succeed.
	var ok: bool = slot.install_module(new_module)
	if not ok:
		# Best-effort rollback.
		if old_module != null:
			slot.install_module(old_module)
			_apply_visual_module(old_module)
			EventBus.core_upgraded.emit(slot_index, old_module.id)
		SynergyManager.check_synergies()
		return false

	_apply_visual_module(new_module, slot_index)
	EventBus.core_upgraded.emit(slot_index, new_module.id)
	SynergyManager.check_synergies()
	return true


## Returns all currently installed modules across slots.
func get_all_active_modules() -> Array[CoreModuleData]:
	var active: Array[CoreModuleData] = []
	active.resize(0)

	for slot: CoreModuleSlot in slots:
		if slot == null:
			continue
		if slot.current_module != null:
			active.append(slot.current_module)

	return active


func _build_visual_prefab_lookup() -> void:
	_visual_prefab_by_id.clear()

	for prefab_scene: PackedScene in visual_module_prefabs:
		if prefab_scene == null:
			continue

		var temp: Node = prefab_scene.instantiate()
		if not temp is CoreVisualModule:
			push_warning(
				"CoreTower: visual_module_prefabs entry root must be CoreVisualModule (%s)."
				% prefab_scene.resource_path
			)
			temp.queue_free()
			continue

		var visual_prefab: CoreVisualModule = temp as CoreVisualModule
		if visual_prefab.module_id == &"":
			push_warning(
				"CoreTower: CoreVisualModule prefab missing module_id (%s)."
				% prefab_scene.resource_path
			)
			temp.queue_free()
			continue

		_visual_prefab_by_id[visual_prefab.module_id] = prefab_scene
		temp.queue_free()


func _apply_visual_module(module: CoreModuleData, slot_index: int = -1) -> void:
	if module == null or module.id == &"":
		return

	var visual: CoreVisualModule = _get_or_create_visual_module(module.id)
	if visual == null:
		return

	if slot_index >= 0:
		visual.position = _get_slot_visual_offset(slot_index)

	visual.activate(module)
	_visual_modules[module.id] = visual


func _get_slot_visual_offset(slot_index: int) -> Vector2:
	var slot_count: int = maxi(slots.size(), 1)
	var angle: float = TAU * float(slot_index) / float(slot_count) - PI * 0.5
	return Vector2.from_angle(angle) * 58.0


func _ensure_ability_controller() -> void:
	if get_node_or_null("CoreAbilityController") != null:
		return
	var controller: Node = CORE_ABILITY_CONTROLLER_SCRIPT.new()
	controller.name = "CoreAbilityController"
	add_child(controller)


func _remove_visual_module(module: CoreModuleData) -> void:
	if module == null or module.id == &"":
		return

	# Another slot may still hold the same module id (unlikely when is_unique).
	if _has_module_id_installed(module.id):
		return

	if not _visual_modules.has(module.id):
		return

	var visual: CoreVisualModule = _visual_modules[module.id]
	_visual_modules.erase(module.id)

	if visual == null or not is_instance_valid(visual):
		return

	visual.deactivate()
	visual.queue_free()


func _get_or_create_visual_module(module_id: StringName) -> CoreVisualModule:
	if _visual_modules.has(module_id):
		var existing: CoreVisualModule = _visual_modules[module_id]
		if existing != null and is_instance_valid(existing):
			return existing

	if not _visual_prefab_by_id.has(module_id):
		return _create_generic_visual_module(module_id)

	var prefab_scene: PackedScene = _visual_prefab_by_id[module_id]
	var node: Node = prefab_scene.instantiate()
	if not node is CoreVisualModule:
		push_warning("CoreTower: visual prefab root must be CoreVisualModule (module_id=%s)." % module_id)
		node.queue_free()
		return null

	var visual: CoreVisualModule = node as CoreVisualModule
	visual_container.add_child(visual)
	return visual


func _create_generic_visual_module(module_id: StringName) -> CoreVisualModule:
	if GENERIC_MODULE_VISUAL == null:
		push_warning("CoreTower: generic module visual scene missing for '%s'." % module_id)
		return null

	var node: Node = GENERIC_MODULE_VISUAL.instantiate()
	if not node is CoreVisualModule:
		push_warning("CoreTower: generic visual prefab must be CoreVisualModule.")
		if node != null:
			node.queue_free()
		return null

	var visual: CoreVisualModule = node as CoreVisualModule
	visual.module_id = module_id
	visual_container.add_child(visual)
	return visual


func _create_slots() -> void:
	slots.clear()
	var slot_count: int = maxi(max_slots, 0)

	for index: int in slot_count:
		var slot: CoreModuleSlot = CoreModuleSlot.new()
		slot.name = "CoreModuleSlot_%d" % index
		slot.slot_type = _get_default_slot_type(index)
		add_child(slot)
		slots.append(slot)


func _get_default_slot_type(index: int) -> StringName:
	if index >= 0 and index < DEFAULT_SLOT_TYPES.size():
		return DEFAULT_SLOT_TYPES[index]
	return &"UTILITY"


func _has_module_id_installed(module_id: StringName, ignore_slot_index: int = -1) -> bool:
	if module_id == &"":
		return false

	for i: int in slots.size():
		if i == ignore_slot_index:
			continue
		var slot: CoreModuleSlot = slots[i]
		if slot == null or slot.current_module == null:
			continue
		if slot.current_module.id == module_id:
			return true

	return false


## Applies damage to the Core, emits global events, and triggers game over at 0 HP.
func take_damage(amount: int) -> void:
	if _is_destroyed or amount <= 0:
		return

	var final_damage: int = _get_mitigated_damage(amount)
	current_hp = maxi(current_hp - final_damage, 0)
	_on_core_damaged_vfx(final_damage)
	EventBus.core_damaged.emit(current_hp, max_hp, final_damage)

	if current_hp <= 0:
		_handle_destroyed()


func _handle_destroyed() -> void:
	if _is_destroyed:
		return

	_is_destroyed = true
	_core_attack_timer.stop()
	AudioManager.stop_loop_sfx(&"core_low_hp")
	if _attack_range_indicator != null:
		_attack_range_indicator.set_indicator_visible(false)
	EventBus.core_destroyed.emit()
	GameManager.end_run(&"core_destroyed")


func _setup_core_attack_timer() -> void:
	_core_attack_timer.timeout.connect(_on_core_attack_timer_timeout)


func _cache_base_combat_stats() -> void:
	_base_attack_speed = attack_speed
	_base_attack_damage = attack_damage
	_base_max_hp = max_hp


## Re-reads stats from ModifierManager (modules, run upgrades, skills).
func refresh_combat_stats() -> void:
	_refresh_combat_stats()


func _refresh_combat_stats() -> void:
	attack_damage = _get_effective_attack_damage()
	attack_speed = ModifierManager.get_modified_attack_interval(
		_base_attack_speed,
		STAT_CORE_ATTACK_SPEED,
	)

	var new_max_hp: int = maxi(
		int(ModifierManager.get_modified_stat(float(_base_max_hp), STAT_CORE_MAX_HP)),
		1,
	)
	if new_max_hp != max_hp:
		var hp_ratio: float = float(current_hp) / float(maxi(max_hp, 1))
		max_hp = new_max_hp
		current_hp = clampi(int(round(float(max_hp) * hp_ratio)), 0, max_hp)

	if not _is_destroyed:
		_start_core_attack_timer()


func get_base_attack_damage() -> int:
	return _base_attack_damage


func get_base_attack_speed() -> float:
	return _base_attack_speed


func get_base_max_hp() -> int:
	return _base_max_hp


## Preview incoming damage after defense modifiers (for debug UI / logs).
func preview_mitigated_damage(incoming_damage: int) -> int:
	return _get_mitigated_damage(incoming_damage)


func _get_effective_attack_damage() -> int:
	var modified: float = ModifierManager.get_modified_stat(
		float(_base_attack_damage),
		STAT_CORE_DAMAGE,
	)
	return maxi(1, int(round(modified)))


func _get_mitigated_damage(incoming_damage: int) -> int:
	var defense_mult: float = maxf(ModifierManager.get_stat_multiplier(STAT_CORE_DEFENSE), 0.01)
	var flat_mitigation: float = ModifierManager.get_stat_additive(STAT_CORE_DEFENSE)
	var mitigated: float = float(incoming_damage) / defense_mult - flat_mitigation
	return maxi(1, int(round(mitigated)))


func _start_core_attack_timer() -> void:
	_core_attack_timer.wait_time = attack_speed
	_core_attack_timer.start()


func _on_core_attack_timer_timeout() -> void:
	if _is_destroyed:
		return

	var target: Node2D = _find_nearest_enemy_for_core()
	if target == null:
		return

	var direction: Vector2 = target.global_position - global_position
	_shoot_core_projectile(direction, target)


## Returns the closest active enemy in group "enemy", or null.
func _find_nearest_enemy_for_core() -> Node2D:
	var nearest_enemy: Node2D = null
	var nearest_distance_squared: float = INF
	var max_range_squared: float = get_attack_range() * get_attack_range()

	var enemies: Array[Node] = get_tree().get_nodes_in_group("enemy")
	for node: Node in enemies:
		if not node is Node2D:
			continue
		if not is_instance_valid(node):
			continue

		var enemy: Node2D = node as Node2D
		# Duck-type check avoids class_name cycle: CoreTower <-> BasicEnemy.
		if enemy.has_method(&"is_active") and not enemy.call(&"is_active"):
			continue

		var distance_squared: float = global_position.distance_squared_to(enemy.global_position)
		if distance_squared > max_range_squared:
			continue
		if distance_squared < nearest_distance_squared:
			nearest_distance_squared = distance_squared
			nearest_enemy = enemy

	return nearest_enemy


func _refresh_attack_range_indicator() -> void:
	if _attack_range_indicator == null:
		return
	_attack_range_indicator.set_radius(get_attack_range())
	_attack_range_indicator.set_indicator_visible(not _is_destroyed)


## Spawns a pooled projectile toward [param direction] (homing on [param target]).
func _shoot_core_projectile(direction: Vector2, target: Node2D) -> void:
	if direction.length_squared() <= 0.0:
		return

	var setup: Callable = func(node: Node) -> void:
		var bolt: BasicProjectile = node as BasicProjectile
		if bolt == null:
			return
		bolt.configure(projectile_data, direction, _get_effective_attack_damage(), target)

	ObjectPoolManager.spawn(projectile_scene, global_position, setup)
	AudioManager.play_sfx(&"core_shot", randf_range(0.96, 1.04))


func _on_core_damaged_vfx(damage: int) -> void:
	VfxSpawner.spawn_damage_number(
		global_position,
		damage,
		DamageNumber.KIND_DAMAGE_TO_CORE,
	)
	VfxSpawner.spawn_hit_effect(global_position, HitEffect.TYPE_CORE_IMPACT)
	ScreenShake.shake(7.0, 0.32, ScreenShake.SHAKE_HEAVY)

	var hp_ratio: float = float(current_hp) / float(maxi(max_hp, 1))
	if hp_ratio > 0.0 and hp_ratio <= 0.25:
		VfxSpawner.trigger_low_hp_flash()
	_update_core_low_hp_audio(hp_ratio)

	AudioManager.play_sfx(&"core_damaged", randf_range(0.95, 1.05), -2.0)


func _update_core_low_hp_audio(hp_ratio: float) -> void:
	if _is_destroyed:
		AudioManager.stop_loop_sfx(&"core_low_hp")
		return
	if hp_ratio > 0.0 and hp_ratio <= 0.25:
		AudioManager.start_loop_sfx(&"core_low_hp", 1.0, -8.0)
	else:
		AudioManager.stop_loop_sfx(&"core_low_hp")


func _on_module_installed_vfx(module: CoreModuleData, slot_index: int) -> void:
	var slot_count: int = maxi(slots.size(), 1)
	var angle: float = TAU * float(slot_index) / float(slot_count)
	var effect_pos: Vector2 = global_position + Vector2.from_angle(angle - PI * 0.5) * 56.0

	VfxSpawner.spawn_module_install_effect(effect_pos)
	if visual_container != null:
		var pulse: Tween = create_tween()
		pulse.tween_property(visual_container, "scale", Vector2(1.08, 1.08), 0.12)
		pulse.tween_property(visual_container, "scale", Vector2.ONE, 0.2)

	if module != null and module.rarity == &"LEGENDARY":
		AudioManager.play_sfx(&"legendary_module", randf_range(0.98, 1.02))
		ScreenShake.shake(5.0, 0.25, ScreenShake.SHAKE_MEDIUM)
	else:
		AudioManager.play_sfx(&"module_installed", randf_range(0.96, 1.04))
