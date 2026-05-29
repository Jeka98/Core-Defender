class_name AuxTowerPickScreen
extends Control

## Overlay to pick an unlocked auxiliary tower before placement (B key).


const GROUP_NAME: String = "aux_tower_pick_screen"

const TITLE_RU: String = "Развёртывание турели"
const SUBTITLE_RU: String = "Выберите тип — установка у позиции героя"
const CANCEL_RU: String = "Отмена (Esc)"

const CARD_MIN_SIZE: Vector2 = Vector2(280.0, 0.0)
const ICON_FRAME_SIZE: Vector2 = Vector2(72.0, 72.0)
const ANIM_DURATION: float = 0.26
const GRID_COLUMNS: int = 2

const DEFAULT_ICON: Texture2D = preload("res://entities/auxiliary_towers/aux_tower_placeholder.svg")

const COLOR_TEXT_DIM: Color = Color(0.62, 0.7, 0.82, 1.0)
const COLOR_TEXT_STAT: Color = Color(0.88, 0.92, 0.98, 1.0)
const COLOR_TEXT_HIGHLIGHT: Color = Color(0.92, 0.96, 1.0, 1.0)

const ROLE_BY_STYLE: Dictionary = {
	AuxiliaryTowerData.AttackStyle.SINGLE_PROJECTILE: {
		&"badge": "Снайпер",
		&"tagline": "Точечный урон",
		&"accent": Color(1.0, 0.72, 0.38, 1.0),
	},
	AuxiliaryTowerData.AttackStyle.AOE_BURST: {
		&"badge": "Мортира",
		&"tagline": "Урон по области",
		&"accent": Color(1.0, 0.55, 0.32, 1.0),
	},
	AuxiliaryTowerData.AttackStyle.SLOWING_SHOT: {
		&"badge": "Крио",
		&"tagline": "Контроль врагов",
		&"accent": Color(0.45, 0.88, 1.0, 1.0),
	},
}

var _hero: Hero = null
var _options: Array[AuxiliaryTowerData] = []
var _pick_locked: bool = false

@onready var _center_panel: PanelContainer = %CenterPanel
@onready var _title_label: Label = %TitleLabel
@onready var _subtitle_label: Label = %SubtitleLabel
@onready var _hint_label: Label = %HintLabel
@onready var _tower_scroll: ScrollContainer = %TowerScroll
@onready var _tower_grid: GridContainer = %TowerGrid
@onready var _cancel_button: Button = %CancelButton
@onready var _status_label: Label = %StatusLabel


func _ready() -> void:
	add_to_group(GROUP_NAME)
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	mouse_filter = Control.MOUSE_FILTER_STOP
	modulate.a = 0.0
	_apply_panel_theme()
	if _center_panel != null:
		_center_panel.scale = Vector2(0.92, 0.92)
	if _subtitle_label != null:
		_subtitle_label.text = SUBTITLE_RU
	if _cancel_button != null:
		_cancel_button.text = CANCEL_RU
		_cancel_button.pressed.connect(_on_cancel_pressed)
	if _tower_scroll != null:
		_tower_scroll.clip_contents = true
	if _tower_grid != null:
		_tower_grid.columns = GRID_COLUMNS


func _apply_panel_theme() -> void:
	if _center_panel == null:
		return
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.08, 0.12, 0.97)
	style.border_color = Color(0.35, 0.55, 0.85, 0.85)
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	style.shadow_size = 12
	style.content_margin_left = 4.0
	style.content_margin_top = 4.0
	style.content_margin_right = 4.0
	style.content_margin_bottom = 4.0
	_center_panel.add_theme_stylebox_override(&"panel", style)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed(&"pause_game") or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_cancel_pick()


func open_for_hero(hero: Hero) -> void:
	if not is_node_ready():
		await ready
	if hero == null or not is_instance_valid(hero):
		return

	_hero = hero
	_pick_locked = false
	_options = hero.get_unlocked_aux_tower_options()
	if _options.is_empty():
		push_warning("AuxTowerPickScreen: no unlocked towers.")
		return

	_build_tower_cards()
	_update_hint_label()
	if _status_label != null:
		_status_label.text = ""

	_title_label.text = TITLE_RU
	_play_show_animation()
	show()
	move_to_front()
	GameManager.pause_for_overlay()
	AudioManager.play_sfx(&"module_installed", randf_range(0.95, 1.05), -3.0)


