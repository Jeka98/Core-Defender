extends Control

## Between-wave roguelike choice UI — options from [member choice_pool] after [signal EventBus.wave_cleared].


const GROUP_NAME: String = "choice_screen"

const SCREEN_TITLE_RU: String = "Выбор улучшения — Волна %d"
const SCREEN_SUBTITLE_RU: String = "Выберите одно"

const CARD_MIN_SIZE: Vector2 = Vector2(620.0, 118.0)
const ICON_SIZE: Vector2 = Vector2(56.0, 56.0)

const ANIM_DURATION: float = 0.28
const HOVER_SCALE: float = 1.02
const CARD_HOVER_PADDING: float = 14.0
const SCROLL_MIN_HEIGHT: float = 280.0
const SCROLL_MAX_HEIGHT: float = 520.0
const SCROLL_VIEWPORT_RATIO: float = 0.52

const DEFAULT_POOL_PATH: String = "res://resources/choices/default_choice_pool.tres"

const RARITY_COLORS: Dictionary = {
	&"COMMON": Color(0.5, 0.56, 0.66, 1.0),
	&"RARE": Color(0.3, 0.58, 1.0, 1.0),
	&"EPIC": Color(0.78, 0.38, 1.0, 1.0),
	&"LEGENDARY": Color(1.0, 0.78, 0.22, 1.0),
}

const RARITY_GLOW: Dictionary = {
	&"COMMON": Color(0.5, 0.56, 0.66, 0.15),
	&"RARE": Color(0.3, 0.58, 1.0, 0.28),
	&"EPIC": Color(0.78, 0.38, 1.0, 0.32),
	&"LEGENDARY": Color(1.0, 0.78, 0.22, 0.38),
}

const RISK_BORDER_COLOR: Color = Color(0.95, 0.32, 0.28, 1.0)

## Pool used when [method show_choices] receives no explicit options.
@export var choice_pool: ChoicePool

var _current_wave: int = 0
var _options: Array[ChoiceOption] = []
var _choice_locked: bool = false
var _card_tweens: Array[Tween] = []

@onready var _backdrop: ColorRect = %Backdrop
@onready var _center_panel: PanelContainer = %CenterPanel
@onready var _title_label: Label = %TitleLabel
@onready var _subtitle_label: Label = %SubtitleLabel
@onready var _choice_scroll: ScrollContainer = %ChoiceScroll
@onready var _choice_list: VBoxContainer = %ChoiceList


func _ready() -> void:
	add_to_group(GROUP_NAME)
	_ensure_choice_pool()
	hide()
	mouse_filter = Control.MOUSE_FILTER_STOP
	modulate.a = 0.0
	if _center_panel != null:
		_center_panel.scale = Vector2(0.92, 0.92)
	if _subtitle_label != null:
		_subtitle_label.text = SCREEN_SUBTITLE_RU
	if _choice_scroll != null:
		_choice_scroll.clip_contents = false
		_choice_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_choice_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO


func _ensure_choice_pool() -> void:
	if choice_pool != null:
		return
	if ResourceLoader.exists(DEFAULT_POOL_PATH):
		choice_pool = load(DEFAULT_POOL_PATH) as ChoicePool


## Shows [param wave_number] and [param options] (generated from pool when empty).
func show_choices(wave_number: int, options: Array[ChoiceOption] = []) -> void:
	if not is_node_ready():
		await ready
	if not is_instance_valid(self):
		return

	_current_wave = wave_number
	_choice_locked = false

	if options.is_empty():
		_options = _generate_options_from_pool(wave_number)
	else:
		_options = options.duplicate()

	if _title_label == null or _choice_list == null:
		push_error("ChoiceScreen: UI nodes missing — check unique names in choice_screen.tscn.")
		return

	_title_label.text = SCREEN_TITLE_RU % wave_number
	_build_choice_cards()
	_update_choice_scroll_area()
	_play_show_animation()
	show()
	move_to_front()

	EventBus.upgrade_choices_offered.emit(wave_number, _options.size())
	print("[ChoiceScreen] Показ: волна %d, вариантов %d." % [wave_number, _options.size()])


func _generate_options_from_pool(wave_number: int) -> Array[ChoiceOption]:
	_ensure_choice_pool()
	if choice_pool == null:
		push_warning("ChoiceScreen: choice_pool is null.")
		return []

	var installed_modules: Array[CoreModuleData] = _get_installed_core_modules()
	var excluded_bonuses: Array[StringName] = ModifierManager.get_run_bonus_source_ids()
	return choice_pool.generate_options(wave_number, installed_modules, excluded_bonuses)


