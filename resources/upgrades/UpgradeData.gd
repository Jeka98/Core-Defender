class_name UpgradeData
extends Resource

## Static blueprint for a between-wave roguelike upgrade (read-only data).
## Applied once when chosen; runtime stacking/count lives in run state (Phase 4+).


# --- Identity ---

## Unique key for ResourceManager, choice pools, and save data (e.g. &"hero_damage_up").
@export var id: StringName = &""

## Name shown on the choice card.
@export var display_name: String = ""

## Card body text explaining the effect to the player.
@export var description: String = ""

## Card icon in the between-wave choice UI.
@export var icon: Texture2D

## Rarity tier for pool weighting: &"COMMON", &"RARE", &"EPIC", &"LEGENDARY".
@export var rarity: StringName = &"COMMON"


# --- Classification ---

## What this upgrade affects: &"CORE_MODULE", &"HERO_SKILL", &"AUXILIARY_TOWER",
## &"HERO_STAT", &"CORE_STAT", &"GLOBAL", &"ECONOMY".
@export var category: StringName = &"GLOBAL"

## Synergy and prerequisite hooks (e.g. &"chill", &"tesla", &"near_core").
@export var tags: Array[StringName] = []


# --- Effect payload ---

## Essence cost to take this upgrade when the choice is not free (0 = no cost).
@export var essence_cost: int = 0

## Magnitude of the effect (flat amount or multiplier depending on is_percentage).
@export var value: float = 0.0

## When true, `value` is interpreted as a percent bonus (e.g. 15.0 = +15%).
## When false, `value` is a flat delta (e.g. +5 damage).
@export var is_percentage: bool = false

## Identifies which stat or system receives the effect (e.g. &"hero_move_speed", &"core_max_hp").
@export var effect_id: StringName = &""

## How many times this upgrade can be picked in one run (1 = unique choice).
@export var max_stacks: int = 1
