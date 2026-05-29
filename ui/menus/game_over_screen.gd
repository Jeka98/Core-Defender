class_name GameOverScreen
extends Control

## Run summary after Core is destroyed.


signal retry_pressed
signal main_menu_pressed


@onready var _wave_label: Label = %WaveLabel
@onready var _earned_label: Label = %EarnedAetherLabel
@onready var _total_label: Label = %TotalAetherLabel
@onready var _retry_button: Button = %RetryButton
@onready var _menu_button: Button = %MainMenuButton


func _ready() -> void:
	_retry_button.pressed.connect(_on_retry_pressed)
	_menu_button.pressed.connect(_on_main_menu_pressed)
	hide()


func show_results(wave_reached: int, aether_earned: int, total_aether: int) -> void:
	_wave_label.text = "Достигнутая волна: %d" % wave_reached
	_earned_label.text = "Получено эфира: +%d" % aether_earned
	_total_label.text = "Всего эфира: %d" % total_aether
	show()


func hide_screen() -> void:
	hide()


func _on_retry_pressed() -> void:
	retry_pressed.emit()


func _on_main_menu_pressed() -> void:
	main_menu_pressed.emit()