func _get_installed_core_modules() -> Array[CoreModuleData]:
	var modules: Array[CoreModuleData] = []
	var core: CoreTower = _get_core_tower()
	if core == null:
		return modules

	for module: CoreModuleData in core.get_all_active_modules():
		if module != null:
			modules.append(module)
	return modules


func _build_choice_cards() -> void:
	_stop_card_tweens()
	for child: Node in _choice_list.get_children():
		child.queue_free()

	for index: int in _options.size():
		var option: ChoiceOption = _options[index]
		var slot: Control = _create_card_slot(option, index)
		_choice_list.add_child(slot)
		_animate_card_in(slot, index)


func _create_card_slot(option: ChoiceOption, option_index: int) -> Control:
	var slot: MarginContainer = MarginContainer.new()
	slot.add_theme_constant_override("margin_left", CARD_HOVER_PADDING)
	slot.add_theme_constant_override("margin_top", CARD_HOVER_PADDING * 0.5)
	slot.add_theme_constant_override("margin_right", CARD_HOVER_PADDING)
	slot.add_theme_constant_override("margin_bottom", CARD_HOVER_PADDING * 0.5)
	slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var card: PanelContainer = _create_choice_card(option, option_index)
	slot.add_child(card)
	return slot


func _create_choice_card(option: ChoiceOption, option_index: int) -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = CARD_MIN_SIZE
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.pivot_offset = CARD_MIN_SIZE * 0.5

	var base_style: StyleBoxFlat = _create_card_stylebox(option)
	var hover_style: StyleBoxFlat = _create_card_stylebox(option, true)
	card.add_theme_stylebox_override("panel", base_style)

	card.set_meta(&"base_style", base_style)
	card.set_meta(&"hover_style", hover_style)
	card.set_meta(&"option_index", option_index)
	card.gui_input.connect(_on_card_gui_input.bind(option_index))
	card.mouse_entered.connect(_on_card_mouse_entered.bind(card))
	card.mouse_exited.connect(_on_card_mouse_exited.bind(card))

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_bottom", 12)
	card.add_child(margin)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	margin.add_child(row)

	row.add_child(_create_icon_rect(option))
	row.add_child(_create_text_column(option))
	row.add_child(_create_rarity_badge(option))

	return card


func _create_icon_rect(option: ChoiceOption) -> TextureRect:
	var icon_rect: TextureRect = TextureRect.new()
	icon_rect.custom_minimum_size = ICON_SIZE
	icon_rect.size = ICON_SIZE
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	icon_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var icon_texture: Texture2D = option.icon
	if icon_texture == null and option.linked_module != null:
		icon_texture = option.linked_module.icon
	if icon_texture == null and option.linked_skill != null:
		icon_texture = option.linked_skill.icon
	if icon_texture == null and option.linked_upgrade != null:
		icon_texture = option.linked_upgrade.icon

	if icon_texture != null:
		icon_rect.texture = icon_texture
	else:
		icon_rect.modulate = Color(0.45, 0.55, 0.75, 0.85)
	return icon_rect


func _create_text_column(option: ChoiceOption) -> VBoxContainer:
	var text_column: VBoxContainer = VBoxContainer.new()
	text_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_column.add_theme_constant_override("separation", 4)

	var title_label: Label = Label.new()
	title_label.text = _resolve_option_title(option)
	title_label.add_theme_font_size_override("font_size", 20)
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_column.add_child(title_label)

	var description_label: Label = Label.new()
	description_label.text = _resolve_option_description(option)
	description_label.add_theme_font_size_override("font_size", 14)
	description_label.modulate = Color(0.78, 0.82, 0.92, 1.0)
	description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_column.add_child(description_label)

	var type_label: Label = Label.new()
	type_label.text = _get_type_label(option)
	type_label.add_theme_font_size_override("font_size", 12)
	type_label.modulate = Color(0.55, 0.62, 0.75, 1.0)
	text_column.add_child(type_label)

	return text_column


func _create_rarity_badge(option: ChoiceOption) -> VBoxContainer:
	var badge_column: VBoxContainer = VBoxContainer.new()
	badge_column.size_flags_horizontal = Control.SIZE_SHRINK_END
	badge_column.alignment = BoxContainer.ALIGNMENT_CENTER

	var rarity_label: Label = Label.new()
	rarity_label.text = _get_rarity_label(option.rarity)
	rarity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rarity_label.add_theme_font_size_override("font_size", 13)
	rarity_label.modulate = _get_rarity_color(option.rarity)
	badge_column.add_child(rarity_label)

	if option.is_risky or option.choice_type == ChoiceOption.TYPE_RISK:
		var risk_label: Label = Label.new()
		risk_label.text = "РИСК"
		risk_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		risk_label.add_theme_font_size_override("font_size", 12)
		risk_label.modulate = RISK_BORDER_COLOR
		badge_column.add_child(risk_label)

	return badge_column


