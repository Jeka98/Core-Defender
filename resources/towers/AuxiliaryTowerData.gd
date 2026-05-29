class_name AuxiliaryTowerData
extends Resource

## Static blueprint for an Auxiliary Tower (read-only data).
## Runtime state (position, carried, cooldowns) lives on the tower node.


@export var id: StringName = &""
@export var display_name: String = ""
@export var description: String = ""
@export var icon: Texture2D

## Essence cost to deploy a new tower from the Hero (0 = free).
@export var essence_cost: int = 15

## Damage per pooled projectile shot.
@export var attack_damage: int = 6

## Seconds between shots.
@export var attack_interval: float = 1.1

## Max targeting / shot range in pixels.
@export var attack_range: float = 260.0

## Minimum distance from the Core when placing (pixels).
@export var min_distance_from_core: float = 140.0

## Minimum distance from another placed tower (pixels).
@export var min_distance_from_tower: float = 56.0

@export var projectile_data: ProjectileData


enum AttackStyle {
	SINGLE_PROJECTILE,
	AOE_BURST,
	SLOWING_SHOT,
}

@export_group("Attack Style")
@export var attack_style: AttackStyle = AttackStyle.SINGLE_PROJECTILE
## Radius for [constant AttackStyle.AOE_BURST] (pixels).
@export var aoe_radius: float = 72.0
## Movement multiplier while slowed ([constant AttackStyle.SLOWING_SHOT]).
@export var slow_factor: float = 0.55
@export var slow_duration: float = 2.0
@export var tower_tint: Color = Color(0.75, 0.95, 1.0, 1.0)
