extends Node

## Central preload and cache for .tres / .tscn data (Autoload singleton).
## Other scripts must not use hardcoded load("res://...") paths — register and fetch here.


@export_group("Inspector Registration")
## Drag .tres CoreModuleData assets here; indexed by each resource's `id` on _ready.
@export var inspector_core_modules: Array[CoreModuleData] = []
## Drag .tres EnemyData assets here.
@export var inspector_enemies: Array[EnemyData] = []
## Drag .tres UpgradeData assets here.
@export var inspector_upgrades: Array[UpgradeData] = []
## Drag .tres HeroSkillData assets here.
@export var inspector_hero_skills: Array[HeroSkillData] = []

@export_group("Optional Directory Scan")
## Resource folders to scan on _ready (e.g. "res://resources/core_modules/").
@export var auto_scan_directories: Array[String] = []
## When true, loads every .tres under auto_scan_directories during _ready.
@export var scan_on_ready: bool = false


var preloaded_modules: Dictionary[StringName, CoreModuleData] = {}
var preloaded_enemies: Dictionary[StringName, EnemyData] = {}
var preloaded_upgrades: Dictionary[StringName, UpgradeData] = {}
var preloaded_hero_skills: Dictionary[StringName, HeroSkillData] = {}
var preloaded_aux_towers: Dictionary[StringName, AuxiliaryTowerData] = {}


const _AUTO_SCAN_DIRS: Array[String] = [
	"res://resources/core_modules/",
	"res://resources/enemies/",
	"res://resources/towers/",
]


func _ready() -> void:
	_register_from_inspector_arrays()
	if scan_on_ready:
		for directory_path: String in auto_scan_directories:
			scan_directory(directory_path)
	else:
		for directory_path: String in _AUTO_SCAN_DIRS:
			scan_directory(directory_path)


# --- Typed accessors (return cached instances) ---


## Returns a preloaded CoreModuleData by id. Fails fast if missing.
func preload_core_module(id: StringName) -> CoreModuleData:
	assert(preloaded_modules.has(id), "CoreModuleData not registered: %s" % id)
	return preloaded_modules[id]


## Returns a preloaded EnemyData by id. Fails fast if missing.
func preload_enemy(id: StringName) -> EnemyData:
	assert(preloaded_enemies.has(id), "EnemyData not registered: %s" % id)
	return preloaded_enemies[id]


## Returns a preloaded UpgradeData by id. Fails fast if missing.
func preload_upgrade(id: StringName) -> UpgradeData:
	assert(preloaded_upgrades.has(id), "UpgradeData not registered: %s" % id)
	return preloaded_upgrades[id]


## Returns a preloaded HeroSkillData by id. Fails fast if missing.
func preload_hero_skill(id: StringName) -> HeroSkillData:
	assert(preloaded_hero_skills.has(id), "HeroSkillData not registered: %s" % id)
	return preloaded_hero_skills[id]


## Returns a preloaded AuxiliaryTowerData by id. Fails fast if missing.
func preload_aux_tower(id: StringName) -> AuxiliaryTowerData:
	assert(preloaded_aux_towers.has(id), "AuxiliaryTowerData not registered: %s" % id)
	return preloaded_aux_towers[id]


# --- Registration ---


## Loads a resource from disk and caches it by type and id.
## Optional resource_id overrides the id taken from the resource's `id` field.
func register_resource(path: String, resource_id: StringName = &"") -> bool:
	if path.is_empty():
		push_error("ResourceManager.register_resource: path is empty.")
		return false

	if not ResourceLoader.exists(path):
		push_error("ResourceManager.register_resource: path does not exist: %s" % path)
		return false

	var loaded: Resource = ResourceLoader.load(path)
	if loaded == null:
		push_error("ResourceManager.register_resource: failed to load: %s" % path)
		return false

	return _cache_resource(loaded, resource_id, false)


## Scans a directory for .tres files and registers each loadable resource (non-recursive).
## Unknown .tres types are skipped silently (e.g. ability blueprints co-located with modules).
func scan_directory(directory_path: String) -> void:
	if not DirAccess.dir_exists_absolute(directory_path):
		push_error("ResourceManager.scan_directory: directory does not exist: %s" % directory_path)
		return

	var files: PackedStringArray = DirAccess.get_files_at(directory_path)
	for file_name: String in files:
		if not file_name.ends_with(".tres"):
			continue
		var path: String = directory_path.path_join(file_name)
		var loaded: Resource = ResourceLoader.load(path)
		if loaded == null:
			push_warning("ResourceManager.scan_directory: failed to load: %s" % path)
			continue
		_cache_resource(loaded, &"", true)


func _register_from_inspector_arrays() -> void:
	for module_data: CoreModuleData in inspector_core_modules:
		if module_data != null:
			_cache_resource(module_data, module_data.id, false)

	for enemy_data: EnemyData in inspector_enemies:
		if enemy_data != null:
			_cache_resource(enemy_data, enemy_data.id, false)

	for upgrade_data: UpgradeData in inspector_upgrades:
		if upgrade_data != null:
			_cache_resource(upgrade_data, upgrade_data.id, false)

	for skill_data: HeroSkillData in inspector_hero_skills:
		if skill_data != null:
			_cache_resource(skill_data, skill_data.id, false)


func _cache_resource(resource: Resource, resource_id: StringName = &"", quiet: bool = false) -> bool:
	if resource is CoreModuleData:
		return _cache_typed(preloaded_modules, resource as CoreModuleData, resource_id)

	if resource is EnemyData:
		return _cache_typed(preloaded_enemies, resource as EnemyData, resource_id)

	if resource is UpgradeData:
		return _cache_typed(preloaded_upgrades, resource as UpgradeData, resource_id)

	if resource is HeroSkillData:
		return _cache_typed(preloaded_hero_skills, resource as HeroSkillData, resource_id)

	if resource is AuxiliaryTowerData:
		return _cache_typed(preloaded_aux_towers, resource as AuxiliaryTowerData, resource_id)

	# Autoload order can run before all global classes are registered — match by script.
	var script: Script = resource.get_script()
	if script != null:
		var global_name: String = script.get_global_name()
		match global_name:
			"CoreModuleData":
				return _cache_typed(preloaded_modules, resource as CoreModuleData, resource_id)
			"EnemyData":
				return _cache_typed(preloaded_enemies, resource as EnemyData, resource_id)
			"UpgradeData":
				return _cache_typed(preloaded_upgrades, resource as UpgradeData, resource_id)
			"HeroSkillData":
				return _cache_typed(preloaded_hero_skills, resource as HeroSkillData, resource_id)
			"AuxiliaryTowerData":
				return _cache_typed(preloaded_aux_towers, resource as AuxiliaryTowerData, resource_id)
			"CoreAbility":
				# Ability .tres live under core_modules/abilities/ — not cached here.
				return false

	if quiet:
		return false

	push_error(
		"ResourceManager: unsupported resource type '%s' (%s)."
		% [resource.get_class(), resource.resource_path]
	)
	return false


func _cache_typed(
	target: Dictionary,
	resource: Resource,
	resource_id: StringName,
) -> bool:
	var resolved_id: StringName = resource_id
	if resolved_id.is_empty() and resource.get("id") != null:
		resolved_id = resource.get("id") as StringName

	if resolved_id.is_empty():
		push_error(
			"ResourceManager: resource '%s' has no id; pass resource_id or set @export id."
			% resource.resource_path
		)
		return false

	if target.has(resolved_id):
		push_warning(
			"ResourceManager: overwriting cached id '%s' (%s)."
			% [resolved_id, resource.resource_path]
		)

	target[resolved_id] = resource
	return true
