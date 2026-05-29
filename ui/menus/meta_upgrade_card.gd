class_name MetaUpgradeCard
extends PanelContainer

## One leveled permanent upgrade card in the meta shop.


signal upgrade_pressed(upgrade_id: StringName)


const RARITY_COLORS: Dictionary = {
	&"COMMON": Color(0.5, 0.58, 0.68, 1.0),
	&"RARE": Color(0.35, 0.62, 1.0, 1.0),
	&"EPIC": Color(0.78, 0.42, 1.0, 1.0),
	&"LEGENDARY": Color(1.0, 0.78, 0.28, 1.0),
}


@onready var _rarity_strip: ColorRect = %RarityStrip
@onready var _title_label: Label = %TitleLabel
@onready var _level_label: Label = %LevelLabel
@onready var _desc_label: Label = %DescLabel
@onready var _current_effect_label: Label = %CurrentEffectLabel
@onready var _next_effect_label: Label = %NextEffectLabel
@onready var _cost_label: Label = %CostLabel
@onready var _upgrade_button: Button = %UpgradeButton


var _upgrade: PermanentUpgradeData = null


func _ready() -> void:
	_upgrade_button.pressed.connect(_on_upgrade_button_pressed)
	if _upgrade != null:
		refresh()


func setup(upgrade: PermanentUpgradeData) -> void:
	_upgrade = upgrade
	if is_node_ready():
		refresh()
	else:
		call_deferred(&"refresh")


func refresh() -> void:
	if _upgrade == null or not is_node_ready():
		return

	var level: int = MetaProgressionManager.get_upgrade_level(_upgrade.upgrade_id)
	var maxed: bool = _upgrade.is_maxed_at_level(level)
	var cost: int = MetaProgressionManager.get_upgrade_cost(_upgrade, level)

	_title_label.text = _upgrade.display_name
	_desc_label.text = _upgrade.description

	if _upgrade.max_level < 0:
		_level_label.text = "Уровень: %d / ∞" % level
	else:
		_level_label.text = "Уровень: %d / %d" % [level, _upgrade.max_level]

	_current_effect_label.text = "Сейчас: %s" % _format_effect(level)
	if maxed:
		_next_effect_label.text = "Максимальный уровень"
		_cost_label.text = "—"
		_upgrade_button.text = "Макс."
		_upgrade_button.disabled = true
	else:
		_next_effect_label.text = "После улучшения: %s" % _format_effect(level + 1)
		_cost_label.text = "Цена: %d эфира" % cost
		var can_afford: bool = MetaProgressionManager.meta_currency >= cost
		_upgrade_button.text = "Улучшить"
		_upgrade_button.disabled = not can_afford

	var rarity_color: Color = RARITY_COLORS.get(_upgrade.rarity, RARITY_COLORS[&"COMMON"]) as Color
	_rarity_strip.color = rarity_color


func play_purchase_feedback() -> void:
	var tween: Tween = create_tween()
	modulate = Color(0.75, 1.0, 0.85, 1.0)
	tween.tween_property(self, "modulate", Color.WHITE, 0.35)


func _format_effect(level: int) -> String:
	if level <= 0:
		return "—"
	var total: float = _upgrade.get_total_effect_at_level(level)
	if _upgrade.is_percentage:
		return "+%.0f%%" % total
	return "+%.0f" % total


func _on_upgrade_button_pressed() -> void:
	if _upgrade == null:
		return
	upgrade_pressed.emit(_upgrade.upgrade_id)
