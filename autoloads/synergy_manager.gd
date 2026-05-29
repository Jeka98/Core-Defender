extends Node

## Detects active module synergies and applies/removes bonuses through ModifierManager.
## Catalog is data-driven: add [SynergyData] .tres files and register them in [_DEFAULT_SYNERGY_PATHS].


const SYNERGY_MODIFIER_PREFIX: String = "synergy_"

const _DEFAULT_SYNERGY_PATHS: Array[String] = [
	"res://resources/synergies/synergy_tesla_overload.tres",
	"res://resources/synergies/synergy_defensive_network.tres",
	"res://resources/synergies/synergy_frost_conduct.tres",
	"res://resources/synergies/synergy_plasma_storm.tres",
	"res://resources/synergies/synergy_essence_cascade.tres",
	"res://resources/synergies/synergy_offense_volley.tres",
	"res://resources/synergies/synergy_economy_greed.tres",
	"res://resources/synergies/synergy_legendary_resonance.tres",
]


var _catalog: Array[SynergyData] = []
var _active_synergy_ids: Dictionary = {}


func _ready() -> void:
	_catalog = _load_catalog()
	EventBus.run_started.connect(_on_run_started)


## Re-evaluates synergies from installed Core modules; applies or removes bonuses as needed.
func check_synergies() -> void:
	if not is_inside_tree():
		return

	var modules: Array[CoreModuleData] = _get_active_modules()
	var tag_counts: Dictionary = _count_tags(modules)
	var category_counts: Dictionary = _count_categories(modules)

	var should_be_active: Dictionary = {}
	for synergy: SynergyData in _catalog:
		if synergy == null or synergy.synergy_id == &"":
			continue
		var match_count: int = _count_matching_modules(synergy, modules, tag_counts, category_counts)
		should_be_active[synergy.synergy_id] = match_count >= synergy.min_module_count

	for synergy: SynergyData in _catalog:
		if synergy == null or synergy.synergy_id == &"":
			continue

		var synergy_id: StringName = synergy.synergy_id
		var want_active: bool = should_be_active.get(synergy_id, false) as bool
		var is_active: bool = _active_synergy_ids.has(synergy_id)

		if want_active and not is_active:
			_activate_synergy(synergy)
		elif not want_active and is_active:
			_deactivate_synergy(synergy_id)

	_refresh_combat_stats()


func is_synergy_active(synergy_id: StringName) -> bool:
	return _active_synergy_ids.has(synergy_id)


func get_active_synergy_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for key: StringName in _active_synergy_ids.keys():
		ids.append(key)
	return ids


func _activate_synergy(synergy: SynergyData) -> void:
	_active_synergy_ids[synergy.synergy_id] = true
	ModifierManager.register_module_modifiers(
		_modifier_source_id(synergy.synergy_id),
		_get_scaled_synergy_modifiers(synergy),
		false,
	)
	EventBus.synergy_activated.emit(synergy.synergy_id)


func _get_scaled_synergy_modifiers(synergy: SynergyData) -> Array[StatModifier]:
	var power_scale: float = MetaProgressionManager.get_synergy_power_multiplier()
	var scaled: Array[StatModifier] = []

	for modifier: StatModifier in synergy.bonus_modifiers:
		if modifier == null:
			continue
		var copy: StatModifier = modifier.duplicate() as StatModifier
		if copy.is_percentage:
			copy.value *= power_scale
		else:
			copy.value *= power_scale
		scaled.append(copy)
	return scaled


func _deactivate_synergy(synergy_id: StringName) -> void:
	_active_synergy_ids.erase(synergy_id)
	ModifierManager.unregister_module_modifiers(_modifier_source_id(synergy_id), false)
	EventBus.synergy_deactivated.emit(synergy_id)


func _on_run_started() -> void:
	_clear_all_synergy_modifiers()
	call_deferred(&"check_synergies")


func _clear_all_synergy_modifiers() -> void:
	for synergy_id: StringName in _active_synergy_ids.keys():
		ModifierManager.unregister_module_modifiers(_modifier_source_id(synergy_id), false)
	_active_synergy_ids.clear()


func _modifier_source_id(synergy_id: StringName) -> StringName:
	return StringName("%s%s" % [SYNERGY_MODIFIER_PREFIX, synergy_id])


func _load_catalog() -> Array[SynergyData]:
	var loaded: Array[SynergyData] = []
	for path: String in _DEFAULT_SYNERGY_PATHS:
		var resource: Resource = load(path) as Resource
		if resource is SynergyData:
			loaded.append(resource as SynergyData)
	return loaded


func _get_active_modules() -> Array[CoreModuleData]:
	var core: CoreTower = _get_core_tower()
	if core == null:
		return []
	return core.get_all_active_modules()


func _get_core_tower() -> CoreTower:
	var node: Node = get_tree().get_first_node_in_group("core_tower")
	if node is CoreTower:
		return node as CoreTower
	return null


func _count_tags(modules: Array[CoreModuleData]) -> Dictionary:
	var counts: Dictionary = {}
	for module: CoreModuleData in modules:
		if module == null:
			continue
		for tag: StringName in module.tags:
			counts[tag] = int(counts.get(tag, 0)) + 1
	return counts


func _count_categories(modules: Array[CoreModuleData]) -> Dictionary:
	var counts: Dictionary = {}
	for module: CoreModuleData in modules:
		if module == null:
			continue
		var category: StringName = module.category
		counts[category] = int(counts.get(category, 0)) + 1
	return counts


func _count_matching_modules(
	synergy: SynergyData,
	modules: Array[CoreModuleData],
	tag_counts: Dictionary,
	category_counts: Dictionary,
) -> int:
	if not synergy.required_tags.is_empty():
		var best_tag_count: int = 0
		for tag: StringName in synergy.required_tags:
			best_tag_count = maxi(best_tag_count, int(tag_counts.get(tag, 0)))
		return best_tag_count

	if synergy.required_category != &"":
		return int(category_counts.get(synergy.required_category, 0))

	return modules.size()


func _refresh_combat_stats() -> void:
	var core: CoreTower = _get_core_tower()
	if core != null:
		core.refresh_combat_stats()

	var hero_node: Node = get_tree().get_first_node_in_group("hero")
	if hero_node != null and hero_node.has_method(&"refresh_combat_stats"):
		hero_node.call(&"refresh_combat_stats")
