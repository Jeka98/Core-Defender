class_name PauseMenu
extends Control

## In-run pause overlay — works while [code]get_tree().paused[/code] is true.


signal resume_pressed
signal main_menu_pressed
signal settings_pressed


@onready var _resume_button: Button = %ResumeButton
@onready var _main_menu_button: Button = %MainMenuButton
@onready var _settings_button: Button = %SettingsButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	_resume_button.pressed.connect(_on_resume_pressed)
	_main_menu_button.pressed.connect(_on_main_menu_pressed)
	_settings_button.pressed.connect(_on_settings_pressed)
	hide()


func show_menu() -> void:
	show()


func hide_menu() -> void:
	hide()


func _on_resume_pressed() -> void:
	resume_pressed.emit()


func _on_main_menu_pressed() -> void:
	main_menu_pressed.emit()


func _on_settings_pressed() -> void:
	settings_pressed.emit()