func _create_card_stylebox(option: ChoiceOption, hovered: bool = false) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	var bg_base: Color = Color(0.09, 0.11, 0.18, 0.97)
	if option.choice_type == ChoiceOption.TYPE_RISK or option.is_risky:
		bg_base = Color(0.16, 0.09, 0.1, 0.98)
	style.bg_color = bg_base if not hovered else bg_base.lightened(0.08)

	var border_color: Color = _get_rarity_color(option.rarity)
	if option.is_risky or option.choice_type == ChoiceOption.TYPE_RISK:
		border_color = border_color.lerp(RISK_BORDER_COLOR, 0.65)

	style.border_color = border_color
	var border_width: int = 3 if hovered else 2
	if option.rarity == &"LEGENDARY" or option.rarity == &"EPIC":
		border_width += 1
	style.border_width_left = border_width
	style.border_width_top = border_width
	style.border_width_right = border_width
	style.border_width_bottom = border_width
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_left = 10
	style.corner_radius_bottom_right = 10
	var glow: Color = RARITY_GLOW.get(option.rarity, Color(0, 0, 0, 0.1)) as Color
	style.shadow_color = glow if not hovered else glow.lightened(0.2)
	style.shadow_size = 8 if hovered else 5
	return style


func _get_rarity_color(rarity: StringName) -> Color:
	if RARITY_COLORS.has(rarity):
		return RARITY_COLORS[rarity] as Color
	return RARITY_COLORS[&"COMMON"] as Color


func _get_rarity_label(rarity: StringName) -> String:
	match rarity:
		&"RARE":
			return "Редкий"
		&"EPIC":
			return "Эпический"
		&"LEGENDARY":
			return "Легендарный"
		_:
			return "Обычный"


func _get_type_label(option: ChoiceOption) -> String:
	match option.choice_type:
		ChoiceOption.TYPE_MODULE:
			return "Модуль ядра"
		ChoiceOption.TYPE_HERO_SKILL:
			return "Навык героя"
		ChoiceOption.TYPE_STAT_UPGRADE:
			return "Улучшение статов"
		ChoiceOption.TYPE_RISK:
			return "Рискованный выбор"
		_:
			return ""


func _resolve_option_title(option: ChoiceOption) -> String:
	if option.title != "":
		return option.title
	if option.title_key != "":
		return tr(option.title_key)
	return "Без названия"


func _resolve_option_description(option: ChoiceOption) -> String:
	if option.description != "":
		return option.description
	if option.description_key != "":
		return tr(option.description_key)
	return ""


func _play_show_animation() -> void:
	modulate.a = 0.0
	if _center_panel != null:
		_center_panel.scale = Vector2(0.9, 0.9)
	if _backdrop != null:
		_backdrop.modulate.a = 0.0

	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(self, "modulate:a", 1.0, ANIM_DURATION)
	if _backdrop != null:
		tween.tween_property(_backdrop, "modulate:a", 1.0, ANIM_DURATION)
	if _center_panel != null:
		tween.tween_property(_center_panel, "scale", Vector2.ONE, ANIM_DURATION)


func _animate_card_in(slot: Control, index: int) -> void:
	var card: Control = _get_card_from_slot(slot)
	if card == null:
		return

	card.modulate.a = 0.0
	card.scale = Vector2(0.94, 0.94)
	var tween: Tween = create_tween()
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_BACK)
	tween.tween_property(card, "modulate:a", 1.0, ANIM_DURATION).set_delay(0.05 * float(index))
	tween.parallel().tween_property(card, "scale", Vector2.ONE, ANIM_DURATION).set_delay(0.05 * float(index))
	_card_tweens.append(tween)


func _stop_card_tweens() -> void:
	for tween: Tween in _card_tweens:
		if tween != null and tween.is_valid():
			tween.kill()
	_card_tweens.clear()


func _update_choice_scroll_area() -> void:
	if _choice_scroll == null:
		return

	var viewport_height: float = get_viewport_rect().size.y
	var scroll_height: float = clampf(
		viewport_height * SCROLL_VIEWPORT_RATIO,
		SCROLL_MIN_HEIGHT,
		SCROLL_MAX_HEIGHT,
	)
	_choice_scroll.custom_minimum_size = Vector2(0.0, scroll_height)


