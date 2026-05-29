#!/usr/bin/env python3
"""Generates short placeholder WAV files for Core Defender (replace with real assets later)."""

import math
import struct
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / "resources" / "audio"
SAMPLE_RATE = 22050


def write_wav(path: Path, samples: list[float], loop: bool = False) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "w") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        frames = b"".join(
            struct.pack("<h", int(max(-1.0, min(1.0, s)) * 32767 * 0.85)) for s in samples
        )
        wf.writeframes(frames)


def tone(freq: float, duration: float, amp: float = 1.0) -> list[float]:
    n = int(SAMPLE_RATE * duration)
    return [
        amp * math.sin(2.0 * math.pi * freq * i / SAMPLE_RATE) * (1.0 - i / max(n, 1))
        for i in range(n)
    ]


def mix(*parts: list[float]) -> list[float]:
    length = max(len(p) for p in parts)
    out = [0.0] * length
    for p in parts:
        for i, v in enumerate(p):
            out[i] += v
    return out


def noise_burst(duration: float, amp: float = 0.3) -> list[float]:
    import random

    random.seed(42)
    n = int(SAMPLE_RATE * duration)
    return [amp * (random.random() * 2.0 - 1.0) * (1.0 - i / max(n, 1)) for i in range(n)]


def music_drone(base: float, duration: float) -> list[float]:
    n = int(SAMPLE_RATE * duration)
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = 0.55 + 0.45 * math.sin(2.0 * math.pi * 0.12 * t)
        s = (
            0.35 * math.sin(2.0 * math.pi * base * t)
            + 0.2 * math.sin(2.0 * math.pi * base * 1.5 * t)
            + 0.12 * math.sin(2.0 * math.pi * base * 2.0 * t)
        )
        out.append(s * env * 0.35)
    return out


SFX = {
    "hero_shot": tone(920, 0.06, 0.9),
    "core_shot": tone(520, 0.09, 0.95),
    "enemy_hit": mix(tone(180, 0.05, 0.8), noise_burst(0.04, 0.15)),
    "enemy_death": mix(tone(320, 0.08, 0.7), tone(160, 0.14, 0.6)),
    "critical_hit": mix(tone(1100, 0.05, 0.8), tone(1400, 0.07, 0.5)),
    "essence_pickup": mix(tone(880, 0.04, 0.6), tone(1320, 0.06, 0.7)),
    "essence_magnet_loop": tone(640, 0.35, 0.18),
    "core_damaged": mix(tone(90, 0.12, 0.9), noise_burst(0.08, 0.25)),
    "core_low_hp": music_drone(55, 1.2),
    "module_installed": mix(tone(660, 0.06, 0.7), tone(990, 0.08, 0.6)),
    "legendary_module": mix(tone(440, 0.1, 0.7), tone(880, 0.12, 0.7), tone(1320, 0.14, 0.6)),
    "button_click": tone(1200, 0.025, 0.5),
    "choice_selected": mix(tone(523, 0.08, 0.65), tone(784, 0.1, 0.55)),
    "upgrade_applied": mix(tone(392, 0.07, 0.6), tone(587, 0.09, 0.65), tone(880, 0.11, 0.5)),
    "wave_start": mix(tone(220, 0.15, 0.75), tone(330, 0.2, 0.55)),
    "game_over": mix(tone(196, 0.2, 0.8), tone(147, 0.35, 0.7)),
}

MUSIC = {
    "battle_music_1": music_drone(110, 8.0),
    "menu_music": music_drone(165, 6.0),
    "victory_sting": mix(tone(523, 0.12, 0.7), tone(659, 0.14, 0.65), tone(784, 0.18, 0.6)),
}


def main() -> None:
    for name, samples in SFX.items():
        write_wav(ROOT / "sfx" / f"{name}.wav", samples, loop=name.endswith("_loop"))
    for name, samples in MUSIC.items():
        write_wav(ROOT / "music" / f"{name}.wav", samples, loop=True)
    print(f"Generated {len(SFX)} SFX and {len(MUSIC)} music placeholders under {ROOT}")


if __name__ == "__main__":
    main()
