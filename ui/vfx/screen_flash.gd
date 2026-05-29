class_name ScreenFlash
extends ColorRect

## Full-screen brief flash overlay (legendary picks, low Core HP).


@export var default_color: Color = Color(1.0, 1.0, 1.0, 0.5)
@export var default_duration: float = 0.2

var _tween: Tween = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(default_color.r, default_color.g, default_color.b, 0.0)
	visible = true
	z_index = 50


func play_flash(flash_color: Color = default_color, duration: float = default_duration) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()

	color = Color(flash_color.r, flash_color.g, flash_color.b, flash_color.a)
	_tween = create_tween()
	_tween.tween_property(self, "color:a", 0.0, maxf(duration, 0.05)).set_ease(Tween.EASE_OUT).set_trans(
		Tween.TRANS_QUAD
	)
