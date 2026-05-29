class_name CoreAbility
extends Resource

## Active ability blueprint attached to [CoreModuleData.ability].
## Executed by [CoreAbilityController] on the Core Tower.


enum AbilityType {
	CHAIN_LIGHTNING,
	PULSE_NOVA,
	ESSENCE_BURST,
}

@export var ability_id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""

@export var ability_type: AbilityType = AbilityType.CHAIN_LIGHTNING
@export var cooldown: float = 3.5
@export var range_px: float = 340.0

@export_group("Damage")
@export var damage: int = 10
@export var chain_count: int = 4
@export var chain_radius_px: float = 95.0

@export_group("Nova / Burst")
@export var nova_radius_px: float = 120.0
@export var essence_bonus: int = 3


## Returns true when at least one valid target exists in range.
func can_trigger(core: CoreTower) -> bool:
	if core == null or not is_instance_valid(core):
		return false
	return _find_enemies_in_range(core, range_px).size() > 0


## Runs the ability (called by [CoreAbilityController]).
func execute(core: CoreTower) -> void:
	if core == null:
		return

	match ability_type:
		AbilityType.CHAIN_LIGHTNING:
			_execute_chain_lightning(core)
		AbilityType.PULSE_NOVA:
			_execute_pulse_nova(core)
		AbilityType.ESSENCE_BURST:
			_execute_essence_burst(core)


func _execute_chain_lightning(core: CoreTower) -> void:
	var targets: Array[Node2D] = _find_enemies_in_range(core, range_px)
	if targets.is_empty():
		return

	var origin: Vector2 = core.global_position
	var current: Node2D = targets[0]
	var hit: Array[Node2D] = []

	for _jump: int in chain_count:
		if current == null or not is_instance_valid(current):
			break
		if current in hit:
			break
		hit.append(current)
		_damage_enemy(current, damage)
		VfxSpawner.spawn_hit_effect(current.global_position, HitEffect.TYPE_ENERGY_HIT)
		AudioManager.play_sfx(&"critical_hit", randf_range(0.9, 1.1), -6.0)

		var next: Node2D = _find_chain_next(current, hit, chain_radius_px)
		if next == null:
			break
		origin = current.global_position
		current = next

	VfxSpawner.spawn_hit_effect(origin, HitEffect.TYPE_CRITICAL_HIT)


func _execute_pulse_nova(core: CoreTower) -> void:
	var center: Vector2 = core.global_position
	var radius_sq: float = nova_radius_px * nova_radius_px
	VfxSpawner.spawn_hit_effect(center, HitEffect.TYPE_CORE_IMPACT)
	AudioManager.play_sfx(&"core_shot", randf_range(0.85, 1.0), -4.0)

	for node: Node in core.get_tree().get_nodes_in_group("enemy"):
		if not node is Node2D:
			continue
		var enemy: Node2D = node as Node2D
		if not _is_valid_enemy(enemy):
			continue
		if center.distance_squared_to(enemy.global_position) > radius_sq:
			continue
		_damage_enemy(enemy, damage)
		VfxSpawner.spawn_hit_effect(enemy.global_position, HitEffect.TYPE_ENERGY_HIT)


func _execute_essence_burst(core: CoreTower) -> void:
	GameManager.add_essence(essence_bonus, &"ability_essence_burst")
	VfxSpawner.spawn_hit_effect(core.global_position, HitEffect.TYPE_ESSENCE_COLLECT)
	AudioManager.play_sfx(&"essence_pickup", 1.0, -2.0)


func _find_enemies_in_range(core: CoreTower, radius: float) -> Array[Node2D]:
	var result: Array[Node2D] = []
	var radius_sq: float = radius * radius
	var center: Vector2 = core.global_position

	for node: Node in core.get_tree().get_nodes_in_group("enemy"):
		if not node is Node2D:
			continue
		var enemy: Node2D = node as Node2D
		if not _is_valid_enemy(enemy):
			continue
		if center.distance_squared_to(enemy.global_position) <= radius_sq:
			result.append(enemy)

	result.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return center.distance_squared_to(a.global_position) < center.distance_squared_to(b.global_position)
	)
	return result


func _find_chain_next(from_enemy: Node2D, already_hit: Array[Node2D], radius: float) -> Node2D:
	var best: Node2D = null
	var best_dist_sq: float = radius * radius
	var origin: Vector2 = from_enemy.global_position

	for node: Node in from_enemy.get_tree().get_nodes_in_group("enemy"):
		if not node is Node2D:
			continue
		var enemy: Node2D = node as Node2D
		if enemy in already_hit or not _is_valid_enemy(enemy):
			continue
		var dist_sq: float = origin.distance_squared_to(enemy.global_position)
		if dist_sq <= best_dist_sq:
			best_dist_sq = dist_sq
			best = enemy

	return best


func _damage_enemy(enemy: Node2D, amount: int) -> void:
	if enemy.has_method("take_damage"):
		enemy.call("take_damage", amount, false)


func _is_valid_enemy(enemy: Node2D) -> bool:
	if enemy == null or not is_instance_valid(enemy):
		return false
	if not enemy.is_in_group("enemy"):
		return false
	if enemy.has_method(&"is_active"):
		return enemy.call(&"is_active")
	return true
