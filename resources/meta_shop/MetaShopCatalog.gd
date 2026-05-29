class_name MetaShopCatalog
extends Resource

## List of items sold in the meta shop between runs.


@export var entries: Array[MetaShopEntry] = []


func get_entries_for_category(category: MetaShopEntry.Category) -> Array[MetaShopEntry]:
	var result: Array[MetaShopEntry] = []
	for entry: MetaShopEntry in entries:
		if entry != null and entry.category == category:
			result.append(entry)
	return result
