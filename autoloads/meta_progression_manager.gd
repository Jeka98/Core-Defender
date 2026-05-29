extends Node

## Between-run meta progression: Aether, unlocks, and leveled permanent upgrades.


signal meta_progression_changed


const SAVE_PATH: String = "user://meta_progression.tres"
const SAVE_TMP_PATH: String = "user://meta_progression.tmp.tres"
const DEFAULT_TEMPLATE_PATH: String = "res://resources/meta_progression/meta_progression.tres"
const UPGRADE_CATALOG_PATH: String = "res://resources/meta/permanent_upgrade_catalog.tres"
const META_PERMANENT_MODIFIER_SOURCE: StringName = &"meta_permanent"


var _data: MetaProgressionData
var _upgrade_catalog: PermanentUpgradeCatalog


func _ready() -> void:
	_upgrade_catalog = load(UPGRADE_CATALOG_PATH) as PermanentUpgradeCatalog
	load_progress()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save_progress()


var meta_currency: int:
	get:
		return _data.meta_currency if _data != null else 0


func get_upgrade_catalog() -> PermanentUpgradeCatalog:
	return _upgrade_catalog


func get_upgrade_data(upgrade_id: StringName) -> PermanentUpgradeData:
	if _upgrade_catalog == null:
		return null
	return _upgrade_catalog.get_upgrade(upgrade_id)


func get_upgrade_level(upgrade_id: StringName) -> int:
	if _data == null or upgrade_id == &"":
		return 0
	return int(_data.purchased_upgrade_levels.get(String(upgrade_id), 0))


func get_upgrade_cost(upgrade: PermanentUpgradeData, current_level: int = -1) -> int:
	if upgrade == null:
		return 0
	if current_level < 0:
		current_level = get_upgrade_level(upgrade.upgrade_id)
	return upgrade.get_cost_for_level(current_level)


func purchase_upgrade(upgrade_id: StringName) -> bool:
	var upgrade: PermanentUpgradeData = get_upgrade_data(upgrade_id)
	if upgrade == null or _data == null:
		return false

	var level: int = get_upgrade_level(upgrade_id)
	if upgrade.is_maxed_at_level(level):
		return false

	var cost: int = get_upgrade_cost(upgrade, level)
	if not try_spend_meta_currency(cost):
		return false

	_data.purchased_upgrade_levels[String(upgrade_id)] = level + 1
	save_progress()
	meta_progression_changed.emit()
	return true


## Multiplier for percentage-based stats (1.0 = no bonus). Flat stats use [method get_total_additive].
func get_total_multiplier(stat_name: StringName) -> float:
	return 1.0 + get_total_percent_sum(stat_name) / 100.0


func get_total_additive(stat_name: StringName) -> float:
	if _upgrade_catalog == null or _data == null:
		return 0.0

	var total: float = 0.0
	for upgrade: PermanentUpgradeData in _upgrade_catalog.upgrades:
		if upgrade == null or upgrade.stat_name != stat_name:
			continue
		if upgrade.is_percentage:
			continue
		var level: int = get_upgrade_level(upgrade.upgrade_id)
		total += upgrade.get_total_effect_at_level(level)
	return total


func get_total_percent_sum(stat_name: StringName) -> float:
	if _upgrade_catalog == null or _data == null:
		return 0.0

	var total: float = 0.0
	for upgrade: PermanentUpgradeData in _upgrade_catalog.upgrades:
		if upgrade == null or upgrade.stat_name != stat_name:
			continue
		if not upgrade.is_percentage:
			continue
		var level: int = get_upgrade_level(upgrade.upgrade_id)
		total += upgrade.get_total_effect_at_level(level)
	return total


func apply_permanent_upgrades_to_modifier_manager() -> void:
	var modifiers: Array[StatModifier] = build_permanent_stat_modifiers()
	ModifierManager.register_module_modifiers(META_PERMANENT_MODIFIER_SOURCE, modifiers, false)


func build_permanent_stat_modifiers() -> Array[StatModifier]:
	var modifiers: Array[StatModifier] = []
	if _upgrade_catalog == null:
		return modifiers

	for upgrade: PermanentUpgradeData in _upgrade_catalog.upgrades:
		if upgrade == null or upgrade.stat_name == &"synergy_power":
			continue
		if upgrade.stat_name == &"aether_earned":
			continue
		var level: int = get_upgrade_level(upgrade.upgrade_id)
		if level <= 0:
			continue
		modifiers.append(upgrade.build_stat_modifier_for_level(level))
	return modifiers


func get_synergy_power_multiplier() -> float:
	return get_total_multiplier(&"synergy_power")


func load_progress() -> void:
	if _try_load_save_file(SAVE_PATH):
		_migrate_legacy_permanent_unlocks()
		return
	if _try_load_save_file(SAVE_TMP_PATH):
		push_warning("MetaProgressionManager: recovered save from .tmp file.")
		_migrate_legacy_permanent_unlocks()
		save_progress()
		return

	_data = _create_from_default_template()
	save_progress()
	meta_progression_changed.emit()


