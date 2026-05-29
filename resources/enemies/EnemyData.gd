class_name EnemyData
extends Resource

## Static blueprint for an enemy archetype (read-only data).
## Runtime state (current HP, velocity, target) lives on the Enemy node.


# --- Identity ---

## Unique key used by ResourceManager, wave tables, and save data (e.g. &"grunt").
@export var id: StringName = &""

## Player-facing name (bestiary, debug overlays).
@export var display_name: String = ""

## Short description for UI or editor reference.
@export var description: String = ""

## Icon for bestiary, wave preview, or editor.
@export var icon: Texture2D

## Rarity tier for spawn weight and UI: &"COMMON", &"RARE", &"EPIC", &"LEGENDARY".
@export var rarity: StringName = &"COMMON"


# --- Classification ---

## Behavior archetype: &"NORMAL", &"FAST", &"TANK", &"FLYING", &"SPAWNER", &"BOSS".
@export var enemy_type: StringName = &"NORMAL"

## Synergy and status hooks (e.g. &"chilled", &"armored", &"undead").
@export var tags: Array[StringName] = []


# --- Base combat stats (applied at spawn; scaled by wave difficulty later) ---

## Maximum hit points when spawned at wave scale 1.0.
@export var health: int = 10

## Movement speed in pixels per second (base blueprint value).
@export var speed: float = 80.0

## Damage dealt to the Core or Hero on contact (per hit or tick — defined by Enemy logic).
@export var damage: int = 1

## Essence granted on death before global multipliers.
@export var essence_value: int = 1


# --- Optional combat tuning ---

## Distance at which the enemy can apply damage (0 = melee / on overlap only).
@export var attack_range: float = 0.0

## Seconds between repeated contact damage ticks (melee only).
@export var contact_damage_interval: float = 1.0


# --- Visuals (applied on [BasicEnemy] at spawn) ---

@export_group("Visuals")
@export var visual_modulate: Color = Color.WHITE
@export var visual_scale: float = 1.0


# --- Spawner archetype (enemy_type == &"SPAWNER") ---

@export_group("Spawner")
@export var spawn_child_enemy_id: StringName = &"grunt_swift"
@export var spawn_interval: float = 3.5
@export var spawn_limit: int = 3
