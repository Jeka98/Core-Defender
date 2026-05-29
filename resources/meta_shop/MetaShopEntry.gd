class_name MetaShopEntry
extends Resource

## One purchasable meta-shop item (between runs).


enum Category {
	CORE_MODULE,
	AUX_TOWER,
	PERMANENT_UPGRADE,
}


@export var entry_id: StringName = &""
@export var category: Category = Category.CORE_MODULE
@export var unlock_id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var cost: int = 0
