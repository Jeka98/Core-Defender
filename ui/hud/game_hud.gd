class_name GameHUD
extends Control

## In-game HUD — top/bottom bars, timers, synergies, floating loot text.


const COLOR_HP_OK: Color = Color(0.35, 0.82, 0.55, 1.0)
const COLOR_HP_WARN: Color = Color(0.95, 0.35, 0.32, 1.0)
const COLOR_HP_LOW_THRESHOLD: float = 0.3

const SYNERGY_DISPLAY_NAMES: Dictionary = {
	&"tesla_overload": "Перегрузка Tesla",
	&"defensive_network": "Оборонительная сеть",
	&"frost_conduct": "Морозная проводимость",
	&"plasma_storm": "Плазменный шторм",
	&"essence_cascade": "Каскад эссенции",
	&"offense_volley": "Шквал атаки",
	&"economy_greed": "Жадность",
	&"legendary_resonance": "Легендарный резонанс",
}

const SYNERGY_TOOLTIPS: Dictionary = {
	&"tesla_overload": "2+ модуля Tesla: +50% урона ядра.",
	&"defensive_network": "2+ модуля защиты: +30% защиты ядра.",
	&"frost_conduct": "Chill + Tesla: +12% урона ядра.",
	&"plasma_storm": "2+ energy: +15% скорости атаки.",
	&"essence_cascade": "2+ essence/economy: +20% эссенции.",
	&"offense_volley": "3+ OFFENSE: +18% урона ядра.",
	&"economy_greed": "2+ ECONOMY: +10% эссенции.",
	&"legendary_resonance": "Burn + легендарный модуль: +25% урона.",
}

const STAT_LABELS_RU: Dictionary = {
	&"core_damage": "урон ядра",
	&"core_attack_speed": "скорость атаки ядра",
	&"core_defense": "защита ядра",
	&"core_max_hp": "макс. HP ядра",
	&"hero_damage": "урон героя",
	&"hero_attack_speed": "скорость атаки героя",
	&"hero_move_speed": "скорость героя",
	&"essence_gained": "получаемая эссенция",
	&"aether_earned": "получаемый эфир",
}

const CATEGORY_LABELS_RU: Dictionary = {
	&"OFFENSE": "Атака",
	&"DEFENSE": "Защита",
	&"UTILITY": "Утилита",
	&"ECONOMY": "Экономика",
	&"СИНЕРГИЯ": "Синергия",
	&"ЗАБЕГ": "Забег",
}

const MODULE_DISPLAY_NAMES_RU: Dictionary = {
	&"test_attack_coil": "Катушка атаки",
	&"test_attack_module": "Боевой модуль",
	&"test_defensive_shell": "Защитная оболочка",
	&"test_barrier_node": "Барьерный узел",
	&"test_economy_core": "Эконом-ядро",
	&"test_overcharge": "Реле перегрузки",
	&"test_legendary_rift": "Легендарный разлом",
	&"test_unique_legendary": "Уникальный легендарный модуль",
	&"plasma_lance": "Плазменное копьё",
	&"frost_prism": "Морозная призма",
	&"solar_flare": "Солнечная вспышка",
	&"void_anchor": "Якорь пустоты",
	&"essence_harvester": "Сборщик эссенции",
	&"overclock_matrix": "Матрица разгона",
	&"arc_capacitor": "Дуговой конденсатор",
	&"gravity_well": "Гравитационный колодец",
	&"magma_core": "Магмовое ядро",
	&"quantum_splitter": "Квантовый расщепитель",
	&"chronometer": "Хронометр",
	&"shield_swarm": "Рой щитов",
}

const RARITY_COLORS: Dictionary = {
	&"COMMON": Color(0.55, 0.62, 0.72, 1.0),
	&"RARE": Color(0.35, 0.65, 1.0, 1.0),
	&"EPIC": Color(0.75, 0.4, 1.0, 1.0),
	&"LEGENDARY": Color(1.0, 0.78, 0.25, 1.0),
}

