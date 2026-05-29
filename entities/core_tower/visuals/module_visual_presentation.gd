class_name ModuleVisualPresentation
extends Node2D

## Per-module VFX shell: tinted sprite, glow, particles, install pulse.


@onready var _sprite: Sprite2D = %ModuleSprite
@onready var _glow: Sprite2D = %GlowSprite
@onready var _particles: GPUParticles2D = %InstallParticles
@onready var _idle_particles: GPUParticles2D = %IdleParticles


func setup(module_data: CoreModuleData) -> void:
	if module_data == null:
		return

	var tint: Color = module_data.visual_tint
	var scale_factor: float = maxf(module_data.visual_scale, 0.4)
	var target_scale: Vector2 = Vector2(scale_factor, scale_factor)

	modulate = tint
	scale = target_scale

	if _glow != null:
		_glow.modulate = module_data.visual_glow_color
		_glow.scale = Vector2(1.25, 1.25)

	if _particles != null:
		_particles.emitting = module_data.use_particles
	if _idle_particles != null:
		_idle_particles.emitting = module_data.use_particles

	_play_install_pulse()


func _play_install_pulse() -> void:
	var target_scale: Vector2 = scale
	var target_alpha: float = modulate.a
	scale = target_scale * 0.15
	modulate.a = 0.0

	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "scale", target_scale, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", target_alpha, 0.25)

	if _particles != null and _particles.emitting:
		_particles.restart()
