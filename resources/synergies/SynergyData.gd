class_name SynergyData
extends Resource

## Blueprint for a module synergy — activated when enough installed modules match criteria.


@export var synergy_id: StringName = &""

## Player-facing tooltip / choice log text.
@export_multiline var description: String = ""

## Module must have at least one of these tags (ignored when empty).
@export var required_tags: Array[StringName] = []

## Module must use this [CoreModuleData.category] (ignored when empty).
@export var required_category: StringName = &""

## Minimum installed modules that satisfy [member required_tags] / [member required_category].
@export var min_module_count: int = 2

## Global stat bonuses applied while this synergy is active (via ModifierManager).
@export var bonus_modifiers: Array[StatModifier] = []