const DEFAULT_MODULE_ICON: Texture2D = preload("res://entities/core_tower/core_placeholder.svg")
const DEFAULT_SKILL_ICON: Texture2D = preload("res://entities/hero/hero_placeholder.svg")

const FLOATING_TEXT_SCENE: PackedScene = preload("res://ui/hud/hud_floating_text.tscn")

const SPEED_BUTTON_LABELS: PackedStringArray = ["1x", "2x", "3x"]
const CHEAT_AETHER_AMOUNT: int = 1000
## Extra gap between top/bottom HUD bars and side drawers / tower picker.
const HUD_MIDDLE_GAP: float = 10.0


@onready var _root: Control = %HUDRoot
@onready var _top_bar: PanelContainer = %TopBar
@onready var _bottom_bar: PanelContainer = %BottomBar
@onready var _core_hp_bar: ProgressBar = %CoreHpBar
@onready var _core_hp_label: Label = %CoreHpLabel
@onready var _wave_label: Label = %WaveLabel
@onready var _essence_panel: Control = %EssencePanel
@onready var _essence_label: Label = %EssenceLabel
@onready var _aether_label: Label = %AetherLabel
@onready var _aux_count_label: Label = %AuxCountLabel
@onready var _aux_icon_slots: Array[ColorRect] = [%AuxIcon0, %AuxIcon1, %AuxIcon2]
@onready var _timer_panel: PanelContainer = %TimerPanel
@onready var _timer_label: Label = %TimerLabel
@onready var _left_drawer: HudSlidePanel = %LeftUpgradesDrawer
@onready var _right_drawer: HudSlidePanel = %RightStatsDrawer
@onready var _aux_tower_pick: Control = %AuxTowerPickScreen
@onready var _floating_layer: Control = %FloatingTextLayer
@onready var _low_hp_pulse: ColorRect = %LowHpPulse
@onready var _pause_button: Button = %PauseButton
@onready var _cheat_aether_button: Button = %CheatAetherButton
@onready var _speed_panel: Control = %SpeedPanel
@onready var _speed_value_label: Label = %SpeedValueLabel
@onready var _speed_buttons: Array[Button] = [%SpeedButton1x, %SpeedButton2x, %SpeedButton3x]


var _core_tower: CoreTower = null
var _hero: Hero = null
var _max_aux_towers: int = 3
var _low_hp_pulse_time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_setup_drawer_panels()
	_setup_speed_and_pause_controls()
	_setup_cheat_buttons()
	_apply_visibility_for_state(GameManager.current_game_state)
	_update_speed_display()
	_fade_hud_in()
	get_viewport().size_changed.connect(_on_viewport_size_changed)
	call_deferred(&"_layout_middle_zone")


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		call_deferred(&"_layout_middle_zone")


func _on_viewport_size_changed() -> void:
	call_deferred(&"_layout_middle_zone")


func _layout_middle_zone() -> void:
	if _root == null or _top_bar == null or _bottom_bar == null:
		return

	var top_inset: float = _top_bar.position.y + _top_bar.size.y + HUD_MIDDLE_GAP
	var bottom_inset: float = _root.size.y - _bottom_bar.position.y + HUD_MIDDLE_GAP

	if _left_drawer != null:
		_left_drawer.apply_strip_insets(top_inset, bottom_inset)
	if _right_drawer != null:
		_right_drawer.apply_strip_insets(top_inset, bottom_inset)
	if _aux_tower_pick != null:
		_aux_tower_pick.offset_top = top_inset
		_aux_tower_pick.offset_bottom = -bottom_inset


func _setup_drawer_panels() -> void:
	if _left_drawer != null:
		_left_drawer.configure_title("Улучшения забега")
		_left_drawer.panel_toggled.connect(_on_left_drawer_toggled)
	if _right_drawer != null:
		_right_drawer.configure_title("Характеристики")
		_right_drawer.panel_toggled.connect(_on_right_drawer_toggled)


