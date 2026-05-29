extends Node

## Controls [member Engine.time_scale] for the active run. Autoload: [code]GameSpeedController[/code].


signal speed_changed(multiplier: float)

const RUN_SPEEDS: Array[float] = [1.0, 2.0, 3.0]

var _run_speed_index: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.game_state_changed.connect(_on_game_state_changed)
	reset_to_normal()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if not event.is_action_pressed(&"pause_game"):
		return
	if not can_toggle_pause():
		return

	get_viewport().set_input_as_handled()
	if GameManager.current_game_state == GameManager.GameState.PAUSED:
		GameManager.resume_game()
	else:
		GameManager.pause_game()


## True when Esc may open/close pause (not during choice screen).
func can_toggle_pause() -> bool:
	if GameManager.current_game_state == GameManager.GameState.PAUSED:
		return true
	if GameManager.current_game_state != GameManager.GameState.PLAYING:
		return false

	if _is_modal_overlay_visible():
		return false

	return true


func _is_modal_overlay_visible() -> bool:
	for group_name: StringName in [&"choice_screen", &"aux_tower_pick_screen"]:
		var node: Node = get_tree().get_first_node_in_group(group_name)
		if node is CanvasItem:
			var ui: CanvasItem = node as CanvasItem
			if ui.visible:
				return true
	return false


func get_run_speed_multiplier() -> float:
	return RUN_SPEEDS[_run_speed_index]


func get_run_speed_index() -> int:
	return _run_speed_index


func get_speed_label() -> String:
	return "%.1fx" % get_run_speed_multiplier()


## Sets run speed by index (0 = 1x, 1 = 2x, 2 = 3x). Persists until MENU / GAME_OVER.
func set_run_speed_index(index: int) -> void:
	var clamped: int = clampi(index, 0, RUN_SPEEDS.size() - 1)
	if clamped == _run_speed_index:
		_apply_for_current_state()
		return

	_run_speed_index = clamped
	_apply_for_current_state()
	speed_changed.emit(get_run_speed_multiplier())


func apply_run_speed() -> void:
	if GameManager.current_game_state == GameManager.GameState.PLAYING:
		Engine.time_scale = get_run_speed_multiplier()


func reset_to_normal() -> void:
	Engine.time_scale = 1.0


func reset_run_speed_to_default() -> void:
	_run_speed_index = 0
	speed_changed.emit(get_run_speed_multiplier())


func _apply_for_current_state() -> void:
	match GameManager.current_game_state:
		GameManager.GameState.PLAYING:
			apply_run_speed()
		GameManager.GameState.PAUSED:
			pass
		_:
			reset_to_normal()


func _on_game_state_changed(_previous: StringName, new_state: StringName) -> void:
	match new_state:
		&"PLAYING":
			apply_run_speed()
		&"PAUSED":
			pass
		&"MENU", &"GAME_OVER":
			reset_to_normal()
		_:
			reset_to_normal()
