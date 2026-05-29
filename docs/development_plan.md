# Development Plan - Core Defender

> **Docs language:** English only for this file and other files under `docs/`.

**Current Phase:** Phase 5 — Polish & Content (in progress)

**Current Gate:** Phase 5 — menus & save in progress

**Vertical Slice Rule:** Each phase should produce something playable, not just infrastructure.
Build features end-to-end before moving on.

---

## Phase 1: Foundation

### 1.1 Global Infrastructure (Strict Order — each step depends on the previous)
1. - [x] `autoloads/event_bus.gd` — Global signals (waves, Core, Hero, economy, choices). Autoload name: `EventBus`.
2. - [x] `autoloads/game_manager.gd` — FSM: `MENU`, `PLAYING`, `PAUSED`, `GAME_OVER`; Essence, wave index, `run_started` / `game_over`.
3. - [x] `autoloads/resource_manager.gd` — `.tres` cache via Inspector arrays and optional directory scan.

> `ObjectPoolManager` was intentionally deferred to Phase 2 — implemented there.

### 1.2 Base Resources
- [x] `resources/core_modules/CoreModuleData.gd` — Core module blueprints + `StatModifier` integration.
- [x] `resources/enemies/EnemyData.gd` — Enemy blueprints (HP, speed, damage, `essence_value`).
- [x] `resources/upgrades/UpgradeData.gd` — Roguelike upgrade blueprints.
- [x] `resources/skills/HeroSkillData.gd` — Hero skill blueprints.

### 1.3 Basic Scenes
- [x] `main.tscn` — Arena (`TileMapLayer`), camera, Core, Hero, UI (`ChoiceScreen`).
- [x] `entities/core_tower/core_tower.tscn` — Static Core, HP, auto-attack.
- [x] `entities/hero/hero.tscn` — `CharacterBody2D`, WASD, arena bounds.

### ✅ Phase 1 Gate — **passed**
- [x] Game loads `main.tscn` via `GameManager.start_new_run()`
- [x] Hero moves with WASD; Core sits at the center
- [x] No critical parse/load errors on startup

---

## Phase 2: Core Systems

- [x] `autoloads/object_pool_manager.gd` — Pool with `activate()` / `deactivate()`; enemies and projectiles.
- [x] Core Tower modular slot system — 5 slots (`CoreModuleSlot`), install/replace/remove, visuals, `ModifierManager`. *(Full test slot set, not a single slot.)*
- [x] Hero basic combat — Attack timer, pooled projectiles, damage to enemies. *(Logic in `hero.gd`, no separate WeaponComponent.)*
- [x] Enemy — `WaveManager` spawn, path to Core (`NavigationAgent2D` + fallback), contact damage.
- [ ] `HealthComponent` — **not done**; HP and `take_damage()` live on entities (`CoreTower`, `BasicEnemy`, `Hero`).
- [ ] Global buff/aura system (basic) — **partial**: `ModifierManager` + modules; no dedicated aura system.

### ✅ Phase 2 Gate — **passed** (with caveats)
- [x] Enemies path to the Core and deal damage
- [x] Hero shoots and kills enemies
- [x] Core has working module slots (≥1)
- [x] Stable load during normal gameplay

---

## Phase 3: Combat Loop

