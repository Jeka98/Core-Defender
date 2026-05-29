class_name StatModifier
extends Resource

## Static stat change from a Core module (blueprint only).
## Aggregated at runtime by ModifierManager.


## Target stat key (e.g. &"core_damage", &"hero_attack_speed", &"core_max_hp").
@export var stat_name: StringName = &""

## Magnitude — flat amount or percentage points depending on [member is_percentage].
@export var value: float = 0.0

## When true, [member value] is interpreted as percent (10.0 = +10%).
@export var is_percentage: bool = false

## When true, stacks additively with other modifiers of the same kind.
## When false, stacks multiplicatively.
@export var is_additive: bool = true
