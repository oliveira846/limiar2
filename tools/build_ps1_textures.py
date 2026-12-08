#!/usr/bin/env python3
"""
Gerador de texturas pixeladas estilo PS1 / Signalis (64x64 e 128x128) + Normal Maps
para o Deposito Industrial 3D em preview/ps1_3d_preview/assets/textures/ (Limiar 2).
"""

from __future__ import annotations

import math
from pathlib import Path
from typing import Dict, Tuple

import numpy as np
from PIL import Image, ImageDraw

PAL: Dict[str, Tuple[int, int, int]] = {
    "OUT_INDIGO": ( 18,  22,  34),
    "OUT_WARM":   ( 38,  24,  22),
    "CONC_0":     ( 30,  37,  50),
    "CONC_1":     ( 48,  58,  72),
    "CONC_2":     ( 68,  80,  96),
    "CONC_3":     ( 94, 108, 124),
    "CONC_4":     (126, 140, 154),
    "WALL_0":     ( 30,  40,  44),
    "WALL_1":     ( 50,  66,  66),
    "WALL_2":     ( 74,  92,  88),
    "WALL_3":     (100, 118, 110),
    "MORTAR":     ( 44,  47,  52),
    "BRICK_0":    ( 76,  44,  38),
    "BRICK_1":    (114,  64,  48),
    "BRICK_2":    (146,  86,  60),
    "STEEL_0":    ( 34,  42,  54),
    "STEEL_1":    ( 58,  71,  86),
    "STEEL_2":    ( 90, 106, 122),
    "STEEL_3":    (132, 150, 166),
    "RUST_0":     ( 76,  40,  28),
    "RUST_1":     (122,  62,  36),
    "RUST_2":     (166,  92,  50),
    "WOOD_0":     ( 56,  38,  28),
    "WOOD_1":     ( 92,  64,  42),
    "WOOD_2":     (130,  90,  56),
    "WOOD_3":     (170, 124,  78),
    "CARD_0":     ( 88,  66,  46),
    "CARD_1":     (124,  96,  68),
    "CARD_2":     (160, 128,  92),
    "DRUM_0":     ( 28,  48,  58),
    "DRUM_1":     ( 48,  78,  88),
    "DRUM_2":     ( 76, 114, 122),
    "BRASS":      (208, 164,  72),
    "MOON_LO":    (132, 174, 214),
    "MOON_HI":    (204, 232, 252),
    "LED_RED":    (255,  72,  84),
}


def hash2(x: int, y: int, seed: int = 0) -> int:
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return (n ^ (n >> 16)) & 0xFF


def tile_noise(x: float, y: float, period_x: int, period_y: int, seed: int = 0) -> float:
    xi = int(math.floor(x))
    yi = int(math.floor(y))
    tx = x - xi
    ty = y - yi
    ux = tx * tx * (3.0 - 2.0 * tx)
    uy = ty * ty * (3.0 - 2.0 * ty)
    x0, x1 = xi % period_x, (xi + 1) % period_x
    y0, y1 = yi % period_y, (yi + 1) % period_y
    v00 = hash2(x0, y0, seed) / 255.0
    v10 = hash2(x1, y0, seed) / 255.0
    v01 = hash2(x0, y1, seed) / 255.0
    v11 = hash2(x1, y1, seed) / 255.0
    a = v00 + (v10 - v00) * ux
    b = v01 + (v11 - v01) * ux
    return a + (b - a) * uy


