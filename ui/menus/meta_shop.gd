class_name MetaShop
extends Control

## Meta shop — leveled permanent upgrades + unlock tabs for modules and towers.


signal back_pressed


const UNLOCK_CATALOG_PATH: String = "res://resources/meta_shop/meta_shop_catalog.tres"
const UPGRADE_CARD_SCENE: PackedScene = preload("res://ui/menus/meta_upgrade_card.tscn")
const FLOATING_TEXT_SCENE: PackedScene = preload("res://ui/hud/hud_floating_text.tscn")

const TAB_CORE: int = 0
const TAB_HERO: int = 1
const TAB_ECONOMY: int = 2
const TAB_DEFENSE: int = 3
const TAB_SYNERGY: int = 4
const TAB_UNLOCKS: int = 5

const UPGRADE_CATEGORY_BY_TAB: Array[int] = [
	PermanentUpgradeData.Category.CORE_POWER,
	PermanentUpgradeData.Category.HERO_MIGHT,
	PermanentUpgradeData.Category.ECONOMY,
	PermanentUpgradeData.Category.DEFENSE,
	PermanentUpgradeData.Category.SYNERGY_BOOST,
]


@onready var _aether_label: Label = %AetherLabel
@onready var _tab_container: TabContainer = %TabContainer
@onready var _core_grid: GridContainer = %CoreGrid
@onready var _hero_grid: GridContainer = %HeroGrid
@onready var _economy_grid: GridContainer = %EconomyGrid
@onready var _defense_grid: GridContainer = %DefenseGrid
@onready var _synergy_grid: GridContainer = %SynergyGrid
@onready var _modules_list: ItemList = %ModulesList
@onready var _aux_list: ItemList = %AuxList
@onready var _unlock_detail: RichTextLabel = %UnlockDetailLabel
@onready var _unlock_buy_button: Button = %UnlockBuyButton
@onready var _back_button: Button = %BackButton
@onready var _floating_layer: Control = %FloatingLayer


var _unlock_catalog: MetaShopCatalog
var _upgrade_cards: Dictionary = {}
var _selected_unlock_entry: MetaShopEntry = null


func _ready() -> void:
	_unlock_catalog = load(UNLOCK_CATALOG_PATH) as MetaShopCatalog
	_tab_container.tab_changed.connect(_on_tab_changed)
	_modules_list.item_selected.connect(_on_unlock_item_selected.bind(_modules_list))
	_aux_list.item_selected.connect(_on_unlock_item_selected.bind(_aux_list))
	_unlock_buy_button.pressed.connect(_on_unlock_buy_pressed)
	_back_button.pressed.connect(_on_back_pressed)
	MetaProgressionManager.meta_progression_changed.connect(_on_meta_changed)
	_build_upgrade_cards()
	hide()


func show_shop() -> void:
	_refresh_aether()
	_refresh_all_upgrade_cards()
	_populate_unlock_lists()
	_tab_container.current_tab = TAB_CORE
	show()


func hide_shop() -> void:
	hide()


func _build_upgrade_cards() -> void:
	var catalog: PermanentUpgradeCatalog = MetaProgressionManager.get_upgrade_catalog()
	if catalog == null:
		return

	for category: PermanentUpgradeData.Category in UPGRADE_CATEGORY_BY_TAB:
		var grid: GridContainer = _get_grid_for_category(category)
		if grid == null:
			continue
		for upgrade: PermanentUpgradeData in catalog.get_upgrades_for_category(category):
			if upgrade == null:
				continue
			var card: MetaUpgradeCard = UPGRADE_CARD_SCENE.instantiate() as MetaUpgradeCard
			if card == null:
				continue
			grid.add_child(card)
			card.upgrade_pressed.connect(_on_upgrade_card_pressed)
			card.setup(upgrade)
			_upgrade_cards[upgrade.upgrade_id] = card


func _get_grid_for_category(category: PermanentUpgradeData.Category) -> GridContainer:
	match category:
		PermanentUpgradeData.Category.CORE_POWER:
			return _core_grid
		PermanentUpgradeData.Category.HERO_MIGHT:
			return _hero_grid
		PermanentUpgradeData.Category.ECONOMY:
			return _economy_grid
		PermanentUpgradeData.Category.DEFENSE:
			return _defense_grid
		PermanentUpgradeData.Category.SYNERGY_BOOST:
			return _synergy_grid
		_:
			return null


