extends Node2D

## Main arena scene — floor, entities, wave bootstrap, and Core module debug tests.


const ARENA_RADIUS_TILES: int = 14
const FLOOR_SOURCE_ID: int = 0
const FLOOR_ATLAS_COORDS: Vector2i = Vector2i(0, 0)
const DEBUG_EVENTS: bool = true

@export var auto_start_wave_1: bool = true

## Drag a CoreModuleData here for quick testing (M / Shift+M / Backspace).
@export var test_module: CoreModuleData

## Which slot to install [member test_module] into when testing (0..4).
@export var test_slot_index: int = 0

## Quick-install presets — keys 1–5 install into slots 0–4 (ATTACK…LEGENDARY).
@export var test_modules: Array[CoreModuleData] = []

## Loaded from [constant _CHOICE_PRESET_PATHS] — Russian card text for ChoiceScreen.
@export var test_choice_options: Array[ChoiceOption] = []

const _TEST_MODULE_PATHS: Array[String] = [
	"res://resources/core_modules/test_attack_coil.tres",
	"res://resources/core_modules/test_defensive_shell.tres",
	"res://resources/core_modules/test_barrier_node.tres",
	"res://resources/core_modules/test_economy_core.tres",
	"res://resources/core_modules/test_overcharge.tres",
	"res://resources/core_modules/test_legendary_rift.tres",
]

## Russian [ChoiceOption] presets for the between-wave screen (see resources/choices/presets/).
const _CHOICE_PRESET_PATHS: Array[String] = [
	"res://resources/choices/presets/choice_attack_coil.tres",
	"res://resources/choices/presets/choice_defensive_shell.tres",
	"res://resources/choices/presets/choice_economy_core.tres",
	"res://resources/choices/presets/choice_overcharge.tres",
	"res://resources/choices/presets/choice_legendary_rift.tres",
]

@onready var _arena_tilemap: TileMapLayer = %ArenaTileMap
@onready var _camera: Camera2D = %GameplayCamera
@onready var _core_spawn: Marker2D = %CoreSpawn
@onready var _core_tower: CoreTower = %CoreTower
@onready var _hero: Hero = %Hero
@onready var _gameplay_root: Node2D = %GameplayRoot
@onready var choice_screen: Control = %ChoiceScreen
@onready var _aux_tower_pick_screen: Control = %AuxTowerPickScreen
@onready var game_hud: GameHUD = %GameHUD
@onready var _main_menu: MainMenu = %MainMenu
@onready var _game_over_screen: GameOverScreen = %GameOverScreen
@onready var _meta_shop: MetaShop = %MetaShop
@onready var _settings_screen: SettingsScreen = %SettingsScreen
@onready var _pause_menu: PauseMenu = %PauseMenu

var _settings_opened_from_pause: bool = false

const AUX_TOWER_SCENE: PackedScene = preload("res://entities/auxiliary_towers/basic_aux_tower.tscn")
const DEFAULT_AUX_TOWER_DATA: AuxiliaryTowerData = preload("res://resources/towers/test_basic_aux.tres")
const _AUX_TOWER_CATALOG: Array[AuxiliaryTowerData] = [
	preload("res://resources/towers/test_basic_aux.tres"),
	preload("res://resources/towers/aux_cryo_turret.tres"),
	preload("res://resources/towers/aux_mortar_pod.tres"),
	preload("res://resources/towers/aux_sniper_node.tres"),
]
const ESSENCE_PICKUP_SCENE: PackedScene = preload("res://entities/loot/essence_pickup.tscn")
const PROJECTILE_SCENE: PackedScene = preload("res://entities/projectiles/basic_projectile.tscn")
const PROJ_CORE: ProjectileData = preload("res://resources/projectiles/proj_core_plasma.tres")
const PROJ_HERO: ProjectileData = preload("res://resources/projectiles/proj_hero_bolt.tres")


