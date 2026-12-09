#!/usr/bin/env python3
"""
Gera efeitos sonoros curtos em .wav (PCM 16-bit mono 22050 Hz) para o preview 3D PS1/Signalis.
Pre-gerados em disco para evitar AudioStreamGenerator em runtime (Web single-threaded seguro).
"""

from __future__ import annotations

import wave
from pathlib import Path

import numpy as np

SR = 22050


def write_wav(path: Path, samples: np.ndarray) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    clipped = np.clip(samples, -1.0, 1.0)
    pcm = (clipped * 32767.0).astype("<i2")
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def make_pistol_shot(rng: np.random.Generator) -> np.ndarray:
    dur = 0.34
    t = np.linspace(0.0, dur, int(SR * dur), endpoint=False)
    # Estalo inicial seco + punch grave + cauda metalica de deposito fechado
    noise = rng.standard_normal(len(t))
    crack = noise * np.exp(-t * 48.0) * 0.95
    # Passa-baixa simples para corpo grave do disparo
    k = np.exp(-np.linspace(0, 4, 15))
    k /= k.sum()
    low_noise = np.convolve(noise, k, mode="same")
    boom = np.sin(2.0 * np.pi * (135.0 * np.exp(-t * 14.0) + 42.0) * t) * np.exp(-t * 24.0) * 0.65
    tail = low_noise * np.exp(-t * 9.5) * 0.38
    sig = crack + boom + tail
    sig /= max(np.max(np.abs(sig)), 1e-4)
    return sig * 0.88


def make_footstep(rng: np.random.Generator) -> np.ndarray:
    dur = 0.11
    t = np.linspace(0.0, dur, int(SR * dur), endpoint=False)
    noise = rng.standard_normal(len(t))
    k = np.exp(-np.linspace(0, 3.5, 19))
    k /= k.sum()
    thud = np.convolve(noise, k, mode="same") * np.exp(-t * 36.0) * 0.80
    heel = np.sin(2.0 * np.pi * (165.0 * np.exp(-t * 25.0) + 65.0) * t) * np.exp(-t * 44.0) * 0.45
    grit = noise * np.exp(-t * 85.0) * 0.25
    sig = thud + heel + grit
    sig /= max(np.max(np.abs(sig)), 1e-4)
    return sig * 0.55


def make_flashlight_click(rng: np.random.Generator) -> np.ndarray:
    dur = 0.055
    t = np.linspace(0.0, dur, int(SR * dur), endpoint=False)
    click1 = (np.sin(2.0 * np.pi * 1650.0 * t) + 0.5 * rng.standard_normal(len(t))) * np.exp(-t * 180.0)
    t2 = np.maximum(t - 0.016, 0.0)
    m2 = (t >= 0.016).astype(np.float64)
    click2 = m2 * (np.sin(2.0 * np.pi * 2300.0 * t2) + 0.4 * rng.standard_normal(len(t))) * np.exp(-t2 * 220.0)
    sig = click1 * 0.7 + click2 * 0.55
    sig /= max(np.max(np.abs(sig)), 1e-4)
    return sig * 0.55


def make_reload_click(rng: np.random.Generator) -> np.ndarray:
    dur = 0.36
    t = np.linspace(0.0, dur, int(SR * dur), endpoint=False)
    sig = np.zeros_like(t)
    # 3 cliques metalicos: destravar carregador -> encaixar -> puxar ferrolho
    for offset, freq, decay, amp in [
        (0.00, 920.0, 95.0, 0.60),
        (0.12, 1380.0, 110.0, 0.75),
        (0.23, 2100.0, 75.0, 0.85),
    ]:
        m = (t >= offset).astype(np.float64)
        dt = np.maximum(t - offset, 0.0)
        sig += m * (np.sin(2.0 * np.pi * freq * dt) * 0.6 + rng.standard_normal(len(t)) * 0.4) * np.exp(-dt * decay) * amp
    sig /= max(np.max(np.abs(sig)), 1e-4)
    return sig * 0.60


def make_zombie_bite(rng: np.random.Generator) -> np.ndarray:
    """Rosnado gutural + estalo organico de mordida do zumbi."""
    dur = 0.44
    t = np.linspace(0.0, dur, int(SR * dur), endpoint=False)
    noise = rng.standard_normal(len(t))
    # Rosnado grave modulado (70-115 Hz)
    growl = (
        np.sin(2.0 * np.pi * (88.0 - 24.0 * t) * t + 2.2 * np.sin(2.0 * np.pi * 26.0 * t))
        * np.exp(-t * 4.8)
        * 0.52
    )
    # Estalo seco + rasgo da mordida em t=0.06s
    dt = np.maximum(t - 0.055, 0.0)
    m = (t >= 0.055).astype(np.float64)
    k = np.exp(-np.linspace(0, 3.0, 11))
    k /= k.sum()
    crunch = m * np.convolve(noise, k, mode="same") * np.exp(-dt * 28.0) * 0.95
    snap = m * noise * np.exp(-dt * 95.0) * 0.65
    sig = growl + crunch + snap
    sig /= max(np.max(np.abs(sig)), 1e-4)
    return sig * 0.80