func _refresh_aether() -> void:
	_aether_label.text = "✦ Эфир: %d" % MetaProgressionManager.meta_currency


func _refresh_all_upgrade_cards() -> void:
	for upgrade_id: StringName in _upgrade_cards.keys():
		var card: MetaUpgradeCard = _upgrade_cards[upgrade_id] as MetaUpgradeCard
		if card != null:
			card.refresh()


func _populate_unlock_lists() -> void:
	_fill_unlock_list(_modules_list, MetaShopEntry.Category.CORE_MODULE)
	_fill_unlock_list(_aux_list, MetaShopEntry.Category.AUX_TOWER)


func _fill_unlock_list(item_list: ItemList, category: MetaShopEntry.Category) -> void:
	item_list.clear()
	if _unlock_catalog == null:
		return

	for entry: MetaShopEntry in _unlock_catalog.get_entries_for_category(category):
		if entry == null:
			continue
		var owned: bool = MetaProgressionManager.is_shop_entry_owned(entry)
		var prefix: String = "✓ " if owned else ""
		var suffix: String = " — куплено" if owned else " — %d эфира" % entry.cost
		var index: int = item_list.add_item("%s%s%s" % [prefix, entry.display_name, suffix])
		item_list.set_item_metadata(index, entry)


func _on_tab_changed(_tab_index: int) -> void:
	if _tab_index == TAB_UNLOCKS:
		_select_first_unlock_item()


func _select_first_unlock_item() -> void:
	if _modules_list.item_count > 0:
		_modules_list.select(0)
		_on_unlock_item_selected(0, _modules_list)
		return
	if _aux_list.item_count > 0:
		_aux_list.select(0)
		_on_unlock_item_selected(0, _aux_list)
	_selected_unlock_entry = null
	_update_unlock_detail()


func _on_unlock_item_selected(index: int, item_list: ItemList) -> void:
	if index < 0:
		_selected_unlock_entry = null
	else:
		_selected_unlock_entry = item_list.get_item_metadata(index) as MetaShopEntry
	_update_unlock_detail()


func _update_unlock_detail() -> void:
	if _selected_unlock_entry == null:
		_unlock_detail.text = "Выберите разблокировку."
		_unlock_buy_button.disabled = true
		return

	var owned: bool = MetaProgressionManager.is_shop_entry_owned(_selected_unlock_entry)
	_unlock_detail.text = "%s\n\n%s\n\nСтоимость: %d эфира" % [
		_selected_unlock_entry.display_name,
		_selected_unlock_entry.description,
		_selected_unlock_entry.cost,
	]

	if owned:
		_unlock_buy_button.text = "Уже куплено"
		_unlock_buy_button.disabled = true
	elif MetaProgressionManager.meta_currency < _selected_unlock_entry.cost:
		_unlock_buy_button.text = "Недостаточно эфира"
		_unlock_buy_button.disabled = true
	else:
		_unlock_buy_button.text = "Разблокировать"
		_unlock_buy_button.disabled = false


func _on_upgrade_card_pressed(upgrade_id: StringName) -> void:
	if MetaProgressionManager.purchase_upgrade(upgrade_id):
		_show_floating_text("Улучшено!")
		var card: MetaUpgradeCard = _upgrade_cards.get(upgrade_id) as MetaUpgradeCard
		if card != null:
			card.play_purchase_feedback()
	_refresh_aether()
	_refresh_all_upgrade_cards()


func _on_unlock_buy_pressed() -> void:
	if _selected_unlock_entry == null:
		return
	if MetaProgressionManager.try_purchase_shop_entry(_selected_unlock_entry):
		_show_floating_text("Разблокировано!")
		_populate_unlock_lists()
		_refresh_aether()
		_update_unlock_detail()


func _on_meta_changed() -> void:
	_refresh_aether()
	_refresh_all_upgrade_cards()
	_populate_unlock_lists()
	_update_unlock_detail()


func _on_back_pressed() -> void:
	MetaProgressionManager.save_progress()
	back_pressed.emit()


func _show_floating_text(text_value: String) -> void:
	if FLOATING_TEXT_SCENE == null or _floating_layer == null:
		return
	var label_node: Control = FLOATING_TEXT_SCENE.instantiate() as Control
	if label_node == null:
		return
	_floating_layer.add_child(label_node)
	var center: Vector2 = _floating_layer.size * 0.5
	if label_node.has_method(&"play"):
		label_node.call(&"play", text_value, center)
