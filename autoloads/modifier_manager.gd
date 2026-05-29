extends Node

## Aggregates global stat modifiers from installed Core modules (cumulative stacking).
## Each module contributes its modifiers; stats are recomputed from the full list.


## module_id → list of [StatModifier] from that installed module.
var _module_modifiers: Dictionary = {}

## Подробные логи в Output при установке/снятии модулей.
const DEBUG_MODIFIER_LOGS: bool = true


func _ready() -> void:
	EventBus.core_upgraded.connect(_on_core_upgraded)
	EventBus.module_removed.connect(_on_module_removed)
	EventBus.run_started.connect(_on_run_started)


## Flat bonus for [param stat_name] — sum of all non-percentage additive modifiers.
func get_stat_additive(stat_name: StringName) -> float:
	if stat_name == &"":
		return 0.0

	var total: float = 0.0
	for module_id: StringName in _module_modifiers.keys():
		var modifiers: Array = _module_modifiers[module_id] as Array
		for modifier: Variant in modifiers:
			if not modifier is StatModifier:
				continue
			var mod: StatModifier = modifier as StatModifier
			if mod.stat_name != stat_name:
				continue
			if mod.is_percentage:
				continue
			if not mod.is_additive:
				continue
			total += mod.value

	return total


## Combined multiplier — non-percentage multiplicative product × (1 + sum of all % / 100).
func get_stat_multiplier(stat_name: StringName) -> float:
	if stat_name == &"":
		return 1.0

	var percent_sum: float = 0.0
	var flat_product: float = 1.0

	for module_id: StringName in _module_modifiers.keys():
		var modifiers: Array = _module_modifiers[module_id] as Array
		for modifier: Variant in modifiers:
			if not modifier is StatModifier:
				continue
			var mod: StatModifier = modifier as StatModifier
			if mod.stat_name != stat_name:
				continue

			if mod.is_percentage:
				percent_sum += mod.value / 100.0
			elif not mod.is_additive:
				flat_product *= mod.value

	return flat_product * (1.0 + percent_sum)


## Final stat from blueprint base: (base + additive) * multiplier.
func get_modified_stat(base_value: float, stat_name: StringName) -> float:
	return (base_value + get_stat_additive(stat_name)) * get_stat_multiplier(stat_name)


## Fire interval (seconds) — higher attack-speed % = shorter wait (faster attacks).
func get_modified_attack_interval(base_interval: float, stat_name: StringName) -> float:
	var mult: float = maxf(get_stat_multiplier(stat_name), 0.01)
	var flat_reduction: float = get_stat_additive(stat_name)
	return maxf((base_interval - flat_reduction) / mult, 0.05)


## Registers all modifiers from one installed module (replaces entry for [param module_id]).
func register_module_modifiers(
	module_id: StringName,
	modifiers: Array[StatModifier],
	emit_report: bool = true,
) -> void:
	if module_id == &"":
		return

	var stored: Array[StatModifier] = []
	for modifier: StatModifier in modifiers:
		if modifier != null:
			stored.append(modifier)

	_module_modifiers[module_id] = stored

	if DEBUG_MODIFIER_LOGS:
		print(
			"[ModifierManager] +модуль '%s' (%d модификаторов). Активные id: %s"
			% [module_id, stored.size(), str(_module_modifiers.keys())]
		)
		if emit_report:
			call_deferred(&"log_full_combat_report")


## Removes every modifier belonging to [param module_id].
func unregister_module_modifiers(module_id: StringName, emit_report: bool = true) -> void:
	if module_id == &"":
		return
	if not _module_modifiers.has(module_id):
		return

	_module_modifiers.erase(module_id)

	if DEBUG_MODIFIER_LOGS:
		print(
			"[ModifierManager] -модуль '%s'. Активные id: %s"
			% [module_id, str(_module_modifiers.keys())]
		)
		if emit_report:
			call_deferred(&"log_full_combat_report")