func _on_card_mouse_entered(card: PanelContainer) -> void:
	if _choice_locked:
		return
	var hover_style: Variant = card.get_meta(&"hover_style", null)
	if hover_style is StyleBoxFlat:
		card.add_theme_stylebox_override("panel", hover_style as StyleBoxFlat)

	var tween: Tween = create_tween()
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(card, "scale", Vector2(HOVER_SCALE, HOVER_SCALE), 0.12)


func _on_card_mouse_exited(card: PanelContainer) -> void:
	if _choice_locked:
		return

	var base_style: Variant = card.get_meta(&"base_style", null)
	if base_style is StyleBoxFlat:
		card.add_theme_stylebox_override("panel", base_style as StyleBoxFlat)

	var tween: Tween = create_tween()
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(card, "scale", Vector2.ONE, 0.12)


func _get_card_from_slot(slot: Control) -> Control:
	if slot.get_child_count() == 0:
		return null
	return slot.get_child(0) as Control


func _on_card_gui_input(event: InputEvent, option_index: int) -> void:
	if _choice_locked:
		return
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		if mouse_event.pressed and mouse_event.button_index == MOUSE_BUTTON_LEFT:
			_on_choice_selected(option_index)


func _on_choice_selected(option_index: int) -> void:
	if _choice_locked:
		return
	if option_index < 0 or option_index >= _options.size():
		return

	_choice_locked = true
	var option: ChoiceOption = _options[option_index]
	_play_choice_selected_animation(option_index, option)


func _play_choice_selected_animation(option_index: int, option: ChoiceOption) -> void:
	var tween: Tween = create_tween()
	tween.set_parallel(true)

	for child_index: int in _choice_list.get_child_count():
		var slot: Control = _choice_list.get_child(child_index) as Control
		if slot == null:
			continue
		var card: Control = _get_card_from_slot(slot)
		if card == null:
			continue
		if child_index == option_index:
			tween.tween_property(card, "scale", Vector2(1.04, 1.04), 0.12).set_ease(Tween.EASE_OUT)
			tween.tween_property(card, "modulate", Color(1.15, 1.12, 1.0, 1.0), 0.12)
		else:
			tween.tween_property(card, "modulate:a", 0.2, 0.14)

	tween.chain().tween_callback(_finish_choice.bind(option))


func _finish_choice(option: ChoiceOption) -> void:
	_apply_choice(option)
	_play_choice_audio(option)
	_play_choice_impact_vfx(option)

	if option.is_risky and option.risky_wave_penalty > 0.0:
		WaveManager.register_risky_penalty(option.risky_wave_penalty)

	var choice_id: StringName = option.get_choice_id()
	print("[ChoiceScreen] Выбрано: %s (%s)" % [_resolve_option_title(option), choice_id])
	EventBus.upgrade_selected.emit(choice_id, _current_wave)

	hide()
	_options.clear()
	_stop_card_tweens()


func _play_choice_audio(option: ChoiceOption) -> void:
	AudioManager.play_sfx(&"choice_selected", randf_range(0.98, 1.02))
	var reward_type: StringName = option.get_effective_reward_type()
	if (
		reward_type == ChoiceOption.TYPE_STAT_UPGRADE
		or reward_type == ChoiceOption.TYPE_HERO_SKILL
	):
		AudioManager.play_sfx(&"upgrade_applied", randf_range(0.96, 1.04))


func _play_choice_impact_vfx(option: ChoiceOption) -> void:
	var is_legendary_module: bool = (
		option.get_effective_reward_type() == ChoiceOption.TYPE_MODULE
		and option.linked_module != null
		and option.linked_module.rarity == &"LEGENDARY"
	)
	var is_risky: bool = option.is_risky or option.choice_type == ChoiceOption.TYPE_RISK

	if is_legendary_module:
		ScreenShake.shake(12.0, 0.5, ScreenShake.SHAKE_EXPLOSION)
		VfxSpawner.trigger_screen_flash(Color(1.0, 0.82, 0.35, 0.5), 0.32)
	elif is_risky:
		ScreenShake.shake(8.0, 0.35, ScreenShake.SHAKE_HEAVY)
		VfxSpawner.trigger_screen_flash(Color(0.95, 0.25, 0.22, 0.38), 0.24)