func _on_left_drawer_toggled(is_open: bool) -> void:
	if is_open:
		update_upgrades_drawer()


func _on_right_drawer_toggled(is_open: bool) -> void:
	if is_open:
		update_stats_drawer()


func _process(delta: float) -> void:
	if not visible:
		return
	_update_timer_section()
	_update_low_hp_pulse(delta)


## Called from Main after arena entities exist.
func setup(core_tower: CoreTower, hero: Hero) -> void:
	_core_tower = core_tower
	_hero = hero
	if _hero != null:
		_max_aux_towers = _hero.max_auxiliary_towers

	_refresh_all_sections()


func connect_event_bus() -> void:
	EventBus.game_state_changed.connect(_on_game_state_changed)
	EventBus.run_started.connect(_on_run_started)
	EventBus.core_damaged.connect(_on_core_damaged)
	EventBus.core_upgraded.connect(_on_core_or_synergy_changed)
	EventBus.module_removed.connect(_on_core_or_synergy_changed)
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.wave_cleared.connect(_on_wave_cleared)
	EventBus.essence_gained.connect(_on_essence_gained)
	EventBus.essence_spent.connect(_on_essence_spent)
	EventBus.synergy_activated.connect(_on_synergy_changed)
	EventBus.synergy_deactivated.connect(_on_synergy_changed)
	EventBus.auxiliary_tower_placed.connect(_on_aux_tower_changed)
	EventBus.auxiliary_tower_picked_up.connect(_on_aux_tower_changed)
	EventBus.upgrade_choices_offered.connect(_on_upgrade_choices_offered)
	EventBus.game_over.connect(_on_game_over)
	EventBus.loot_collected.connect(_on_loot_collected)
	GameSpeedController.speed_changed.connect(_on_speed_changed)


func _setup_speed_and_pause_controls() -> void:
	if _pause_button != null:
		_pause_button.pressed.connect(_on_pause_button_pressed)

	for i: int in _speed_buttons.size():
		var button: Button = _speed_buttons[i]
		if button == null:
			continue
		if i < SPEED_BUTTON_LABELS.size():
			button.text = SPEED_BUTTON_LABELS[i]
		button.pressed.connect(_on_speed_button_pressed.bind(i))


func _setup_cheat_buttons() -> void:
	if _cheat_aether_button == null:
		return
	_cheat_aether_button.pressed.connect(_on_cheat_aether_pressed)
	_cheat_aether_button.mouse_filter = Control.MOUSE_FILTER_STOP


func _on_cheat_aether_pressed() -> void:
	MetaProgressionManager.add_meta_currency(CHEAT_AETHER_AMOUNT)
	update_aether_section()
	AudioManager.play_sfx(&"essence_pickup", randf_range(0.95, 1.05), -2.0)
	print("[Cheat] +%d Aether (всего %d)." % [CHEAT_AETHER_AMOUNT, MetaProgressionManager.meta_currency])


func _on_pause_button_pressed() -> void:
	if not GameSpeedController.can_toggle_pause():
		return
	if GameManager.current_game_state == GameManager.GameState.PAUSED:
		GameManager.resume_game()
	else:
		GameManager.pause_game()


func _on_speed_button_pressed(index: int) -> void:
	GameSpeedController.set_run_speed_index(index)


func _on_speed_changed(_multiplier: float) -> void:
	_update_speed_display()


func _update_speed_display() -> void:
	if _speed_value_label != null:
		_speed_value_label.text = GameSpeedController.get_speed_label()

	var active_index: int = GameSpeedController.get_run_speed_index()
	for i: int in _speed_buttons.size():
		var button: Button = _speed_buttons[i]
		if button == null:
			continue
		button.disabled = GameManager.current_game_state != GameManager.GameState.PLAYING
		button.modulate = Color(1.15, 1.12, 0.85, 1.0) if i == active_index else Color.WHITE


