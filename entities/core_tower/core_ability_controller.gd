class_name CoreAbilityController
extends Node

## Ticks active module abilities on the parent [CoreTower] (cooldown-based).


const TICK_INTERVAL: float = 0.12

var _core: CoreTower = null
var _cooldowns: Dictionary = {}
var _tick_accumulator: float = 0.0


func _ready() -> void:
	_core = get_parent() as CoreTower
	EventBus.run_started.connect(_reset_cooldowns)


func _process(delta: float) -> void:
	if _core == null or not is_instance_valid(_core):
		return
	if GameManager.current_game_state != GameManager.GameState.PLAYING:
		return

	for key: StringName in _cooldowns.keys():
		var remaining: float = float(_cooldowns[key]) - delta
		if remaining <= 0.0:
			_cooldowns.erase(key)
		else:
			_cooldowns[key] = remaining

	_tick_accumulator += delta
	if _tick_accumulator < TICK_INTERVAL:
		return
	_tick_accumulator = 0.0
	_tick_abilities()


func _tick_abilities() -> void:
	for slot: CoreModuleSlot in _core.slots:
		if slot == null or slot.current_module == null:
			continue
		var module: CoreModuleData = slot.current_module
		if module.ability == null:
			continue
		_try_trigger(module)


func _try_trigger(module: CoreModuleData) -> void:
	var ability: CoreAbility = module.ability
	var key: StringName = module.id if module.id != &"" else ability.ability_id
	if _cooldowns.has(key):
		return
	if not ability.can_trigger(_core):
		return

	ability.execute(_core)
	_cooldowns[key] = ability.cooldown


func _reset_cooldowns() -> void:
	_cooldowns.clear()
	_tick_accumulator = 0.0
