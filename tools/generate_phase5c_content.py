#!/usr/bin/env python3
"""Generate Phase 5C content .tres files for Core Defender."""

from __future__ import annotations

import os
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

MOD_SCRIPT = "res://resources/core_modules/CoreModuleData.gd"
STAT_SCRIPT = "res://resources/modifiers/StatModifier.gd"
ABILITY_SCRIPT = "res://resources/core_modules/CoreAbility.gd"
ENEMY_SCRIPT = "res://resources/enemies/EnemyData.gd"
TOWER_SCRIPT = "res://resources/towers/AuxiliaryTowerData.gd"
SYNERGY_SCRIPT = "res://resources/synergies/SynergyData.gd"
CHOICE_SCRIPT = "res://resources/choices/ChoiceOption.gd"
WAVE_ENTRY_SCRIPT = "res://resources/waves/WaveSpawnEntry.gd"
WAVE_TABLE_SCRIPT = "res://resources/waves/WaveSpawnTable.gd"
ICON = "res://entities/core_tower/core_placeholder.svg"
ENEMY_ICON = "res://entities/enemies/enemy_placeholder.svg"


def write(path: str, content: str) -> None:
    full = ROOT / path.replace("res://", "")
    full.parent.mkdir(parents=True, exist_ok=True)
    full.write_text(content, encoding="utf-8")
    print(f"  wrote {path}")


def stat_block(stat_name: str, value: float, pct: bool = False, sid: str = "mod") -> str:
    pct_line = "is_percentage = true\n" if pct else ""
    return f"""[sub_resource type="Resource" id="{sid}"]
script = ExtResource("2_mod")
stat_name = &"{stat_name}"
value = {value}
{pct_line}"""


def module_tres(
    path: str,
    mid: str,
    name: str,
    desc: str,
    category: str,
    tags: list[str],
    rarity: str,
    mods: list[tuple],
    tint: str,
    scale: float = 1.0,
    ability_path: str | None = None,
    glow: str = "Color(1, 0.9, 0.55, 0.65)",
    unique: bool = False,
) -> None:
    mod_lines = []
    sub_resources = []
    for i, (sname, val, pct) in enumerate(mods):
        sid = f"mod_{i}"
        sub_resources.append(stat_block(sname, val, pct, sid))
        mod_lines.append(f'SubResource("{sid}")')

    ability_ext = ""
    ability_assign = ""
    if ability_path:
        ability_ext = f'\n[ext_resource type="Resource" path="{ability_path}" id="3_ability"]'
        ability_assign = "\nability = ExtResource(\"3_ability\")"

    subs = "\n\n".join(sub_resources)
    mod_array = ", ".join(mod_lines) if mod_lines else ""

    content = f"""[gd_resource type="Resource" script_class="CoreModuleData" load_steps={4 + len(mods) + (1 if ability_path else 0)} format=3]

[ext_resource type="Script" path="{MOD_SCRIPT}" id="1_data"]
[ext_resource type="Script" path="{STAT_SCRIPT}" id="2_mod"]{ability_ext}

{subs}

[resource]
script = ExtResource("1_data")
id = &"{mid}"
display_name = "{name}"
description = "{desc}"
category = &"{category}"
tags = Array[StringName]([{", ".join(f'&"{t}"' for t in tags)}])
rarity = &"{rarity}"
visual_tint = {tint}
visual_scale = {scale}
visual_glow_color = {glow}
use_particles = true
modifiers = Array[ExtResource("2_mod")]([{mod_array}]){ability_assign}
is_unique = {"true" if unique else "false"}
"""
    write(path, content)


def ability_tres(path: str, aid: str, atype: int, cooldown: float, **kwargs) -> None:
    extra = "\n".join(f"{k} = {v}" for k, v in kwargs.items())
    content = f"""[gd_resource type="Resource" script_class="CoreAbility" load_steps=2 format=3]

[ext_resource type="Script" path="{ABILITY_SCRIPT}" id="1_ab"]

[resource]
script = ExtResource("1_ab")
ability_id = &"{aid}"
ability_type = {atype}
cooldown = {cooldown}
{extra}
"""
    write(path, content)


