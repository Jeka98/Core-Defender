extends Node

## Spawns pooled VFX and screen feedback (damage numbers, hits, flashes).


const DAMAGE_NUMBER_SCENE: PackedScene = preload("res://entities/vfx/damage_number.tscn")
const HIT_EFFECT_SCENE: PackedScene = preload("res://entities/vfx/hit_effect.tscn")

const SCREEN_FLASH_SCENE: PackedScene = preload("res://ui/vfx/screen_flash.tscn")

var _screen_flash: ScreenFlash = null


func _ready() -> void:
	call_deferred(&"_ensure_screen_flash")


func prewarm_pools() -> void:
	ObjectPoolManager.prewarm(DAMAGE_NUMBER_SCENE, 24)
	ObjectPoolManager.prewarm(HIT_EFFECT_SCENE, 20)


func spawn_damage_number(
	world_position: Vector2,
	amount: int,
	kind: StringName = DamageNumber.KIND_DAMAGE_TO_ENEMY,
	jitter: Vector2 = Vector2.ZERO,
) -> void:
	if amount <= 0 and kind != DamageNumber.KIND_HEAL:
		return

	var setup: Callable = func(node: Node) -> void:
		var dmg: DamageNumber = node as DamageNumber
		if dmg != null:
			dmg.configure_with_jitter(amount, kind, jitter)

	ObjectPoolManager.spawn(DAMAGE_NUMBER_SCENE, world_position, setup)


func spawn_hit_effect(world_position: Vector2, effect_type: StringName) -> void:
	var setup: Callable = func(node: Node) -> void:
		var hit: HitEffect = node as HitEffect
		if hit != null:
			hit.configure(effect_type)

	ObjectPoolManager.spawn(HIT_EFFECT_SCENE, world_position, setup)


func spawn_enemy_death_effect(world_position: Vector2, enemy_data: EnemyData = null) -> void:
	var effect_type: StringName = HitEffect.TYPE_DEATH_BLOOD
	if enemy_data != null:
		if enemy_data.enemy_type == &"BOSS" or enemy_data.rarity == &"LEGENDARY":
			effect_type = HitEffect.TYPE_DEATH_ENERGY
		elif enemy_data.enemy_type == &"FAST" or &"energy" in str(enemy_data.tags):
			effect_type = HitEffect.TYPE_DEATH_ENERGY

	spawn_hit_effect(world_position, effect_type)


func spawn_module_install_effect(world_position: Vector2) -> void:
	spawn_hit_effect(world_position, HitEffect.TYPE_MODULE_INSTALL)


func spawn_essence_collect_effect(world_position: Vector2) -> void:
	spawn_hit_effect(world_position, HitEffect.TYPE_ESSENCE_COLLECT)


func trigger_screen_flash(
	color: Color = Color(1.0, 1.0, 1.0, 0.55),
	duration: float = 0.22,
) -> void:
	_ensure_screen_flash()
	if _screen_flash == null:
		return
	_screen_flash.play_flash(color, duration)


func trigger_low_hp_flash() -> void:
	trigger_screen_flash(Color(1.0, 0.92, 0.92, 0.28), 0.18)


func _ensure_screen_flash() -> void:
	if _screen_flash != null and is_instance_valid(_screen_flash):
		return

	var ui_layer: CanvasLayer = _find_ui_layer()
	if ui_layer == null:
		return

	var flash_node: Node = SCREEN_FLASH_SCENE.instantiate()
	ui_layer.add_child(flash_node)
	_screen_flash = flash_node as ScreenFlash


func _find_ui_layer() -> CanvasLayer:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null

	for node: Node in tree.get_nodes_in_group("game_ui_layer"):
		if node is CanvasLayer:
			return node as CanvasLayer

	var current: Node = tree.current_scene
	if current == null:
		return null

	var ui: Node = current.get_node_or_null("UI")
	if ui is CanvasLayer:
		return ui as CanvasLayer

	return null
