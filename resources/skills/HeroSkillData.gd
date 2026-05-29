class_name HeroSkillData
extends Resource

## Static blueprint for a Hero skill (read-only data).
## Runtime state (cooldown timer, active buffs) lives on the Hero / skill component.


# --- Identity ---

## Unique key for ResourceManager, UI, and save data (e.g. &"dash_strike").
@export var id: StringName = &""

## Name shown in skill bar, upgrades, and tooltips.
@export var display_name: String = ""

## Tooltip / card description.
@export var description: String = ""

## Skill icon for HUD and choice screens.
@export var icon: Texture2D

## Rarity tier for unlock pools: &"COMMON", &"RARE", &"EPIC", &"LEGENDARY".
@export var rarity: StringName = &"COMMON"


# --- Classification ---

## Activation model: &"ACTIVE", &"PASSIVE", &"ULTIMATE".
@export var skill_type: StringName = &"ACTIVE"

## Synergy hooks (e.g. &"chill", &"melee", &"near_core") — pairs with enemy/status tags.
@export var tags: Array[StringName] = []


# --- Base combat & timing (blueprint values; scaled by upgrades later) ---

## Seconds before the skill can be used again (0 for PASSIVE with no proc cooldown).
@export var cooldown: float = 1.0

## Base damage per use (0 if the skill is utility-only).
@export var damage: int = 0

## Effective reach in pixels (cast range, dash distance, or aura radius).
@export var skill_range: float = 100.0

## How long buffs, zones, or channel effects last in seconds (0 = instant).
@export var duration: float = 0.0


# --- Cost ---

## Resource spent on activation (0 = free).
@export var cost: int = 0

## What `cost` consumes: &"NONE", &"ESSENCE", &"ENERGY" (future Hero resource).
@export var cost_type: StringName = &"NONE"