func close_picker() -> void:
	if not visible:
		return
	hide()
	_hero = null
	_options.clear()
	_pick_locked = false
	if GameManager.is_overlay_pause():
		GameManager.resume_game()


func _cancel_pick() -> void:
	close_picker()


func _on_cancel_pressed() -> void:
	_cancel_pick()


func _build_tower_cards() -> void:
	for child: Node in _tower_grid.get_children():
		child.queue_free()

	for index: int in _options.size():
		var tower_data: AuxiliaryTowerData = _options[index]
		_tower_grid.add_child(_create_tower_card(tower_data, index))


func _create_tower_card(tower_data: AuxiliaryTowerData, option_index: int) -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = CARD_MIN_SIZE
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.clip_contents = true

	var can_afford: bool = GameManager.player_essence >= tower_data.essence_cost
	var can_place: bool = _hero != null and _hero.can_place_aux_tower_at_deploy_position(tower_data)
	var is_enabled: bool = can_afford and can_place
	var accent: Color = _get_role_accent(tower_data)

	var base_style: StyleBoxFlat = _create_card_stylebox(accent, false, is_enabled)
	var hover_style: StyleBoxFlat = _create_card_stylebox(accent, true, is_enabled)
	card.add_theme_stylebox_override(&"panel", base_style)
	card.set_meta(&"base_style", base_style)
	card.set_meta(&"hover_style", hover_style)
	card.set_meta(&"option_index", option_index)
	card.set_meta(&"is_enabled", is_enabled)
	card.modulate = Color.WHITE if is_enabled else Color(0.68, 0.7, 0.76, 0.94)

	if is_enabled:
		card.gui_input.connect(_on_card_gui_input.bind(option_index))
		card.mouse_entered.connect(_on_card_mouse_entered.bind(card))
		card.mouse_exited.connect(_on_card_mouse_exited.bind(card))
	else:
		card.tooltip_text = _get_disabled_reason(tower_data, can_afford, can_place)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override(&"margin_left", 14)
	margin.add_theme_constant_override(&"margin_top", 12)
	margin.add_theme_constant_override(&"margin_right", 14)
	margin.add_theme_constant_override(&"margin_bottom", 12)
	card.add_child(margin)

	var root_column: VBoxContainer = VBoxContainer.new()
	root_column.add_theme_constant_override(&"separation", 10)
	margin.add_child(root_column)

	root_column.add_child(_create_card_header(tower_data, accent))
	root_column.add_child(_create_feature_panel(tower_data, accent))
	root_column.add_child(_create_stats_block(tower_data))
	root_column.add_child(_create_footer_row(tower_data, can_afford, is_enabled))

	return card


func _create_card_header(tower_data: AuxiliaryTowerData, accent: Color) -> HBoxContainer:
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override(&"separation", 12)

	var icon_frame: PanelContainer = PanelContainer.new()
	icon_frame.custom_minimum_size = ICON_FRAME_SIZE
	var frame_style: StyleBoxFlat = StyleBoxFlat.new()
	frame_style.bg_color = accent.darkened(0.55)
	frame_style.border_color = accent
	frame_style.set_border_width_all(2)
	frame_style.set_corner_radius_all(10)
	icon_frame.add_theme_stylebox_override(&"panel", frame_style)

	var icon_center: CenterContainer = CenterContainer.new()
	icon_frame.add_child(icon_center)

	var icon_rect: TextureRect = TextureRect.new()
	icon_rect.custom_minimum_size = Vector2(52.0, 52.0)
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.texture = tower_data.icon if tower_data.icon != null else DEFAULT_ICON
	icon_rect.modulate = tower_data.tower_tint
	icon_center.add_child(icon_rect)

	header.add_child(icon_frame)

	var title_block: VBoxContainer = VBoxContainer.new()
	title_block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_block.add_theme_constant_override(&"separation", 4)
	header.add_child(title_block)

	var name_label: Label = Label.new()
	name_label.text = _get_display_name(tower_data)
	name_label.add_theme_font_size_override(&"font_size", 19)
	title_block.add_child(name_label)

	title_block.add_child(_create_role_badge(tower_data, accent))

	if tower_data.description != "":
		var desc: Label = Label.new()
		desc.text = tower_data.description
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override(&"font_size", 12)
		desc.add_theme_color_override(&"font_color", COLOR_TEXT_DIM)
		title_block.add_child(desc)

	return header


