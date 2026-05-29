class_name HitEffect
extends Node2D

## Short pooled burst — flash sprite + one-shot particles.


const TYPE_BLOOD_HIT: StringName = &"blood_hit"
const TYPE_ENERGY_HIT: StringName = &"energy_hit"
const TYPE_CORE_IMPACT: StringName = &"core_impact"
const TYPE_CRITICAL_HIT: StringName = &"critical_hit"
const TYPE_DEATH_BLOOD: StringName = &"death_blood"
const TYPE_DEATH_ENERGY: StringName = &"death_energy"
const TYPE_MODULE_INSTALL: StringName = &"module_install"
const TYPE_ESSENCE_COLLECT: StringName = &"essence_collect"
const TYPE_FROST_HIT: StringName = &"frost_hit"
const TYPE_MORTAR_EXPLOSION: StringName = &"mortar_explosion"
const TYPE_SNIPER_HIT: StringName = &"sniper_hit"
const TYPE_CORE_SHOT: StringName = &"core_shot"

@export var default_duration: float = 0.45

var _effect_type: StringName = TYPE_BLOOD_HIT
var _elapsed: float = 0.0
var _duration: float = default_duration

@onready var _flash: Sprite2D = %Flash
@onready var _particles: GPUParticles2D = %Particles


func configure(effect_type: StringName) -> void:
	_effect_type = effect_type


func activate() -> void:
	_elapsed = 0.0
	_duration = _get_duration_for_type()
	_apply_visual_preset()
	visible = true
	set_process(true)

	if _particles != null:
		_particles.restart()
		_particles.emitting = true

	if _flash != null:
		_flash.modulate.a = 1.0
		var flash_scale: float = _get_flash_scale()
		_flash.scale = Vector2(flash_scale, flash_scale)


func deactivate() -> void:
	_elapsed = 0.0
	set_process(false)
	visible = false
	if _particles != null:
		_particles.emitting = false


func _process(delta: float) -> void:
	_elapsed += delta

	if _flash != null and _duration > 0.0:
		var t: float = clampf(_elapsed / _duration, 0.0, 1.0)
		_flash.modulate.a = lerpf(1.0, 0.0, t)
		var flash_scale: float = lerpf(_get_flash_scale(), _get_flash_scale() * 1.6, t)
		_flash.scale = Vector2(flash_scale, flash_scale)

	if _elapsed >= _duration:
		ObjectPoolManager.recycle(self)
		return


func _apply_visual_preset() -> void:
	match _effect_type:
		TYPE_ENERGY_HIT:
			_set_flash_color(Color(0.45, 0.75, 1.0, 0.9))
			_set_particle_color(Color(0.5, 0.85, 1.0))
			_set_particle_amount(10)
		TYPE_CORE_IMPACT:
			_set_flash_color(Color(1.0, 0.45, 0.15, 0.95))
			_set_particle_color(Color(1.0, 0.55, 0.2))
			_set_particle_amount(18)
		TYPE_CRITICAL_HIT:
			_set_flash_color(Color(1.0, 0.9, 0.35, 1.0))
			_set_particle_color(Color(1.0, 0.85, 0.3))
			_set_particle_amount(14)
		TYPE_DEATH_BLOOD:
			_set_flash_color(Color(0.85, 0.15, 0.2, 0.75))
			_set_particle_color(Color(0.9, 0.2, 0.25))
			_set_particle_amount(22)
		TYPE_DEATH_ENERGY:
			_set_flash_color(Color(0.35, 0.55, 1.0, 0.8))
			_set_particle_color(Color(0.5, 0.7, 1.0))
			_set_particle_amount(20)
		TYPE_MODULE_INSTALL:
			_set_flash_color(Color(0.55, 0.95, 1.0, 0.95))
			_set_particle_color(Color(0.65, 1.0, 0.95))
			_set_particle_amount(24)
		TYPE_ESSENCE_COLLECT:
			_set_flash_color(Color(0.45, 1.0, 0.65, 0.85))
			_set_particle_color(Color(0.5, 1.0, 0.7))
			_set_particle_amount(12)
		TYPE_FROST_HIT:
			_set_flash_color(Color(0.55, 0.92, 1.0, 0.9))
			_set_particle_color(Color(0.65, 0.95, 1.0))
			_set_particle_amount(14)
		TYPE_MORTAR_EXPLOSION:
			_set_flash_color(Color(1.0, 0.55, 0.2, 0.95))
			_set_particle_color(Color(1.0, 0.65, 0.25))
			_set_particle_amount(28)
		TYPE_SNIPER_HIT:
			_set_flash_color(Color(0.95, 0.85, 1.0, 1.0))
			_set_particle_color(Color(0.85, 0.7, 1.0))
			_set_particle_amount(10)
		TYPE_CORE_SHOT:
			_set_flash_color(Color(1.0, 0.65, 0.25, 0.95))
			_set_particle_color(Color(1.0, 0.75, 0.35))
			_set_particle_amount(16)
		_:
			_set_flash_color(Color(0.95, 0.25, 0.3, 0.85))
			_set_particle_color(Color(0.9, 0.3, 0.35))
			_set_particle_amount(12)


func _set_flash_color(color: Color) -> void:
	if _flash != null:
		_flash.modulate = color


func _set_particle_color(color: Color) -> void:
	if _particles == null:
		return
	var mat: ParticleProcessMaterial = _particles.process_material as ParticleProcessMaterial
	if mat == null:
		return
	mat.color = color


func _set_particle_amount(count: int) -> void:
	if _particles != null:
		_particles.amount = maxi(count, 4)


func _get_flash_scale() -> float:
	match _effect_type:
		TYPE_CORE_IMPACT, TYPE_MODULE_INSTALL, TYPE_MORTAR_EXPLOSION:
			return 1.4
		TYPE_DEATH_BLOOD, TYPE_DEATH_ENERGY:
			return 1.25
		TYPE_CRITICAL_HIT:
			return 1.1
		_:
			return 0.85


func _get_duration_for_type() -> float:
	match _effect_type:
		TYPE_CORE_IMPACT, TYPE_MODULE_INSTALL, TYPE_MORTAR_EXPLOSION:
			return 0.55
		TYPE_DEATH_BLOOD, TYPE_DEATH_ENERGY:
			return 0.6
		TYPE_ESSENCE_COLLECT:
			return 0.35
		_:
			return default_duration
