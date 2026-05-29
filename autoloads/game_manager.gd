extends Node

## Global run and session state (Autoload singleton).
## Owns wave index, Essence balance, and high-level game state per architecture.md.


enum GameState {
	MENU,
	PLAYING,
	PAUSED,
	GAME_OVER,
}


enum PendingMainAction {
	NONE,
	START_NEW_RUN,
}


## High-level game state (MENU, PLAYING, PAUSED, GAME_OVER).
var current_game_state: GameState = GameState.MENU

## Set before reloading [code]main.tscn[/code] to auto-start a run.
var pending_main_action: PendingMainAction = PendingMainAction.NONE

## Current wave index for the active run (0 = no wave started yet).
var current_wave: int = 0

## Player Essence balance for the current run.
var player_essence: int = 0

## Essence granted at run start so the player can deploy at least one aux tower.
const STARTING_ESSENCE: int = 15

## True while a run is in progress (from start_new_run until end_run / return_to_menu).
var is_run_active: bool = false

## Last completed run summary (for Game Over UI).
var last_run_wave_reached: int = 0
var last_run_aether_earned: int = 0

## Aether granted per wave reached when a run ends (added to [constant META_REWARD_BASE]).
const META_REWARD_PER_WAVE: int = 10
const META_REWARD_BASE: int = 5

const PAUSE_KIND_ESC: StringName = &"esc"
const PAUSE_KIND_OVERLAY: StringName = &"overlay"

## Distinguishes Esc pause menu from overlay pickers (tower deploy, etc.).
var _pause_kind: StringName = &""


func _ready() -> void:
	change_game_state(GameState.MENU)


## Switches game state, applies side effects, and notifies listeners via EventBus.
func change_game_state(new_state: GameState) -> void:
	if new_state == current_game_state:
		return

	var previous_state: GameState = current_game_state
	current_game_state = new_state
	_apply_state_side_effects()
	EventBus.game_state_changed.emit(
		_game_state_to_string_name(previous_state),
		_game_state_to_string_name(new_state),
	)


## Starts a fresh run: resets run-only data (Essence, wave); meta progression is unchanged.
func start_new_run() -> void:
	_reset_run_state()
	is_run_active = true
	GameSpeedController.reset_run_speed_to_default()
	change_game_state(GameState.PLAYING)
	EventBus.run_started.emit()


## Ends the current run in failure or completion; grants Aether, enters GAME_OVER.
func end_run(reason: StringName) -> void:
	if not is_run_active and current_game_state == GameState.GAME_OVER:
		return

	GameSpeedController.reset_to_normal()
	last_run_wave_reached = maxi(current_wave, 0)
	last_run_aether_earned = _grant_meta_currency_for_completed_run()
	is_run_active = false
	MetaProgressionManager.save_progress()
	EventBus.game_over.emit(reason)
	change_game_state(GameState.GAME_OVER)


## Pauses gameplay for an in-run overlay (tower picker, etc.) — no Esc pause menu.
func pause_for_overlay() -> void:
	if current_game_state != GameState.PLAYING:
		return
	_pause_kind = PAUSE_KIND_OVERLAY
	change_game_state(GameState.PAUSED)


## Pauses gameplay via Esc / HUD button (shows pause menu).
func pause_game() -> void:
	if current_game_state != GameState.PLAYING:
		return
	_pause_kind = PAUSE_KIND_ESC
	change_game_state(GameState.PAUSED)


## Resumes gameplay (only valid from PAUSED).
func resume_game() -> void:
	if current_game_state != GameState.PAUSED:
		return
	_pause_kind = &""
	change_game_state(GameState.PLAYING)


## True while paused for tower picker / similar overlay (not Esc menu).
func is_overlay_pause() -> bool:
	return current_game_state == GameState.PAUSED and _pause_kind == PAUSE_KIND_OVERLAY


## Leaves the run and returns to the main menu; clears run-only state (meta unchanged).
func return_to_menu() -> void:
	is_run_active = false
	_reset_run_state()
	GameSpeedController.reset_to_normal()
	MetaProgressionManager.save_progress()
	change_game_state(GameState.MENU)


## Adds Essence to the player balance and emits essence_gained.
func add_essence(amount: int, source: StringName) -> void:
	if amount <= 0:
		return

	var final_amount: int = maxi(
		1,
		int(
			round(
				ModifierManager.get_modified_stat(float(amount), &"essence_gained"),
			),
		),
	)
	player_essence += final_amount
	EventBus.essence_gained.emit(final_amount, player_essence, source)


## Spends Essence if the balance is sufficient; returns false when funds are insufficient.
func try_spend_essence(amount: int, reason: StringName) -> bool:
	if amount <= 0:
		push_error("GameManager.try_spend_essence: amount must be positive.")
		return false

	if player_essence < amount:
		return false

	player_essence -= amount
	EventBus.essence_spent.emit(amount, player_essence, reason)
	return true


## Updates the current wave index (call from wave systems when a wave begins).
func set_current_wave(wave_number: int) -> void:
	assert(wave_number >= 0, "Wave number must be non-negative.")
	current_wave = wave_number


## Schedules a new run after [code]main.tscn[/code] reload.
func request_new_run_via_reload() -> void:
	pending_main_action = PendingMainAction.START_NEW_RUN
	get_tree().reload_current_scene()


func _reset_run_state() -> void:
	current_wave = 0
	player_essence = STARTING_ESSENCE


func _grant_meta_currency_for_completed_run() -> int:
	var waves_reached: int = maxi(current_wave, 0)
	if waves_reached <= 0:
		return 0

	var base_reward: int = META_REWARD_BASE + waves_reached * META_REWARD_PER_WAVE
	var reward: int = maxi(
		1,
		int(round(float(base_reward) * MetaProgressionManager.get_total_multiplier(&"aether_earned"))),
	)
	MetaProgressionManager.add_meta_currency(reward, true)
	return reward


func _apply_state_side_effects() -> void:
	get_tree().paused = current_game_state == GameState.PAUSED


func _game_state_to_string_name(state: GameState) -> StringName:
	match state:
		GameState.MENU:
			return &"MENU"
		GameState.PLAYING:
			return &"PLAYING"
		GameState.PAUSED:
			return &"PAUSED"
		GameState.GAME_OVER:
			return &"GAME_OVER"
		_:
			push_error("GameManager: unknown GameState value: %s" % state)
			return &"UNKNOWN"