def enemy_tres(path: str, eid: str, name: str, etype: str, hp: int, speed: float, dmg: int, essence: int, tint: str, scale: float, tags: list[str] | None = None, spawn_child: str = "", spawn_interval: float = 3.5, spawn_limit: int = 3) -> None:
    tags = tags or []
    spawn_lines = ""
    if etype == "SPAWNER":
        spawn_lines = f"""
spawn_child_enemy_id = &"{spawn_child}"
spawn_interval = {spawn_interval}
spawn_limit = {spawn_limit}"""
    content = f"""[gd_resource type="Resource" script_class="EnemyData" load_steps=2 format=3]

[ext_resource type="Script" path="{ENEMY_SCRIPT}" id="1_data"]

[resource]
script = ExtResource("1_data")
id = &"{eid}"
display_name = "{name}"
enemy_type = &"{etype}"
health = {hp}
speed = {speed}
damage = {dmg}
essence_value = {essence}
visual_modulate = {tint}
visual_scale = {scale}
tags = Array[StringName]([{", ".join(f'&"{t}"' for t in tags)}]){spawn_lines}
"""
    write(path, content)


def tower_tres(path: str, tid: str, name: str, desc: str, dmg: int, interval: float, rng: float, cost: int, style: int, aoe: float = 72, slow_f: float = 0.55, slow_d: float = 2.0, tint: str = "Color(0.8, 0.95, 1, 1)") -> None:
    content = f"""[gd_resource type="Resource" script_class="AuxiliaryTowerData" load_steps=2 format=3]

[ext_resource type="Script" path="{TOWER_SCRIPT}" id="1_data"]

[resource]
script = ExtResource("1_data")
id = &"{tid}"
display_name = "{name}"
description = "{desc}"
essence_cost = {cost}
attack_damage = {dmg}
attack_interval = {interval}
attack_range = {rng}
attack_style = {style}
aoe_radius = {aoe}
slow_factor = {slow_f}
slow_duration = {slow_d}
tower_tint = {tint}
"""
    write(path, content)


def synergy_tres(path: str, sid: str, desc: str, tags: list[str], category: str, min_count: int, mods: list[tuple]) -> None:
    tag_list = ", ".join(f'&"{t}"' for t in tags)
    req_cat = f'required_category = &"{category}"' if category and not tags else 'required_category = &""'

    sub_resources = []
    mod_lines = []
    for i, (sname, val, pct) in enumerate(mods):
        mod_sub_id = f"mod_{i}"
        sub_resources.append(stat_block(sname, val, pct, mod_sub_id))
        mod_lines.append(f'SubResource("{mod_sub_id}")')

    subs = "\n\n".join(sub_resources)
    content = f"""[gd_resource type="Resource" script_class="SynergyData" load_steps={2 + len(mods)} format=3]

[ext_resource type="Script" path="{SYNERGY_SCRIPT}" id="1_syn"]
[ext_resource type="Script" path="{STAT_SCRIPT}" id="2_mod"]

{subs}

[resource]
script = ExtResource("1_syn")
synergy_id = &"{sid}"
description = "{desc}"
required_tags = Array[StringName]([{", ".join(f'&"{t}"' for t in tags)}])
{req_cat}
min_module_count = {min_count}
bonus_modifiers = Array[ExtResource("2_mod")]([{", ".join(mod_lines)}])
"""
    write(path, content)


def choice_preset(path: str, title: str, desc: str, module_path: str, title_key: str = "", desc_key: str = "") -> None:
    content = f"""[gd_resource type="Resource" script_class="ChoiceOption" load_steps=4 format=3]

[ext_resource type="Script" path="{CHOICE_SCRIPT}" id="1_option"]
[ext_resource type="Resource" path="{module_path}" id="2_module"]
[ext_resource type="Texture2D" path="{ICON}" id="3_icon"]

[resource]
script = ExtResource("1_option")
title = "{title}"
description = "{desc}"
title_key = "{title_key}"
description_key = "{desc_key}"
icon = ExtResource("3_icon")
choice_type = &"MODULE"
linked_module = ExtResource("2_module")
"""
    write(path, content)


