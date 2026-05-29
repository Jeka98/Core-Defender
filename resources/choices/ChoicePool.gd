class_name ChoicePool
extends Resource

## Generates between-wave [ChoiceOption] cards from presets and blueprints.


const TYPE_MODULE: StringName = &"MODULE"
const TYPE_HERO_SKILL: StringName = &"HERO_SKILL"
const TYPE_STAT_UPGRADE: StringName = &"STAT_UPGRADE"
const TYPE_RISK: StringName = &"RISK"

const RARITY_COMMON: StringName = &"COMMON"
const RARITY_RARE: StringName = &"RARE"
const RARITY_EPIC: StringName = &"EPIC"
const RARITY_LEGENDARY: StringName = &"LEGENDARY"

const MIN_WAVE_FOR_RARE: int = 2
const MIN_WAVE_FOR_EPIC: int = 4
const MIN_WAVE_FOR_RISK_SLOT: int = 3

@export_group("Counts")
@export var min_choices: int = 3
@export var max_choices: int = 4

@export_group("Type Mix (relative weights)")
@export var weight_module: float = 40.0
@export var weight_hero_skill: float = 28.0
@export var weight_stat_upgrade: float = 27.0
@export var weight_risk: float = 18.0

@export_group("Risk / Reward")
@export var risky_roll_chance: float = 0.28
@export var risky_reward_multiplier: float = 1.5
@export var risky_wave_penalty: float = 0.2
@export var force_one_risk_from_wave: int = 3

@export_group("Rarity Scaling")
## Added to rare+ weights per wave (higher = more rare cards late game).
@export var rarity_wave_bonus: float = 0.08

@export_group("Content — Presets (full ChoiceOption cards)")
@export var module_presets: Array[ChoiceOption] = []
@export var skill_presets: Array[ChoiceOption] = []
@export var upgrade_presets: Array[ChoiceOption] = []
@export var risk_presets: Array[ChoiceOption] = []

@export_group("Content — Blueprints (built into cards at roll time)")
@export var skill_blueprints: Array[HeroSkillData] = []
@export var upgrade_blueprints: Array[UpgradeData] = []


## [param installed_modules] — modules already on the Core (blocks duplicates / uniques).
## [param excluded_run_bonus_ids] — skill_/upgrade_ ids already taken this run.
func generate_options(
	wave_number: int,
	installed_modules: Array[CoreModuleData] = [],
	excluded_run_bonus_ids: Array[StringName] = [],
	count: int = -1,
) -> Array[ChoiceOption]:
	var target_count: int = count
	if target_count < 0:
		target_count = _roll_choice_count()

	var used_module_ids: Array[StringName] = []
	var used_choice_ids: Array[StringName] = []
	var results: Array[ChoiceOption] = []
	var type_queue: Array[StringName] = _build_type_queue(target_count, wave_number)

	for slot_index: int in target_count:
		var choice_type: StringName = type_queue[slot_index] if slot_index < type_queue.size() else TYPE_MODULE
		var option: ChoiceOption = _roll_option_of_type(
			choice_type,
			wave_number,
			installed_modules,
			used_module_ids,
			used_choice_ids,
			excluded_run_bonus_ids,
		)
		if option == null:
			option = _roll_fallback_option(
				wave_number,
				installed_modules,
				used_module_ids,
				used_choice_ids,
				excluded_run_bonus_ids,
			)
		if option == null:
			continue

		results.append(option)
		_track_used_option(option, used_module_ids, used_choice_ids)

	if results.size() < mini(min_choices, target_count):
		push_warning(
			"ChoicePool: only %d/%d options generated for wave %d."
			% [results.size(), target_count, wave_number]
		)

	return results


func _roll_choice_count() -> int:
	if max_choices <= min_choices:
		return maxi(min_choices, 1)
	return randi_range(min_choices, max_choices)


