class_name CoreModuleData
extends Resource

## Static blueprint for a Core Tower module (read-only data).
## Runtime state (cooldowns, active targets, current level) lives on CoreTower / slot nodes.


# --- Identity ---

## Unique key used by ResourceManager and save data (e.g. &"tesla_coil").
@export var id: StringName = &""

## Player-facing name shown in UI and upgrade choices.
@export var display_name: String = ""

## Short tooltip / card description.
@export var description: String = ""

## Icon for inventory, slot UI, and between-wave choices.
@export var icon: Texture2D

## Rarity tier for drop weight and UI framing: &"COMMON", &"RARE", &"EPIC", &"LEGENDARY".
@export var rarity: StringName = &"COMMON"


# --- Classification ---

## Default module categories (must match CoreModuleSlot.slot_type rules).
const CATEGORY_OFFENSE: StringName = &"OFFENSE"
const CATEGORY_DEFENSE: StringName = &"DEFENSE"
const CATEGORY_UTILITY: StringName = &"UTILITY"
const CATEGORY_ECONOMY: StringName = &"ECONOMY"

## High-level role — use [constant CATEGORY_*] values above.
## Slot mapping: ATTACK→OFFENSE, DEFENSE→DEFENSE, UTILITY→UTILITY|ECONOMY, SPECIAL→non-ECONOMY, LEGENDARY→rarity.
@export var category: StringName = CATEGORY_UTILITY

## Synergy hooks for future systems (e.g. &"aura", &"chill", &"essence_bonus").
@export var tags: Array[StringName] = []


# --- Visuals (runtime via [CoreVisualModule] + [ModuleVisualPresentation]) ---

@export_group("Visuals")
@export var visual_tint: Color = Color(0.85, 0.92, 1.0, 1.0)
@export var visual_scale: float = 1.0
@export var visual_glow_color: Color = Color(1.0, 0.9, 0.55, 0.65)
@export var use_particles: bool = true


# --- Active ability (optional; driven by [CoreAbilityController] on Core) ---

@export_group("Ability")
@export var ability: CoreAbility


# --- Economy & progression ---

## Essence cost to install or purchase this module for the first time.
@export var essence_cost: int = 0

## Essence cost to upgrade from one level to the next (index 0 = Lv1→Lv2).
## Empty array means the module cannot be leveled.
@export var upgrade_costs: Array[int] = []

## Maximum level this module can reach (1 = no upgrades).
@export var max_level: int = 1

## When true, only one copy of this module can occupy Core slots at a time.
@export var is_unique: bool = false


# --- Stat modifiers ---

## Global stat changes applied while this module is installed on the Core.
## Common [StatModifier.stat_name] keys:
##   &"core_damage", &"core_attack_speed", &"core_defense", &"core_max_hp"
##   &"hero_damage", &"hero_attack_speed", &"essence_gained"
## Attack-speed stats reduce fire interval (higher % = faster shots).
@export var modifiers: Array[StatModifier] = []
