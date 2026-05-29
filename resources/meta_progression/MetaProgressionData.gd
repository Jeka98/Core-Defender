class_name MetaProgressionData
extends Resource

## Persistent between-run profile — saved to user:// (not run-specific state).


## Permanent meta currency ("Aether") earned after runs.
@export var meta_currency: int = 0

## Core module ids available in roguelike pools / shop (between runs).
@export var unlocked_modules: Array[StringName] = []

## Hero ids unlocked for future roster selection.
@export var unlocked_heroes: Array[StringName] = []

## Biome ids unlocked for future procedural arenas.
@export var unlocked_biomes: Array[StringName] = []

## Auxiliary tower ids available for deployment between runs.
@export var unlocked_aux_towers: Array[StringName] = []

## Permanent upgrade id (string key) → purchased level.
@export var purchased_upgrade_levels: Dictionary = {}

## Legacy unlock list — migrated to [member purchased_upgrade_levels] on load.
@export var unlocked_permanent_upgrades: Array[StringName] = []
