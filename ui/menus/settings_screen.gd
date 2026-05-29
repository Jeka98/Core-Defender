class_name SettingsScreen
extends Control

## Placeholder settings screen (Phase 5 stub).


signal back_pressed


@onready var _back_button: Button = %BackButton


func _ready() -> void:
	_back_button.pressed.connect(_on_back_pressed)
	hide()


func show_screen() -> void:
	show()


func hide_screen() -> void:
	hide()


func _on_back_pressed() -> void:
	back_pressed.emit()