func _create_role_badge(tower_data: AuxiliaryTowerData, accent: Color) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)

	var role: Dictionary = ROLE_BY_STYLE.get(tower_data.attack_style, {}) as Dictionary
	var badge_text: String = String(role.get(&"badge", "Турель"))
	var tagline: String = String(role.get(&"tagline", ""))

	var badge: Label = Label.new()
	badge.text = "  %s  " % badge_text
	badge.add_theme_font_size_override(&"font_size", 12)
	badge.add_theme_color_override(&"font_color", accent.lightened(0.15))

	var badge_bg: StyleBoxFlat = StyleBoxFlat.new()
	badge_bg.bg_color = accent.darkened(0.7)
	badge_bg.set_corner_radius_all(6)
	badge_bg.content_margin_left = 6.0
	badge_bg.content_margin_right = 6.0
	badge_bg.content_margin_top = 2.0
	badge_bg.content_margin_bottom = 2.0
	# Label can't use stylebox directly — wrap in Panel
	var badge_panel: PanelContainer = PanelContainer.new()
	badge_panel.add_theme_stylebox_override(&"panel", badge_bg)
	badge_panel.add_child(badge)
	row.add_child(badge_panel)

	if tagline != "":
		var tag: Label = Label.new()
		tag.text = tagline
		tag.add_theme_font_size_override(&"font_size", 12)
		tag.add_theme_color_override(&"font_color", COLOR_TEXT_DIM)
		row.add_child(tag)

	return row


func _create_feature_panel(tower_data: AuxiliaryTowerData, accent: Color) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = accent.darkened(0.82)
	style.border_color = accent
	style.border_width_left = 4
	style.border_width_top = 0
	style.border_width_right = 0
	style.border_width_bottom = 0
	style.set_corner_radius_all(8)
	style.content_margin_left = 12.0
	style.content_margin_top = 8.0
	style.content_margin_right = 10.0
	style.content_margin_bottom = 8.0
	panel.add_theme_stylebox_override(&"panel", style)

	var feature_label: Label = Label.new()
	feature_label.text = _get_feature_text(tower_data)
	feature_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feature_label.add_theme_font_size_override(&"font_size", 13)
	feature_label.add_theme_color_override(&"font_color", COLOR_TEXT_HIGHLIGHT)
	panel.add_child(feature_label)

	return panel


func _create_stats_block(tower_data: AuxiliaryTowerData) -> VBoxContainer:
	var stats: VBoxContainer = VBoxContainer.new()
	stats.add_theme_constant_override(&"separation", 5)

	var header: Label = Label.new()
	header.text = "Характеристики"
	header.add_theme_font_size_override(&"font_size", 11)
	header.add_theme_color_override(&"font_color", COLOR_TEXT_DIM)
	stats.add_child(header)

	stats.add_child(_create_stat_row("Урон за выстрел", str(tower_data.attack_damage)))
	stats.add_child(_create_stat_row("Скорострельность", "%.1f с" % tower_data.attack_interval))
	stats.add_child(_create_stat_row("Дальность", "%.0f px" % tower_data.attack_range))
	stats.add_child(_create_stat_row("DPS (примерно)", "%.1f" % _estimate_dps(tower_data)))

	for extra_row: HBoxContainer in _create_extra_stat_rows(tower_data):
		stats.add_child(extra_row)

	stats.add_child(_create_stat_row("От ядра (мин.)", "%.0f px" % tower_data.min_distance_from_core))
	stats.add_child(_create_stat_row("От турели (мин.)", "%.0f px" % tower_data.min_distance_from_tower))

	return stats


