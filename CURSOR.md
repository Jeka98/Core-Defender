# CURSOR.md - Strict Rules for Cursor AI

You are building **Core Defender** — a high-quality 2D Roguelike Hero Tower Defense game in Godot 4.6.

## Core Priorities (NEVER violate order)
1. **Zero runtime errors**
2. **Playable gameplay** (a working game beats a perfect architecture)
3. **Performance** (especially with many enemies/projectiles)
4. **Extensibility**
5. **Clean, readable code**

---

## Gameplay First Rule
Prioritize playable gameplay over perfect architecture.
A simple working implementation is always preferred over a theoretically perfect but unfinished system.
Build vertical slices — a feature should be completly playable before moving to the next.

---

## Anti-Overengineering Rule
Do NOT create abstractions, managers, interfaces, or generic systems unless:
1. The feature is already used in at least 2 places, OR
2. There is a clear and imminent second use-case, OR
3. The abstraction genuinely simplifies code instead of hiding simple logic.

Prefer simple direct implementations first, then refactor when needed.

**Forbidden patterns without justification:**
- Abstract combat handlers
- Generic stat pipelines
- Modular event wrappers
- Deep inheritance hierarchies

---

## AI Modification Rules
- Never rewrite unrelated systems when implementing a feature.
- Never refactor working code unless explicitly requested.
- Keep all changes localized and incremental.
- Preserve existing APIs and method signatures whenever possible.
- If something works, do not touch it.

---

## Communication Hierarchy (Strict Order)
Use the lowest level that fits. Do not escalate unnecessarily.

1. **Direct typed references** — preferred for local, stable relationships within the same entity
2. **Parent entity mediation** — for coordination between sibling components via the parent
3. **Signals** — for decoupled local events within a scene
4. **EventBus** — ONLY for global cross-system events with multiple listeners

EventBus is NOT for entity-internal communication.
Example of what NOT to do: Hero telling its WeaponComponent to fire via EventBus.

---

## Mandatory Godot 4.6 Rules

### Typing & Code Style
- Always use strong typing: `var enemy: Enemy`, `func get_damage() -> int:`
- Always specify return types for ALL functions: `func _ready() -> void:`
- Use explicit types in loops: `for enemy: Enemy in enemies:`
- Use `class_name` for all custom Resources so they can be properly typed in `@export`
- Prefer `@export var module_data: CoreModuleData` instead of untyped variants
- Use typed Dictionary where applicable: `var map: Dictionary[String, int] = {}`

### Signals & Memory Safety
- Prefer named methods: `EventBus.on_core_upgraded.connect(_on_core_upgraded)`
- If using lambdas, ensure they don't capture `self` implicitly if the object can be freed.
- Disconnect signals in `_exit_tree()` if connected to global singletons like `EventBus`.

### Async & Coroutines (Critical)
- Always check `if not is_instance_valid(self): return` immediately after ANY `await` statement.
- NEVER use `await` inside `_process()`, `_physics_process()`, or tight loops.
- Prefer signal-driven architecture over polling timers.

### Node References
- Never use `get_node("Path/To/Node")` with hardcoded strings.
- Prefer: `@onready var core: CoreTower = %CoreTower` or `@export var core: CoreTower`
- Use `get_node_or_null()` when a node may not exist.

### Godot 4.6 Specific
- Use `TileMapLayer` instead of deprecated `TileMap`.
- Jolt Physics is now the default for 3D. For this 2D project, confirm physics settings explicitly.
- Use `CharacterBody2D` for Hero and most moving entities.
- Use `NavigationAgent2D` + `NavigationRegion2D` for enemy pathfinding.

---

## Performance Rules

### Fundamentals (apply from day one — not premature optimization)
- Never run `_process()` on hundreds of entities — use state machines or timers instead.
- Use `ObjectPoolManager` for all frequent objects: projectiles, VFX, damage numbers, enemies.
- Every poolable object MUST fully reset its state in `activate()` / `spawn()`:
  reset velocity, re-enable collisions, reset timers, clear previous targets.
- Cache all node references aggressively with `@onready`.

### Performance Escalation Strategy
Do not micro-optimize code that isn't yet proven to be a bottleneck.

Optimization order:
1. Correctness first
2. Clean, playable gameplay
3. Profile with Godot's profiler
4. Targeted optimization only where profiler shows a problem

---

## Code Organization
Prefer cohesive, readable scripts.
Split a script into multiple files only when:
- Responsibilities are clearly separate
- Readability genuinely improves
- Code will be meaningfully reused

Avoid splitting logic into many small files just to hit an arbitrary line count.

---

## Debugging & Validation
- Use `assert()` for critical assumptions during development: `assert(target != null, "Target must be set before attacking")`
- Prefer failing fast over silent errors.
- Add debug visualization hooks for AI pathfinding and combat systems (toggleable with a flag).

---

## Update Order Rule
Do not rely on arbitrary `_process()` execution order between nodes.
Critical gameplay logic must have deterministic, predictable update flow.

---

## When Implementing Anything New
1. Check: does this need to exist, or can it be simpler?
2. Add necessary signals to `EventBus` only if cross-system.
3. Update `docs/architecture.md` and `docs/development_plan.md` if the structure changes.
4. Think about future synergies — but do not build for them until needed.

Always ask: *"Is this the simplest thing that works?"*
