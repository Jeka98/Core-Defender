# Architecture Document

## High-Level Overview
**Core Defender** uses a clean, modular architecture optimized for performance and extensibility
in a survivor + tower defense hybrid. Architecture serves the gameplay — not the other way around.

---

## Folder Structure

```
core_defender/
├── autoloads/              # Global singletons (EventBus, GameManager, etc.)
├── entities/               # Hero, CoreTower, AuxiliaryTower, Enemy
├── components/             # Reusable components (HealthComponent, etc.)
├── resources/              # All data definitions (CoreModuleData, EnemyData, etc.)
├── systems/                # Managers and high-level systems
├── ui/
├── levels/
├── utils/
└── docs/
```

---

## Key Architecture Rules

### State Ownership Rule (Data Layers)
The most important rule for preventing runtime bugs and tangled state.

1. **Global Autoloads** — Own global run state, meta-progression, and high-level game states.
   Example: `GameManager` holds `current_wave`, `player_essence`, `game_state`.

2. **Entities (Nodes)** — Own temporary local state that only exists during gameplay.
   Example: an `Enemy` node holds current HP, current velocity, active target.

3. **Custom Resources** — Pure static data templates. **NEVER hold runtime state.**
   `EnemyData` defines base speed — not current speed. Resources are read-only blueprints.

---

### Communication Hierarchy
Use the lowest level that fits. Do not use EventBus when a direct reference is cleaner.

1. **Direct typed references** — preferred for local, stable relationships within the same entity
2. **Parent entity mediation** — for component coordination within one scene
3. **Signals** — for decoupled events within a scene tree
4. **EventBus** — ONLY for global cross-system events (wave started, core damaged, loot dropped)

---

### Component Communication Rule
Components inside an entity (e.g. `HealthComponent`, `VisualFXComponent`, `DamageComponent`)
should avoid tight coupling where possible.

**Preferred:** emit signals upward to the parent, or communicate via the parent entity.

**Allowed:** direct typed references between sibling components IF:
- They belong to the same entity
- The relationship is local and stable
- It genuinely improves clarity or performance over a signal relay

**Forbidden:** `get_parent().get_node("HealthComponent")` — use typed `@onready` instead.

---

### Scene Ownership Rule
Each scene must fully own and manage its own child nodes.
External systems must never reach into and modify the internal nodes of another scene directly.

Correct: `enemy.take_damage(10)` — calling a public method on the entity.
Wrong: `enemy.get_node("HealthComponent").current_hp -= 10` — bypassing the entity.

---

### Composition Depth Rule
Avoid deep nested component hierarchies. Prefer shallow, readable scene trees.
If a scene tree becomes hard to follow, it's a signal to simplify — not add more abstraction.

---

### Pooling Strategy
- All frequent objects (projectiles, damage numbers, particles, enemies) must use pooling.
- Central `ObjectPoolManager` autoload manages all pools.
- Each poolable object implements `activate()` / `deactivate()` or `spawn()` / `recycle()`.
- **State Reset:** Every poolable object MUST fully reset its state on `activate()` / `spawn()`:
  reset velocity, re-enable collisions, reset timers, clear previous targets.

---

### Resource Management Layer
- `ResourceManager` is an Autoload for preloading and caching `.tres` and `.tscn` files.
- Uses exported arrays in the Inspector or automatic directory scanning.
- **No hardcoded `load("res://...")` strings** inside local scripts.

---

### Core Tower System
The central system of the game. All other systems (Hero, Waves, Auxiliary Towers)
exist primarily to support the Core Tower.

---

### EventBus Role
Used only for global cross-system events: wave lifecycle, core state changes, loot, game state.
It is not a replacement for direct references or local signals.

---

## High Entity Count Rule
Design all systems assuming hundreds of enemies and projectiles simultaneously.

Avoid per-entity:
- Expensive physics queries every frame
- Deep node tree traversals
- Excessive signal emissions
- Per-frame allocations (no `[]` or `{}` literals inside `_process()`)

---

## Performance & Scalability Strategy
- Object pooling for all frequent runtime objects (non-negotiable from day one).
- Reduced use of `_process()` through state machines.
- Spatial awareness for enemy behavior at high counts.
- Signal-driven flow instead of polling.

**Future-Proofing:**
Every major new feature should be introduced as a Resource, Component, or separate System.
Never embed feature logic directly into autoloads or the main scene.