func _create_extra_stat_rows(tower_data: AuxiliaryTowerData) -> Array[HBoxContainer]:
	var rows: Array[HBoxContainer] = []
	match tower_data.attack_style:
		AuxiliaryTowerData.AttackStyle.AOE_BURST:
			rows.append(_create_stat_row("Радиус AoE", "%.0f px" % tower_data.aoe_radius, Color(1.0, 0.7, 0.4)))
		AuxiliaryTowerData.AttackStyle.SLOWING_SHOT:
			rows.append(
				_create_stat_row(
					"Замедление",
					"%.0f%% на %.1f с" % [tower_data.slow_factor * 100.0, tower_data.slow_duration],
					Color(0.5, 0.9, 1.0),
				)
			)
		_:
			rows.append(_create_stat_row("Тип цели", "Ближайший враг", Color(0.85, 0.9, 1.0)))
	return rows


func _create_stat_row(label_text: String, value_text: String, value_color: Color = COLOR_TEXT_STAT) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)

	var label: Label = Label.new()
	label.text = label_text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override(&"font_size", 13)
	label.add_theme_color_override(&"font_color", COLOR_TEXT_DIM)
	row.add_child(label)

	var value: Label = Label.new()
	value.text = value_text
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.add_theme_font_size_override(&"font_size", 13)
	value.add_theme_color_override(&"font_color", value_color)
	row.add_child(value)

	return row


func _create_footer_row(
	tower_data: AuxiliaryTowerData,
	can_afford: bool,
	is_enabled: bool,
) -> HBoxContainer:
	var footer: HBoxContainer = HBoxContainer.new()
	footer.add_theme_constant_override(&"separation", 8)

	var cost_panel: PanelContainer = PanelContainer.new()
	var cost_style: StyleBoxFlat = StyleBoxFlat.new()
	cost_style.bg_color = Color(0.08, 0.2, 0.14, 0.95) if can_afford else Color(0.22, 0.1, 0.1, 0.95)
	cost_style.border_color = Color(0.45, 0.95, 0.65, 1.0) if can_afford else Color(0.9, 0.35, 0.32, 1.0)
	cost_style.set_border_width_all(1)
	cost_style.set_corner_radius_all(8)
	cost_style.content_margin_left = 10.0
	cost_style.content_margin_right = 10.0
	cost_style.content_margin_top = 5.0
	cost_style.content_margin_bottom = 5.0
	cost_panel.add_theme_stylebox_override(&"panel", cost_style)

	var cost_label: Label = Label.new()
	if tower_data.essence_cost <= 0:
		cost_label.text = "◆ Бесплатно"
	else:
		cost_label.text = "◆ %d Essence" % tower_data.essence_cost
	cost_label.add_theme_font_size_override(&"font_size", 14)
	cost_label.add_theme_color_override(
		&"font_color",
		Color(0.55, 1.0, 0.75, 1.0) if can_afford else Color(1.0, 0.5, 0.45, 1.0),
	)
	cost_panel.add_child(cost_label)
	footer.add_child(cost_panel)

	var hint: Label = Label.new()
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.text = "Нажмите, чтобы установить" if is_enabled else "Недоступно"
	hint.add_theme_font_size_override(&"font_size", 12)
	hint.add_theme_color_override(
		&"font_color",
		Color(0.7, 0.85, 1.0, 0.9) if is_enabled else Color(0.75, 0.55, 0.55, 1.0),
	)
	footer.add_child(hint)

	return footer


func _get_display_name(tower_data: AuxiliaryTowerData) -> String:
	if tower_data.display_name != "":
		return tower_data.display_name
	return String(tower_data.id)


func _get_role_accent(tower_data: AuxiliaryTowerData) -> Color:
	var role: Dictionary = ROLE_BY_STYLE.get(tower_data.attack_style, {}) as Dictionary
	if role.has(&"accent"):
		return role[&"accent"] as Color
	return tower_data.tower_tint


func _get_feature_text(tower_data: AuxiliaryTowerData) -> String:
	match tower_data.attack_style:
		AuxiliaryTowerData.AttackStyle.AOE_BURST:
			return (
				"Взрыв по области: бьёт всех врагов в радиусе %.0f px без снаряда — "
				% tower_data.aoe_radius
				+ "сильна против плотных групп."
			)
		AuxiliaryTowerData.AttackStyle.SLOWING_SHOT:
			return (
				"Крио-выстрелы замедляют цель до %.0f%% скорости на %.1f с — "
				% [tower_data.slow_factor * 100.0, tower_data.slow_duration]
				+ "даёт ядру и герою время на ответ."
			)
		_:
			if tower_data.attack_damage >= 12:
				return (
					"Снайперский режим: высокий урон (%d) по одной цели на дистанции до %.0f px. "
					% [tower_data.attack_damage, tower_data.attack_range]
					+ "Лучший выбор для элитных целей."
				)
			return (
				"Классическая турель: стабильно атакует ближайшего врага в радиусе %.0f px. "
				% tower_data.attack_range
				+ "Универсальный вариант на любую волну."
			)


