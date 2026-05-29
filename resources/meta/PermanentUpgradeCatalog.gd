class_name PermanentUpgradeCatalog
extends Resource

## All permanent upgrades available in the meta shop.


@export var upgrades: Array[PermanentUpgradeData] = []


func get_upgrade(upgrade_id: StringName) -> PermanentUpgradeData:
	for entry: PermanentUpgradeData in upgrades:
		if entry != null and entry.upgrade_id == upgrade_id:
			return entry
	return null


func get_upgrades_for_category(category: PermanentUpgradeData.Category) -> Array[PermanentUpgradeData]:
	var result: Array[PermanentUpgradeData] = []
	for entry: PermanentUpgradeData in upgrades:
		if entry != null and entry.category == category:
			result.append(entry)
	return result