func _ready() -> void:
	_ensure_test_modules_loaded()
	_ensure_test_choice_options_loaded()
	_paint_radial_arena()
	_camera.make_current()
	_apply_hud_safe_camera()
	ScreenShake.register_camera(_camera)
	_setup_entities()
	_setup_projectiles()
	_setup_vfx()
	if DEBUG_EVENTS:
		_connect_debug_event_bus()
		_connect_debug_slot_signals()
	_setup_choice_screen()
	_setup_game_hud()
	_setup_menus()
	_setup_ui_audio()
	_setup_auxiliary_towers()
	_setup_loot()
	WaveManager.auto_start_on_run = false
	_apply_flow_for_game_state()

	if GameManager.pending_main_action == GameManager.PendingMainAction.START_NEW_RUN:
		GameManager.pending_main_action = GameManager.PendingMainAction.NONE
		_begin_new_run()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return

	if GameManager.current_game_state != GameManager.GameState.PLAYING:
		return

	if _is_modal_overlay_blocking_input():
		return

	if event.is_action_pressed("skip_intermission"):
		WaveManager.skip_intermission()
		return

	if event.is_action_pressed("aux_tower_interact"):
		_hero.try_aux_tower_interact()
		return

	if event.is_action_pressed("aux_tower_deploy"):
		_hero.try_deploy_aux_tower()
		return

	if event.is_action_pressed("test_replace_module"):
		_run_module_replace_test()
		return

	if event.is_action_pressed("test_install_module"):
		_run_module_install_test()
		return

	if event.is_action_pressed("test_remove_module"):
		_run_module_remove_test()
		return

	if event.is_action_pressed("debug_meta_add"):
		_debug_add_meta_currency()
		return

	if event.is_action_pressed("debug_meta_unlock"):
		_debug_unlock_random_module()
		return

	var quick_slot: int = _get_quick_install_slot_index(event)
	if quick_slot >= 0:
		_quick_install_test_module(quick_slot)
		return


## Nudges the camera so the arena sits in the gap between top/bottom HUD strips.
func _apply_hud_safe_camera() -> void:
	if _camera == null:
		return
	_camera.offset = Vector2(0.0, 10.0)
	_camera.zoom = Vector2(0.58, 0.58)
	ScreenShake.register_camera(_camera)


func _setup_projectiles() -> void:
	if _core_tower != null and _core_tower.projectile_data == null:
		_core_tower.projectile_data = PROJ_CORE
	if _hero != null and _hero.projectile_data == null:
		_hero.projectile_data = PROJ_HERO
	ObjectPoolManager.prewarm(PROJECTILE_SCENE, 28)


func _setup_entities() -> void:
	_core_tower.add_to_group("core_tower")
	_hero.add_to_group("hero")

	if _hero.core_spawn_marker == null:
		_hero.core_spawn_marker = _core_spawn


func _setup_loot() -> void:
	ObjectPoolManager.prewarm(ESSENCE_PICKUP_SCENE, 16)


func _setup_vfx() -> void:
	VfxSpawner.prewarm_pools()


func _process(delta: float) -> void:
	_update_hero_motion_tilt(delta)


## Subtle camera lean while the Hero sprints (optional juice).
func _update_hero_motion_tilt(delta: float) -> void:
	if _camera == null or _hero == null:
		return
	if GameManager.current_game_state != GameManager.GameState.PLAYING:
		_camera.rotation = lerpf(_camera.rotation, 0.0, 10.0 * delta)
		return

	var speed_ratio: float = 0.0
	if _hero.move_speed > 0.0:
		speed_ratio = clampf(_hero.velocity.length() / _hero.move_speed, 0.0, 1.0)
	var target_tilt: float = clampf(_hero.velocity.x / maxf(_hero.move_speed, 1.0) * 0.035, -0.035, 0.035)
	target_tilt *= speed_ratio
	_camera.rotation = lerpf(_camera.rotation, target_tilt, 8.0 * delta)


func _setup_auxiliary_towers() -> void:
	_hero.aux_tower_scene = AUX_TOWER_SCENE
	_hero.default_aux_tower_data = DEFAULT_AUX_TOWER_DATA
	_hero.aux_tower_catalog = _AUX_TOWER_CATALOG.duplicate()
	ObjectPoolManager.prewarm(AUX_TOWER_SCENE, 3)
	if _aux_tower_pick_screen != null:
		AudioManager.connect_button_clicks(_aux_tower_pick_screen)