# --- Section updates (extend here for new HUD blocks) ---


func update_core_health_section() -> void:
	if _core_tower == null:
		return

	var current_hp: int = _core_tower.current_hp
	var max_hp: int = maxi(_core_tower.max_hp, 1)
	var ratio: float = clampf(float(current_hp) / float(max_hp), 0.0, 1.0)

	_core_hp_bar.max_value = max_hp
	_core_hp_bar.value = current_hp
	_core_hp_label.text = "%d / %d" % [current_hp, max_hp]

	var fill_color: Color = COLOR_HP_OK if ratio > COLOR_HP_LOW_THRESHOLD else COLOR_HP_WARN
	var fill_style: StyleBoxFlat = _core_hp_bar.get_theme_stylebox(&"fill") as StyleBoxFlat
	if fill_style != null:
		fill_style.bg_color = fill_color

	_low_hp_pulse.visible = ratio <= COLOR_HP_LOW_THRESHOLD and ratio > 0.0


func update_wave_section(wave_number: int = -1) -> void:
	var wave: int = wave_number
	if wave < 0:
		wave = maxi(GameManager.current_wave, WaveManager.current_wave)
	_wave_label.text = "Волна %d" % wave


func update_essence_section(new_total: int = -1, pop_amount: int = 0) -> void:
	var total: int = new_total if new_total >= 0 else GameManager.player_essence
	_essence_label.text = str(total)

	if pop_amount > 0:
		_play_essence_pop_animation()


func update_aether_section() -> void:
	_aether_label.text = str(MetaProgressionManager.meta_currency)


func update_auxiliary_towers_section() -> void:
	var placed: int = 0
	if _hero != null:
		placed = _hero.get_placed_auxiliary_tower_count()

	_aux_count_label.text = "%d / %d" % [placed, _max_aux_towers]

	for index: int in _aux_icon_slots.size():
		var icon: ColorRect = _aux_icon_slots[index]
		if icon == null:
			continue
		var active: bool = index < placed
		icon.modulate = Color(0.55, 0.75, 0.95, 1.0) if active else Color(0.35, 0.38, 0.42, 0.55)


func update_timer_section() -> void:
	if WaveManager.is_waiting_for_choice():
		_timer_panel.visible = true
		_timer_label.text = "Выбор улучшения"
		return

	if WaveManager.is_intermission_active():
		_timer_panel.visible = true
		var seconds_left: float = ceilf(WaveManager.get_intermission_time_left())
		_timer_label.text = "Перерыв: %d с" % int(seconds_left)
		return

	if WaveManager.is_wave_active():
		_timer_panel.visible = true
		var remaining: int = WaveManager.get_enemies_remaining()
		_timer_label.text = "Враги: %d" % remaining
		return

	_timer_panel.visible = false