func _estimate_dps(tower_data: AuxiliaryTowerData) -> float:
	if tower_data.attack_interval <= 0.0:
		return 0.0
	return float(tower_data.attack_damage) / tower_data.attack_interval


func _create_card_stylebox(accent: Color, hover: bool, enabled: bool) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	if hover and enabled:
		style.bg_color = Color(0.12, 0.15, 0.22, 0.98)
		style.border_color = accent.lightened(0.2)
		style.set_border_width_all(2)
		style.shadow_size = 0
	else:
		style.bg_color = Color(0.09, 0.11, 0.16, 0.96)
		style.border_color = accent.darkened(0.15) if enabled else Color(0.35, 0.38, 0.45, 0.8)
		style.set_border_width_all(1)
		style.shadow_size = 0
	style.set_corner_radius_all(10)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.0)
	return style


func _get_disabled_reason(
	tower_data: AuxiliaryTowerData,
	can_afford: bool,
	can_place: bool,
) -> String:
	if not can_afford:
		return "Не хватает Essence (нужно %d)." % tower_data.essence_cost
	if not can_place:
		return "Слишком близко к ядру или другой турели — отойдите и попробуйте снова."
	return ""


func _on_card_gui_input(event: InputEvent, option_index: int) -> void:
	if _pick_locked:
		return
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_LEFT and mouse_event.pressed:
			_select_option(option_index)


func _on_card_mouse_entered(card: PanelContainer) -> void:
	if _pick_locked:
		return
	var hover_style: StyleBoxFlat = card.get_meta(&"hover_style") as StyleBoxFlat
	if hover_style != null:
		card.add_theme_stylebox_override(&"panel", hover_style)
	card.modulate = Color(1.05, 1.05, 1.08, 1.0)


func _on_card_mouse_exited(card: PanelContainer) -> void:
	var base_style: StyleBoxFlat = card.get_meta(&"base_style") as StyleBoxFlat
	if base_style != null:
		card.add_theme_stylebox_override(&"panel", base_style)
	var enabled: bool = bool(card.get_meta(&"is_enabled", true))
	card.modulate = Color.WHITE if enabled else Color(0.68, 0.7, 0.76, 0.94)


func _select_option(option_index: int) -> void:
	if _pick_locked or _hero == null:
		return
	if option_index < 0 or option_index >= _options.size():
		return

	var tower_data: AuxiliaryTowerData = _options[option_index]
	_pick_locked = true

	if not _hero.try_finish_aux_tower_deploy(tower_data):
		_pick_locked = false
		if _status_label != null:
			_status_label.text = _get_disabled_reason(
				tower_data,
				GameManager.player_essence >= tower_data.essence_cost,
				_hero.can_place_aux_tower_at_deploy_position(tower_data),
			)
		return

	AudioManager.play_sfx(&"module_installed", randf_range(0.98, 1.04))
	close_picker()


func _update_hint_label() -> void:
	if _hint_label == null:
		return
	var essence: int = GameManager.player_essence
	var placed: int = _hero.get_placed_auxiliary_tower_count() if _hero != null else 0
	var max_count: int = _hero.max_auxiliary_towers if _hero != null else 3
	_hint_label.text = (
		"Позиция героя  •  Essence: %d  •  Турели на карте: %d / %d"
		% [essence, placed, max_count]
	)


func _play_show_animation() -> void:
	modulate.a = 0.0
	if _center_panel != null:
		_center_panel.scale = Vector2(0.9, 0.9)
	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "modulate:a", 1.0, ANIM_DURATION).set_ease(Tween.EASE_OUT)
	if _center_panel != null:
		tween.tween_property(_center_panel, "scale", Vector2.ONE, ANIM_DURATION).set_trans(Tween.TRANS_BACK)
