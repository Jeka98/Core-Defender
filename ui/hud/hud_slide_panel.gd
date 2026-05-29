class_name HudSlidePanel
extends Control

## Collapsible side drawer — slides in/out from the left or right edge.
## Parent should be a narrow strip (panel_width + tab_width) between HUD bars.


signal panel_toggled(is_open: bool)

@export var slide_from_left: bool = true
@export var panel_width: float = 268.0
@export var tab_width: float = 36.0
@export var anim_duration: float = 0.24

var is_open: bool = false

@onready var _tab_button: Button = %TabButton
@onready var _panel: PanelContainer = %DrawerPanel
@onready var _title_label: Label = %DrawerTitle
@onready var _content_list: VBoxContainer = %DrawerContentList

var _hidden_offset: float = 0.0
var _open_offset: float = 0.0
var _slide_tween: Tween = null


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _panel != null:
		_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	if _tab_button != null:
		_tab_button.mouse_filter = Control.MOUSE_FILTER_STOP
		_tab_button.custom_minimum_size.x = tab_width
		_tab_button.pressed.connect(_on_tab_pressed)
	call_deferred(&"_refresh_layout")


func configure_title(title: String) -> void:
	if _title_label != null:
		_title_label.text = title


func get_content_list() -> VBoxContainer:
	return _content_list


func toggle() -> void:
	set_open(not is_open)


func set_open(open: bool, animate: bool = true) -> void:
	if is_open == open:
		return
	is_open = open
	var target: float = _open_offset if is_open else _hidden_offset
	_apply_panel_offset(target, animate)
	_update_tab_label()
	panel_toggled.emit(is_open)


func _on_tab_pressed() -> void:
	toggle()
	AudioManager.play_sfx(&"hero_shot", randf_range(0.85, 0.95), -8.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		call_deferred(&"_refresh_layout")


func _refresh_layout() -> void:
	_recompute_offsets()
	_apply_panel_size()
	_position_tab_button()
	_apply_panel_offset(_open_offset if is_open else _hidden_offset, false)
	_update_tab_label()


func apply_strip_insets(top: float, bottom: float) -> void:
	offset_top = top
	offset_bottom = -bottom
	_sync_strip_width()
	call_deferred(&"_refresh_layout")


func _sync_strip_width() -> void:
	var strip_width: float = panel_width + tab_width
	if slide_from_left:
		offset_right = strip_width
	else:
		offset_left = -strip_width


func _apply_panel_size() -> void:
	if _panel == null:
		return
	_panel.size = Vector2(panel_width, maxf(size.y, 1.0))


func _recompute_offsets() -> void:
	if slide_from_left:
		_open_offset = tab_width
		_hidden_offset = -panel_width
	else:
		_open_offset = 0.0
		_hidden_offset = panel_width


func _position_tab_button() -> void:
	if _tab_button == null:
		return

	var tab_height: float = _tab_button.size.y
	if tab_height <= 1.0:
		tab_height = _tab_button.custom_minimum_size.y
	var tab_y: float = size.y * 0.5 - tab_height * 0.5

	if slide_from_left:
		_tab_button.position = Vector2(0.0, tab_y)
	else:
		_tab_button.position = Vector2(size.x - tab_width, tab_y)


func _apply_panel_offset(offset_x: float, animate: bool) -> void:
	if _panel == null:
		return
	if _slide_tween != null and _slide_tween.is_valid():
		_slide_tween.kill()

	if not animate:
		_panel.position.x = offset_x
		return

	_slide_tween = create_tween()
	_slide_tween.set_trans(Tween.TRANS_CUBIC)
	_slide_tween.set_ease(Tween.EASE_OUT)
	_slide_tween.tween_property(_panel, "position:x", offset_x, anim_duration)


func _update_tab_label() -> void:
	if _tab_button == null:
		return
	if is_open:
		_tab_button.text = "◀" if slide_from_left else "▶"
	else:
		_tab_button.text = "▶" if slide_from_left else "◀"
