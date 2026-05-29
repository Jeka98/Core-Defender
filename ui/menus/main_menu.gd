class_name MainMenu
extends Control

## Main menu — new run, meta shop, settings, quit.


signal new_run_pressed
signal meta_shop_pressed
signal settings_pressed


@onready var _aether_label: Label = %AetherLabel
@onready var _new_run_button: Button = %NewRunButton
@onready var _shop_button: Button = %MetaShopButton
@onready var _settings_button: Button = %SettingsButton
@onready var _quit_button: Button = %QuitButton


func _ready() -> void:
	_new_run_button.pressed.connect(_on_new_run_pressed)
	_shop_button.pressed.connect(_on_meta_shop_pressed)
	_settings_button.pressed.connect(_on_settings_pressed)
	_quit_button.pressed.connect(_on_quit_pressed)
	MetaProgressionManager.meta_progression_changed.connect(_refresh_aether)
	_refresh_aether()


func show_menu() -> void:
	_refresh_aether()
	show()


func hide_menu() -> void:
	hide()


func _refresh_aether() -> void:
	_aether_label.text = "Эфир: %d" % MetaProgressionManager.meta_currency


func _on_new_run_pressed() -> void:
	new_run_pressed.emit()


func _on_meta_shop_pressed() -> void:
	meta_shop_pressed.emit()


func _on_settings_pressed() -> void:
	settings_pressed.emit()


func _on_quit_pressed() -> void:
	MetaProgressionManager.save_progress()
	get_tree().quit()