def height_to_normal(height: np.ndarray, strength: float = 2.6, wrap: bool = True) -> Image.Image:
    if wrap:
        gx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5
        gy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5
    else:
        gx = np.zeros_like(height)
        gy = np.zeros_like(height)
        gx[:, 1:-1] = (height[:, 2:] - height[:, :-2]) * 0.5
        gy[1:-1, :] = (height[2:, :] - height[:-2, :]) * 0.5
    nx = -gx * strength
    ny = -gy * strength
    nz = np.ones_like(height)
    mag = np.sqrt(nx * nx + ny * ny + nz * nz)
    nx /= mag
    ny /= mag
    nz /= mag
    rgb = np.zeros((height.shape[0], height.shape[1], 3), dtype=np.uint8)
    rgb[:, :, 0] = np.clip(np.round((nx * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8)
    rgb[:, :, 1] = np.clip(np.round((ny * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8)
    rgb[:, :, 2] = np.clip(np.round((nz * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8)
    return Image.fromarray(rgb, "RGB")


def make_floor_concrete(out_dir: Path) -> None:
    w, h = 128, 128
    rgb = np.zeros((h, w, 3), dtype=np.uint8)
    ht = np.full((h, w), 0.65, dtype=np.float32)

    for y in range(h):
        for x in range(w):
            lx, ly = x % 64, y % 64
            is_seam = (lx in (0, 63)) or (ly in (0, 63))
            is_bevel_hi = (lx == 1 or ly == 1) and not is_seam
            is_bevel_lo = (lx == 62 or ly == 62) and not is_seam

            if is_seam:
                rgb[y, x] = PAL["OUT_INDIGO"]
                ht[y, x] = 0.12
            elif is_bevel_hi:
                rgb[y, x] = PAL["CONC_3"]
                ht[y, x] = 0.78
            elif is_bevel_lo:
                rgb[y, x] = PAL["CONC_0"]
                ht[y, x] = 0.42
            else:
                n1 = tile_noise(x / 16.0, y / 16.0, 8, 8, 11)
                n2 = tile_noise(x / 4.0, y / 4.0, 32, 32, 29)
                v = n1 * 0.72 + n2 * 0.28
                if v < 0.33:
                    rgb[y, x] = PAL["CONC_1"]
                    ht[y, x] = 0.56
                elif v > 0.72:
                    rgb[y, x] = PAL["CONC_3"]
                    ht[y, x] = 0.74
                else:
                    rgb[y, x] = PAL["CONC_2"]
                    ht[y, x] = 0.65

    # Rachadura artesanal em uma das 4 lajes
    im = Image.fromarray(rgb, "RGB")
    dr = ImageDraw.Draw(im)
    crack = [(72, 16), (82, 24), (88, 35), (98, 42), (112, 48)]
    dr.line(crack, fill=PAL["OUT_INDIGO"], width=1)
    dr.line([(88, 35), (80, 48), (74, 54)], fill=PAL["OUT_INDIGO"], width=1)
    rgb = np.array(im)
    # Abaixa altura na rachadura
    crack_m = np.all(rgb == PAL["OUT_INDIGO"], axis=2)
    ht[crack_m] = 0.15

    Image.fromarray(rgb, "RGB").save(out_dir / "floor_concrete.png")
    height_to_normal(ht, strength=3.0, wrap=True).save(out_dir / "floor_concrete_n.png")


def make_wall_plaster(out_dir: Path) -> None:
    w, h = 128, 128
    rgb = np.zeros((h, w, 3), dtype=np.uint8)
    ht = np.full((h, w), 0.72, dtype=np.float32)

    for y in range(h):
        for x in range(w):
            rel_y = y / float(h)  # 0=topo, 1=chao
            n1 = tile_noise(x / 16.0, y / 16.0, 8, 8, 43)
            n2 = tile_noise(x / 4.0, y / 4.0, 32, 32, 61)
            v = n1 * 0.75 + n2 * 0.25

            if rel_y > 0.86:
                # Rodape de concreto escuro/umido
                rgb[y, x] = PAL["CONC_0"] if rel_y > 0.90 else PAL["OUT_INDIGO"]
                ht[y, x] = 0.80 if rel_y > 0.90 else 0.55
            elif rel_y < 0.06:
                rgb[y, x] = PAL["WALL_0"]
                ht[y, x] = 0.60
            else:
                # Rasgo de tijolos expostos no reboco
                d_brick = ((x - 42.0) / 17.0) ** 2 + ((y - 68.0) / 14.0) ** 2 + (n2 - 0.5) * 0.65
                d_brick2 = ((x - 98.0) / 13.0) ** 2 + ((y - 36.0) / 11.0) ** 2 + (n2 - 0.5) * 0.65
                d_b = min(d_brick, d_brick2)
                if d_b < 0.85:
                    row = y // 6
                    bu = (x + (row % 2) * 5) % 10
                    if y % 6 == 0 or bu == 0:
                        rgb[y, x] = PAL["MORTAR"]
                        ht[y, x] = 0.30
                    else:
                        bh = hash2(x // 10, row, 91)
                        rgb[y, x] = PAL["BRICK_0"] if bh < 85 else (PAL["BRICK_2"] if bh > 185 else PAL["BRICK_1"])
                        ht[y, x] = 0.52
                elif d_b < 1.05:
                    rgb[y, x] = PAL["OUT_INDIGO"]
                    ht[y, x] = 0.45
                else:
                    if v < 0.32 or (rel_y > 0.70 and v < 0.52):
                        rgb[y, x] = PAL["WALL_1"]
                        ht[y, x] = 0.66
                    elif v > 0.74:
                        rgb[y, x] = PAL["WALL_3"]
                        ht[y, x] = 0.78
                    else:
                        rgb[y, x] = PAL["WALL_2"]
                        ht[y, x] = 0.72

    Image.fromarray(rgb, "RGB").save(out_dir / "wall_plaster.png")
    height_to_normal(ht, strength=2.8, wrap=True).save(out_dir / "wall_plaster_n.png")


def make_crate_wood(out_dir: Path) -> None:
    s = 64
    rgb = np.zeros((s, s, 3), dtype=np.uint8)
    ht = np.full((s, s), 0.55, dtype=np.float32)

    for y in range(s):
        for x in range(s):
            outer = (x in (0, s - 1)) or (y in (0, s - 1))
            frame = (x < 8) or (x >= s - 8) or (y < 8) or (y >= s - 8)
            inner_b = (x in (8, s - 9)) or (y in (8, s - 9))
            tx = (x - 8) / float(s - 16)
            ty = (y - 8) / float(s - 16)
            in_x = (abs(tx - ty) < 0.14) or (abs((1.0 - tx) - ty) < 0.14)
            nv = tile_noise(x / 5.0, y / 2.5, 16, 32, 105)

            if outer:
                rgb[y, x] = PAL["OUT_WARM"]
                ht[y, x] = 0.25
            elif frame:
                col = PAL["WOOD_3"] if (y < 4 or x < 4) else (PAL["WOOD_2"] if nv > 0.4 else PAL["WOOD_1"])
                if (x in (3, 4, s - 5, s - 4)) and (y in (3, 4, s - 5, s - 4)):
                    col = PAL["STEEL_0"]
                rgb[y, x] = col
                ht[y, x] = 0.85
            elif inner_b:
                rgb[y, x] = PAL["OUT_WARM"]
                ht[y, x] = 0.30
            elif in_x:
                rgb[y, x] = PAL["WOOD_2"] if nv > 0.45 else PAL["WOOD_1"]
                ht[y, x] = 0.72
            elif y % 8 == 0:
                rgb[y, x] = PAL["OUT_WARM"]
                ht[y, x] = 0.35
            else:
                rgb[y, x] = PAL["WOOD_1"] if nv > 0.42 else PAL["WOOD_0"]
                ht[y, x] = 0.52

    Image.fromarray(rgb, "RGB").save(out_dir / "crate_wood.png")
    height_to_normal(ht, strength=3.0, wrap=False).save(out_dir / "crate_wood_n.png")


def make_metal_rust(out_dir: Path) -> None:
    s = 64
    rgb = np.zeros((s, s, 3), dtype=np.uint8)
    ht = np.full((s, s), 0.60, dtype=np.float32)
    for y in range(s):
        for x in range(s):
            n = tile_noise(x / 6.0, y / 6.0, 12, 12, 201)
            nr = tile_noise(x / 4.0, y / 4.0, 16, 16, 223)
            if nr < 0.26:
                rgb[y, x] = PAL["RUST_1"] if n > 0.45 else PAL["RUST_0"]
                ht[y, x] = 0.50
            elif n > 0.72:
                rgb[y, x] = PAL["STEEL_2"]
                ht[y, x] = 0.68
            elif n < 0.28:
                rgb[y, x] = PAL["STEEL_0"]
                ht[y, x] = 0.55
            else:
                rgb[y, x] = PAL["STEEL_1"]
                ht[y, x] = 0.62
    Image.fromarray(rgb, "RGB").save(out_dir / "metal_rust.png")
    height_to_normal(ht, strength=2.2, wrap=True).save(out_dir / "metal_rust_n.png")


def make_door_steel(out_dir: Path) -> None:
    w, h = 64, 128
    rgb = np.zeros((h, w, 3), dtype=np.uint8)
    ht = np.full((h, w), 0.60, dtype=np.float32)
    for y in range(h):
        for x in range(w):
            outer = x in (0, w - 1) or y in (0, h - 1)
            frame = x < 6 or x >= w - 6 or y < 6
            panel_hi = (12 <= x <= 51) and (14 <= y <= 54)
            panel_lo = (12 <= x <= 51) and (66 <= y <= 114)
            n = tile_noise(x / 5.0, y / 5.0, 16, 32, 311)
            if outer:
                rgb[y, x] = PAL["OUT_INDIGO"]
                ht[y, x] = 0.25
            elif frame:
                rgb[y, x] = PAL["STEEL_2"] if (x < 3 or y < 3) else PAL["STEEL_0"]
                ht[y, x] = 0.82
            elif y > 106 and n < 0.52:
                rgb[y, x] = PAL["RUST_1"] if (x + y) % 2 == 0 else PAL["RUST_0"]
                ht[y, x] = 0.54
            elif (panel_hi and (x in (12, 51) or y in (14, 54))) or (panel_lo and (x in (12, 51) or y in (66, 114))):
                rgb[y, x] = PAL["OUT_INDIGO"] if (x == 12 or y in (14, 66)) else PAL["STEEL_2"]
                ht[y, x] = 0.42
            else:
                rgb[y, x] = PAL["STEEL_1"] if n > 0.35 else PAL["STEEL_0"]
                ht[y, x] = 0.60

    im = Image.fromarray(rgb, "RGB")
    dr = ImageDraw.Draw(im)
    # Dobradicas enferrujadas a esquerda
    for hy in (24, 92):
        dr.rectangle([4, hy, 11, hy + 10], fill=PAL["RUST_1"], outline=PAL["OUT_INDIGO"])
    # Ferrolho + cadeado de latao a direita
    dr.rectangle([44, 56, 58, 63], fill=PAL["STEEL_2"], outline=PAL["OUT_INDIGO"])
    dr.rectangle([48, 62, 54, 67], outline=PAL["STEEL_3"])
    dr.rectangle([47, 67, 55, 76], fill=PAL["BRASS"], outline=PAL["OUT_WARM"])
    dr.point((51, 71), fill=PAL["OUT_INDIGO"])
    im.save(out_dir / "door_steel.png")
    height_to_normal(ht, strength=2.6, wrap=False).save(out_dir / "door_steel_n.png")


def make_locker_front(out_dir: Path) -> None:
    w, h = 64, 128
    im = Image.new("RGB", (w, h), PAL["STEEL_1"])
    dr = ImageDraw.Draw(im)
    dr.rectangle([0, 0, w - 1, h - 1], outline=PAL["OUT_INDIGO"])
    dr.rectangle([2, 2, 30, h - 3], fill=PAL["STEEL_1"], outline=PAL["STEEL_0"])
    dr.rectangle([33, 2, w - 3, h - 3], fill=PAL["STEEL_1"], outline=PAL["STEEL_0"])
    dr.line([(31, 0), (31, h - 1)], fill=PAL["OUT_INDIGO"], width=2)
    # Venezianas de ventilacao
    for lx0 in (7, 38):
        for vy in range(12, 34, 4):
            dr.rectangle([lx0, vy, lx0 + 18, vy + 1], fill=PAL["OUT_INDIGO"])
        # Puxador
        dr.rectangle([lx0 + 14, 58, lx0 + 17, 72], fill=PAL["STEEL_3"], outline=PAL["OUT_INDIGO"])
    # Ferrugem na base
    arr = np.array(im)
    for y in range(100, h - 2):
        for x in range(2, w - 2):
            if tile_noise(x / 4.0, y / 4.0, 16, 32, 419) < 0.48:
                arr[y, x] = PAL["RUST_1"] if (x + y) % 2 == 0 else PAL["RUST_0"]
    Image.fromarray(arr, "RGB").save(out_dir / "locker_front.png")


def make_barrel_side(out_dir: Path) -> None:
    w, h = 128, 64
    rgb = np.zeros((h, w, 3), dtype=np.uint8)
    for y in range(h):
        is_rib = y in (16, 17, 46, 47)
        is_band = 26 <= y <= 37
        for x in range(w):
            n = tile_noise(x / 6.0, y / 6.0, 20, 10, 503)
            if is_rib:
                rgb[y, x] = PAL["DRUM_2"] if y in (16, 46) else PAL["OUT_INDIGO"]
            elif (y < 10 or y > 54) and n < 0.40:
                rgb[y, x] = PAL["RUST_1"] if n > 0.22 else PAL["RUST_0"]
            elif is_band:
                rgb[y, x] = PAL["BRASS"] if n > 0.32 else PAL["RUST_1"]
            else:
                rgb[y, x] = PAL["DRUM_1"] if n > 0.35 else PAL["DRUM_0"]
    Image.fromarray(rgb, "RGB").save(out_dir / "barrel_side.png")


def make_pillar_concrete(out_dir: Path) -> None:
    w, h = 64, 128
    rgb = np.zeros((h, w, 3), dtype=np.uint8)
    ht = np.full((h, w), 0.68, dtype=np.float32)
    for y in range(h):
        for x in range(w):
            n = tile_noise(x / 8.0, y / 8.0, 8, 16, 613)
            if x in (0, w - 1):
                rgb[y, x] = PAL["OUT_INDIGO"]
                ht[y, x] = 0.30
            elif 22 <= x <= 38 and 54 <= y <= 92:
                # Fenda profunda com vergalhoes expostos
                if x in (27, 28, 33, 34):
                    rgb[y, x] = PAL["RUST_2"] if x in (27, 33) else PAL["RUST_0"]
                    ht[y, x] = 0.45
                else:
                    rgb[y, x] = PAL["OUT_INDIGO"]
                    ht[y, x] = 0.15
            elif y > 110:
                rgb[y, x] = PAL["CONC_0"]
                ht[y, x] = 0.58
            else:
                rgb[y, x] = PAL["CONC_3"] if n > 0.65 else (PAL["CONC_1"] if n < 0.32 else PAL["CONC_2"])
                ht[y, x] = 0.72 if n > 0.65 else 0.64
    Image.fromarray(rgb, "RGB").save(out_dir / "pillar_concrete.png")
    height_to_normal(ht, strength=2.8, wrap=False).save(out_dir / "pillar_concrete_n.png")


def make_window_bars(out_dir: Path) -> None:
    w, h = 64, 64
    im = Image.new("RGB", (w, h), PAL["MOON_HI"])
    dr = ImageDraw.Draw(im)
    # Gradiente sutil de luar
    dr.rectangle([0, 34, w - 1, h - 1], fill=PAL["MOON_LO"])
    # Moldura e grades de ferro
    dr.rectangle([0, 0, w - 1, h - 1], outline=PAL["OUT_INDIGO"], width=4)
    for bx in range(10, w - 6, 10):
        dr.rectangle([bx, 0, bx + 2, h - 1], fill=PAL["STEEL_0"])
        dr.line([(bx, 0), (bx, h - 1)], fill=PAL["OUT_INDIGO"])
    dr.rectangle([0, 30, w - 1, 33], fill=PAL["STEEL_0"])
    im.save(out_dir / "window_bars.png")


def make_breaker_box(out_dir: Path) -> None:
    w, h = 64, 64
    im = Image.new("RGB", (w, h), PAL["STEEL_2"])
    dr = ImageDraw.Draw(im)
    dr.rectangle([0, 0, w - 1, h - 1], outline=PAL["OUT_INDIGO"], width=3)
    dr.rectangle([4, 4, w - 5, h - 5], outline=PAL["STEEL_3"], width=1)
    # Chaves disjuntoras
    for cx in (16, 32):
        dr.rectangle([cx, 24, cx + 10, 44], fill=PAL["STEEL_0"], outline=PAL["OUT_INDIGO"])
        dr.rectangle([cx + 2, 32, cx + 8, 36], fill=PAL["STEEL_3"])
    # Ferrugem inferior
    dr.rectangle([5, 50, 26, 59], fill=PAL["RUST_1"])
    dr.rectangle([40, 52, 58, 59], fill=PAL["RUST_0"])
    # LED vermelho
    dr.rectangle([48, 12, 54, 18], fill=PAL["LED_RED"])
    im.save(out_dir / "breaker_box.png")


def make_cardboard_box(out_dir: Path) -> None:
    s = 64
    im = Image.new("RGB", (s, s), PAL["CARD_1"])
    dr = ImageDraw.Draw(im)
    dr.rectangle([0, 0, s - 1, s - 1], outline=PAL["OUT_WARM"], width=2)
    dr.rectangle([28, 2, 35, s - 3], fill=PAL["CARD_2"])
    dr.rectangle([8, 44, 24, 54], fill=PAL["CARD_0"])
    im.save(out_dir / "cardboard_box.png")


def main() -> None:
    repo_root = Path(__file__).resolve().parent.parent
    out_dir = repo_root / "preview/ps1_3d_preview/assets/textures"
    out_dir.mkdir(parents=True, exist_ok=True)

    make_floor_concrete(out_dir)
    make_wall_plaster(out_dir)
    make_crate_wood(out_dir)
    make_metal_rust(out_dir)
    make_door_steel(out_dir)
    make_locker_front(out_dir)
    make_barrel_side(out_dir)
    make_pillar_concrete(out_dir)
    make_window_bars(out_dir)
    make_breaker_box(out_dir)
    make_cardboard_box(out_dir)

    pngs = sorted(out_dir.glob("*.png"))
    print(f"[build_ps1_textures] OK -> {len(pngs)} texturas pixeladas PS1 em {out_dir}")


if __name__ == "__main__":
    main()