## Returns modifiers registered under [param source_id] (module id, skill_*, upgrade_*, synergy_*).
func get_modifiers_for_source(source_id: StringName) -> Array[StatModifier]:
	if source_id == &"" or not _module_modifiers.has(source_id):
		return []

	var result: Array[StatModifier] = []
	for modifier: Variant in _module_modifiers[source_id] as Array:
		if modifier is StatModifier:
			result.append(modifier as StatModifier)
	return result


## Returns ModifierManager keys for run-wide skill/upgrade picks (skill_*, upgrade_*).
func get_run_bonus_source_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for key: StringName in _module_modifiers.keys():
		var key_text: String = String(key)
		if key_text.begins_with("skill_") or key_text.begins_with("upgrade_"):
			ids.append(key)
	return ids


## Clears all stacked modifiers (new run / reset).
func clear_all_modifiers() -> void:
	_module_modifiers.clear()
	if DEBUG_MODIFIER_LOGS:
		print("[ModifierManager] все модификаторы сброшены.")
		call_deferred(&"log_full_combat_report")


## Полный отчёт по Core и Hero в Output (после пересчёта статов на сущностях).
func log_full_combat_report() -> void:
	if not DEBUG_MODIFIER_LOGS:
		return

	print("")
	print("========== БОЕВЫЕ СТАТЫ (Core + Hero) ==========")
	print("Активные модули: %s" % str(_module_modifiers.keys()))
	_print_modifier_contributions()

	var core: CoreTower = _get_core_tower()
	if core != null:
		_print_core_tower_stats(core)
	else:
		print("[Core] башня не найдена")

	var hero: Hero = _get_hero()
	if hero != null:
		_print_hero_stats(hero)
	else:
		print("[Hero] герой не найден")

	print("================================================")
	print("")


func _print_modifier_contributions() -> void:
	if _module_modifiers.is_empty():
		print("  (нет активных модификаторов)")
		return

	for module_id: StringName in _module_modifiers.keys():
		var modifiers: Array = _module_modifiers[module_id] as Array
		var parts: PackedStringArray = PackedStringArray()
		for modifier: Variant in modifiers:
			if not modifier is StatModifier:
				continue
			var mod: StatModifier = modifier as StatModifier
			var chunk: String = _format_modifier_chunk(mod)
			if not chunk.is_empty():
				parts.append(chunk)
		print("  • %s: %s" % [module_id, ", ".join(parts)])


func _format_modifier_chunk(mod: StatModifier) -> String:
	if mod.is_percentage:
		return "%s +%.0f%%" % [mod.stat_name, mod.value]
	if mod.is_additive:
		return "%s +%.0f" % [mod.stat_name, mod.value]
	return "%s ×%.2f" % [mod.stat_name, mod.value]


func _print_core_tower_stats(core: CoreTower) -> void:
	print("--- CORE TOWER ---")
	_print_scaled_stat_line(
		"Урон выстрела (core_damage)",
		float(core.get_base_attack_damage()),
		&"core_damage",
		false,
		float(core.attack_damage),
	)
	_print_interval_stat_line(
		"Интервал атаки (core_attack_speed)",
		core.get_base_attack_speed(),
		&"core_attack_speed",
		core.attack_speed,
	)
	_print_scaled_stat_line(
		"Макс. HP (core_max_hp)",
		float(core.get_base_max_hp()),
		&"core_max_hp",
		false,
		float(core.max_hp),
	)
	print("  Текущее HP: %d / %d" % [core.current_hp, core.max_hp])
	_print_defense_line(core)


func _print_hero_stats(hero: Hero) -> void:
	print("--- HERO ---")
	_print_scaled_stat_line(
		"Урон выстрела (hero_damage)",
		float(hero.get_base_attack_damage()),
		&"hero_damage",
		false,
		float(hero.attack_damage),
	)
	_print_interval_stat_line(
		"Интервал атаки (hero_attack_speed)",
		hero.get_base_attack_speed(),
		&"hero_attack_speed",
		hero.attack_speed,
	)
	print("  Скорость бега (move_speed): %.0f  [без модулей]" % hero.move_speed)
	print("  Текущее HP: %d / %d" % [hero.current_hp, hero.max_hp])


