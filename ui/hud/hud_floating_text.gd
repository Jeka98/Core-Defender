extends Label

## Short-lived "+N" popup for Essence gains on the HUD.


func play(text_value: String, screen_position: Vector2) -> void:
	text = text_value
	modulate = Color(0.55, 0.92, 1.0, 1.0)
	global_position = screen_position

	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "global_position:y", screen_position.y - 48.0, 0.85).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 0.0, 0.85).set_delay(0.2)
	tween.chain().tween_callback(queue_free)
