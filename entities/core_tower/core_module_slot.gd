class_name CoreModuleSlot
extends Node

## A single Core module slot. Holds one CoreModuleData blueprint.
## Runtime effects are handled by CoreTower / module systems later.


## Slot category / restrictions (e.g. &"ATTACK", &"DEFENSE", &"UTILITY", &"SPECIAL", &"LEGENDARY").
@export var slot_type: StringName = &"ATTACK"

## Installed module data (null if empty).
@export var current_module: CoreModuleData

## Emitted after a module is successfully installed.
signal module_installed(module: CoreModuleData)

## Emitted after a module is removed (the removed module is provided).
signal module_removed(module: CoreModuleData)

## Emitted on any change (install/remove/replace).
## old_module/new_module can be null depending on the operation.
signal module_changed(old_module: CoreModuleData, new_module: CoreModuleData)


## Installs a module into an empty slot. Returns false if the slot is occupied or module is null.
func install_module(new_module: CoreModuleData) -> bool:
	if new_module == null:
		return false
	if current_module != null:
		return false
	if not can_accept_module(new_module):
		return false

	var old_module: CoreModuleData = current_module
	current_module = new_module
	module_installed.emit(new_module)
	module_changed.emit(old_module, new_module)
	return true


## Removes the currently installed module (if any) and returns it.
func remove_module() -> CoreModuleData:
	if current_module == null:
		return null

	var removed: CoreModuleData = current_module
	current_module = null
	module_removed.emit(removed)
	module_changed.emit(removed, null)
	return removed


## True if this slot can accept the provided module, based on slot_type/category.
## Variant A (simple): hard mapping of slot types to module categories.
func can_accept_module(module: CoreModuleData) -> bool:
	if module == null:
		return false

	match slot_type:
		&"ATTACK":
			return module.category == &"OFFENSE"
		&"DEFENSE":
			return module.category == &"DEFENSE"
		&"UTILITY":
			return module.category == &"UTILITY" or module.category == &"ECONOMY"
		&"SPECIAL":
			return module.category != &"ECONOMY"
		&"LEGENDARY":
			return module.rarity == &"LEGENDARY"
		_:
			return true
