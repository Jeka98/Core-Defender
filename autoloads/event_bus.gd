extends Node

## Global cross-system signal hub (Autoload singleton).
## Use only when multiple unrelated systems must react to the same event.
## Do NOT use for entity-internal logic or parent/child coordination — use direct refs or local signals.


# --- Game flow (emit from GameManager) ---

## Emitted when the high-level game state changes (MENU, PLAYING, PAUSED, GAME_OVER).
## Emit from GameManager after the new state is applied and any transition logic has run.
signal game_state_changed(previous_state: StringName, new_state: StringName)

## Emitted once when a new run/session begins (player enters the arena from menu or restart).
## Emit from GameManager when PLAYING starts and the level is ready.
signal run_started

## Emitted when the run ends in failure (Core destroyed or other fail condition).
## Emit from GameManager or the system that detects game-over, before returning to menu/retry UI.
signal game_over(reason: StringName)


# --- Core Tower (emit from CoreTower / Core systems) ---

## Emitted after the Core takes damage and HP has been updated.
## Emit from CoreTower (or HealthComponent relaying upward) once per damage application.
signal core_damaged(current_hp: int, max_hp: int, damage_amount: int)

## Emitted after a module is successfully installed or upgraded in a slot.
## Emit from CoreTower when the slot assignment and essence cost are committed.
signal core_upgraded(slot_index: int, module_id: StringName)

## Emitted after a module is removed from a Core slot.
## Emit from CoreTower when the slot is cleared (before the next install).
signal module_removed(slot_index: int, module_id: StringName)

## Emitted when a module synergy becomes active (threshold met).
## Emit from SynergyManager after synergy bonuses are registered in ModifierManager.
signal synergy_activated(synergy_id: StringName)

## Emitted when a module synergy is no longer active.
## Emit from SynergyManager after synergy bonuses are removed from ModifierManager.
signal synergy_deactivated(synergy_id: StringName)

## Emitted when Core HP reaches zero and the run is lost.
## Emit from CoreTower once, immediately before game_over is triggered.
signal core_destroyed


# --- Waves (emit from WaveManager / spawn systems) ---

## Emitted when a wave begins spawning or combat phase starts.
## Emit from the wave controller when wave_number is set and spawners are enabled.
signal wave_started(wave_number: int)

## Emitted when all enemies for the wave are defeated and the wave is complete.
## Emit from the wave controller after the last enemy is cleared and before intermission/choices.
signal wave_cleared(wave_number: int)


# --- Enemies (emit from Enemy entity on death) ---

## Emitted when an enemy dies and is about to be pooled or freed.
## Emit from Enemy after loot/essence drop is decided but before the node is recycled.
signal enemy_died(enemy: Node2D, world_position: Vector2)


# --- Hero (emit from Hero entity) ---

## Emitted when the Hero's HP reaches zero and respawn countdown begins.
## Emit from Hero once per death, not on every frame of the penalty timer.
signal hero_died(hero: Node2D)

## Emitted when the Hero respawns at the Core after the death penalty.
## Emit from Hero when position and combat state are restored.
signal hero_respawned(hero: Node2D)


# --- Economy / loot (emit from pickups, Enemy, GameManager) ---

## Emitted when the player collects a loot pickup in the world (before adding to totals).
## Emit from the pickup or Hero collection handler when collection is confirmed.
signal loot_collected(loot_type: StringName, amount: int, world_position: Vector2)

## Emitted when the global Essence total increases (pickup, wave bonus, module effect).
## Emit from GameManager after player_essence is updated with the new balance.
signal essence_gained(amount: int, new_total: int, source: StringName)

## Emitted when Essence is spent (Core upgrade, auxiliary tower, relocate).
## Emit from GameManager after a successful purchase and balance deduction.
signal essence_spent(amount: int, new_total: int, reason: StringName)


# --- Auxiliary towers (emit from placement systems — Phase 3+) ---

## Emitted when the Hero successfully places an auxiliary tower on the map.
## Emit after placement validation, essence cost, and node spawn are complete.
signal auxiliary_tower_placed(tower: Node2D, grid_position: Vector2)

## Emitted when an auxiliary tower is picked up for relocation.
## Emit after the tower instance is removed from the world and held by the Hero.
signal auxiliary_tower_picked_up(tower_id: StringName)


# --- Roguelike choices (emit from between-wave UI — Phase 4+) ---

## Emitted when the between-wave choice screen is shown with options.
## Emit from the upgrade/choice UI when options are generated and input is enabled.
signal upgrade_choices_offered(wave_number: int, choice_count: int)

## Emitted when the player selects one roguelike upgrade.
## Emit after the choice is applied to run state and before the next wave starts.
signal upgrade_selected(upgrade_id: StringName, wave_number: int)