func update_upgrades_drawer() -> void:
	if _left_drawer == null:
		return
	var list: VBoxContainer = _left_drawer.get_content_list()
	if list == null:
		return
	_clear_container_children(list)

	var has_any: bool = false

	if _core_tower != null:
		var modules: Array[CoreModuleData] = _core_tower.get_all_active_modules()
		for module: CoreModuleData in modules:
			if module == null:
				continue
			has_any = true
			var module_title: String = _resolve_module_title(module)
			var module_desc: String = _build_module_description(module)
			list.add_child(_create_upgrade_entry(
				module_title,
				module_desc,
				module.icon if module.icon != null else DEFAULT_MODULE_ICON,
				_translate_category(module.category),
				String(module.rarity),
				module.visual_tint,
			))

	var synergy_ids: Array[StringName] = SynergyManager.get_active_synergy_ids()
	for synergy_id: StringName in synergy_ids:
		has_any = true
		var title: String = String(SYNERGY_DISPLAY_NAMES.get(synergy_id, synergy_id))
		var tip: String = String(SYNERGY_TOOLTIPS.get(synergy_id, "Активная синергия"))
		list.add_child(_create_upgrade_entry(
			title,
			tip,
			DEFAULT_MODULE_ICON,
			"СИНЕРГИЯ",
			"RARE",
			Color(0.45, 0.78, 1.0, 1.0),
		))

	for bonus_id: StringName in ModifierManager.get_run_bonus_source_ids():
		has_any = true
		var bonus_info: Dictionary = _resolve_run_bonus_display(bonus_id)
		var bonus_title: String = String(bonus_info.get("title", _format_run_bonus_title(bonus_id)))
		var bonus_desc: String = String(bonus_info.get("description", ""))
		if bonus_desc == "":
			bonus_desc = _format_modifiers_ru(ModifierManager.get_modifiers_for_source(bonus_id))
		if bonus_desc == "":
			bonus_desc = "Бонус текущего забега"
		list.add_child(_create_upgrade_entry(
			bonus_title,
			bonus_desc,
			bonus_info.get("icon", DEFAULT_SKILL_ICON) as Texture2D,
			_translate_category(&"ЗАБЕГ"),
			String(bonus_info.get("rarity", "EPIC")),
			Color(0.85, 0.7, 1.0, 1.0),
		))

	if not has_any:
		list.add_child(_create_empty_hint("Пока нет улучшений — выберите карту после волны."))


func update_stats_drawer() -> void:
	if _right_drawer == null or _core_tower == null or _hero == null:
		return
	var list: VBoxContainer = _right_drawer.get_content_list()
	if list == null:
		return
	_clear_container_children(list)

	list.add_child(_create_section_header("Ядро"))
	list.add_child(_create_stat_row("HP", "%d / %d" % [_core_tower.current_hp, _core_tower.max_hp]))
	list.add_child(_create_stat_row("Урон выстрела", str(_core_tower.attack_damage)))
	list.add_child(_create_stat_row("Интервал атаки", "%.2f с" % _core_tower.attack_speed))
	list.add_child(_create_stat_row("Дальность", "%.0f px" % _core_tower.get_attack_range()))
	list.add_child(_create_stat_row(
		"Защита",
		"×%.2f" % ModifierManager.get_stat_multiplier(&"core_defense"),
	))

	list.add_child(_create_section_header("Герой"))
	list.add_child(_create_stat_row("HP", "%d / %d" % [_hero.current_hp, _hero.max_hp]))
	list.add_child(_create_stat_row("Урон выстрела", str(_hero.attack_damage)))
	list.add_child(_create_stat_row("Интервал атаки", "%.2f с" % _hero.attack_speed))
	list.add_child(_create_stat_row("Скорость", "%.0f px/с" % _hero.move_speed))
	list.add_child(_create_stat_row("Турели", "%d / %d" % [
		_hero.get_placed_auxiliary_tower_count(),
		_max_aux_towers,
	]))


func update_synergy_section() -> void:
	update_upgrades_drawer()
	if _right_drawer != null and _right_drawer.is_open:
		update_stats_drawer()


func show_floating_essence(amount: int, world_position: Vector2 = Vector2.ZERO) -> void:
	if amount <= 0 or FLOATING_TEXT_SCENE == null:
		return

	var label_node: Control = FLOATING_TEXT_SCENE.instantiate() as Control
	if label_node == null:
		return

	_floating_layer.add_child(label_node)
	if label_node.has_method(&"play"):
		var screen_pos: Vector2 = _world_to_hud_position(world_position)
		label_node.call(&"play", "+%d" % amount, screen_pos)
	else:
		label_node.queue_free()


# --- Event handlers ---


func _on_game_state_changed(_previous: StringName, _new_state: StringName) -> void:
	_apply_visibility_for_state(GameManager.current_game_state)


