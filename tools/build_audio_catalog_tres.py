#!/usr/bin/env python3
from pathlib import Path

root = Path(__file__).resolve().parents[1] / "resources" / "audio"
sfx = sorted((root / "sfx").glob("*.wav"))
music = sorted((root / "music").glob("*.wav"))
load_steps = 1 + len(sfx) + len(music) + 1
lines = [f'[gd_resource type="Resource" load_steps={load_steps} format=3]']
lines.append('[ext_resource type="Script" path="res://resources/audio/AudioCatalog.gd" id="script"]')
idx = 1
sfx_map = []
for p in sfx:
    rel = f"res://resources/audio/sfx/{p.name}"
    lines.append(f'[ext_resource type="AudioStream" path="{rel}" id="{idx}"]')
    sfx_map.append((p.stem, idx))
    idx += 1
music_map = []
for p in music:
    rel = f"res://resources/audio/music/{p.name}"
    lines.append(f'[ext_resource type="AudioStream" path="{rel}" id="{idx}"]')
    music_map.append((p.stem, idx))
    idx += 1
lines.append("[resource]")
lines.append('script = ExtResource("script")')
lines.append("sfx = {")
for name, i in sfx_map:
    lines.append(f'"{name}": ExtResource("{i}"),')
lines.append("}")
lines.append("music = {")
for name, i in music_map:
    lines.append(f'"{name}": ExtResource("{i}"),')
lines.append("}")
(root / "audio_catalog.tres").write_text("\n".join(lines) + "\n", encoding="utf-8")
print("wrote", len(sfx_map), "sfx,", len(music_map), "music")