func _setup_game_hud() -> void:
	if game_hud == null:
		push_warning("Main: %GameHUD is missing under UI CanvasLayer.")
		return

	game_hud.setup(_core_tower, _hero)
	game_hud.connect_event_bus()


func _setup_ui_audio() -> void:
	AudioManager.connect_button_clicks(_main_menu)
	AudioManager.connect_button_clicks(_game_over_screen)
	AudioManager.connect_button_clicks(_meta_shop)
	AudioManager.connect_button_clicks(_settings_screen)
	AudioManager.connect_button_clicks(_pause_menu)
	if game_hud != null:
		AudioManager.connect_button_clicks(game_hud)


func _setup_menus() -> void:
	EventBus.game_state_changed.connect(_on_game_state_changed)
	_main_menu.new_run_pressed.connect(_on_main_menu_new_run)
	_main_menu.meta_shop_pressed.connect(_on_main_menu_meta_shop)
	_main_menu.settings_pressed.connect(_on_main_menu_settings)
	_game_over_screen.retry_pressed.connect(_on_game_over_retry)
	_game_over_screen.main_menu_pressed.connect(_on_game_over_main_menu)
	_meta_shop.back_pressed.connect(_on_meta_shop_back)
	_settings_screen.back_pressed.connect(_on_settings_back)
	_pause_menu.resume_pressed.connect(_on_pause_resume)
	_pause_menu.main_menu_pressed.connect(_on_pause_main_menu)
	_pause_menu.settings_pressed.connect(_on_pause_settings)


func _apply_flow_for_game_state() -> void:
	_hide_all_menu_screens()
	match GameManager.current_game_state:
		GameManager.GameState.MENU:
			_set_gameplay_visible(false)
			_main_menu.show_menu()
		GameManager.GameState.PLAYING:
			_set_gameplay_visible(true)
		GameManager.GameState.PAUSED:
			_set_gameplay_visible(true)
			if GameManager.is_overlay_pause():
				_pause_menu.hide_menu()
			else:
				_pause_menu.show_menu()
		GameManager.GameState.GAME_OVER:
			_set_gameplay_visible(false)
			_game_over_screen.show_results(
				GameManager.last_run_wave_reached,
				GameManager.last_run_aether_earned,
				MetaProgressionManager.meta_currency,
			)


func _hide_all_menu_screens() -> void:
	_main_menu.hide_menu()
	_game_over_screen.hide_screen()
	_meta_shop.hide_shop()
	_settings_screen.hide_screen()
	_pause_menu.hide_menu()


func _set_gameplay_visible(visible_in_game: bool) -> void:
	if _gameplay_root != null:
		_gameplay_root.visible = visible_in_game


func _begin_new_run() -> void:
	_hide_all_menu_screens()
	_set_gameplay_visible(true)
	GameManager.start_new_run()
	if auto_start_wave_1:
		WaveManager.start_next_wave()


func _on_game_state_changed(_previous: StringName, _new_state: StringName) -> void:
	_apply_flow_for_game_state()


func _on_main_menu_new_run() -> void:
	GameManager.request_new_run_via_reload()


func _on_main_menu_meta_shop() -> void:
	_main_menu.hide_menu()
	_meta_shop.show_shop()


func _on_main_menu_settings() -> void:
	_main_menu.hide_menu()
	_settings_screen.show_screen()


func _on_meta_shop_back() -> void:
	_meta_shop.hide_shop()
	_main_menu.show_menu()


func _on_settings_back() -> void:
	_settings_screen.hide_screen()
	if _settings_opened_from_pause:
		_settings_opened_from_pause = false
		_pause_menu.show_menu()
	else:
		_main_menu.show_menu()


func _on_pause_resume() -> void:
	GameManager.resume_game()


func _on_pause_main_menu() -> void:
	_pause_menu.hide_menu()
	GameManager.return_to_menu()
	get_tree().reload_current_scene()


func _on_pause_settings() -> void:
	_settings_opened_from_pause = true
	_pause_menu.hide_menu()
	_settings_screen.show_screen()


func _is_modal_overlay_blocking_input() -> bool:
	if choice_screen != null and choice_screen.visible:
		return true
	if _aux_tower_pick_screen != null and _aux_tower_pick_screen.visible:
		return true
	return false


