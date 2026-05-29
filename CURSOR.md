# CURSOR.md - Strict Rules for Cursor AI

You are building **Core Defender** — a high-quality 2D Roguelike Hero Tower Defense game in Godot 4.6.

## Core Priorities (NEVER violate)
1. **Zero runtime errors** — Code must be safe, well-typed, and robust.
2. **Performance** — Optimize for many enemies + projectiles.
3. **Extensibility** — Every system must be easy to extend later.
4. **Code Quality** — Clean, readable, excellent naming and architecture.

## Mandatory Rules
- Godot 4.6 + GDScript only.
- Strong typing everywhere (`var enemy: Enemy = ...`).
- Use `@export`, `@onready`, and `preload()` appropriately.
- All major communication goes through `EventBus` (signals).
- Prefer **composition** and **Resource-driven design**.
- Core Tower is the most important system — everything supports it.
- Keep individual scripts under ~400 lines when possible.
- Use object pooling for projectiles, damage numbers, and effects.

## Architecture Principles
- Lightweight Entity Component System for Hero and Enemies.
- All upgrades, modules, and definitions are Resources.
- Modular Core Tower with 4–5 slots (Attack, Defense, Utility, Special).
- Hero supports Core (damage, loot, tower moving, tanking).
- Roguelike progression with meaningful choices after waves.

## Naming Conventions
- Files: `snake_case.gd` / `snake_case.tscn`
- Classes: `PascalCase`
- Variables/Functions: `snake_case`
- Constants: `UPPER_SNAKE_CASE`
- Signals: `on_verb_past_tense` (e.g. `on_core_upgraded`)

## Performance Rules
- Avoid unnecessary `_process()` on many nodes.
- Use `NavigationAgent2D` efficiently.
- Cache references heavily.
- Use pooling for frequent objects.

**When adding new features:**
1. Update `docs/architecture.md` if architecture changes.
2. Update `docs/development_plan.md`.
3. Add relevant signals to `EventBus`.
4. Think about future synergies.

Always ask yourself: "Will this be easy to extend in 3–6 months?"