func _build_type_queue(count: int, wave_number: int) -> Array[StringName]:
	var queue: Array[StringName] = []
	var available_types: Array[StringName] = _get_available_types([], [], [])
	if available_types.is_empty():
		return queue

	var shuffled_types: Array[StringName] = available_types.duplicate()
	shuffled_types.shuffle()
	for type_name: StringName in shuffled_types:
		if queue.size() >= count:
			break
		queue.append(type_name)

	while queue.size() < count:
		queue.append(_pick_weighted_type([], [], []))

	if wave_number >= force_one_risk_from_wave and TYPE_RISK in available_types:
		if not queue.has(TYPE_RISK) and queue.size() > 0:
			queue[randi() % queue.size()] = TYPE_RISK

	queue.shuffle()
	return queue


func _get_available_types(
	installed_modules: Array[CoreModuleData],
	used_module_ids: Array[StringName],
	used_choice_ids: Array[StringName],
) -> Array[StringName]:
	var types: Array[StringName] = []
	if _has_module_candidates(installed_modules, used_module_ids):
		types.append(TYPE_MODULE)
	if _has_skill_candidates(used_choice_ids, []):
		types.append(TYPE_HERO_SKILL)
	if _has_upgrade_candidates(used_choice_ids, []):
		types.append(TYPE_STAT_UPGRADE)
	if _has_risk_candidates(installed_modules, used_module_ids, used_choice_ids, []):
		types.append(TYPE_RISK)
	return types


func _pick_weighted_type(
	installed_modules: Array[CoreModuleData],
	used_module_ids: Array[StringName],
	used_choice_ids: Array[StringName],
) -> StringName:
	var total: float = 0.0
	if _has_module_candidates(installed_modules, used_module_ids):
		total += weight_module
	if _has_skill_candidates(used_choice_ids, []):
		total += weight_hero_skill
	if _has_upgrade_candidates(used_choice_ids, []):
		total += weight_stat_upgrade
	if _has_risk_candidates(installed_modules, used_module_ids, used_choice_ids, []):
		total += weight_risk

	if total <= 0.0:
		return TYPE_MODULE

	var roll: float = randf() * total
	var cursor: float = 0.0

	if _has_module_candidates(installed_modules, used_module_ids):
		cursor += weight_module
		if roll <= cursor:
			return TYPE_MODULE

	if _has_skill_candidates(used_choice_ids, []):
		cursor += weight_hero_skill
		if roll <= cursor:
			return TYPE_HERO_SKILL

	if _has_upgrade_candidates(used_choice_ids, []):
		cursor += weight_stat_upgrade
		if roll <= cursor:
			return TYPE_STAT_UPGRADE

	return TYPE_RISK


func _roll_option_of_type(
	choice_type: StringName,
	wave_number: int,
	installed_modules: Array[CoreModuleData],
	used_module_ids: Array[StringName],
	used_choice_ids: Array[StringName],
	excluded_run_bonus_ids: Array[StringName],
) -> ChoiceOption:
	match choice_type:
		TYPE_MODULE:
			return _roll_module_option(wave_number, installed_modules, used_module_ids, used_choice_ids)
		TYPE_HERO_SKILL:
			return _roll_skill_option(wave_number, used_choice_ids, excluded_run_bonus_ids)
		TYPE_STAT_UPGRADE:
			return _roll_upgrade_option(wave_number, used_choice_ids, excluded_run_bonus_ids)
		TYPE_RISK:
			return _roll_risk_option(
				wave_number,
				installed_modules,
				used_module_ids,
				used_choice_ids,
				excluded_run_bonus_ids,
			)
		_:
			return null


func _roll_fallback_option(
	wave_number: int,
	installed_modules: Array[CoreModuleData],
	used_module_ids: Array[StringName],
	used_choice_ids: Array[StringName],
	excluded_run_bonus_ids: Array[StringName],
) -> ChoiceOption:
	var types: Array[StringName] = _get_available_types(installed_modules, used_module_ids, used_choice_ids)
	types.shuffle()
	for choice_type: StringName in types:
		var option: ChoiceOption = _roll_option_of_type(
			choice_type,
			wave_number,
			installed_modules,
			used_module_ids,
			used_choice_ids,
			excluded_run_bonus_ids,
		)
		if option != null:
			return option
	return null