func _on_game_over_retry() -> void:
	GameManager.request_new_run_via_reload()


func _on_game_over_main_menu() -> void:
	GameManager.return_to_menu()
	get_tree().reload_current_scene()


func _setup_choice_screen() -> void:
	if choice_screen == null:
		push_warning("Main: %ChoiceScreen is missing under UI CanvasLayer.")
		return

	choice_screen.hide()
	WaveManager.register_choice_screen(choice_screen)

	var pool: Resource = choice_screen.get("choice_pool") as Resource
	if pool is ChoicePool:
		WaveManager.choice_pool = pool as ChoicePool


func _connect_debug_event_bus() -> void:
	EventBus.core_damaged.connect(_on_debug_core_damaged)
	EventBus.core_destroyed.connect(_on_debug_core_destroyed)
	EventBus.hero_died.connect(_on_debug_hero_died)
	EventBus.hero_respawned.connect(_on_debug_hero_respawned)
	EventBus.enemy_died.connect(_on_debug_enemy_died)
	EventBus.core_upgraded.connect(_on_debug_core_upgraded)
	EventBus.wave_started.connect(_on_debug_wave_started)
	EventBus.wave_cleared.connect(_on_debug_wave_cleared)
	EventBus.run_started.connect(_on_debug_run_started)
	EventBus.game_over.connect(_on_debug_game_over)
	EventBus.upgrade_choices_offered.connect(_on_debug_upgrade_choices_offered)
	EventBus.upgrade_selected.connect(_on_debug_upgrade_selected)
	EventBus.essence_gained.connect(_on_debug_essence_gained)
	EventBus.loot_collected.connect(_on_debug_loot_collected)


func _connect_debug_slot_signals() -> void:
	for slot_index: int in _core_tower.slots.size():
		var slot: CoreModuleSlot = _core_tower.get_slot(slot_index)
		if slot == null:
			continue

		if not slot.module_installed.is_connected(_on_debug_slot_module_installed):
			slot.module_installed.connect(_on_debug_slot_module_installed.bind(slot_index))
		if not slot.module_removed.is_connected(_on_debug_slot_module_removed):
			slot.module_removed.connect(_on_debug_slot_module_removed.bind(slot_index))
		if not slot.module_changed.is_connected(_on_debug_slot_module_changed):
			slot.module_changed.connect(_on_debug_slot_module_changed.bind(slot_index))


func _paint_radial_arena() -> void:
	_arena_tilemap.clear()
	var radius_squared: float = float(ARENA_RADIUS_TILES * ARENA_RADIUS_TILES)

	for x: int in range(-ARENA_RADIUS_TILES, ARENA_RADIUS_TILES + 1):
		for y: int in range(-ARENA_RADIUS_TILES, ARENA_RADIUS_TILES + 1):
			if float(x * x + y * y) > radius_squared:
				continue
			_arena_tilemap.set_cell(
				Vector2i(x, y),
				FLOOR_SOURCE_ID,
				FLOOR_ATLAS_COORDS,
			)


func _ensure_test_modules_loaded() -> void:
	if not test_modules.is_empty():
		return

	for path: String in _TEST_MODULE_PATHS:
		var module: CoreModuleData = load(path) as CoreModuleData
		if module != null:
			test_modules.append(module)
		else:
			push_warning("Main: failed to load test module at %s" % path)


func _ensure_test_choice_options_loaded() -> void:
	if not test_choice_options.is_empty():
		return

	for path: String in _CHOICE_PRESET_PATHS:
		var option: ChoiceOption = load(path) as ChoiceOption
		if option != null:
			test_choice_options.append(option)
		else:
			push_warning("Main: failed to load choice preset at %s" % path)


## Example: open choice UI with a freshly rolled pool (debug).
func debug_show_all_choice_presets() -> void:
	if choice_screen == null:
		return
	choice_screen.show_choices(maxi(WaveManager.current_wave, 1))


func _get_quick_install_slot_index(event: InputEvent) -> int:
	if not event is InputEventKey:
		return -1

	var key_event: InputEventKey = event as InputEventKey
	match key_event.physical_keycode:
		KEY_1, KEY_KP_1:
			return 0
		KEY_2, KEY_KP_2:
			return 1
		KEY_3, KEY_KP_3:
			return 2
		KEY_4, KEY_KP_4:
			return 3
		KEY_5, KEY_KP_5:
			return 4
		_:
			return -1