func _print_scaled_stat_line(
	label: String,
	base: float,
	stat_name: StringName,
	_is_interval: bool,
	final_runtime: float,
) -> void:
	var flat_bonus: float = get_stat_additive(stat_name)
	var multiplier: float = get_stat_multiplier(stat_name)
	var computed: float = get_modified_stat(base, stat_name)
	print(
		"  %s\n    база=%.1f  +flat=%.1f  ×mult=%.2f  → расчёт=%.1f  | в игре=%.1f"
		% [label, base, flat_bonus, multiplier, computed, final_runtime]
	)


func _print_interval_stat_line(
	label: String,
	base: float,
	stat_name: StringName,
	final_runtime: float,
) -> void:
	var flat_bonus: float = get_stat_additive(stat_name)
	var multiplier: float = get_stat_multiplier(stat_name)
	var computed: float = get_modified_attack_interval(base, stat_name)
	print(
		"  %s\n    база=%.2fс  +flat=%.1f  ×mult=%.2f  → расчёт=%.2fс  | в игре=%.2fс  (меньше=быстрее)"
		% [label, base, flat_bonus, multiplier, computed, final_runtime]
	)


func _print_defense_line(core: CoreTower) -> void:
	var stat_name: StringName = &"core_defense"
	var flat_bonus: float = get_stat_additive(stat_name)
	var multiplier: float = get_stat_multiplier(stat_name)
	var sample_incoming: int = 10
	var mitigated: int = core.preview_mitigated_damage(sample_incoming)
	print(
		"  Защита (core_defense) — снижение входящего урона\n"
		+ "    +flat=%.1f  ×mult=%.2f  | пример: %d урона → %d по Core"
		% [flat_bonus, multiplier, sample_incoming, mitigated]
	)


func _get_core_tower() -> CoreTower:
	var node: Node = get_tree().get_first_node_in_group("core_tower")
	if node is CoreTower:
		return node as CoreTower
	return null


func _get_hero() -> Hero:
	var node: Node = get_tree().get_first_node_in_group("hero")
	if node is Hero:
		return node as Hero
	return null


## Applies all modifiers from an installed module.
func apply_module(module: CoreModuleData, emit_report: bool = true) -> void:
	if module == null or module.id == &"":
		return
	register_module_modifiers(module.id, module.modifiers, emit_report)


## Removes all modifiers from a module by id.
func remove_module_by_id(module_id: StringName, emit_report: bool = true) -> void:
	unregister_module_modifiers(module_id, emit_report)


## Clears every tracked modifier (new run / reset).
func clear_all() -> void:
	clear_all_modifiers()


func _on_core_upgraded(slot_index: int, _module_id: StringName) -> void:
	var module: CoreModuleData = _get_installed_module(slot_index)
	if module != null:
		apply_module(module)


func _on_module_removed(_slot_index: int, module_id: StringName) -> void:
	remove_module_by_id(module_id)


func _on_run_started() -> void:
	clear_all_modifiers()
	MetaProgressionManager.apply_permanent_upgrades_to_modifier_manager()
	_sync_installed_modules_from_core()


func _sync_installed_modules_from_core() -> void:
	var core: Node = get_tree().get_first_node_in_group("core_tower")
	if core == null or not core.has_method(&"get_all_active_modules"):
		return

	var modules: Array = core.call(&"get_all_active_modules")
	for entry: Variant in modules:
		if entry is CoreModuleData:
			apply_module(entry as CoreModuleData, false)

	if DEBUG_MODIFIER_LOGS:
		call_deferred(&"log_full_combat_report")


func _get_installed_module(slot_index: int) -> CoreModuleData:
	var core_node: Node = get_tree().get_first_node_in_group("core_tower")
	if not core_node is CoreTower:
		return null

	var slot: CoreModuleSlot = (core_node as CoreTower).get_slot(slot_index)
	if slot == null:
		return null

	return slot.current_module