func _roll_module_option(
	wave_number: int,
	installed_modules: Array[CoreModuleData],
	used_module_ids: Array[StringName],
	used_choice_ids: Array[StringName],
) -> ChoiceOption:
	var candidates: Array[ChoiceOption] = []
	for preset: ChoiceOption in module_presets:
		if preset == null or preset.linked_module == null:
			continue
		if _is_module_blocked(preset.linked_module, installed_modules, used_module_ids):
			continue
		if preset.get_choice_id() in used_choice_ids:
			continue
		if not _rarity_allowed_for_wave(preset.rarity, wave_number):
			continue
		candidates.append(preset)

	if candidates.is_empty():
		return null

	var picked: ChoiceOption = _pick_weighted_by_rarity(candidates, wave_number)
	return picked.duplicate_option()


func _roll_skill_option(
	wave_number: int,
	used_choice_ids: Array[StringName],
	excluded_run_bonus_ids: Array[StringName],
) -> ChoiceOption:
	var candidates: Array[ChoiceOption] = []
	for preset: ChoiceOption in skill_presets:
		if preset == null:
			continue
		if _is_run_bonus_blocked(preset, excluded_run_bonus_ids):
			continue
		if preset.get_choice_id() in used_choice_ids:
			continue
		if not _rarity_allowed_for_wave(preset.rarity, wave_number):
			continue
		candidates.append(preset)

	for skill: HeroSkillData in skill_blueprints:
		if skill == null:
			continue
		if _is_skill_blocked(skill, excluded_run_bonus_ids, used_choice_ids):
			continue
		if not _rarity_allowed_for_wave(skill.rarity, wave_number):
			continue
		candidates.append(_build_skill_option(skill))

	if candidates.is_empty():
		return null

	var picked: ChoiceOption = _pick_weighted_by_rarity(candidates, wave_number)
	return picked.duplicate_option()


func _roll_upgrade_option(
	wave_number: int,
	used_choice_ids: Array[StringName],
	excluded_run_bonus_ids: Array[StringName],
) -> ChoiceOption:
	var candidates: Array[ChoiceOption] = []
	for preset: ChoiceOption in upgrade_presets:
		if preset == null:
			continue
		if _is_run_bonus_blocked(preset, excluded_run_bonus_ids):
			continue
		if preset.get_choice_id() in used_choice_ids:
			continue
		if not _rarity_allowed_for_wave(preset.rarity, wave_number):
			continue
		candidates.append(preset)

	for upgrade: UpgradeData in upgrade_blueprints:
		if upgrade == null:
			continue
		if _is_upgrade_blocked(upgrade, excluded_run_bonus_ids, used_choice_ids):
			continue
		if not _rarity_allowed_for_wave(upgrade.rarity, wave_number):
			continue
		candidates.append(_build_upgrade_option(upgrade))

	if candidates.is_empty():
		return null

	var picked: ChoiceOption = _pick_weighted_by_rarity(candidates, wave_number)
	return picked.duplicate_option()


