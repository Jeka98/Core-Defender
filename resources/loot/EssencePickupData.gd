class_name EssencePickupData
extends Resource

## Static blueprint for Essence orb pickups (read-only data).
## Runtime amount and source are set when spawned from an enemy.


@export var id: StringName = &"essence_orb"

## Pixels — orb starts moving toward the Hero inside this radius.
@export var magnet_radius: float = 140.0

## Magnet flight speed in pixels per second.
@export var magnet_speed: float = 420.0

## Pixels — auto-collect when this close to the Hero (also used by magnet stop).
@export var collect_radius: float = 32.0

## Seconds before an uncollected orb returns to the pool (0 = no timeout).
@export var lifetime_seconds: float = 20.0

@export var icon: Texture2D

## Sprite tint when no icon texture is set.
@export var tint: Color = Color(0.45, 0.92, 1.0, 1.0)