## Keys 1–5 — install matching [member test_modules] entry into slot 0–4.
func _quick_install_test_module(slot_index: int) -> void:
	if slot_index < 0 or slot_index >= test_modules.size():
		push_warning("[ModuleTest] quick install: no module for key %d." % (slot_index + 1))
		return

	var module: CoreModuleData = test_modules[slot_index]
	if module == null:
		push_warning("[ModuleTest] quick install: module at index %d is null." % slot_index)
		return

	var slot: CoreModuleSlot = _core_tower.get_slot(slot_index)
	if slot == null:
		push_warning("[ModuleTest] quick install: invalid slot %d." % slot_index)
		return

	var ok: bool = false
	if slot.current_module != null:
		ok = _core_tower.replace_module(slot_index, module)
	else:
		ok = _core_tower.install_module_to_slot(module, slot_index)

	if ok:
		print("Installed [%s] → effects applied (slot %d: %s)" % [
			module.display_name,
			slot_index,
			slot.slot_type,
		])
		_print_module_effects_summary(module)
	else:
		print(
			"[ModuleTest] quick install failed: %s → slot %d (%s)"
			% [module.display_name, slot_index, slot.slot_type]
		)

	_print_active_modules()


func _print_module_effects_summary(module: CoreModuleData) -> void:
	for modifier: StatModifier in module.modifiers:
		if modifier == null:
			continue
		var sign: String = "+" if modifier.is_additive else "x"
		var suffix: String = "%" if modifier.is_percentage else ""
		print("  • %s: %s%s%s" % [modifier.stat_name, sign, modifier.value, suffix])


## M — install test_module into test_slot_index.
func _run_module_install_test() -> void:
	if not _validate_test_module("install"):
		return

	var can_install: bool = _core_tower.can_install_module(test_module, test_slot_index)
	print("[ModuleTest] can_install slot %d => %s" % [test_slot_index, can_install])

	var ok: bool = _core_tower.install_module_to_slot(test_module, test_slot_index)
	if ok:
		print("Installed [%s] → effects applied" % test_module.display_name)
		_print_module_effects_summary(test_module)
	_print_module_test_result("install", ok)


## Shift+M — replace module in test_slot_index.
func _run_module_replace_test() -> void:
	if not _validate_test_module("replace"):
		return

	var ok: bool = _core_tower.replace_module(test_slot_index, test_module)
	_print_module_test_result("replace", ok)


## Backspace/Delete — remove module from test_slot_index.
func _run_module_remove_test() -> void:
	var slot: CoreModuleSlot = _core_tower.get_slot(test_slot_index)
	if slot == null:
		push_warning("[ModuleTest] remove: invalid slot index %d." % test_slot_index)
		return

	var had_module: bool = slot.current_module != null
	var removed: CoreModuleData = _core_tower.remove_module_from_slot(test_slot_index)
	var ok: bool = removed != null
	print(
		"[ModuleTest] remove slot %d => %s (had_module=%s, removed_id=%s)"
		% [test_slot_index, ok, had_module, removed.id if removed != null else &""]
	)
	_print_active_modules()


func _debug_add_meta_currency() -> void:
	MetaProgressionManager.add_meta_currency(1000)
	print(
		"[MetaDebug] P — +1000 Aether (balance %d)."
		% MetaProgressionManager.meta_currency
	)
	if game_hud != null:
		game_hud.update_aether_section()


func _debug_unlock_random_module() -> void:
	var candidate_ids: Array[StringName] = _collect_debug_module_ids()
	var unlocked_id: StringName = MetaProgressionManager.debug_unlock_random_module(candidate_ids)
	if unlocked_id != &"":
		print("[MetaDebug] U — unlocked module: %s" % unlocked_id)


func _collect_debug_module_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for module_id: StringName in ResourceManager.preloaded_modules.keys():
		ids.append(module_id)

	if not ids.is_empty():
		return ids

	for path: String in _TEST_MODULE_PATHS:
		var module: CoreModuleData = load(path) as CoreModuleData
		if module != null and module.id != &"":
			ids.append(module.id)

	return ids


