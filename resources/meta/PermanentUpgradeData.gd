class_name PermanentUpgradeData
extends Resource

## Meta-shop permanent upgrade — leveled stat bonus applied every run.


enum Category {
	CORE_POWER,
	HERO_MIGHT,
	ECONOMY,
	DEFENSE,
	SYNERGY_BOOST,
}


const CATEGORY_CORE_POWER: StringName = &"CORE_POWER"
const CATEGORY_HERO_MIGHT: StringName = &"HERO_MIGHT"
const CATEGORY_ECONOMY: StringName = &"ECONOMY"
const CATEGORY_DEFENSE: StringName = &"DEFENSE"
const CATEGORY_SYNERGY_BOOST: StringName = &"SYNERGY_BOOST"


@export var upgrade_id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var icon: Texture2D
@export var category: Category = Category.CORE_POWER

@export var stat_name: StringName = &""
@export var value: float = 0.0
@export var is_percentage: bool = true

@export var base_cost: int = 25
@export var cost_multiplier_per_level: float = 1.35
## -1 = unlimited levels.
@export var max_level: int = -1

@export var rarity: StringName = &"COMMON"


func get_category_key() -> StringName:
	match category:
		Category.CORE_POWER:
			return CATEGORY_CORE_POWER
		Category.HERO_MIGHT:
			return CATEGORY_HERO_MIGHT
		Category.ECONOMY:
			return CATEGORY_ECONOMY
		Category.DEFENSE:
			return CATEGORY_DEFENSE
		Category.SYNERGY_BOOST:
			return CATEGORY_SYNERGY_BOOST
		_:
			return CATEGORY_CORE_POWER


func get_cost_for_level(current_level: int) -> int:
	return maxi(int(round(float(base_cost) * pow(cost_multiplier_per_level, float(current_level)))), 1)


func is_maxed_at_level(current_level: int) -> bool:
	if max_level < 0:
		return false
	return current_level >= max_level


func get_total_effect_at_level(level: int) -> float:
	return value * float(maxi(level, 0))


func build_stat_modifier_for_level(level: int) -> StatModifier:
	var modifier: StatModifier = StatModifier.new()
	modifier.stat_name = stat_name
	modifier.value = get_total_effect_at_level(level)
	modifier.is_percentage = is_percentage
	modifier.is_additive = true
	return modifier