func _on_run_started() -> void:
	_refresh_all_sections()
	_fade_hud_in()


func _on_core_damaged(_current_hp: int, _max_hp: int, _damage: int) -> void:
	update_core_health_section()
	if _right_drawer != null and _right_drawer.is_open:
		update_stats_drawer()


func _on_core_or_synergy_changed(_a: Variant = null, _b: Variant = null) -> void:
	update_core_health_section()
	call_deferred(&"update_synergy_section")
	if _left_drawer != null and _left_drawer.is_open:
		call_deferred(&"update_upgrades_drawer")
	if _right_drawer != null and _right_drawer.is_open:
		call_deferred(&"update_stats_drawer")


func _on_synergy_changed(_synergy_id: StringName) -> void:
	update_synergy_section()


func _on_wave_started(wave_number: int) -> void:
	update_wave_section(wave_number)
	update_timer_section()


func _on_wave_cleared(wave_number: int) -> void:
	update_wave_section(wave_number)
	update_timer_section()


func _on_essence_gained(amount: int, new_total: int, _source: StringName) -> void:
	update_essence_section(new_total, amount)


func _on_essence_spent(_amount: int, new_total: int, _reason: StringName) -> void:
	update_essence_section(new_total, 0)


func _on_aux_tower_changed(_arg: Variant = null, _arg_b: Variant = null) -> void:
	update_auxiliary_towers_section()
	if _right_drawer != null and _right_drawer.is_open:
		update_stats_drawer()


func _on_upgrade_choices_offered(_wave_number: int, _choice_count: int) -> void:
	update_timer_section()


func _on_game_over(_reason: StringName) -> void:
	update_aether_section()


func _on_loot_collected(loot_type: StringName, amount: int, world_position: Vector2) -> void:
	if loot_type == &"essence":
		show_floating_essence(amount, world_position)


# --- Internal ---


func _refresh_all_sections() -> void:
	update_core_health_section()
	update_wave_section()
	update_essence_section(GameManager.player_essence, 0)
	update_aether_section()
	update_auxiliary_towers_section()
	update_timer_section()
	update_synergy_section()
	if _left_drawer != null and _left_drawer.is_open:
		update_upgrades_drawer()
	if _right_drawer != null and _right_drawer.is_open:
		update_stats_drawer()


func _update_timer_section() -> void:
	update_timer_section()


func _apply_visibility_for_state(state: GameManager.GameState) -> void:
	visible = state == GameManager.GameState.PLAYING or state == GameManager.GameState.PAUSED
	var drawers_visible: bool = visible
	if _left_drawer != null:
		_left_drawer.visible = drawers_visible
	if _right_drawer != null:
		_right_drawer.visible = drawers_visible
	if _speed_panel != null:
		_speed_panel.visible = state == GameManager.GameState.PLAYING
	if _pause_button != null:
		_pause_button.visible = (
			(state == GameManager.GameState.PLAYING or state == GameManager.GameState.PAUSED)
			and not GameManager.is_overlay_pause()
		)
	if _cheat_aether_button != null:
		_cheat_aether_button.visible = (
			state == GameManager.GameState.PLAYING or state == GameManager.GameState.PAUSED
		)
	if visible:
		_refresh_all_sections()
	_update_speed_display()