func _roll_risk_option(
	wave_number: int,
	installed_modules: Array[CoreModuleData],
	used_module_ids: Array[StringName],
	used_choice_ids: Array[StringName],
	excluded_run_bonus_ids: Array[StringName],
) -> ChoiceOption:
	if wave_number < MIN_WAVE_FOR_RISK_SLOT and randf() > risky_roll_chance:
		return null

	for preset: ChoiceOption in risk_presets:
		if preset == null:
			continue
		if preset.get_choice_id() in used_choice_ids:
			continue
		var risk_copy: ChoiceOption = preset.duplicate_option()
		_apply_risky_variant(risk_copy, true)
		return risk_copy

	var base_types: Array[StringName] = [TYPE_MODULE, TYPE_HERO_SKILL, TYPE_STAT_UPGRADE]
	base_types.shuffle()
	for base_type: StringName in base_types:
		var base_option: ChoiceOption = _roll_option_of_type(
			base_type,
			wave_number,
			installed_modules,
			used_module_ids,
			used_choice_ids,
			excluded_run_bonus_ids,
		)
		if base_option == null:
			continue
		base_option.choice_type = TYPE_RISK
		_apply_risky_variant(base_option, true)
		return base_option

	return null


func _is_module_blocked(
	module: CoreModuleData,
	installed_modules: Array[CoreModuleData],
	used_module_ids: Array[StringName],
) -> bool:
	if module == null:
		return true
	if not MetaProgressionManager.is_module_unlocked(module.id):
		return true
	if module.id in used_module_ids:
		return true

	for installed: CoreModuleData in installed_modules:
		if installed == null:
			continue
		if installed.id != module.id:
			continue
		if module.is_unique or installed.is_unique:
			return true
		return true

	return false


func _is_skill_blocked(
	skill: HeroSkillData,
	excluded_run_bonus_ids: Array[StringName],
	used_choice_ids: Array[StringName],
) -> bool:
	if skill.id in used_choice_ids:
		return true
	var bonus_key: StringName = StringName("skill_%s" % skill.id)
	if bonus_key in excluded_run_bonus_ids:
		return true
	return false


func _is_upgrade_blocked(
	upgrade: UpgradeData,
	excluded_run_bonus_ids: Array[StringName],
	used_choice_ids: Array[StringName],
) -> bool:
	if upgrade.id in used_choice_ids:
		return true
	var bonus_key: StringName = StringName("upgrade_%s" % upgrade.id)
	if bonus_key in excluded_run_bonus_ids:
		return true
	return false


func _is_run_bonus_blocked(option: ChoiceOption, excluded_run_bonus_ids: Array[StringName]) -> bool:
	if option.linked_skill != null:
		return _is_skill_blocked(option.linked_skill, excluded_run_bonus_ids, [])
	if option.linked_upgrade != null:
		return _is_upgrade_blocked(option.linked_upgrade, excluded_run_bonus_ids, [])
	return false


func _build_skill_option(skill: HeroSkillData) -> ChoiceOption:
	var option: ChoiceOption = ChoiceOption.new()
	option.choice_type = TYPE_HERO_SKILL
	option.linked_skill = skill
	option.title = skill.display_name
	option.description = skill.description
	option.icon = skill.icon
	option.rarity = skill.rarity
	return option


func _build_upgrade_option(upgrade: UpgradeData) -> ChoiceOption:
	var option: ChoiceOption = ChoiceOption.new()
	option.choice_type = TYPE_STAT_UPGRADE
	option.linked_upgrade = upgrade
	option.title = upgrade.display_name
	option.description = upgrade.description
	option.icon = upgrade.icon
	option.rarity = upgrade.rarity
	return option


func _pick_weighted_by_rarity(candidates: Array[ChoiceOption], wave_number: int) -> ChoiceOption:
	var total_weight: float = 0.0
	var weights: Array[float] = []

	for option: ChoiceOption in candidates:
		var w: float = _get_rarity_weight(option.rarity, wave_number)
		weights.append(w)
		total_weight += w

	if total_weight <= 0.0:
		return candidates[randi() % candidates.size()]

	var roll: float = randf() * total_weight
	var cursor: float = 0.0
	for index: int in candidates.size():
		cursor += weights[index]
		if roll <= cursor:
			return candidates[index]

	return candidates[candidates.size() - 1]