def make_miriam_hurt(rng: np.random.Generator) -> np.ndarray:
    """Impacto abafado + suspiro agudo de dor de Miriam ao ser mordida."""
    dur = 0.28
    t = np.linspace(0.0, dur, int(SR * dur), endpoint=False)
    noise = rng.standard_normal(len(t))
    k = np.exp(-np.linspace(0, 4.0, 21))
    k /= k.sum()
    thump = np.convolve(noise, k, mode="same") * np.exp(-t * 22.0) * 0.72
    # Formante vocal curto descendente (suspiro de dor)
    f0 = 320.0 * np.exp(-t * 2.2) + 190.0
    breath = (np.sin(2.0 * np.pi * f0 * t) * 0.45 + np.sin(2.0 * np.pi * (f0 * 2.1) * t) * 0.22) * (1.0 - np.exp(-t * 55.0)) * np.exp(-t * 9.5)
    sig = thump + breath * 0.70
    sig /= max(np.max(np.abs(sig)), 1e-4)
    return sig * 0.72


def make_knife_slash(rng: np.random.Generator) -> np.ndarray:
    """Corte rapido no ar + zunido metalico sutil da lamina (silencioso para furtividade)."""
    dur = 0.20
    t = np.linspace(0.0, dur, int(SR * dur), endpoint=False)
    noise = rng.standard_normal(len(t))
    # Envoltorio rapido de corte (pico em t=0.055s)
    env = np.exp(-((t - 0.055) / 0.042) ** 2) * np.exp(-t * 4.5)
    # Filtro passa-alta simples (derivada) + corpo medio para dar som de vento cortado
    diff = np.diff(noise, prepend=0.0)
    k = np.exp(-np.linspace(0, 3.0, 7))
    k /= k.sum()
    whoosh = np.convolve(diff, k, mode="same") * env * 0.90
    # Brilho metalico discreto da lamina sacada
    ring = np.sin(2.0 * np.pi * (2450.0 - 950.0 * t) * t) * np.exp(-t * 28.0) * 0.22
    sig = whoosh + ring
    sig /= max(np.max(np.abs(sig)), 1e-4)
    return sig * 0.62


def make_knife_hit(rng: np.random.Generator) -> np.ndarray:
    """Impacto organico seco da faca acertando o zumbi (sem estalo alto de tiro)."""
    dur = 0.22
    t = np.linspace(0.0, dur, int(SR * dur), endpoint=False)
    noise = rng.standard_normal(len(t))
    k = np.exp(-np.linspace(0, 3.5, 13))
    k /= k.sum()
    thud = np.convolve(noise, k, mode="same") * np.exp(-t * 26.0) * 0.85
    slice_hi = np.diff(noise, prepend=0.0) * np.exp(-t * 48.0) * 0.55
    low_punch = np.sin(2.0 * np.pi * (140.0 * np.exp(-t * 16.0) + 52.0) * t) * np.exp(-t * 30.0) * 0.65
    sig = thud + slice_hi + low_punch
    sig /= max(np.max(np.abs(sig)), 1e-4)
    return sig * 0.78


def main() -> None:
    repo = Path(__file__).resolve().parent.parent
    out_dir = repo / "preview/ps1_3d_preview/assets/sfx"
    rng = np.random.default_rng(2026)
    write_wav(out_dir / "pistol_shot.wav", make_pistol_shot(rng))
    write_wav(out_dir / "footstep_concrete.wav", make_footstep(rng))
    write_wav(out_dir / "flashlight_click.wav", make_flashlight_click(rng))
    write_wav(out_dir / "reload_click.wav", make_reload_click(rng))
    write_wav(out_dir / "zombie_bite.wav", make_zombie_bite(rng))
    write_wav(out_dir / "miriam_hurt.wav", make_miriam_hurt(rng))
    write_wav(out_dir / "knife_slash.wav", make_knife_slash(rng))
    write_wav(out_dir / "knife_hit.wav", make_knife_hit(rng))
    print(f"[build_ps1_sfx] 8 WAVs gerados em {out_dir}")


if __name__ == "__main__":
    main()