func _fade_hud_in() -> void:
	if _root == null:
		return
	_root.modulate.a = 0.0
	var tween: Tween = create_tween()
	tween.tween_property(_root, "modulate:a", 1.0, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


func _play_essence_pop_animation() -> void:
	if _essence_panel == null:
		return

	var tween: Tween = create_tween()
	tween.tween_property(_essence_panel, "scale", Vector2(1.18, 1.18), 0.12).set_ease(Tween.EASE_OUT)
	tween.tween_property(_essence_panel, "scale", Vector2.ONE, 0.2).set_ease(Tween.EASE_IN_OUT)


func _update_low_hp_pulse(delta: float) -> void:
	if _core_tower == null or _core_hp_bar == null:
		return

	var ratio: float = float(_core_tower.current_hp) / float(maxi(_core_tower.max_hp, 1))
	if ratio > COLOR_HP_LOW_THRESHOLD or ratio <= 0.0:
		_core_hp_bar.modulate = Color.WHITE
		if _low_hp_pulse != null:
			_low_hp_pulse.visible = false
		return

	if _low_hp_pulse != null:
		_low_hp_pulse.visible = true

	_low_hp_pulse_time += delta * 4.0
	var pulse: float = 0.82 + absf(sin(_low_hp_pulse_time)) * 0.18
	_core_hp_bar.modulate = Color(1.0, pulse * 0.55, pulse * 0.55, 1.0)


func _clear_container_children(container: Node) -> void:
	for child: Node in container.get_children():
		child.queue_free()


func _create_section_header(title: String) -> Label:
	var label: Label = Label.new()
	label.text = title
	label.add_theme_font_size_override(&"font_size", 15)
	label.add_theme_color_override(&"font_color", Color(0.72, 0.82, 0.98, 1.0))
	return label


func _create_stat_row(label_text: String, value_text: String, value_color: Color = Color(0.92, 0.96, 1.0, 1.0)) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)

	var label: Label = Label.new()
	label.text = label_text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override(&"font_size", 13)
	label.add_theme_color_override(&"font_color", Color(0.62, 0.7, 0.82, 1.0))
	row.add_child(label)

	var value: Label = Label.new()
	value.text = value_text
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.add_theme_font_size_override(&"font_size", 13)
	value.add_theme_color_override(&"font_color", value_color)
	row.add_child(value)

	return row


func _create_empty_hint(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override(&"font_size", 13)
	label.add_theme_color_override(&"font_color", Color(0.58, 0.66, 0.78, 1.0))
	return label


func _create_upgrade_entry(
	title: String,
	description: String,
	icon_texture: Texture2D,
	category_text: String,
	rarity_text: String,
	accent: Color,
) -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.11, 0.16, 0.95)
	style.border_color = accent.darkened(0.2)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 8.0
	style.content_margin_top = 6.0
	style.content_margin_right = 8.0
	style.content_margin_bottom = 6.0
	card.add_theme_stylebox_override(&"panel", style)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override(&"margin_left", 2)
	margin.add_theme_constant_override(&"margin_top", 2)
	margin.add_theme_constant_override(&"margin_right", 2)
	margin.add_theme_constant_override(&"margin_bottom", 2)
	card.add_child(margin)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	margin.add_child(row)

	var icon_rect: TextureRect = TextureRect.new()
	icon_rect.custom_minimum_size = Vector2(44.0, 44.0)
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.texture = icon_texture
	icon_rect.modulate = accent
	row.add_child(icon_rect)

	var text_col: VBoxContainer = VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override(&"separation", 2)
	row.add_child(text_col)

	var title_label: Label = Label.new()
	title_label.text = title
	title_label.add_theme_font_size_override(&"font_size", 14)
	text_col.add_child(title_label)

	if description != "":
		var desc_label: Label = Label.new()
		desc_label.text = description
		desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_label.add_theme_font_size_override(&"font_size", 11)
		desc_label.add_theme_color_override(&"font_color", Color(0.68, 0.76, 0.88, 1.0))
		text_col.add_child(desc_label)

	var meta_row: HBoxContainer = HBoxContainer.new()
	meta_row.add_theme_constant_override(&"separation", 6)
	text_col.add_child(meta_row)

	var cat: Label = Label.new()
	cat.text = category_text
	cat.add_theme_font_size_override(&"font_size", 10)
	cat.add_theme_color_override(&"font_color", Color(0.55, 0.62, 0.72, 1.0))
	meta_row.add_child(cat)

	var rarity: Label = Label.new()
	rarity.text = rarity_text
	rarity.add_theme_font_size_override(&"font_size", 10)
	var rarity_key: StringName = StringName(rarity_text)
	rarity.add_theme_color_override(
		&"font_color",
		RARITY_COLORS.get(rarity_key, Color(0.7, 0.75, 0.85, 1.0)) as Color,
	)
	meta_row.add_child(rarity)

	return card


