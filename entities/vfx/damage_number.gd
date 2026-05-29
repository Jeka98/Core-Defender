class_name DamageNumber
extends Node2D

## Pooled floating combat text in world space.
## Red ([member KIND_DAMAGE_TO_ENEMY]) — damage TO an enemy (hero / core / turrets).
## Orange ([member KIND_DAMAGE_TO_CORE]) — damage TO the core (enemy attacks).


const KIND_DAMAGE_TO_ENEMY: StringName = &"enemy"
const KIND_DAMAGE_TO_CORE: StringName = &"core"
const KIND_HEAL: StringName = &"heal"
const KIND_CRITICAL: StringName = &"critical"

## Backwards-compatible alias used by existing call sites.
const KIND_ENEMY: StringName = KIND_DAMAGE_TO_ENEMY
const KIND_CORE: StringName = KIND_DAMAGE_TO_CORE

const COLOR_DAMAGE_TO_ENEMY: Color = Color(1.0, 0.32, 0.32, 1.0)
const COLOR_DAMAGE_TO_CORE: Color = Color(1.0, 0.52, 0.12, 1.0)
const COLOR_HEAL: Color = Color(0.38, 0.95, 0.48, 1.0)
const COLOR_CRITICAL: Color = Color(1.0, 0.92, 0.28, 1.0)
const COLOR_OUTLINE: Color = Color(0.06, 0.04, 0.1, 0.92)

@export var lifetime: float = 0.72
@export var rise_speed: float = 52.0
@export var base_font_size: int = 18
@export var max_font_size: int = 34
@export var damage_size_step: int = 8

var _amount: int = 0
var _kind: StringName = KIND_DAMAGE_TO_ENEMY
var _elapsed: float = 0.0
var _start_scale: float = 1.0
var _text: String = ""
var _font_size: int = 18
var _text_color: Color = COLOR_DAMAGE_TO_ENEMY
var _draw_offset: Vector2 = Vector2.ZERO
## Local float animation — never reset [member Node2D.global_position] (pool sets world pos).
var _float_offset: Vector2 = Vector2.ZERO
var _spawn_jitter: Vector2 = Vector2.ZERO


func configure(amount: int, kind: StringName = KIND_DAMAGE_TO_ENEMY) -> void:
	_amount = amount
	_kind = kind


func configure_with_jitter(amount: int, kind: StringName, jitter: Vector2) -> void:
	configure(amount, kind)
	_spawn_jitter = jitter


func activate() -> void:
	_elapsed = 0.0
	_float_offset = Vector2.ZERO
	# Do NOT assign position — ObjectPoolManager already set global_position in world space.

	_text = str(_amount)
	if _kind == KIND_CRITICAL:
		_text = "CRIT %d" % _amount

	_text_color = _get_kind_color()
	_font_size = _compute_font_size()
	_start_scale = 0.85 if _kind != KIND_CRITICAL else 1.05
	scale = Vector2(_start_scale, _start_scale)
	_update_draw_offset()
	visible = true
	set_process(true)
	queue_redraw()


func deactivate() -> void:
	_elapsed = 0.0
	_float_offset = Vector2.ZERO
	_spawn_jitter = Vector2.ZERO
	set_process(false)
	visible = false
	scale = Vector2.ONE
	modulate = Color.WHITE


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= lifetime:
		ObjectPoolManager.recycle(self)
		return

	var t: float = _elapsed / lifetime
	_float_offset.y -= rise_speed * delta

	var scale_peak: float = 1.12 if _kind == KIND_CRITICAL else 1.06
	var scale_t: float
	if t < 0.22:
		scale_t = lerpf(_start_scale, scale_peak, t / 0.22)
	else:
		scale_t = lerpf(scale_peak, 0.92, (t - 0.22) / 0.78)
	scale = Vector2(scale_t, scale_t)

	modulate.a = 1.0 if t < 0.45 else lerpf(1.0, 0.0, (t - 0.45) / 0.55)
	queue_redraw()


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return

	var draw_pos: Vector2 = _draw_offset + _float_offset + _spawn_jitter
	var outline_offsets: Array[Vector2] = [
		Vector2(-1.0, 0.0),
		Vector2(1.0, 0.0),
		Vector2(0.0, -1.0),
		Vector2(0.0, 1.0),
	]
	for offset: Vector2 in outline_offsets:
		draw_string(
			font,
			draw_pos + offset,
			_text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			_font_size,
			Color(COLOR_OUTLINE.r, COLOR_OUTLINE.g, COLOR_OUTLINE.b, modulate.a),
		)

	draw_string(
		font,
		draw_pos,
		_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		_font_size,
		Color(_text_color.r, _text_color.g, _text_color.b, modulate.a),
	)


func _update_draw_offset() -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		_draw_offset = Vector2.ZERO
		return

	var text_size: Vector2 = font.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size)
	_draw_offset = Vector2(-text_size.x * 0.5, -text_size.y * 0.35)


func _get_kind_color() -> Color:
	match _kind:
		KIND_DAMAGE_TO_CORE:
			return COLOR_DAMAGE_TO_CORE
		KIND_HEAL:
			return COLOR_HEAL
		KIND_CRITICAL:
			return COLOR_CRITICAL
		_:
			return COLOR_DAMAGE_TO_ENEMY


func _compute_font_size() -> int:
	var extra_steps: int = maxi(_amount / damage_size_step, 0)
	var size: int = base_font_size + mini(extra_steps * 2, max_font_size - base_font_size)
	if _kind == KIND_CRITICAL:
		size += 4
	return mini(size, max_font_size)