func _get_rarity_weight(rarity: StringName, wave_number: int) -> float:
	var wave_bonus: float = float(maxi(wave_number - 1, 0)) * rarity_wave_bonus
	match rarity:
		RARITY_LEGENDARY:
			return 0.12 + wave_bonus * 1.2
		RARITY_EPIC:
			return 0.28 + wave_bonus * 0.9
		RARITY_RARE:
			return 0.65 + wave_bonus * 0.55
		_:
			return 1.35 - wave_bonus * 0.25


func _rarity_allowed_for_wave(rarity: StringName, wave_number: int) -> bool:
	match rarity:
		RARITY_EPIC, RARITY_LEGENDARY:
			return wave_number >= MIN_WAVE_FOR_EPIC
		RARITY_RARE:
			return wave_number >= MIN_WAVE_FOR_RARE
		_:
			return true


func _has_module_candidates(
	installed_modules: Array[CoreModuleData],
	used_module_ids: Array[StringName],
) -> bool:
	for preset: ChoiceOption in module_presets:
		if preset == null or preset.linked_module == null:
			continue
		if _is_module_blocked(preset.linked_module, installed_modules, used_module_ids):
			continue
		return true
	return false


func _has_skill_candidates(
	used_choice_ids: Array[StringName],
	excluded_run_bonus_ids: Array[StringName],
) -> bool:
	for preset: ChoiceOption in skill_presets:
		if preset != null and not _is_run_bonus_blocked(preset, excluded_run_bonus_ids):
			if preset.get_choice_id() not in used_choice_ids:
				return true
	for skill: HeroSkillData in skill_blueprints:
		if skill != null and not _is_skill_blocked(skill, excluded_run_bonus_ids, used_choice_ids):
			return true
	return false


func _has_upgrade_candidates(
	used_choice_ids: Array[StringName],
	excluded_run_bonus_ids: Array[StringName],
) -> bool:
	for preset: ChoiceOption in upgrade_presets:
		if preset != null and not _is_run_bonus_blocked(preset, excluded_run_bonus_ids):
			if preset.get_choice_id() not in used_choice_ids:
				return true
	for upgrade: UpgradeData in upgrade_blueprints:
		if upgrade != null and not _is_upgrade_blocked(upgrade, excluded_run_bonus_ids, used_choice_ids):
			return true
	return false


func _has_risk_candidates(
	installed_modules: Array[CoreModuleData],
	used_module_ids: Array[StringName],
	used_choice_ids: Array[StringName],
	_excluded_run_bonus_ids: Array[StringName],
) -> bool:
	if not risk_presets.is_empty():
		return true
	return (
		_has_module_candidates(installed_modules, used_module_ids)
		or _has_skill_candidates(used_choice_ids, _excluded_run_bonus_ids)
		or _has_upgrade_candidates(used_choice_ids, _excluded_run_bonus_ids)
	)


func _apply_risky_variant(option: ChoiceOption, strong: bool = false) -> void:
	option.is_risky = true
	option.risky_wave_penalty = risky_wave_penalty

	var mult: float = risky_reward_multiplier if strong else 1.2
	if option.title != "" and not option.title.contains("Риск"):
		option.title = "⚠ %s" % option.title

	var penalty_percent: int = int(round(risky_wave_penalty * 100.0))
	option.description = (
		"%s\n\n🔥 Сильный бонус (×%.1f). Следующая волна: +%d%% HP врагов."
		% [option.description, mult, penalty_percent]
	)


func _track_used_option(
	option: ChoiceOption,
	used_module_ids: Array[StringName],
	used_choice_ids: Array[StringName],
) -> void:
	var choice_id: StringName = option.get_choice_id()
	if choice_id != &"" and choice_id not in used_choice_ids:
		used_choice_ids.append(choice_id)

	var base_id: StringName = option.get_base_content_id()
	if base_id != &"" and base_id not in used_choice_ids:
		used_choice_ids.append(base_id)

	if option.linked_module != null:
		var module_id: StringName = option.linked_module.id
		if module_id not in used_module_ids:
			used_module_ids.append(module_id)
