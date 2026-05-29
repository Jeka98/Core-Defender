extends Node

## Controls wave lifecycle: spawn enemies, track clears, scale difficulty, intermission timer.


const BASE_ENEMY_COUNT: int = 3
const ENEMIES_ADDED_PER_WAVE: int = 2
const BASE_HEALTH_MULTIPLIER: float = 1.0
const HEALTH_MULTIPLIER_PER_WAVE: float = 0.2
const ARENA_EDGE_SPAWN_RADIUS: float = 14.0 * 32.0 - 48.0

@export var default_enemy_id: StringName = &"grunt_standard"
@export var wave_spawn_table: WaveSpawnTable = preload("res://resources/waves/default_wave_spawn_table.tres")
@export var intermission_duration: float = 5.0
@export var auto_start_on_run: bool = false

## Generates between-wave cards when the choice screen opens.
@export var choice_pool: ChoicePool

## Active wave index (0 = no wave started yet).
var current_wave: int = 0

var _wave_active: bool = false
var _enemies_remaining: int = 0
var _current_wave_enemy_data: EnemyData = null
var _waiting_for_choice: bool = false

var _enemy_scene: PackedScene = preload("res://entities/enemies/basic_enemy.tscn")
var _fallback_enemy_data: EnemyData = preload("res://resources/enemies/test_grunt.tres")

var _intermission_timer: Timer

var _choice_screen: Control = null

## Extra enemy HP multiplier for the next wave after a risky choice (stacked, then consumed).
var _pending_risky_penalty: float = 0.0


func _ready() -> void:
	_intermission_timer = Timer.new()
	_intermission_timer.name = "IntermissionTimer"
	_intermission_timer.one_shot = true
	_intermission_timer.timeout.connect(_on_intermission_timer_timeout)
	add_child(_intermission_timer)

	EventBus.enemy_died.connect(_on_enemy_died)
	EventBus.run_started.connect(_on_run_started)
	EventBus.upgrade_selected.connect(_on_upgrade_selected)


## Called from [Main] so the screen is found reliably (not only via group).
func register_choice_screen(screen: Control) -> void:
	_choice_screen = screen


## Begins the next wave (increment, emit wave_started, spawn enemies).
func start_next_wave() -> void:
	if _wave_active:
		push_warning("WaveManager.start_next_wave: a wave is already active.")
		return

	if GameManager.current_game_state != GameManager.GameState.PLAYING:
		push_warning("WaveManager.start_next_wave: game is not in PLAYING state.")
		return

	current_wave += 1
	GameManager.set_current_wave(current_wave)
	EventBus.wave_started.emit(current_wave)
	spawn_wave()


## Spawns all enemies for [member current_wave] using scaled EnemyData.
func spawn_wave() -> void:
	if current_wave <= 0:
		push_error("WaveManager.spawn_wave: current_wave is not set. Call start_next_wave() first.")
		return

	if _wave_active:
		push_warning("WaveManager.spawn_wave: wave already active.")
		return

	var base_data: EnemyData = _resolve_base_enemy_data()
	_current_wave_enemy_data = _build_scaled_enemy_data(base_data, current_wave)
	var spawn_count: int = _get_spawn_count_for_wave(current_wave)

	_wave_active = true
	_enemies_remaining = spawn_count

	for _index: int in spawn_count:
		var enemy_data: EnemyData = _pick_enemy_data_for_spawn(current_wave)
		_spawn_enemy(enemy_data)


## Ends the active wave, emits wave_cleared, starts intermission before the next wave.
func end_current_wave() -> void:
	if not _wave_active:
		return

	_wave_active = false
	_enemies_remaining = 0
	_current_wave_enemy_data = null
	EventBus.wave_cleared.emit(current_wave)
	_waiting_for_choice = true
	_open_choice_screen()


## True while enemies are still spawning / alive for the current wave.
func is_wave_active() -> bool:
	return _wave_active


## True while the between-wave choice screen is waiting for input.
func is_waiting_for_choice() -> bool:
	return _waiting_for_choice


## True while the post-choice intermission countdown is running.
func is_intermission_active() -> bool:
	return _intermission_timer != null and not _intermission_timer.is_stopped()


## Seconds left on the intermission timer (0 when inactive).
func get_intermission_time_left() -> float:
	if not is_intermission_active():
		return 0.0
	return _intermission_timer.time_left


## Living enemies left in the active wave (0 when no wave is active).
func get_enemies_remaining() -> int:
	if not _wave_active:
		return 0
	return _enemies_remaining


## Skips the between-wave timer and immediately starts the next wave (debug / testing).
func skip_intermission() -> void:
	if _wave_active:
		return
	if _waiting_for_choice:
		return
	if _intermission_timer == null:
		return
	if _intermission_timer.is_stopped():
		return

	_intermission_timer.stop()
	start_next_wave()


func _spawn_enemy(enemy_data: EnemyData) -> void:
	var spawn_position: Vector2 = _get_arena_edge_spawn_position()
	var setup: Callable = func(node: Node) -> void:
		var enemy: BasicEnemy = node as BasicEnemy
		if enemy == null:
			return
		enemy.configure(enemy_data)

	ObjectPoolManager.spawn(_enemy_scene, spawn_position, setup)


func _get_arena_edge_spawn_position() -> Vector2:
	var angle: float = randf() * TAU
	return Vector2.from_angle(angle) * ARENA_EDGE_SPAWN_RADIUS


