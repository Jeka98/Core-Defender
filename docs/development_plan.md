# Development Plan - Core Defender

**Current Phase:** 0 (Setup)

## Phase 0: Project Setup (Done)
- [x] Cursor rules (`CURSOR.md`)
- [x] Architecture & plan documents
- [x] Project structure

## Phase 1: Foundation (Priority)
- [ ] Autoloads (`EventBus`, `GameManager`, `ResourceManager`)
- [ ] Base Resource classes (`CoreModuleData`, `EnemyData`, `HeroSkillData`, `UpgradeData`)
- [ ] Main scene + Camera + Input setup
- [ ] Core Tower basic scene + visual placeholder
- [ ] Hero basic movement + collision

## Phase 2: Core Systems
- [ ] Core Tower modular system (slots + module application)
- [ ] Global buff / aura system
- [ ] Hero combat (auto-attack + skills)
- [ ] Lightweight Component System
- [ ] Navigation & enemy pathfinding to Core

## Phase 3: Combat Loop
- [ ] Enemy spawning & WaveManager
- [ ] Projectile pooling
- [ ] Damage system + floating numbers
- [ ] Auxiliary tower placement & moving mechanic
- [ ] Loot collection system

## Phase 4: Roguelike Layer
- [ ] Choice screen after waves
- [ ] Upgrade application logic
- [ ] Synergy system
- [ ] Run progression & meta currency

## Phase 5: Content & Polish
- [ ] Procedural arena generation
- [ ] Biomes & environmental effects
- [ ] Audio, VFX, Screen shake
- [ ] UI / HUD / Menus
- [ ] Save system

## Phase 6: Advanced Content
- [ ] Boss fights
- [ ] Crisis events
- [ ] Tower combining mechanics
- [ ] Multiple heroes and Core themes

## Extensibility Rules
- New features must be added as Resources or Components when possible
- Always update this file when starting a new major phase
- Keep Core Tower as the heart of the game

**Next Immediate Step:** Complete Phase 1.