func _apply_choice(option: ChoiceOption) -> void:
	var reward_type: StringName = option.get_effective_reward_type()
	match reward_type:
		ChoiceOption.TYPE_MODULE:
			_apply_module_choice(option.linked_module, option.is_risky)
		ChoiceOption.TYPE_HERO_SKILL:
			_apply_hero_skill_choice(option)
		ChoiceOption.TYPE_STAT_UPGRADE:
			_apply_stat_upgrade_choice(option)
		_:
			push_warning("ChoiceScreen: unsupported reward type '%s'." % reward_type)


func _apply_module_choice(module: CoreModuleData, _risky: bool = false) -> void:
	if module == null:
		push_warning("ChoiceScreen: MODULE choice has no linked_module.")
		return

	var core: CoreTower = _get_core_tower()
	if core == null:
		return

	for slot_index: int in core.slots.size():
		if core.can_install_module(module, slot_index):
			if core.install_module_to_slot(module, slot_index):
				print("[ChoiceScreen] Модуль '%s' → слот %d." % [module.id, slot_index])
				return

	for slot_index: int in core.slots.size():
		var slot: CoreModuleSlot = core.get_slot(slot_index)
		if slot == null or slot.current_module == null:
			continue
		if not slot.can_accept_module(module):
			continue
		if core.replace_module(slot_index, module):
			print("[ChoiceScreen] Слот %d заменён на '%s'." % [slot_index, module.id])
			return

	push_warning("ChoiceScreen: не удалось установить модуль '%s'." % module.id)


func _apply_hero_skill_choice(option: ChoiceOption) -> void:
	var skill: HeroSkillData = option.linked_skill
	if skill == null:
		push_warning("ChoiceScreen: HERO_SKILL has no linked_skill.")
		return

	var modifiers: Array[StatModifier] = _modifiers_for_skill(skill, option.is_risky)
	if modifiers.is_empty():
		push_warning("ChoiceScreen: skill '%s' has no mapped modifiers yet." % skill.id)
		return

	var bonus_id: StringName = StringName("skill_%s" % skill.id)
	ModifierManager.register_module_modifiers(bonus_id, modifiers, false)
	_refresh_combat_entities()
	print("[ChoiceScreen] Навык '%s' применён." % skill.id)


func _apply_stat_upgrade_choice(option: ChoiceOption) -> void:
	var upgrade: UpgradeData = option.linked_upgrade
	if upgrade == null:
		push_warning("ChoiceScreen: STAT_UPGRADE has no linked_upgrade.")
		return

	var modifiers: Array[StatModifier] = _modifiers_for_upgrade(upgrade, option.is_risky)
	var bonus_id: StringName = StringName("upgrade_%s" % upgrade.id)
	ModifierManager.register_module_modifiers(bonus_id, modifiers, false)
	_refresh_combat_entities()
	print("[ChoiceScreen] Апгрейд '%s' применён." % upgrade.id)


func _modifiers_for_upgrade(upgrade: UpgradeData, risky: bool) -> Array[StatModifier]:
	var modifier: StatModifier = StatModifier.new()
	modifier.stat_name = upgrade.effect_id
	modifier.value = upgrade.value
	modifier.is_percentage = upgrade.is_percentage
	modifier.is_additive = true
	if risky:
		modifier.value *= _get_risk_reward_multiplier()
	return [modifier]


func _get_risk_reward_multiplier() -> float:
	if choice_pool != null:
		return choice_pool.risky_reward_multiplier
	return 1.5


func _modifiers_for_skill(skill: HeroSkillData, risky: bool) -> Array[StatModifier]:
	var modifier: StatModifier = StatModifier.new()
	modifier.is_percentage = true
	modifier.is_additive = true

	match skill.id:
		&"power_strike":
			modifier.stat_name = &"hero_damage"
			modifier.value = 12.0
		&"swift_step":
			modifier.stat_name = &"hero_attack_speed"
			modifier.value = 15.0
		_:
			return []

	if risky:
		modifier.value *= _get_risk_reward_multiplier()
	return [modifier]


func _refresh_combat_entities() -> void:
	var core: CoreTower = _get_core_tower()
	if core != null:
		core.refresh_combat_stats()

	var hero: Hero = _get_hero()
	if hero != null:
		hero.refresh_combat_stats()

	ModifierManager.log_full_combat_report()


func _get_hero() -> Hero:
	var node: Node = get_tree().get_first_node_in_group("hero")
	if node is Hero:
		return node as Hero
	return null


func _get_core_tower() -> CoreTower:
	var core_node: Node = get_tree().get_first_node_in_group("core_tower")
	if core_node is CoreTower:
		return core_node as CoreTower

	push_warning("ChoiceScreen: CoreTower not found in group 'core_tower'.")
	return null