func save_progress() -> void:
	if _data == null:
		return

	var err: Error = ResourceSaver.save(_data, SAVE_TMP_PATH)
	if err != OK:
		push_error("MetaProgressionManager.save_progress (tmp) failed: %s" % error_string(err))
		return

	var dir: DirAccess = DirAccess.open("user://")
	if dir == null:
		push_error("MetaProgressionManager: cannot open user:// for save.")
		return

	if dir.file_exists("meta_progression.tres"):
		dir.remove("meta_progression.tres")
	var rename_err: Error = dir.rename("meta_progression.tmp.tres", "meta_progression.tres")
	if rename_err != OK:
		push_error("MetaProgressionManager.save_progress (rename) failed: %s" % rename_err)


func add_meta_currency(amount: int, auto_save: bool = true) -> void:
	if amount <= 0 or _data == null:
		return
	_data.meta_currency += amount
	if auto_save:
		save_progress()
	meta_progression_changed.emit()


func try_spend_meta_currency(amount: int) -> bool:
	if amount <= 0 or _data == null:
		return false
	if _data.meta_currency < amount:
		return false
	_data.meta_currency -= amount
	save_progress()
	meta_progression_changed.emit()
	return true


func unlock_module(module_id: StringName, auto_save: bool = true) -> bool:
	if module_id == &"" or _data == null:
		return false
	if is_module_unlocked(module_id):
		return false
	_data.unlocked_modules.append(module_id)
	if auto_save:
		save_progress()
	meta_progression_changed.emit()
	return true


func is_module_unlocked(module_id: StringName) -> bool:
	if _data == null or module_id == &"":
		return false
	return module_id in _data.unlocked_modules


func get_unlocked_modules() -> Array[StringName]:
	if _data == null:
		return []
	return _data.unlocked_modules.duplicate()


func unlock_aux_tower(tower_id: StringName, auto_save: bool = true) -> bool:
	if tower_id == &"" or _data == null:
		return false
	if is_aux_tower_unlocked(tower_id):
		return false
	_data.unlocked_aux_towers.append(tower_id)
	if auto_save:
		save_progress()
	meta_progression_changed.emit()
	return true


func is_aux_tower_unlocked(tower_id: StringName) -> bool:
	if _data == null or tower_id == &"":
		return false
	if tower_id == &"test_basic_aux":
		tower_id = &"basic_aux"
	return tower_id in _data.unlocked_aux_towers


func try_purchase_shop_entry(entry: MetaShopEntry) -> bool:
	if entry == null or _data == null:
		return false
	if is_shop_entry_owned(entry):
		return false
	if not try_spend_meta_currency(entry.cost):
		return false

	match entry.category:
		MetaShopEntry.Category.CORE_MODULE:
			unlock_module(entry.unlock_id, false)
		MetaShopEntry.Category.AUX_TOWER:
			unlock_aux_tower(entry.unlock_id, false)

	save_progress()
	meta_progression_changed.emit()
	return true


func is_shop_entry_owned(entry: MetaShopEntry) -> bool:
	if entry == null:
		return true
	match entry.category:
		MetaShopEntry.Category.CORE_MODULE:
			return is_module_unlocked(entry.unlock_id)
		MetaShopEntry.Category.AUX_TOWER:
			return is_aux_tower_unlocked(entry.unlock_id)
		MetaShopEntry.Category.PERMANENT_UPGRADE:
			return get_upgrade_level(entry.unlock_id) > 0
	return true


func debug_unlock_random_module(candidate_ids: Array[StringName]) -> StringName:
	if candidate_ids.is_empty() or _data == null:
		return &""
	var locked: Array[StringName] = []
	for module_id: StringName in candidate_ids:
		if module_id != &"" and not is_module_unlocked(module_id):
			locked.append(module_id)
	if locked.is_empty():
		return &""
	var picked: StringName = locked[randi() % locked.size()]
	unlock_module(picked)
	return picked


func _migrate_legacy_permanent_unlocks() -> void:
	if _data == null:
		return
	for legacy_id: StringName in _data.unlocked_permanent_upgrades:
		var key: String = String(legacy_id)
		if not _data.purchased_upgrade_levels.has(key):
			_data.purchased_upgrade_levels[key] = 1
	_data.unlocked_permanent_upgrades.clear()


func _try_load_save_file(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var loaded: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	if loaded is MetaProgressionData:
		_data = (loaded as MetaProgressionData).duplicate(true) as MetaProgressionData
		return true
	return false


func _create_from_default_template() -> MetaProgressionData:
	var template: Resource = load(DEFAULT_TEMPLATE_PATH)
	if template is MetaProgressionData:
		return (template as MetaProgressionData).duplicate(true) as MetaProgressionData
	return MetaProgressionData.new()
