class_name CoreVisualModule
extends Node2D

## Runtime visual layer for one installed Core module.
## Instantiates [member visual_scene] when activated; freed on deactivate.


@export var module_id: StringName

## Scene with Sprite2D / VFX for this module (instanced as a child while active).
@export var visual_scene: PackedScene

var _module_data: CoreModuleData = null
var _active_visual: Node2D = null


## Shows the visual for [param module_data]. Replaces any previous active visual.
func activate(module_data: CoreModuleData) -> void:
	_module_data = module_data

	if module_id == &"" and module_data != null:
		module_id = module_data.id

	deactivate()

	if visual_scene == null:
		return

	var instance: Node = visual_scene.instantiate()
	if not instance is Node2D:
		push_warning(
			"CoreVisualModule.activate: visual_scene root must be Node2D (module_id=%s)."
			% module_id
		)
		if instance != null:
			instance.queue_free()
		return

	_active_visual = instance as Node2D
	add_child(_active_visual)

	if _active_visual is ModuleVisualPresentation and module_data != null:
		(_active_visual as ModuleVisualPresentation).setup(module_data)
	elif _active_visual.has_method(&"setup") and module_data != null:
		_active_visual.call(&"setup", module_data)


## Hides and frees the active visual instance.
func deactivate() -> void:
	_module_data = null

	if _active_visual == null:
		return

	if is_instance_valid(_active_visual):
		_active_visual.queue_free()

	_active_visual = null