func _resolve_module_title(module: CoreModuleData) -> String:
	if MODULE_DISPLAY_NAMES_RU.has(module.id):
		return String(MODULE_DISPLAY_NAMES_RU[module.id])
	if module.display_name != "":
		return module.display_name
	return String(module.id)


func _build_module_description(module: CoreModuleData) -> String:
	var effects: String = _format_modifiers_ru(module.modifiers)
	if effects != "":
		return effects
	return module.description


func _resolve_run_bonus_display(bonus_id: StringName) -> Dictionary:
	var key_text: String = String(bonus_id)
	if key_text.begins_with("skill_"):
		var skill_id: StringName = StringName(key_text.substr(6))
		if ResourceManager.preloaded_hero_skills.has(skill_id):
			var skill: HeroSkillData = ResourceManager.preloaded_hero_skills[skill_id]
			return {
				"title": skill.display_name if skill.display_name != "" else String(skill_id),
				"description": skill.description,
				"icon": skill.icon if skill.icon != null else DEFAULT_SKILL_ICON,
				"rarity": String(skill.rarity),
			}
	if key_text.begins_with("upgrade_"):
		var upgrade_id: StringName = StringName(key_text.substr(8))
		if ResourceManager.preloaded_upgrades.has(upgrade_id):
			var upgrade: UpgradeData = ResourceManager.preloaded_upgrades[upgrade_id]
			return {
				"title": upgrade.display_name if upgrade.display_name != "" else String(upgrade_id),
				"description": upgrade.description,
				"icon": upgrade.icon if upgrade.icon != null else DEFAULT_SKILL_ICON,
				"rarity": String(upgrade.rarity),
			}
	return {}


func _format_modifiers_ru(modifiers: Array[StatModifier]) -> String:
	if modifiers.is_empty():
		return ""

	var lines: PackedStringArray = PackedStringArray()
	for modifier: StatModifier in modifiers:
		if modifier == null:
			continue
		var line: String = _format_modifier_line_ru(modifier)
		if line != "":
			lines.append(line)
	return "\n".join(lines)


func _format_modifier_line_ru(modifier: StatModifier) -> String:
	var stat_label: String = String(STAT_LABELS_RU.get(modifier.stat_name, modifier.stat_name))
	if modifier.is_percentage:
		return "+%.0f%% к %s" % [modifier.value, stat_label]
	if modifier.is_additive:
		return "+%.0f к %s" % [modifier.value, stat_label]
	return "×%.2f к %s" % [modifier.value, stat_label]


func _translate_category(category: StringName) -> String:
	var key: String = String(category)
	if CATEGORY_LABELS_RU.has(category):
		return String(CATEGORY_LABELS_RU[category])
	if CATEGORY_LABELS_RU.has(StringName(key)):
		return String(CATEGORY_LABELS_RU[StringName(key)])
	return key


func _format_run_bonus_title(bonus_id: StringName) -> String:
	var text: String = String(bonus_id)
	if text.begins_with("skill_"):
		return text.substr(6).replace("_", " ").capitalize()
	if text.begins_with("upgrade_"):
		return text.substr(8).replace("_", " ").capitalize()
	return text


func _world_to_hud_position(world_position: Vector2) -> Vector2:
	if world_position == Vector2.ZERO:
		return _essence_panel.global_position + Vector2(40.0, 0.0)

	var camera: Camera2D = get_viewport().get_camera_2d()
	if camera == null:
		return _floating_layer.size * 0.5

	var canvas_transform: Transform2D = camera.get_canvas_transform()
	return canvas_transform * world_position