func _validate_test_module(action_name: String) -> bool:
	if test_module == null:
		push_warning(
			"[ModuleTest] %s: test_module is null — assign a .tres from res://resources/core_modules/."
			% action_name
		)
		return false

	var slot: CoreModuleSlot = _core_tower.get_slot(test_slot_index)
	if slot == null:
		push_warning("[ModuleTest] %s: invalid test_slot_index %d." % [action_name, test_slot_index])
		return false

	print(
		"[ModuleTest] %s: slot=%d type=%s module_id=%s category=%s unique=%s"
		% [
			action_name,
			test_slot_index,
			slot.slot_type,
			test_module.id,
			test_module.category,
			test_module.is_unique,
		]
	)
	return true


func _print_module_test_result(action_name: String, ok: bool) -> void:
	print("[ModuleTest] %s slot %d => %s" % [action_name, test_slot_index, ok])
	_print_active_modules()


func _print_active_modules() -> void:
	var active: Array[CoreModuleData] = _core_tower.get_all_active_modules()
	var summary: Array[String] = []
	for module: CoreModuleData in active:
		summary.append("%s@%s" % [module.id, module.category])
	print("[ModuleTest] active modules (%d): %s" % [active.size(), summary])


func _on_debug_slot_module_installed(module: CoreModuleData, slot_index: int) -> void:
	print("[Slot] module_installed: slot %d -> %s" % [slot_index, module.id if module != null else &""])


func _on_debug_slot_module_removed(module: CoreModuleData, slot_index: int) -> void:
	print("[Slot] module_removed: slot %d -> %s" % [slot_index, module.id if module != null else &""])


func _on_debug_slot_module_changed(
	old_module: CoreModuleData,
	new_module: CoreModuleData,
	slot_index: int,
) -> void:
	var old_id: StringName = old_module.id if old_module != null else &""
	var new_id: StringName = new_module.id if new_module != null else &""
	print("[Slot] module_changed: slot %d : %s -> %s" % [slot_index, old_id, new_id])


func _on_debug_core_damaged(current_hp: int, max_hp: int, damage_amount: int) -> void:
	print("[EventBus] core_damaged: %d/%d (-%d)" % [current_hp, max_hp, damage_amount])


func _on_debug_core_destroyed() -> void:
	print("[EventBus] core_destroyed")


func _on_debug_hero_died(hero: Node2D) -> void:
	print("[EventBus] hero_died: ", hero.name)


func _on_debug_hero_respawned(hero: Node2D) -> void:
	print("[EventBus] hero_respawned: ", hero.name)


func _on_debug_enemy_died(enemy: Node2D, world_position: Vector2) -> void:
	print("[EventBus] enemy_died: %s at %s" % [enemy.name, world_position])


func _on_debug_core_upgraded(slot_index: int, module_id: StringName) -> void:
	print("[EventBus] core_upgraded: slot %d -> %s" % [slot_index, module_id])


func _on_debug_wave_started(wave_number: int) -> void:
	print("[EventBus] wave_started: ", wave_number)


func _on_debug_wave_cleared(wave_number: int) -> void:
	print("[EventBus] wave_cleared: ", wave_number)


func _on_debug_run_started() -> void:
	print("[EventBus] run_started")


func _on_debug_game_over(reason: StringName) -> void:
	print("[EventBus] game_over: ", reason)


func _on_debug_upgrade_choices_offered(wave_number: int, choice_count: int) -> void:
	print("[EventBus] upgrade_choices_offered: wave %d, %d options" % [wave_number, choice_count])


func _on_debug_upgrade_selected(upgrade_id: StringName, wave_number: int) -> void:
	print("[EventBus] upgrade_selected: %s (wave %d)" % [upgrade_id, wave_number])


func _on_debug_essence_gained(amount: int, new_total: int, source: StringName) -> void:
	print("[EventBus] essence_gained: +%d → total %d (source=%s)" % [amount, new_total, source])


func _on_debug_loot_collected(loot_type: StringName, amount: int, world_position: Vector2) -> void:
	print(
		"[EventBus] loot_collected: %s x%d at %s"
		% [loot_type, amount, world_position]
	)
