# Architecture Document

## High-Level Overview
**Core Defender** uses a hybrid architecture combining:
- Autoload singletons for global systems
- Resource-driven data
- Lightweight Entity Component System (composition)
- Signal-based communication via EventBus

## Folder Structure (recommended)
core_defender/
├── autoloads/              # Global managers
├── entities/
│   ├── hero/
│   ├── core_tower/
│   ├── auxiliary_tower/
│   └── enemies/
├── components/             # Reusable components
├── resources/
│   ├── upgrades/
│   ├── enemies/
│   ├── core_modules/
│   └── skills/
├── systems/                # Game systems
├── ui/
├── levels/
├── utils/
└── docs/
text## Major Systems

### 1. Core Tower System
- One central `CoreTower` node
- Modular slots: Attack, Defense, Utility, Special, Legendary
- Visual evolution system
- Global aura/buff emitter

### 2. Hero System
- Player-controlled character
- Movement, combat, loot collection, tower interaction

### 3. EventBus (Central Communication)
All important events go through here (core upgraded, wave started, enemy died, etc.)

### 4. Entity Component System
Lightweight components:
- `HealthComponent`
- `DamageComponent`
- `SteeringComponent`
- `LootComponent`
- `VisualFXComponent`

### 5. Upgrade & Roguelike System
- All upgrades are Resources
- Choice screen presents 3–4 options
- Synergy detection between different systems

## Communication Flow
`Hero` → `EventBus` → `GameManager` / `CoreTower` / `WaveManager`
All systems listen to relevant events instead of direct references.

## Performance Strategy
- Pooling for projectiles and effects
- Spatial partitioning when enemy count grows
- Reduced `_process()` usage via state machines

**Future-Proofing:**
Every new major feature should be added as its own module or resource type.