- [x] Wave spawning system — `WaveManager`: enemy count, HP/count scaling, intermission, risky-choice penalty.
- [x] Projectile pooling — `ObjectPoolManager` + `BasicProjectile.activate/deactivate`.
- [x] Auxiliary tower: placement, pickup, relocation by Hero — `AuxiliaryTowerData`, `basic_aux_tower`, Hero **B**/**E**, pool, max 3 towers.
- [x] Loot (Essence) drops and collection — `EssencePickup` pool, enemy `essence_value` drop, Hero `%PickupArea`, magnet + `GameManager.add_essence()`.

### ✅ Phase 3 Gate — **passed**
- [x] Full wave from start to `wave_cleared` and choice screen
- [x] Essence drops, can be collected, and is tracked by `GameManager`

---

## Phase 4: Roguelike Layer

- [x] Choice screen between waves — `ChoiceScreen` + `ChoicePool`: 3–4 cards, **MODULE / HERO_SKILL / STAT_UPGRADE / RISK**, wave-scaled rarity, unique-module filter, hover tooltips, select animation.
- [x] Upgrade application system — **basic**: Core modules, `STAT_UPGRADE` / `HERO_SKILL` / risk via `ModifierManager`; run-wide skill/upgrade dedup.
- [x] Synergy detection and bonuses — `SynergyData`, `SynergyManager` autoload, tag/category thresholds, `ModifierManager` bonuses, `EventBus.synergy_activated` / `synergy_deactivated`; `CoreTower` calls `check_synergies()` on install/remove/replace.
- [x] Run progression (between-run state) — `MetaProgressionData` + `meta_progression.tres` template, `MetaProgressionManager` (Aether, module/hero/biome unlocks, `user://` save); `GameManager.end_run()` grants Aether by wave; `start_new_run()` resets run-only state; debug **P** / **U** in `main.gd`.

### ✅ Phase 4 Gate — **ready for review**

---

## Phase 5: Polish & Content

### 5.C — Content expansion (release prep)
- [x] Module visuals — `ModuleVisualPresentation` (tint, glow, particles, install pulse); generic `CoreVisualModule` fallback per module id; slot orbit offsets on `VisualContainer`.
- [x] Active module abilities — `CoreAbility` resource + `CoreAbilityController` on Core (chain lightning, pulse nova, essence burst).
- [x] New Core modules (12) — `plasma_lance`, `frost_prism`, `solar_flare`, `void_anchor`, `essence_harvester`, `overclock_matrix`, `arc_capacitor`, `gravity_well`, `magma_core`, `quantum_splitter`, `chronometer`, `shield_swarm` (+ existing test modules).
- [x] Enemy variety — `WaveSpawnTable` + 6 archetypes (`grunt_standard`, `grunt_swift`, `brute_titan`, `specter_wing`, `brood_spawner`, `void_elite`) with type-specific behaviour in `BasicEnemy`.
- [x] Auxiliary towers (3) — `aux_cryo_turret` (slow), `aux_mortar_pod` (AoE), `aux_sniper_node` (single); Hero deploy cycles unlocked catalog entries.
- [x] Synergies (+6) — frost conduct, plasma storm, essence cascade, offense volley, economy greed, legendary resonance.
- [x] Choice pool & meta shop — `default_choice_pool.tres` presets; `meta_shop_catalog.tres` unlock entries for new modules/towers.
- [x] `ResourceManager` auto-scan for `core_modules/`, `enemies/`, `towers/` on boot.
- [x] Content generator — `tools/generate_phase5c_content.py` for batch `.tres` authoring.
- [x] Auxiliary tower deploy picker — `ui/aux_tower_pick_screen.tscn`: overlay pause, cards with stats/cost, click to place at hero; **B** opens picker.

- [ ] Procedural generation and biomes
- [x] VFX (gameplay juice) — pooled `DamageNumber` / `HitEffect`, `ScreenShake` + `VfxSpawner` autoloads, projectile trails, essence magnet/collect particles, Core/module/choice screen flashes & shake; integrated into combat loop entities.
- [x] Audio — `AudioManager` autoload (pooled SFX, music crossfade, loop layers); `AudioCatalog` + `audio_catalog.tres`; placeholder WAVs under `resources/audio/`; integrated combat/UI/Core/Essence/state music.
- [x] In-game HUD — `ui/hud/game_hud.tscn`: top bar (Core HP, wave, Essence), bottom bar (aux towers, Aether), timer, synergies, floating Essence text, low-HP pulse, pause button, game-speed controls (1x/2x/3x); EventBus-driven; visible in `PLAYING` / `PAUSED`.
- [x] Pause & game speed QoL — `ui/menus/pause_menu.tscn` (Esc / HUD pause; resume, main menu with save, settings); `GameSpeedController` autoload (`Engine.time_scale`); speed persists between waves; reset on MENU / GAME_OVER / new run; no pause during Choice Screen.
- [x] Menus & meta shop — `ui/menus/`: Main Menu, Game Over, Meta Shop, Settings stub; `Menus` CanvasLayer (30); `GameManager` state flow + `main.gd` screen switching.
- [x] Save system — `MetaProgressionManager`: atomic `user://` save, load on boot, autosave on `end_run` / purchase / quit.
- [x] Permanent upgrades — `PermanentUpgradeData` + `permanent_upgrade_catalog.tres` (10 upgrades, 5 categories); leveled `purchased_upgrade_levels`; `MetaUpgradeCard` UI; applied via `ModifierManager` on `run_started`; synergy/aether integration.

---

**Instruction for AI:**
Never implement an entire Phase at once.
Always implement one micro-step at a time and ask for confirmation before moving to the next.
If a step touches more than one system, stop and ask.
Write and update all `docs/` files in **English**.
