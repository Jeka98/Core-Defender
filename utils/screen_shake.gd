extends Node

## Camera shake autoload — register the gameplay [Camera2D] from Main.


const SHAKE_LIGHT: StringName = &"light"
const SHAKE_MEDIUM: StringName = &"medium"
const SHAKE_HEAVY: StringName = &"heavy"
const SHAKE_EXPLOSION: StringName = &"explosion"
const SHAKE_DEFAULT: StringName = &"default"

const TYPE_MULTIPLIERS: Dictionary = {
	SHAKE_LIGHT: 0.45,
	SHAKE_MEDIUM: 0.75,
	SHAKE_HEAVY: 1.15,
	SHAKE_EXPLOSION: 1.55,
	SHAKE_DEFAULT: 1.0,
}

var _camera: Camera2D = null
var _base_offset: Vector2 = Vector2.ZERO
var _intensity: float = 0.0
var _duration: float = 0.0
var _elapsed: float = 0.0
var _active: bool = false


func register_camera(camera: Camera2D) -> void:
	_camera = camera
	if _camera != null:
		_base_offset = _camera.offset


func shake(intensity: float, duration: float, shake_type: StringName = SHAKE_DEFAULT) -> void:
	if _camera == null or not is_instance_valid(_camera):
		return

	var multiplier: float = TYPE_MULTIPLIERS.get(shake_type, 1.0) as float
	var scaled_intensity: float = maxf(intensity * multiplier, 0.0)
	var scaled_duration: float = maxf(duration, 0.02)

	if _active and scaled_intensity <= _intensity * (1.0 - _elapsed / maxf(_duration, 0.001)):
		return

	_intensity = scaled_intensity
	_duration = scaled_duration
	_elapsed = 0.0
	_active = true
	set_process(true)


func _process(delta: float) -> void:
	if not _active or _camera == null or not is_instance_valid(_camera):
		_stop_shake()
		return

	_elapsed += delta
	if _elapsed >= _duration:
		_stop_shake()
		return

	var falloff: float = 1.0 - (_elapsed / _duration)
	var shake_amount: float = _intensity * falloff * falloff
	var offset: Vector2 = Vector2(
		randf_range(-1.0, 1.0),
		randf_range(-1.0, 1.0),
	) * shake_amount
	_camera.offset = _base_offset + offset


func _stop_shake() -> void:
	_active = false
	_elapsed = 0.0
	_intensity = 0.0
	set_process(false)
	if _camera != null and is_instance_valid(_camera):
		_camera.offset = _base_offset
