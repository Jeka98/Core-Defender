# AGENTS.md - Game Design Document & Constraints

**Project:** Core Defender
**Genre:** 2D Roguelike Hero Tower Defense (Vampire Survivors + Tangy TD + Protect the Core)

---

## Core Fantasy
The player builds an incredibly powerful Central Core Tower while actively supporting it
with a mobile hero in a chaotic survival arena.

---

## Key Pillars
- Core Tower is the main power fantasy and progression focus.
- Hero acts as active supporter (damage, loot, repositioning, tanking).
- Strong synergies between Core modules, Hero skills, and Auxiliary Towers.
- Meaningful roguelike choices after each wave.

---

## Core Design Constraints (Hard Rules for AI — Never Violate)

- **The Core Tower is STATIC.** It cannot move, rotate, or change position.
  It is the absolute center of the map. If it is destroyed → Game Over.

- **The Hero is MOBILE.** Moves via WASD, aims with mouse.
  The Hero cannot be permanently destroyed — on death, they respawn at the Core after a penalty timer.

- **Auxiliary Towers are MOVABLE.** They can be placed, picked up, and relocated
  by the Hero during or between waves.

- **Essence is the only currency.** Used for upgrading the Core and buying/moving Auxiliary Towers.
  Priority always goes to the Core.

---

## Project Glossary

| Term | Definition |
|------|-----------|
| **The Core** | The central, static structure with 4–5 slots for Modules. The heart of the game. |
| **Module** | A Resource-driven upgrade inserted into a Core slot (e.g., "Tesla Coil", "Repair Drone"). |
| **Auxiliary Tower** | A smaller autonomous defense structure deployed by the Hero around the map. |
| **Essence** | The primary resource dropped by enemies, used for all economic actions. |
| **Wave** | A timed horde of enemies with increasing difficulty. Between waves, the player makes roguelike choices. |

---

## Synergy Examples (Context for AI Code Generation)

These examples exist so the AI understands how systems are meant to interact.
Do not invent new mechanics — extend from these patterns.

- **Example A (Proximity buff):**
  A Core Module increases the Hero's movement speed by 25% when within 300px of the Core.

- **Example B (Status interaction):**
  An Auxiliary Tower applies a "Chill" status to enemies, slowing them.
  A Hero skill deals 2× damage to "Chilled" targets.

- **Example C (Economy synergy):**
  A Core Module generates bonus Essence at wave end based on the Hero's remaining HP percentage.

---

*Technical note: All major mechanics must follow the clean architecture described in CURSOR.md and architecture.md.*