def main() -> None:
    print("Generating abilities...")
    ability_tres("res://resources/core_modules/abilities/ability_chain_lightning.tres", "chain_lightning", 0, 3.2, damage=14, chain_count=5, range_px=360.0)
    ability_tres("res://resources/core_modules/abilities/ability_pulse_nova.tres", "pulse_nova", 1, 4.5, damage=8, nova_radius_px=130.0)
    ability_tres("res://resources/core_modules/abilities/ability_essence_burst.tres", "essence_burst", 2, 6.0, essence_bonus=4)

    print("Generating modules...")
    A_CHAIN = "res://resources/core_modules/abilities/ability_chain_lightning.tres"
    A_NOVA = "res://resources/core_modules/abilities/ability_pulse_nova.tres"
    A_ESS = "res://resources/core_modules/abilities/ability_essence_burst.tres"

    modules = [
        ("res://resources/core_modules/plasma_lance.tres", "plasma_lance", "Plasma Lance", "Arc damage + chain lightning.", "OFFENSE", ["tesla", "energy"], "RARE", [("core_damage", 18, True), ("core_attack_speed", 8, True)], "Color(0.55, 0.85, 1, 1)", 1.1, A_CHAIN),
        ("res://resources/core_modules/frost_prism.tres", "frost_prism", "Frost Prism", "Chilling defense lattice.", "DEFENSE", ["chill", "defense"], "RARE", [("core_defense", 20, True), ("core_max_hp", 40, False)], "Color(0.7, 0.92, 1, 1)", 1.0, None),
        ("res://resources/core_modules/solar_flare.tres", "solar_flare", "Solar Flare", "Burning solar output.", "OFFENSE", ["burn", "energy"], "EPIC", [("core_damage", 12, True), ("core_attack_speed", 15, True)], "Color(1, 0.75, 0.4, 1)", 1.15, None),
        ("res://resources/core_modules/void_anchor.tres", "void_anchor", "Void Anchor", "Void-tuned hull reinforcement.", "DEFENSE", ["void", "defense"], "EPIC", [("core_max_hp", 120, False), ("core_defense", 12, True)], "Color(0.65, 0.55, 0.95, 1)", 1.05, None),
        ("res://resources/core_modules/essence_harvester.tres", "essence_harvester", "Essence Harvester", "Periodic essence surge.", "ECONOMY", ["essence", "economy"], "RARE", [("essence_gained", 18, True)], "Color(0.55, 1, 0.75, 1)", 0.95, A_ESS),
        ("res://resources/core_modules/overclock_matrix.tres", "overclock_matrix", "Overclock Matrix", "Overclocks Core and Hero.", "UTILITY", ["overclock", "utility"], "RARE", [("core_attack_speed", 12, True), ("hero_attack_speed", 10, True)], "Color(1, 0.9, 0.5, 1)", 1.0, None),
        ("res://resources/core_modules/arc_capacitor.tres", "arc_capacitor", "Arc Capacitor", "Stores arcs for chain bursts.", "OFFENSE", ["tesla", "arc"], "EPIC", [("core_damage", 10, True)], "Color(0.5, 0.8, 1, 1)", 1.2, A_CHAIN),
        ("res://resources/core_modules/gravity_well.tres", "gravity_well", "Gravity Well", "Pulse nova on nearby foes.", "UTILITY", ["gravity", "nova"], "EPIC", [("core_damage", 8, True)], "Color(0.75, 0.7, 1, 1)", 1.25, A_NOVA),
        ("res://resources/core_modules/magma_core.tres", "magma_core", "Magma Core", "Legendary volcanic nova.", "OFFENSE", ["burn", "nova"], "LEGENDARY", [("core_damage", 30, True), ("core_max_hp", 80, False)], "Color(1, 0.45, 0.25, 1)", 1.35, A_NOVA, "Color(1, 0.9, 0.55, 0.65)", True),
        ("res://resources/core_modules/quantum_splitter.tres", "quantum_splitter", "Quantum Splitter", "Splits damage across timelines.", "OFFENSE", ["quantum"], "EPIC", [("core_damage", 22, True), ("hero_damage", 12, True)], "Color(0.85, 0.55, 1, 1)", 1.1, None),
        ("res://resources/core_modules/chronometer.tres", "chronometer", "Chronometer", "Temporal attack rhythm.", "UTILITY", ["chrono", "utility"], "RARE", [("core_attack_speed", 18, True)], "Color(0.9, 0.95, 1, 1)", 0.9, None),
        ("res://resources/core_modules/shield_swarm.tres", "shield_swarm", "Shield Swarm", "Drone shield network.", "DEFENSE", ["drone", "defense"], "RARE", [("core_defense", 15, True), ("core_max_hp", 60, False)], "Color(0.8, 0.9, 1, 1)", 1.0, None),
    ]

    for entry in modules:
        head = entry[:10]
        tail = entry[10:]
        ability_path: str | None = tail[0] if tail else None
        glow: str = "Color(1, 0.9, 0.55, 0.65)"
        unique: bool = False
        if len(tail) >= 3:
            glow = tail[1]
            unique = tail[2]
        module_tres(*head, ability_path=ability_path, glow=glow, unique=unique)

    print("Generating enemies...")
    enemy_tres("res://resources/enemies/grunt_standard.tres", "grunt_standard", "Grunt", "NORMAL", 12, 80, 1, 1, "Color(1, 1, 1, 1)", 1.0)
    enemy_tres("res://resources/enemies/grunt_swift.tres", "grunt_swift", "Swift Grunt", "FAST", 8, 125, 1, 1, "Color(0.85, 1, 0.9, 1)", 0.85, ["fast"])
    enemy_tres("res://resources/enemies/brute_titan.tres", "brute_titan", "Brute Titan", "TANK", 45, 52, 3, 3, "Color(0.9, 0.75, 0.7, 1)", 1.35, ["armored"])
    enemy_tres("res://resources/enemies/specter_wing.tres", "specter_wing", "Specter Wing", "FLYING", 14, 105, 2, 2, "Color(0.75, 0.85, 1, 1)", 0.9, ["flying"])
    enemy_tres("res://resources/enemies/brood_spawner.tres", "brood_spawner", "Brood Spawner", "SPAWNER", 28, 65, 1, 4, "Color(0.85, 0.55, 0.9, 1)", 1.15, ["spawner"], "grunt_swift")
    enemy_tres("res://resources/enemies/void_elite.tres", "void_elite", "Void Elite", "NORMAL", 22, 88, 4, 5, "Color(0.7, 0.55, 1, 1)", 1.1, ["elite", "void"])

    print("Generating towers...")
    tower_tres("res://resources/towers/aux_cryo_turret.tres", "aux_cryo_turret", "Cryo Turret", "Slowing shots.", 5, 1.0, 240, 35, 2, tint="Color(0.65, 0.9, 1, 1)")
    tower_tres("res://resources/towers/aux_mortar_pod.tres", "aux_mortar_pod", "Mortar Pod", "AoE burst.", 9, 1.6, 200, 45, 1, aoe=88, tint="Color(1, 0.8, 0.55, 1)")
    tower_tres("res://resources/towers/aux_sniper_node.tres", "aux_sniper_node", "Sniper Node", "Long-range single target.", 14, 1.8, 340, 55, 0, tint="Color(0.9, 0.75, 1, 1)")

    print("Generating synergies...")
    synergy_tres("res://resources/synergies/synergy_frost_conduct.tres", "frost_conduct", "Chill + Tesla: +12% core damage.", ["chill", "tesla"], "", 2, [("core_damage", 12, True)])
    synergy_tres("res://resources/synergies/synergy_plasma_storm.tres", "plasma_storm", "2+ energy modules: +15% attack speed.", ["energy"], "", 2, [("core_attack_speed", 15, True)])
    synergy_tres("res://resources/synergies/synergy_essence_cascade.tres", "essence_cascade", "2+ essence tags: +20% essence gained.", ["essence", "economy"], "", 2, [("essence_gained", 20, True)])
    synergy_tres("res://resources/synergies/synergy_offense_volley.tres", "offense_volley", "3+ OFFENSE: +18% core damage.", [], "OFFENSE", 3, [("core_damage", 18, True)])
    synergy_tres("res://resources/synergies/synergy_economy_greed.tres", "economy_greed", "2+ ECONOMY: +10% essence.", [], "ECONOMY", 2, [("essence_gained", 10, True)])
    synergy_tres("res://resources/synergies/synergy_legendary_resonance.tres", "legendary_resonance", "Any LEGENDARY module + burn: +25% damage.", ["burn"], "", 2, [("core_damage", 25, True)])

    print("Generating wave spawn table...")
    entries = [
        ("grunt_standard", 5.0, 1),
        ("grunt_swift", 2.0, 2),
        ("brute_titan", 1.2, 3),
        ("specter_wing", 1.5, 4),
        ("brood_spawner", 0.8, 5),
        ("void_elite", 0.6, 6),
    ]
    entry_subs = []
    entry_refs = []
    for i, (eid, w, mw) in enumerate(entries):
        entry_subs.append(f"""[sub_resource type="Resource" id="entry_{i}"]
script = ExtResource("2_entry")
enemy_id = &"{eid}"
weight = {w}
min_wave = {mw}
""")
        entry_refs.append(f'SubResource("entry_{i}")')

    wave_content = f"""[gd_resource type="Resource" script_class="WaveSpawnTable" load_steps={2 + len(entries)} format=3]

[ext_resource type="Script" path="{WAVE_TABLE_SCRIPT}" id="1_table"]
[ext_resource type="Script" path="{WAVE_ENTRY_SCRIPT}" id="2_entry"]

{chr(10).join(entry_subs)}
[resource]
script = ExtResource("1_table")
entries = Array[ExtResource("2_entry")]([{", ".join(entry_refs)}])
"""
    write("res://resources/waves/default_wave_spawn_table.tres", wave_content)

    print("Generating choice presets...")
    choice_map = [
        ("plasma_lance", "Плазменное копьё", "Цепная молния и +урон ядра"),
        ("frost_prism", "Ледяная призма", "Защита и тег chill"),
        ("solar_flare", "Солнечная вспышка", "Жар и скорость атаки"),
        ("void_anchor", "Якорь пустоты", "Макс. HP и защита"),
        ("essence_harvester", "Сборщик эссенции", "Периодический бонус эссенции"),
        ("overclock_matrix", "Матрица разгона", "Ускорение ядра и героя"),
        ("arc_capacitor", "Дуговой конденсатор", "Цепные разряды"),
        ("gravity_well", "Гравитационный колодец", "Импульсная nova"),
        ("magma_core", "Магмовое ядро", "Легендарная nova"),
        ("quantum_splitter", "Квантовый расщепитель", "Урон ядра и героя"),
        ("chronometer", "Хронометр", "Скорость атаки ядра"),
        ("shield_swarm", "Рой щитов", "HP и защита"),
    ]
    preset_paths = []
    for mid, title, desc in choice_map:
        p = f"res://resources/choices/presets/choice_{mid}.tres"
        choice_preset(p, title, desc, f"res://resources/core_modules/{mid}.tres")
        preset_paths.append(p)

    print("Updating default_choice_pool.tres...")
    preset_exts = "\n".join(
        f'[ext_resource type="Resource" path="{p}" id="p{i}"]' for i, p in enumerate(preset_paths)
    )
    old_presets = [
        "res://resources/choices/presets/choice_attack_coil.tres",
        "res://resources/choices/presets/choice_defensive_shell.tres",
        "res://resources/choices/presets/choice_economy_core.tres",
        "res://resources/choices/presets/choice_overcharge.tres",
        "res://resources/choices/presets/choice_legendary_rift.tres",
    ]
    all_presets = old_presets + preset_paths
    ext_lines = "\n".join(f'[ext_resource type="Resource" path="{p}" id="m{i}"]' for i, p in enumerate(all_presets))
    refs = ", ".join(f'ExtResource("m{i}")' for i in range(len(all_presets)))
    pool = f"""[gd_resource type="Resource" script_class="ChoicePool" load_steps={2 + len(all_presets)} format=3]

[ext_resource type="Script" path="res://resources/choices/ChoicePool.gd" id="1_pool"]
{ext_lines}
[ext_resource type="Resource" path="res://resources/choices/presets/choice_hero_damage_up.tres" id="u1"]
[ext_resource type="Resource" path="res://resources/choices/presets/choice_power_strike.tres" id="s1"]
[ext_resource type="Resource" path="res://resources/upgrades/test_core_hp_up.tres" id="hp1"]
[ext_resource type="Resource" path="res://resources/skills/test_swift_step.tres" id="sk1"]

[resource]
script = ExtResource("1_pool")
min_choices = 3
max_choices = 4
risky_roll_chance = 0.22
module_presets = Array[ExtResource("1_pool")]([{refs}])
skill_presets = Array[ExtResource("s1")]([ExtResource("s1")])
upgrade_presets = Array[ExtResource("u1")]([ExtResource("u1")])
skill_blueprints = Array[ExtResource("sk1")]([ExtResource("sk1")])
upgrade_blueprints = Array[ExtResource("hp1")]([ExtResource("hp1")])
"""
    # Fix module_presets array type - use first ext as template
    pool = pool.replace(
        'module_presets = Array[ExtResource("1_pool")]([',
        "module_presets = Array[Resource]([",
    )
    write("res://resources/choices/default_choice_pool.tres", pool)

    print("Done.")


if __name__ == "__main__":
    main()
