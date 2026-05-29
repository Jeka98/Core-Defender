class_name ChoiceOption
extends Resource

## One selectable card in the between-wave roguelike choice screen.
## [member title] / [member description] are shown now (RU for testing).
## [member title_key] / [member description_key] — keys for future TranslationServer.


const TYPE_MODULE: StringName = &"MODULE"
const TYPE_HERO_SKILL: StringName = &"HERO_SKILL"
const TYPE_STAT_UPGRADE: StringName = &"STAT_UPGRADE"
## High reward + harder next wave (may wrap any underlying reward).
const TYPE_RISK: StringName = &"RISK"

const RARITY_COMMON: StringName = &"COMMON"
const RARITY_RARE: StringName = &"RARE"
const RARITY_EPIC: StringName = &"EPIC"
const RARITY_LEGENDARY: StringName = &"LEGENDARY"


@export var title: String = ""
@export var description: String = ""
@export var title_key: String = ""
@export var description_key: String = ""
@export var icon: Texture2D

## &"MODULE", &"HERO_SKILL", &"STAT_UPGRADE" (not named `type` — reserved in GDScript).
@export var choice_type: StringName = TYPE_MODULE

## &"COMMON", &"RARE", &"EPIC", &"LEGENDARY" — border color and pool weighting.
@export var rarity: StringName = RARITY_COMMON

## Risk/reward card: stronger effect, harder next wave ([member risky_wave_penalty]).
@export var is_risky: bool = false

## Added to next wave enemy HP multiplier when [member is_risky] is chosen (0.15 = +15%).
@export var risky_wave_penalty: float = 0.15

@export var linked_module: CoreModuleData
@export var linked_skill: HeroSkillData
@export var linked_upgrade: UpgradeData


## Stable id for EventBus and deduplication (module/skill/upgrade id).
func get_choice_id() -> StringName:
	var base_id: StringName = _get_base_content_id()
	if choice_type == TYPE_RISK and base_id != &"":
		return StringName("risk_%s" % base_id)
	return base_id


func get_base_content_id() -> StringName:
	return _get_base_content_id()


func _get_base_content_id() -> StringName:
	if linked_module != null:
		return linked_module.id
	if linked_skill != null:
		return linked_skill.id
	if linked_upgrade != null:
		return linked_upgrade.id
	return &""


## Underlying reward when [member choice_type] is [constant TYPE_RISK].
func get_effective_reward_type() -> StringName:
	if choice_type != TYPE_RISK:
		return choice_type
	if linked_module != null:
		return TYPE_MODULE
	if linked_skill != null:
		return TYPE_HERO_SKILL
	if linked_upgrade != null:
		return TYPE_STAT_UPGRADE
	return TYPE_RISK


func duplicate_option() -> ChoiceOption:
	var copy: ChoiceOption = duplicate(true) as ChoiceOption
	return copy