func _pick_enemy_data_for_spawn(wave_number: int) -> EnemyData:
	var base_data: EnemyData = _resolve_base_enemy_data()

	if wave_spawn_table != null:
		var picked_id: StringName = wave_spawn_table.pick_enemy_id(wave_number)
		if picked_id != &"" and ResourceManager.preloaded_enemies.has(picked_id):
			base_data = ResourceManager.preloaded_enemies[picked_id]

	return _build_scaled_enemy_data(base_data, wave_number)


func _resolve_base_enemy_data() -> EnemyData:
	if default_enemy_id != &"" and ResourceManager.preloaded_enemies.has(default_enemy_id):
		return ResourceManager.preloaded_enemies[default_enemy_id]

	if not ResourceManager.preloaded_enemies.is_empty():
		var first_key: StringName = ResourceManager.preloaded_enemies.keys()[0]
		return ResourceManager.preloaded_enemies[first_key]

	return _fallback_enemy_data


func _build_scaled_enemy_data(base_data: EnemyData, wave_number: int) -> EnemyData:
	var scaled_data: EnemyData = base_data.duplicate() as EnemyData
	var health_multiplier: float = _get_health_multiplier_for_wave(wave_number)
	scaled_data.health = maxi(int(float(base_data.health) * health_multiplier), 1)
	return scaled_data


func _get_spawn_count_for_wave(wave_number: int) -> int:
	var count_multiplier: float = _get_count_multiplier_for_wave(wave_number)
	var scaled_count: int = int(ceil(float(BASE_ENEMY_COUNT + (wave_number - 1) * ENEMIES_ADDED_PER_WAVE) * count_multiplier))
	return maxi(scaled_count, 1)


func _get_health_multiplier_for_wave(wave_number: int) -> float:
	var penalty: float = _consume_pending_risky_penalty()
	return BASE_HEALTH_MULTIPLIER + float(wave_number - 1) * HEALTH_MULTIPLIER_PER_WAVE + penalty


## Called by ChoiceScreen when the player picks a risky card.
func register_risky_penalty(penalty: float) -> void:
	if penalty <= 0.0:
		return
	_pending_risky_penalty += penalty
	print("[WaveManager] Риск: +%.0f%% HP врагов на следующей волне." % (penalty * 100.0))


func _consume_pending_risky_penalty() -> float:
	var penalty: float = _pending_risky_penalty
	_pending_risky_penalty = 0.0
	return penalty


func _get_count_multiplier_for_wave(wave_number: int) -> float:
	# +10% enemy count per wave after the first.
	return 1.0 + float(wave_number - 1) * 0.1


func _on_enemy_died(_enemy: Node2D, _world_position: Vector2) -> void:
	if not _wave_active:
		return

	_enemies_remaining = maxi(_enemies_remaining - 1, 0)
	if _enemies_remaining <= 0:
		end_current_wave()


func _on_intermission_timer_timeout() -> void:
	if not GameManager.is_run_active:
		return
	if GameManager.current_game_state != GameManager.GameState.PLAYING:
		return
	start_next_wave()


func _open_choice_screen() -> void:
	var generated: Array[ChoiceOption] = _generate_wave_choices()
	var screen: Control = _resolve_choice_screen()
	if screen == null:
		push_warning("WaveManager: ChoiceScreen missing — skipping to intermission.")
		_begin_intermission()
		return

	if screen.has_method(&"show_choices"):
		screen.call_deferred(&"show_choices", current_wave, generated)
		return

	push_warning("WaveManager: ChoiceScreen has no show_choices().")
	_begin_intermission()


func _resolve_choice_screen() -> Control:
	if _choice_screen != null and is_instance_valid(_choice_screen):
		return _choice_screen

	var screen: Node = get_tree().get_first_node_in_group("choice_screen")
	if screen is Control:
		_choice_screen = screen as Control
		return _choice_screen

	return null


func _generate_wave_choices() -> Array[ChoiceOption]:
	_ensure_choice_pool()
	if choice_pool == null:
		return []

	var installed_modules: Array[CoreModuleData] = _get_installed_core_modules()
	var excluded_bonuses: Array[StringName] = ModifierManager.get_run_bonus_source_ids()
	return choice_pool.generate_options(current_wave, installed_modules, excluded_bonuses)


func _ensure_choice_pool() -> void:
	if choice_pool != null:
		return

	const POOL_PATH: String = "res://resources/choices/default_choice_pool.tres"
	if ResourceLoader.exists(POOL_PATH):
		choice_pool = load(POOL_PATH) as ChoicePool


func _get_installed_core_modules() -> Array[CoreModuleData]:
	var modules: Array[CoreModuleData] = []
	var core_node: Node = get_tree().get_first_node_in_group("core_tower")
	if not core_node is CoreTower:
		return modules

	for module: CoreModuleData in (core_node as CoreTower).get_all_active_modules():
		if module != null:
			modules.append(module)
	return modules


func _begin_intermission() -> void:
	_waiting_for_choice = false
	_intermission_timer.wait_time = intermission_duration
	_intermission_timer.start()


func _on_upgrade_selected(_upgrade_id: StringName, _wave_number: int) -> void:
	if not _waiting_for_choice:
		return
	_begin_intermission()


func _on_run_started() -> void:
	current_wave = 0
	_wave_active = false
	_enemies_remaining = 0
	_waiting_for_choice = false
	_pending_risky_penalty = 0.0
	_intermission_timer.stop()
	if auto_start_on_run:
		call_deferred("start_next_wave")
