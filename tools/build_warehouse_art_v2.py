#!/usr/bin/env python3
"""
Pipeline de Direcao de Arte V3 (HI-BIT HD 960x540) — Deposito Industrial Sombrio (Limiar 2)
Padrao Hi-Bit Pixel Art HD (Eastward x Enigma do Medo x Resident Evil)

Escala Hi-Bit HD (Caminho 2 escolhido pelo criador — fidelidade total a protagonista 150px):
  - Viewport nativo: 960x540 (16:9 pixel-perfect, divisor inteiro 2x de 1080p, enquadramento full-bleed!)
  - Tiles isometricos 2:1: 144x72 px (1.5x nativo sem mixels!)
  - Paredes industriais NW/NE: 144x216 px (altura util 138 px — janela gradeada, disjuntor LED, porta rebitada, tijolos e canos super nitidos!)
  - Protagonista: 160x160 px (150 px util, paleta global fixa de 64 cores + Normal Map 2.5D)
  - Props 3D isometricos Hi-Bit HD nativos com arestas chanfradas, pregos, travas em X, vergalhoes e sel-out nitido!
  - Iluminacao 2.5D limpa e contrastada: escuridao densa indigo-ardosia, cone nitido de lanterna quente
    + luar frio na janela NW + LED vermelho + luminaria ambar.
"""

from __future__ import annotations

import json
import math
from pathlib import Path
from typing import Dict, List, Optional, Tuple

import numpy as np
from PIL import Image, ImageDraw

# ==============================================================================
# 1. PALETA MESTRE HI-BIT (47 cores curadas — Zero #000000, alto contraste limpo)
# ==============================================================================
PAL: Dict[str, Tuple[int, int, int]] = {
    "OUT_INDIGO":   ( 14,  19,  32),
    "OUT_SAGE":     ( 20,  29,  34),
    "OUT_WARM":     ( 36,  22,  20),
    "CONC_0":       ( 24,  31,  44),
    "CONC_1":       ( 42,  52,  66),
    "CONC_2":       ( 62,  74,  90),
    "CONC_3":       ( 88, 102, 118),
    "CONC_4":       (122, 136, 150),
    "WALL_0":       ( 28,  38,  42),
    "WALL_1":       ( 48,  63,  64),
    "WALL_2":       ( 72,  90,  86),
    "WALL_3":       ( 98, 116, 108),
    "WALL_4":       (126, 142, 132),
    "MORTAR":       ( 40,  43,  48),
    "BRICK_0":      ( 72,  43,  38),
    "BRICK_1":      (110,  62,  46),
    "BRICK_2":      (144,  84,  58),
    "STEEL_0":      ( 30,  38,  50),
    "STEEL_1":      ( 54,  67,  82),
    "STEEL_2":      ( 86, 102, 118),
    "STEEL_3":      (128, 146, 162),
    "RUST_0":       ( 74,  38,  28),
    "RUST_1":       (120,  60,  34),
    "RUST_2":       (164,  90,  48),
    "WOOD_0":       ( 54,  36,  26),
    "WOOD_1":       ( 90,  62,  40),
    "WOOD_2":       (128,  88,  54),
    "WOOD_3":       (168, 122,  76),
    "CARD_0":       ( 86,  65,  46),
    "CARD_1":       (120,  94,  66),
    "CARD_2":       (156, 124,  88),
    "WATER_0":      ( 14,  22,  36),
    "WATER_1":      ( 32,  50,  74),
    "WATER_2":      ( 78, 108, 138),
    "DRUM_0":       ( 26,  46,  54),
    "DRUM_1":       ( 46,  76,  84),
    "DRUM_2":       ( 74, 112, 118),
    "CAN_OLIVE":    ( 88, 108,  72),
    "CAN_RED":      (156,  56,  54),
    "BRASS":        (206, 162,  70),
    "PAPER":        (192, 188, 172),
    "MOON_LO":      (128, 166, 202),
    "MOON_HI":      (198, 228, 250),
    "LED_RED_LO":   (168,  28,  38),
    "LED_RED_HI":   (255,  76,  86),
    "LAMP_LO":      (202, 128,  44),
    "LAMP_HI":      (255, 220, 128),
}

N_FLOOR = (0.00,  0.00, 1.00)
N_NW    = (0.58,  0.34, 0.74)
N_NE    = (-0.58, 0.34, 0.74)
N_TOP   = (0.00, -0.18, 0.98)
N_LEFT  = (-0.64, 0.34, 0.69)
N_RIGHT = (0.64,  0.34, 0.69)


def enc_norm(nx: float, ny: float, nz: float) -> Tuple[int, int, int]:
    l = math.sqrt(nx * nx + ny * ny + nz * nz)
    if l < 1e-6:
        nx, ny, nz = 0.0, 0.0, 1.0
    else:
        nx, ny, nz = nx / l, ny / l, nz / l
    nz = max(nz, 0.48)
    l2 = math.sqrt(nx * nx + ny * ny + nz * nz)
    nx, ny, nz = nx / l2, ny / l2, nz / l2
    return (
        int(round((nx * 0.5 + 0.5) * 255.0)),
        int(round((ny * 0.5 + 0.5) * 255.0)),
        int(round((nz * 0.5 + 0.5) * 255.0)),
    )


def bayer2(x: int, y: int) -> int:
    return ((x & 1) * 2 + (y & 1) * 3) & 3


def hash2(x: int, y: int, seed: int = 0) -> int:
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return (n ^ (n >> 16)) & 0xFF


def smooth_noise(x: float, y: float, seed: int = 0) -> float:
    xi = int(math.floor(x))
    yi = int(math.floor(y))
    tx = x - xi
    ty = y - yi
    ux = tx * tx * (3.0 - 2.0 * tx)
    uy = ty * ty * (3.0 - 2.0 * ty)
    v00 = hash2(xi, yi, seed) / 255.0
    v10 = hash2(xi + 1, yi, seed) / 255.0
    v01 = hash2(xi, yi + 1, seed) / 255.0
    v11 = hash2(xi + 1, yi + 1, seed) / 255.0
    a = v00 + (v10 - v00) * ux
    b = v01 + (v11 - v01) * ux
    return a + (b - a) * uy


class PixelCanvas:
    def __init__(self, w: int, h: int) -> None:
        self.w = w
        self.h = h
        self.diff = np.zeros((h, w, 4), dtype=np.uint8)
        self.norm = np.zeros((h, w, 4), dtype=np.uint8)
        self.emit = np.zeros((h, w, 4), dtype=np.uint8)

    def px(self, x: int, y: int, col: str | Tuple[int, int, int], n: Tuple[float, float, float] = N_FLOOR) -> None:
        if 0 <= x < self.w and 0 <= y < self.h:
            rgb = PAL[col] if isinstance(col, str) else col
            self.diff[y, x, :3] = rgb
            self.diff[y, x, 3] = 255
            self.norm[y, x, :3] = enc_norm(*n)
            self.norm[y, x, 3] = 255

    def emit_px(self, x: int, y: int, col: str | Tuple[int, int, int]) -> None:
        if 0 <= x < self.w and 0 <= y < self.h:
            rgb = PAL[col] if isinstance(col, str) else col
            self.emit[y, x, :3] = rgb
            self.emit[y, x, 3] = 255

    def line(self, x0: int, y0: int, x1: int, y1: int, col: str | Tuple[int, int, int], n: Tuple[float, float, float] = N_FLOOR) -> None:
        dx = abs(x1 - x0)
        dy = -abs(y1 - y0)
        sx = 1 if x0 < x1 else -1
        sy = 1 if y0 < y1 else -1
        err = dx + dy
        while True:
            self.px(x0, y0, col, n)
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                x0 += sx
            if e2 <= dx:
                err += dx
                y0 += sy

    def rect(self, x0: int, y0: int, x1: int, y1: int, col: str | Tuple[int, int, int], n: Tuple[float, float, float] = N_FLOOR) -> None:
        for y in range(min(y0, y1), max(y0, y1) + 1):
            for x in range(min(x0, x1), max(x0, x1) + 1):
                self.px(x, y, col, n)

    def poly(self, pts: List[Tuple[int, int]], col: str | Tuple[int, int, int], n: Tuple[float, float, float] = N_FLOOR) -> None:
        im = Image.new("L", (self.w, self.h), 0)
        ImageDraw.Draw(im).polygon(pts, fill=255)
        m = np.array(im) > 0
        rgb = PAL[col] if isinstance(col, str) else col
        nrgb = enc_norm(*n)
        self.diff[m, :3] = rgb
        self.diff[m, 3] = 255
        self.norm[m, :3] = nrgb
        self.norm[m, 3] = 255

    def add_sel_out(self, warm: bool = False, col_override: Optional[str] = None) -> None:
        alpha = self.diff[:, :, 3] == 255
        out_col = col_override if col_override else ("OUT_WARM" if warm else "OUT_INDIGO")
        nrgb = enc_norm(0.0, 0.0, 1.0)
        rgb = PAL[out_col]
        border = np.zeros_like(alpha)
        border[1:, :] |= alpha[:-1, :]
        border[:-1, :] |= alpha[1:, :]
        border[:, 1:] |= alpha[:, :-1]
        border[:, :-1] |= alpha[:, 1:]
        border &= ~alpha
        self.diff[border, :3] = rgb
        self.diff[border, 3] = 255
        self.norm[border, :3] = nrgb
        self.norm[border, 3] = 255

    def save(self, out_dir: Path, stem: str, save_emit: bool = False) -> None:
        out_dir.mkdir(parents=True, exist_ok=True)
        Image.fromarray(self.diff, "RGBA").save(out_dir / f"{stem}.png")
        Image.fromarray(self.norm, "RGBA").save(out_dir / f"{stem}_n.png")
        if save_emit and np.any(self.emit[:, :, 3] == 255):
            Image.fromarray(self.emit, "RGBA").save(out_dir / f"{stem}_emit.png")


# ==============================================================================
# 2. TILES DE PISO ISOMETRICOS HI-BIT HD 144x72 (Nativo 960x540 — Zero mixels!)
# ==============================================================================
TILE_W = 144
TILE_H = 72
TILE_CX = 71.5
TILE_CY = 35.5


def in_iso_diamond(x: int, y: int, cx: float = TILE_CX, cy: float = TILE_CY, rx: float = 71.5, ry: float = 35.5) -> bool:
    return (abs(x - cx) / rx + abs(y - cy) / ry) <= 1.010


def make_floor_base(seed: int, variant: str = "a") -> PixelCanvas:
    c = PixelCanvas(TILE_W, TILE_H)
    for y in range(TILE_H):
        for x in range(TILE_W):
            if not in_iso_diamond(x, y):
                continue
            dx = x - TILE_CX
            dy = y - TILE_CY
            dist_edge = 1.0 - (abs(dx) / 71.5 + abs(dy) / 35.5)

            if dist_edge < 0.030:
                c.px(x, y, "OUT_INDIGO", (0.0, 0.0, 1.0))
                continue
            if dist_edge < 0.068:
                if dy < 0:
                    c.px(x, y, "CONC_4" if dx < 0 else "CONC_3", (-0.28, -0.34, 0.90))
                else:
                    c.px(x, y, "CONC_0", (0.28, 0.34, 0.90))
                continue

            nv = smooth_noise(x / 24.0, y / 13.0, seed) * 0.76 + smooth_noise(x / 11.0, y / 6.0, seed + 19) * 0.24
            base_col = "CONC_2"
            n_vec = (0.0, 0.0, 1.0)
            if nv < 0.34:
                base_col = "CONC_1"
                n_vec = (0.06, 0.08, 0.99)
            elif nv > 0.72:
                base_col = "CONC_3"
                n_vec = (-0.06, -0.08, 0.99)
            elif variant == "b" and nv < 0.40 and bayer2(x, y) == 0:
                base_col = "CONC_1"

            c.px(x, y, base_col, n_vec)

    if variant == "a":
        for i in range(12):
            c.px(48 + i * 2, 28 + i // 2, "CONC_1", (0.14, 0.18, 0.97))
            c.px(49 + i * 2, 27 + i // 2, "CONC_3", (-0.14, -0.18, 0.97))
    else:
        for px0, py0 in [(56, 33), (57, 33), (84, 39), (85, 39)]:
            c.px(px0, py0, "CONC_0", (0.12, 0.18, 0.97))
            c.px(px0, py0 - 1, "CONC_3", (-0.12, -0.18, 0.97))
    return c


def make_floor_cracked() -> PixelCanvas:
    c = make_floor_base(33, "a")
    paths = [
        [(30, 35), (42, 32), (54, 36), (70, 33), (86, 37), (100, 34), (112, 39)],
        [(70, 33), (78, 26), (87, 21), (96, 21)],
        [(54, 36), (46, 44), (42, 48)],
    ]
    for path in paths:
        for i in range(len(path) - 1):
            x0, y0 = path[i]
            x1, y1 = path[i + 1]
            c.line(x0, y0 - 1, x1, y1 - 1, "CONC_4", (-0.24, -0.46, 0.85))
            c.line(x0, y0, x1, y1, "OUT_INDIGO", (0.22, 0.44, 0.87))
            if in_iso_diamond(x0, y0 + 1) and in_iso_diamond(x1, y1 + 1):
                c.line(x0, y0 + 1, x1, y1 + 1, "CONC_0", (0.14, 0.28, 0.95))
    for lx, ly in [(66, 31), (69, 36), (75, 36)]:
        c.rect(lx, ly, lx + 2, ly + 1, "CONC_0", (0.15, 0.22, 0.96))
    return c


def make_floor_puddle() -> PixelCanvas:
    c = make_floor_base(51, "b")
    for y in range(TILE_H):
        for x in range(TILE_W):
            if not in_iso_diamond(x, y):
                continue
            d1 = ((x - 67.5) / 34.0) ** 2 + ((y - 36.0) / 15.5) ** 2
            d2 = ((x - 94.5) / 19.5) ** 2 + ((y - 32.0) / 9.2) ** 2
            d3 = ((x - 43.5) / 15.0) ** 2 + ((y - 40.5) / 7.5) ** 2
            d = min(d1, d2, d3)
            if 0.95 <= d < 1.16:
                c.px(x, y, "CONC_1", (0.0, 0.0, 1.0))
            elif d < 0.95:
                if d > 0.83 and y < 39:
                    c.px(x, y, "WATER_2", (0.0, -0.06, 0.998))
                elif d > 0.64:
                    c.px(x, y, "WATER_1", (0.0, 0.0, 1.0))
                else:
                    c.px(x, y, "WATER_0", (0.0, 0.0, 1.0))
    c.line(52, 30, 72, 30, "WATER_2", (0.0, -0.08, 0.996))
    c.line(57, 33, 66, 33, "WATER_1", (0.0, -0.04, 0.999))
    c.line(82, 31, 96, 31, "WATER_2", (0.0, -0.08, 0.996))
    return c


def make_floor_drain() -> PixelCanvas:
    c = make_floor_base(77, "a")
    for y in range(16, 56):
        for x in range(39, 105):
            rx = abs(x - TILE_CX) / 27.0
            ry = abs(y - TILE_CY) / 13.5
            d = rx + ry
            if 0.92 <= d <= 1.11:
                col = "STEEL_3" if y < 36 else "STEEL_0"
                c.px(x, y, col, (-0.25, -0.25, 0.93) if y < 36 else (0.25, 0.25, 0.93))
            elif d < 0.92:
                diag = (x + 2 * y) % 8
                if diag in (0, 1, 2):
                    col = "RUST_1" if (x + y) % 13 == 0 else ("STEEL_2" if diag == 0 else "STEEL_1")
                    c.px(x, y, col, (0.0, -0.15, 0.98))
                else:
                    c.px(x, y, "OUT_INDIGO", (0.0, 0.0, 1.0))
    return c


def make_floor_oil_stain() -> PixelCanvas:
    c = make_floor_base(91, "b")
    for y in range(TILE_H):
        for x in range(TILE_W):
            if not in_iso_diamond(x, y):
                continue
            d1 = ((x - 72.0) / 28.5) ** 2 + ((y - 36.0) / 12.8) ** 2
            d2 = ((x - 54.0) / 17.2) ** 2 + ((y - 31.5) / 8.2) ** 2
            d = min(d1, d2)
            if d < 0.86:
                col = "WATER_2" if (0.76 < d < 0.86 and y < 36) else ("OUT_INDIGO" if d < 0.54 else "WATER_0")
                c.px(x, y, col, (0.0, 0.0, 1.0))
            elif d < 1.08:
                c.px(x, y, "CONC_1", (0.0, 0.0, 1.0))
    return c


# ==============================================================================
# 3. PAREDES INDUSTRIAIS HI-BIT HD 144x216 (pivo em (72, 180), wall_h = 138 px!)
# ==============================================================================
WALL_W = 144
WALL_H_IMG = 216
WALL_PIVOT_Y = 180
WALL_HEIGHT = 138


def wall_y_bottom(x: int, side: str) -> float:
    # NW: de (0, 180) ate (72, 144)  |  NE: de (72, 144) ate (144, 180)
    if side == "nw":
        return 180.0 - x * 0.5
    return 144.0 + (x - 72.0) * 0.5


def make_wall_base(side: str, seed: int) -> PixelCanvas:
    c = PixelCanvas(WALL_W, WALL_H_IMG)
    n_face = N_NW if side == "nw" else N_NE
    x_start, x_end = (0, 72) if side == "nw" else (72, 144)
    thick = 14

    for x in range(x_start, x_end):
        yb = int(round(wall_y_bottom(x, side)))
        yt = yb - WALL_HEIGHT

        for y in range(yt, yb + 1):
            rel_h = (yb - y) / float(WALL_HEIGHT)
            nv = smooth_noise(x / 22.0, (yb - y) / 20.0, seed) * 0.76 + smooth_noise(x / 10.0, (yb - y) / 11.0, seed + 13) * 0.24
            if y >= yb - 2:
                col = "OUT_INDIGO"
            elif rel_h < 0.13:
                col = "WALL_0" if rel_h < 0.09 else "WALL_1"
            elif rel_h > 0.955:
                col = "WALL_4" if side == "nw" else "WALL_3"
            else:
                if side == "nw":
                    col = "WALL_2"
                    if nv < 0.33 or (rel_h < 0.22 and nv < 0.48):
                        col = "WALL_1"
                    elif nv > 0.74 and rel_h > 0.40:
                        col = "WALL_3"
                else:
                    col = "WALL_1"
                    if nv < 0.35 or (rel_h < 0.22 and nv < 0.48):
                        col = "WALL_0"
                    elif nv > 0.76 and rel_h > 0.45:
                        col = "WALL_2"
                streak = smooth_noise(x / 4.5, 0.0, seed + 31)
                if streak < 0.16 and rel_h < 0.44 and bayer2(x, y) < 2:
                    col = "WALL_0" if side == "ne" else "WALL_1"
            c.px(x, y, col, n_face)

        for ty in range(yt - thick, yt):
            if ty == yt - thick:
                c.px(x, ty, "OUT_INDIGO", N_TOP)
            elif ty == yt - 1 or ty == yt - 2:
                c.px(x, ty, "WALL_4" if side == "nw" else "WALL_3", N_TOP)
            else:
                c.px(x, ty, "WALL_0", N_TOP)

    return c


def paint_brick_patch(c: PixelCanvas, side: str, cx: int, cy_rel: int, rx: int, ry: int, seed: int) -> None:
    n_face = N_NW if side == "nw" else N_NE
    x_min = 4 if side == "nw" else 76
    x_max = 68 if side == "nw" else 140
    for x in range(max(x_min, cx - rx - 4), min(x_max, cx + rx + 4)):
        yb = int(round(wall_y_bottom(x, side)))
        yc = yb - cy_rel
        for dy in range(-ry - 4, ry + 5):
            y = yc + dy
            ang_n = (smooth_noise(x / 6.5, y / 6.5, seed) - 0.5) * 0.55
            d = ((x - cx) / float(rx)) ** 2 + (dy / float(ry)) ** 2 + ang_n
            if d < 0.86:
                local_y = int(round(yb - y))
                row = local_y // 7
                brick_u = (x + (row % 2) * 6) % 12
                in_mortar = (local_y % 7 == 0) or (brick_u == 0)
                if in_mortar:
                    c.px(x, y, "MORTAR", (n_face[0] * 0.7, n_face[1] + 0.25, 0.78))
                else:
                    bh = hash2(x // 10, row, seed + 9)
                    col = "BRICK_1"
                    if bh < 75:
                        col = "BRICK_0"
                    elif bh > 175 and side == "nw":
                        col = "BRICK_2"
                    nb = (n_face[0], n_face[1] - 0.16 if (local_y % 7 == 6) else n_face[1], n_face[2])
                    c.px(x, y, col, nb)
            elif d < 1.05:
                col = "WALL_4" if dy > 0 else "OUT_SAGE"
                c.px(x, y, col, n_face)


def make_wall_brick(side: str) -> PixelCanvas:
    c = make_wall_base(side, 11 if side == "nw" else 23)
    cx = 36 if side == "nw" else 108
    paint_brick_patch(c, side, cx, 48, 18, 19, 41 if side == "nw" else 67)
    paint_brick_patch(c, side, cx + (12 if side == "nw" else -13), 99, 12, 12, 83)
    return c


def make_wall_pipes(side: str) -> PixelCanvas:
    c = make_wall_base(side, 31 if side == "nw" else 47)
    n_face = N_NW if side == "nw" else N_NE
    pipe_xs = [21, 39] if side == "nw" else [96, 114]
    for idx, px0 in enumerate(pipe_xs):
        yb = int(round(wall_y_bottom(px0, side)))
        yt = yb - (WALL_HEIGHT - 4)
        for y in range(yt, yb):
            c.px(px0 + 7, y, "OUT_INDIGO", n_face)
            c.px(px0 + 8, y, "WALL_0", n_face)
        for y in range(yt, yb):
            is_collar = (y - yt) in (26, 27, 28, 74, 75, 76, 114, 115, 116)
            rusty = smooth_noise(px0 / 4.5, y / 10.0, 19 + idx) < 0.34
            if is_collar:
                for ox in range(-1, 8):
                    col = "OUT_INDIGO" if ox in (-1, 7) else ("RUST_2" if ox in (2, 3) else "STEEL_0")
                    c.px(px0 + ox, y, col, (0.0, 0.2, 0.95))
            else:
                c.px(px0,     y, "OUT_INDIGO", (-0.65, 0.20, 0.73))
                c.px(px0 + 1, y, "RUST_1" if rusty else "STEEL_1", (-0.42, 0.20, 0.88))
                c.px(px0 + 2, y, "RUST_2" if rusty else "STEEL_2", (-0.18, 0.20, 0.96))
                c.px(px0 + 3, y, "RUST_2" if rusty else "STEEL_3", ( 0.05, 0.20, 0.98))
                c.px(px0 + 4, y, "RUST_0" if rusty else "STEEL_1", ( 0.36, 0.20, 0.91))
                c.px(px0 + 5, y, "RUST_0" if rusty else "STEEL_0", ( 0.54, 0.20, 0.81))
                c.px(px0 + 6, y, "OUT_INDIGO", ( 0.65, 0.20, 0.73))
    return c


def make_wall_nw_window() -> PixelCanvas:
    """Janela alta gradeada Hi-Bit HD com moldura chanfrada, grades de ferro e luar frio cristalino."""
    c = make_wall_base("nw", 59)
    for x in range(9, 64):
        yb = int(round(wall_y_bottom(x, "nw")))
        win_bot = yb - 54
        win_top = yb - 108
        for y in range(win_top - 4, win_bot + 5):
            if x in (9, 63) or y in (win_top - 4, win_bot + 4):
                c.px(x, y, "OUT_INDIGO", N_NW)
            elif x in (10, 11, 12) or y in (win_top - 3, win_top - 2, win_top - 1):
                c.px(x, y, "STEEL_0", (-0.25, 0.45, 0.86))
            elif x in (60, 61, 62) or y in (win_bot + 1, win_bot + 2, win_bot + 3):
                c.px(x, y, "WALL_4" if y == win_bot + 1 else "STEEL_2", (0.0, -0.35, 0.93))
            else:
                is_vbar = ((x - 13) % 9) in (0, 1, 2)
                is_hbar = abs(y - (win_top + win_bot) // 2) <= 1
                if is_vbar or is_hbar:
                    col = "STEEL_1" if ((x - 13) % 9 == 0 or y == (win_top + win_bot) // 2 - 1) else "OUT_INDIGO"
                    c.px(x, y, col, N_NW)
                else:
                    bright = (y < (win_top + win_bot) // 2 + 6) or (x < 39)
                    col = "MOON_HI" if bright else "MOON_LO"
                    c.px(x, y, col, N_NW)
                    c.emit_px(x, y, col)
    for sx in (16, 33, 51):
        yb = int(round(wall_y_bottom(sx, "nw")))
        for dy in range(26, 51):
            if bayer2(sx, yb - dy) < 2:
                c.px(sx, yb - dy, "RUST_0" if dy > 43 else "WALL_0", N_NW)
    return c


def make_wall_nw_breaker() -> PixelCanvas:
    """Caixa eletrica industrial Hi-Bit HD com conduites duplos, disjuntores e LED vermelho vivo."""
    c = make_wall_base("nw", 73)
    for cx in (30, 41):
        yb = int(round(wall_y_bottom(cx, "nw")))
        for y in range(yb - 135, yb - 6):
            c.px(cx, y, "OUT_INDIGO", N_NW)
            c.px(cx + 1, y, "STEEL_2", N_NW)
            c.px(cx + 2, y, "STEEL_1", N_NW)
            c.px(cx + 3, y, "RUST_0", N_NW)
    for x in range(19, 54):
        yb = int(round(wall_y_bottom(x, "nw")))
        bt = yb - 94
        bb = yb - 42
        for y in range(bt, bb + 1):
            if x in (19, 53) or y in (bt, bb):
                c.px(x, y, "OUT_INDIGO", N_NW)
            elif x in (20, 21, 22):
                c.px(x, y, "STEEL_0", N_LEFT)
            elif x in (23, 24) or y in (bt + 1, bt + 2):
                c.px(x, y, "STEEL_3", (0.2, -0.3, 0.93))
            else:
                rusty = (y > bb - 12 and smooth_noise(x / 6.0, y / 6.0, 77) < 0.42)
                c.px(x, y, "RUST_1" if rusty else "STEEL_2", N_NW)
    for bx0 in (28, 38):
        for x in range(bx0, bx0 + 5):
            yb = int(round(wall_y_bottom(x, "nw")))
            for y in range(yb - 69, yb - 54):
                c.px(x, y, "OUT_INDIGO" if x == bx0 else "STEEL_0", N_NW)
                if y in (yb - 62, yb - 61):
                    c.px(x, y, "STEEL_3", N_NW)
    yb_led = int(round(wall_y_bottom(45, "nw")))
    for lx in range(43, 48):
        for ly in range(yb_led - 84, yb_led - 79):
            col = "LED_RED_HI" if (44 <= lx <= 46 and yb_led - 83 <= ly <= yb_led - 81) else "LED_RED_LO"
            c.px(lx, ly, col, N_NW)
            c.emit_px(lx, ly, col)
    return c


def make_wall_ne_door() -> PixelCanvas:
    """Porta industrial pesada de aco rebitado Hi-Bit HD com dobradicas, ferrolho, cadeado de latao e LED."""
    c = make_wall_base("ne", 89)
    for x in range(82, 135):
        yb = int(round(wall_y_bottom(x, "ne")))
        dt = yb - 108
        db = yb - 2
        for y in range(dt - 4, db + 1):
            is_outer = (x in (82, 134) or y == dt - 4)
            is_frame = (x in (83, 84, 85, 86, 130, 131, 132, 133) or y in (dt - 3, dt - 2, dt - 1, dt))
            if is_outer:
                c.px(x, y, "OUT_INDIGO", N_NE)
            elif is_frame:
                c.px(x, y, "STEEL_2" if x in (83, 84, 85) or y in (dt - 3, dt - 2) else "STEEL_0", N_NE)
            else:
                in_panel = (93 <= x <= 123) and (dt + 10 <= y <= db - 15)
                rust_low = (y > db - 22 and smooth_noise(x / 7.5, y / 7.5, 13) < 0.46)
                if rust_low:
                    c.px(x, y, "RUST_1" if (x + y) % 2 == 0 else "RUST_0", N_NE)
                elif in_panel and (x in (93, 94, 122, 123) or y in (dt + 10, dt + 11, db - 16, db - 15)):
                    c.px(x, y, "OUT_INDIGO" if x in (93, 94) or y in (dt + 10, dt + 11) else "STEEL_2", N_NE)
                else:
                    c.px(x, y, "STEEL_1", N_NE)
    for hy_off in (27, 76):
        for x in range(85, 93):
            yb = int(round(wall_y_bottom(x, "ne")))
            for y in range(yb - hy_off - 7, yb - hy_off + 3):
                col = "OUT_INDIGO" if (x in (85, 92) or y in (yb - hy_off - 7, yb - hy_off + 2)) else ("RUST_2" if x in (88, 89) else "RUST_1")
                c.px(x, y, col, N_NE)
    yb_lk = int(round(wall_y_bottom(118, "ne")))
    for x in range(111, 128):
        for y in range(yb_lk - 57, yb_lk - 50):
            c.px(x, y, "OUT_INDIGO" if y in (yb_lk - 57, yb_lk - 51) else ("STEEL_3" if y in (yb_lk - 56, yb_lk - 55) else "STEEL_1"), N_NE)
    c.rect(115, yb_lk - 51, 122, yb_lk - 46, "STEEL_3", N_NE)
    c.rect(117, yb_lk - 49, 120, yb_lk - 46, "OUT_INDIGO", N_NE)
    for x in range(114, 124):
        for y in range(yb_lk - 45, yb_lk - 34):
            col = "OUT_WARM" if (x in (114, 123) or y in (yb_lk - 45, yb_lk - 35)) else ("BRASS" if x < 120 else "RUST_2")
            c.px(x, y, col, N_NE)
    c.rect(118, yb_lk - 41, 119, yb_lk - 39, "OUT_INDIGO", N_NE)
    yb_rd = int(round(wall_y_bottom(76, "ne")))
    for x in range(74, 80):
        for y in range(yb_rd - 66, yb_rd - 52):
            c.px(x, y, "OUT_INDIGO" if x in (74, 79) or y in (yb_rd - 66, yb_rd - 53) else "STEEL_1", N_NE)
    c.rect(76, yb_rd - 63, 77, yb_rd - 61, "LAMP_HI", N_NE)
    c.emit_px(76, yb_rd - 63, "LAMP_HI")
    c.emit_px(77, yb_rd - 63, "LAMP_HI")
    c.emit_px(76, yb_rd - 62, "LAMP_LO")
    c.emit_px(77, yb_rd - 62, "LAMP_LO")
    return c


# ==============================================================================
# 4. PRIMITIVA DE PRISMA ISOMETRICO EXATO 2:1 (Zero V-gap)
# ==============================================================================
def draw_iso_box(c: PixelCanvas, cx: int, base_y: int, rx: int, h: int, top_fn, left_fn, right_fn) -> None:
    ry = rx // 2
    top_cy = base_y - ry - h
    for y in range(top_cy - ry, top_cy + ry + 1):
        for x in range(cx - rx, cx + rx + 1):
            dx = x - cx
            dy = y - top_cy
            if abs(dx) / float(rx) + abs(dy) / float(ry) <= 1.016:
                col, n = top_fn(x, y, dx, dy, rx, ry)
                c.px(x, y, col, n)
    for dx in range(-rx, rx + 1):
        x = cx + dx
        y_edge = int(round(top_cy + ry - abs(dx) * 0.5))
        for k in range(0, h + 1):
            y = y_edge + k
            if dx <= 0:
                col, n = left_fn(x, y, dx, k, rx, h)
                c.px(x, y, col, n)
            else:
                col, n = right_fn(x, y, dx, k, rx, h)
                c.px(x, y, col, n)


# ==============================================================================
# 5. PROPS HI-BIT HD 3D ISOMETRICOS (1.5x nativo — 100% proporcional a 150px!)
# ==============================================================================
def make_prop_crate_wood(stacked: bool = False) -> PixelCanvas:
    w, h_img = (124, 148) if stacked else (102, 102)
    c = PixelCanvas(w, h_img)

    def paint_crate(cx: int, base_y: int, rx: int, bh: int, seed: int) -> None:
        def top_fn(x: int, y: int, dx: int, dy: int, rx_: int, ry_: int):
            edge = abs(dx) / float(rx_) + abs(dy) / float(ry_)
            if edge > 0.87:
                return ("WOOD_3" if dy < 0 else "WOOD_1", N_TOP)
            if edge > 0.82:
                return ("OUT_WARM", N_TOP)
            u = int(round((dx + 2 * dy) * 0.5))
            if u % 9 == 0:
                return ("WOOD_0", (0.0, 0.25, 0.96))
            nv = smooth_noise(x / 7.5, y / 4.5, seed)
            return ("WOOD_3" if nv > 0.68 else "WOOD_2", N_TOP)

        def left_fn(x: int, y: int, dx: int, k: int, rx_: int, bh_: int):
            frame = (dx <= -rx_ + 5) or (dx >= -3) or (k <= 5) or (k >= bh_ - 5)
            inner_edge = (dx == -rx_ + 6) or (dx == -4) or (k == 6) or (k == bh_ - 6)
            tx = (dx + rx_) / float(max(1, rx_))
            ty = k / float(max(1, bh_))
            in_x = (abs(tx - ty) < 0.13) or (abs((1.0 - tx) - ty) < 0.13)
            if frame:
                col = "WOOD_3" if (k <= 2 or dx >= -2) else "WOOD_2"
                if (dx in (-rx_ + 3, -rx_ + 4, -4, -5)) and (k in (3, 4, bh_ - 4, bh_ - 3)):
                    col = "STEEL_0"
                return (col, N_LEFT)
            if inner_edge:
                return ("OUT_WARM", N_LEFT)
            if in_x:
                return ("WOOD_2", (-0.50, 0.25, 0.82))
            if k % 9 == 0:
                return ("OUT_WARM", (-0.64, 0.45, 0.62))
            return ("WOOD_1", N_LEFT)

        def right_fn(x: int, y: int, dx: int, k: int, rx_: int, bh_: int):
            frame = (dx >= rx_ - 5) or (dx <= 3) or (k <= 5) or (k >= bh_ - 5)
            inner_edge = (dx == rx_ - 6) or (dx == 4) or (k == 6) or (k == bh_ - 6)
            tx = dx / float(max(1, rx_))
            ty = k / float(max(1, bh_))
            in_x = (abs(tx - ty) < 0.13) or (abs((1.0 - tx) - ty) < 0.13)
            if frame:
                col = "WOOD_2" if k <= 2 else "WOOD_1"
                if (dx in (4, 5, rx_ - 4, rx_ - 3)) and (k in (3, 4, bh_ - 4, bh_ - 3)):
                    col = "STEEL_0"
                return (col, N_RIGHT)
            if inner_edge:
                return ("OUT_WARM", N_RIGHT)
            if in_x:
                return ("WOOD_1", (0.50, 0.25, 0.82))
            if k % 9 == 0:
                return ("OUT_WARM", (0.64, 0.45, 0.62))
            return ("WOOD_0", N_RIGHT)

        draw_iso_box(c, cx, base_y, rx, bh, top_fn, left_fn, right_fn)

    if not stacked:
        paint_crate(51, 89, 36, 39, 101)
    else:
        paint_crate(63, 132, 39, 42, 107)
        paint_crate(56, 84, 32, 33, 113)
    c.add_sel_out(warm=True)
    return c


def make_prop_pillar_rebar() -> PixelCanvas:
    c = PixelCanvas(90, 192)
    cx, base_y, rx, bh = 45, 177, 26, 117

    def top_fn(x: int, y: int, dx: int, dy: int, rx_: int, ry_: int):
        if dx > 10 and dy > 2:
            return ("CONC_1", N_TOP)
        return ("CONC_4" if dy < -3 else ("CONC_3" if dy < 3 else "CONC_2"), N_TOP)

    def left_fn(x: int, y: int, dx: int, k: int, rx_: int, bh_: int):
        if -18 <= dx <= -7 and 52 <= k <= 81:
            if dx in (-14, -13, -12):
                return ("RUST_2" if dx == -14 else "RUST_0", N_LEFT)
            return ("OUT_INDIGO" if (56 <= k <= 77 and -16 <= dx <= -9) else "CONC_0", N_LEFT)
        if k > bh_ - 15:
            return ("CONC_1", N_LEFT)
        if dx in (-2, -1):
            return ("CONC_4", (-0.28, 0.18, 0.94))
        nv = smooth_noise(x / 9.0, y / 10.5, 211)
        return ("CONC_3" if nv > 0.62 else "CONC_2", N_LEFT)

    def right_fn(x: int, y: int, dx: int, k: int, rx_: int, bh_: int):
        if k > bh_ - 15:
            return ("CONC_0", N_RIGHT)
        if dx in (1, 2):
            return ("CONC_3", (0.28, 0.18, 0.94))
        nv = smooth_noise(x / 9.0, y / 10.5, 223)
        return ("CONC_2" if nv > 0.66 else "CONC_1", N_RIGHT)

    draw_iso_box(c, cx, base_y, rx, bh, top_fn, left_fn, right_fn)

    for rx0, ry_base, rlen in [(31, 45, 24), (43, 40, 30), (55, 45, 22), (46, 51, 20)]:
        for i in range(rlen):
            col_l = "RUST_2" if i % 5 == 0 else "RUST_1"
            col_r = "OUT_INDIGO" if i % 4 == 0 else "RUST_0"
            c.px(rx0,     ry_base - i, col_l, (-0.35, 0.0, 0.94))
            c.px(rx0 + 1, ry_base - i, col_l, ( 0.00, 0.0, 1.00))
            c.px(rx0 + 2, ry_base - i, col_r, ( 0.40, 0.0, 0.91))

    c.add_sel_out(warm=False)
    return c


def make_prop_shelf_industrial() -> PixelCanvas:
    c = PixelCanvas(144, 162)

    def draw_tier_plate(y_base: int) -> None:
        pts = [(21, y_base), (54, y_base + 16), (123, y_base - 18), (90, y_base - 34)]
        c.poly(pts, "STEEL_1", N_TOP)
        c.line(21, y_base, 54, y_base + 16, "STEEL_3", N_LEFT)
        c.line(54, y_base + 16, 123, y_base - 18, "STEEL_0", N_RIGHT)
        c.line(21, y_base + 1, 54, y_base + 17, "STEEL_0", N_LEFT)
        c.line(21, y_base + 2, 54, y_base + 18, "OUT_INDIGO", N_LEFT)
        c.line(54, y_base + 17, 123, y_base - 17, "OUT_INDIGO", N_RIGHT)
        for rx, ry in [(45, y_base - 3), (78, y_base - 15), (99, y_base - 21)]:
            c.rect(rx, ry, rx + 5, ry + 2, "RUST_1", N_TOP)
            c.px(rx + 2, ry, "RUST_2", N_TOP)

    for px0, y_bot, y_top in [(90, 99, 18), (123, 115, 34)]:
        c.rect(px0, y_top, px0 + 3, y_bot, "STEEL_0", N_RIGHT)

    tiers = [123, 87, 51]
    for idx, ty in enumerate(tiers):
        draw_tier_plate(ty)
        if idx == 0:
            draw_iso_box(
                c, 60, ty + 3, 16, 16,
                lambda x, y, dx, dy, r, ry: ("OUT_WARM" if abs(dx) < 9 and abs(dy) < 4 else "CARD_2", N_TOP),
                lambda x, y, dx, k, r, h: ("CARD_2" if k <= 1 else "CARD_1", N_LEFT),
                lambda x, y, dx, k, r, h: ("CARD_0", N_RIGHT),
            )
            draw_iso_box(
                c, 94, ty - 15, 14, 14,
                lambda x, y, dx, dy, r, ry: ("CARD_2", N_TOP),
                lambda x, y, dx, k, r, h: ("CARD_1", N_LEFT),
                lambda x, y, dx, k, r, h: ("CARD_0", N_RIGHT),
            )
        elif idx == 1:
            for cx0, cy0, can_col in [(48, ty - 2, "CAN_OLIVE"), (62, ty - 9, "CAN_RED"), (77, ty - 16, "CAN_OLIVE"), (95, ty - 24, "BRASS")]:
                c.rect(cx0, cy0 - 12, cx0 + 7, cy0, can_col, N_LEFT)
                c.rect(cx0 + 1, cy0 - 9, cx0 + 6, cy0 - 6, "PAPER", N_LEFT)
                c.rect(cx0, cy0 - 13, cx0 + 7, cy0 - 13, "STEEL_3", N_TOP)
                c.line(cx0 + 7, cy0 - 12, cx0 + 7, cy0, "OUT_INDIGO", N_RIGHT)
        else:
            for cx0, cy0, can_col in [(43, ty - 2, "CAN_OLIVE"), (57, ty - 9, "STEEL_2")]:
                c.rect(cx0, cy0 - 12, cx0 + 7, cy0, can_col, N_LEFT)
                c.rect(cx0, cy0 - 13, cx0 + 7, cy0 - 13, "STEEL_3", N_TOP)
            draw_iso_box(
                c, 93, ty - 16, 15, 15,
                lambda x, y, dx, dy, r, ry: ("CARD_2", N_TOP),
                lambda x, y, dx, k, r, h: ("CARD_1", N_LEFT),
                lambda x, y, dx, k, r, h: ("CARD_0", N_RIGHT),
            )

    for px0, y_bot, y_top in [(21, 138, 49), (54, 154, 66)]:
        for y in range(y_top, y_bot + 1):
            rusty = (y % 18 in (0, 1, 2))
            c.px(px0,     y, "RUST_2" if rusty else "STEEL_3", N_LEFT)
            c.px(px0 + 1, y, "RUST_1" if rusty else "STEEL_2", N_LEFT)
            c.px(px0 + 2, y, "RUST_0" if rusty else "STEEL_1", N_LEFT)
            c.px(px0 + 3, y, "OUT_INDIGO", N_RIGHT)

    c.add_sel_out(warm=False)
    return c


def make_prop_barrel_upright() -> PixelCanvas:
    c = PixelCanvas(78, 102)
    cx, top_y, bot_y, rx, ry = 39, 24, 81, 22, 11

    for y in range(top_y, bot_y + 1):
        is_rib = (y - top_y) in (15, 16, 17, 36, 37, 38)
        for dx in range(-rx, rx + 1):
            x = cx + dx
            t = dx / float(rx)
            if y > bot_y - ry:
                if t * t + ((y - (bot_y - ry)) / float(ry)) ** 2 > 1.03:
                    continue
            nx = t * 0.78
            nz = math.sqrt(max(0.25, 1.0 - nx * nx))
            if is_rib:
                col = "DRUM_2" if t < 0.1 else "DRUM_0"
                ny = -0.35
            else:
                rusty = (y < top_y + 10 or y > bot_y - 13) and smooth_noise(x / 6.0, y / 6.0, 307) < 0.36
                if rusty:
                    col = "RUST_2" if t < 0.0 else "RUST_0"
                elif t < -0.35:
                    col = "DRUM_2"
                elif t < 0.35:
                    col = "DRUM_1"
                else:
                    col = "DRUM_0"
                if 24 <= (y - top_y) <= 30:
                    col = "BRASS" if t < -0.25 else ("CARD_1" if t < 0.35 else "RUST_0")
                ny = 0.18
            c.px(x, y, col, (nx, ny, nz))

    for dy in range(-ry, ry + 1):
        for dx in range(-rx, rx + 1):
            d = (dx / float(rx)) ** 2 + (dy / float(ry)) ** 2
            if d <= 1.02:
                col = "DRUM_2" if d > 0.76 else ("RUST_1" if (dx > 4 and dy < 0) else "DRUM_1")
                c.px(cx + dx, top_y + dy, col, N_TOP)
    c.rect(cx - 9, top_y - 3, cx - 4, top_y, "STEEL_3", N_TOP)
    c.add_sel_out(warm=False)
    return c


def make_prop_barrel_tipped() -> PixelCanvas:
    c = PixelCanvas(106, 78)
    for y in range(42, 74):
        for x in range(8, 54):
            d = ((x - 28.5) / 21.0) ** 2 + ((y - 58.5) / 10.8) ** 2
            if d < 1.0:
                col = "WATER_2" if (0.74 < d < 0.90 and y < 58) else ("OUT_INDIGO" if d < 0.6 else "WATER_0")
                c.px(x, y, col, N_FLOOR)
    for i in range(48):
        mx = 33 + i
        my = 48 - i * 0.42
        is_rib = i in (13, 14, 15, 31, 32, 33)
        for dv in range(-15, 16):
            y = int(round(my + dv))
            t = dv / 15.0
            ny = t * 0.72
            nz = math.sqrt(max(0.28, 1.0 - ny * ny))
            if is_rib:
                col = "DRUM_2" if t < 0 else "DRUM_0"
            elif t < -0.32:
                col = "DRUM_2"
            elif t < 0.35:
                col = "DRUM_1"
            else:
                col = "DRUM_0"
            if smooth_noise(mx / 6.5, y / 6.5, 331) < 0.28:
                col = "RUST_1" if t < 0.1 else "RUST_0"
            c.px(mx, y, col, (0.15, ny, nz))
    for dy in range(-15, 16):
        for dx in range(-9, 10):
            d = (dx / 9.0) ** 2 + (dy / 15.0) ** 2
            if d <= 1.02:
                c.px(33 + dx, 48 + dy, "DRUM_2" if d > 0.74 else "DRUM_0", N_LEFT)
    c.add_sel_out(warm=False)
    return c


def make_prop_locker_rusted() -> PixelCanvas:
    c = PixelCanvas(96, 168)

    def top_fn(x: int, y: int, dx: int, dy: int, rx_: int, ry_: int):
        return ("STEEL_3" if dy < -3 else ("STEEL_2" if dy < 3 else "STEEL_1"), N_TOP)

    def left_fn(x: int, y: int, dx: int, k: int, rx_: int, bh_: int):
        if k > bh_ - 21 and smooth_noise(x / 6.0, y / 6.0, 401) < 0.48:
            return ("RUST_1" if k % 2 == 0 else "RUST_0", N_LEFT)
        return ("STEEL_1" if dx < -5 else "STEEL_2", N_LEFT)

    def right_fn(x: int, y: int, dx: int, k: int, rx_: int, bh_: int):
        if dx == 13:
            return ("OUT_INDIGO", N_RIGHT)
        if 13 <= k <= 29 and k % 4 == 0 and (3 <= dx <= 10 or 16 <= dx <= 24):
            return ("OUT_INDIGO", (0.5, 0.5, 0.7))
        if 54 <= k <= 64 and dx in (9, 10, 18, 19):
            return ("STEEL_3", N_RIGHT)
        if k > bh_ - 18 and smooth_noise(x / 6.0, y / 6.0, 419) < 0.50:
            return ("RUST_1", N_RIGHT)
        return ("STEEL_2" if dx <= 3 else "STEEL_1", N_RIGHT)

    draw_iso_box(c, 48, 153, 27, 108, top_fn, left_fn, right_fn)
    c.add_sel_out(warm=False)
    return c


def make_prop_workbench_lamp() -> PixelCanvas:
    c = PixelCanvas(142, 120)
    for lx, ly_bot in [(24, 98), (62, 116), (117, 89), (80, 71)]:
        c.rect(lx, ly_bot - 33, lx + 3, ly_bot, "STEEL_0", N_LEFT)
        c.line(lx, ly_bot - 33, lx, ly_bot, "STEEL_2", N_LEFT)
    pts = [(21, 65), (62, 84), (120, 56), (80, 36)]
    c.poly(pts, "WOOD_1", N_TOP)
    c.line(21, 65, 62, 84, "WOOD_3", N_LEFT)
    c.line(21, 66, 62, 85, "WOOD_2", N_LEFT)
    c.line(21, 67, 62, 86, "WOOD_1", N_LEFT)
    c.line(21, 68, 62, 87, "OUT_WARM", N_LEFT)
    c.line(62, 84, 120, 56, "WOOD_2", N_RIGHT)
    c.line(62, 85, 120, 57, "WOOD_1", N_RIGHT)
    c.line(62, 86, 120, 58, "WOOD_0", N_RIGHT)
    c.line(62, 87, 120, 59, "OUT_WARM", N_RIGHT)
    c.poly([(52, 63), (69, 71), (84, 63), (67, 55)], "PAPER", N_TOP)
    c.line(60, 63, 74, 63, "CONC_1", N_TOP)
    c.line(63, 66, 72, 66, "CONC_2", N_TOP)
    c.rect(89, 46, 98, 51, "STEEL_2", N_TOP)
    c.line(93, 46, 96, 28, "STEEL_3", N_LEFT)
    c.line(94, 46, 97, 28, "STEEL_2", N_LEFT)
    c.line(95, 46, 98, 28, "STEEL_1", N_RIGHT)
    c.line(96, 28, 86, 27, "STEEL_3", N_LEFT)
    c.poly([(80, 28), (90, 25), (93, 33), (78, 36)], "STEEL_1", N_TOP)
    c.line(80, 28, 90, 25, "STEEL_3", N_TOP)
    for bx in range(81, 88):
        col = "LAMP_HI" if 83 <= bx <= 86 else "LAMP_LO"
        c.px(bx, 36, col, N_FLOOR)
        c.emit_px(bx, 36, col)
    for bx in range(82, 87):
        c.px(bx, 37, "LAMP_LO", N_FLOOR)
        c.emit_px(bx, 37, "LAMP_LO")
    c.add_sel_out(warm=False)
    return c


# ==============================================================================
# 6. COMPOSITOR FULL-BLEED 960x540 (100% DA TELA PREENCHIDA — ZERO VAZIO PRETO!)
# ==============================================================================
SCENE_W = 960
SCENE_H = 540
MAP_COLS = 13
MAP_ROWS = 13
ORIGIN_X = 552
ORIGIN_Y = 45


def grid_to_iso(gx: float, gy: float) -> Tuple[int, int]:
    ix = ORIGIN_X + int(round((gx - gy) * 72.0))
    iy = ORIGIN_Y + int(round((gx + gy) * 36.0))
    return ix, iy


def blit_rgba(dst_d: np.ndarray, dst_n: np.ndarray, dst_e: np.ndarray,
              src_d: np.ndarray, src_n: np.ndarray, src_e: Optional[np.ndarray],
              px: int, py: int, ox: int, oy: int) -> None:
    h, w = src_d.shape[:2]
    H, W = dst_d.shape[:2]
    x0 = px + ox
    y0 = py + oy
    sx0 = max(0, -x0)
    sy0 = max(0, -y0)
    dx0 = max(0, x0)
    dy0 = max(0, y0)
    cw = min(w - sx0, W - dx0)
    ch = min(h - sy0, H - dy0)
    if cw <= 0 or ch <= 0:
        return
    sub_d = src_d[sy0:sy0 + ch, sx0:sx0 + cw]
    sub_n = src_n[sy0:sy0 + ch, sx0:sx0 + cw]
    m = sub_d[:, :, 3] == 255
    dst_d[dy0:dy0 + ch, dx0:dx0 + cw][m] = sub_d[m]
    dst_n[dy0:dy0 + ch, dx0:dx0 + cw][m] = sub_n[m]
    if src_e is not None:
        sub_e = src_e[sy0:sy0 + ch, sx0:sx0 + cw]
        me = sub_e[:, :, 3] == 255
        dst_e[dy0:dy0 + ch, dx0:dx0 + cw][me] = sub_e[me]


def compose_scene_layers(assets_root: Path):
    """Compoe o deposito Hi-Bit HD 144x72 preenchendo 100% da tela 960x540 (BG + Protagonista 160x160 + FG)."""
    H, W = SCENE_H, SCENE_W
    bg_d = np.zeros((H, W, 4), dtype=np.uint8)
    bg_n = np.zeros((H, W, 4), dtype=np.uint8)
    bg_e = np.zeros((H, W, 4), dtype=np.uint8)
    fg_d = np.zeros((H, W, 4), dtype=np.uint8)
    fg_n = np.zeros((H, W, 4), dtype=np.uint8)
    fg_e = np.zeros((H, W, 4), dtype=np.uint8)

    bg_d[:, :, :3] = (7, 11, 20)
    bg_d[:, :, 3] = 255
    bg_n[:, :, :3] = (128, 128, 255)
    bg_n[:, :, 3] = 255

    # Laje arquitetonica escura de corte do teto acima das paredes NW/NE (zero vazio morto nos cantos superiores)
    for y in range(H):
        for x in range(W):
            y_roof = ORIGIN_Y + abs(x - ORIGIN_X) * 0.5 - 132.0
            if y <= y_roof:
                bg_d[y, x, :3] = PAL["OUT_INDIGO"]
                bg_n[y, x, :3] = enc_norm(*N_TOP)

    def load_asset(rel: str):
        d = np.array(Image.open(assets_root / f"{rel}.png").convert("RGBA"))
        n = np.array(Image.open(assets_root / f"{rel}_n.png").convert("RGBA"))
        ep = assets_root / f"{rel}_emit.png"
        e = np.array(Image.open(ep).convert("RGBA")) if ep.exists() else None
        return d, n, e

    t_a, t_b, t_cr, t_pu, t_dr, t_oi = [
        load_asset(f"tiles/{nm}")
        for nm in ("tile_slab_a", "tile_slab_b", "tile_slab_cracked", "tile_puddle", "tile_drain", "tile_oil_stain")
    ]
    for gy in range(MAP_ROWS):
        for gx in range(MAP_COLS):
            ix, iy = grid_to_iso(gx + 0.5, gy + 0.5)
            tile = t_a if (gx + gy) % 2 == 0 else t_b
            if (gx, gy) in ((2, 4), (4, 3), (3, 6), (2, 8), (6, 5), (8, 4)):
                tile = t_cr
            elif (gx, gy) in ((3, 2), (2, 5), (5, 3), (4, 8), (7, 5)):
                tile = t_pu
            elif (gx, gy) == (3, 4):
                tile = t_dr
            elif (gx, gy) in ((1, 4), (1, 7)):
                tile = t_oi
            blit_rgba(bg_d, bg_n, bg_e, tile[0], tile[1], tile[2], ix, iy, -72, -36)

    nw_seq = [
        "wall_nw_brick", "wall_nw_plaster", "wall_nw_breaker", "wall_nw_window",
        "wall_nw_pipes", "wall_nw_brick", "wall_nw_plaster", "wall_nw_pipes",
        "wall_nw_brick", "wall_nw_plaster",
    ]
    ne_seq = [
        "wall_ne_plaster", "wall_ne_brick", "wall_ne_door", "wall_ne_brick",
        "wall_ne_pipes", "wall_ne_plaster", "wall_ne_brick", "wall_ne_plaster",
        "wall_ne_pipes", "wall_ne_brick",
    ]
    anchors: Dict[str, Tuple[int, int]] = {}

    for gy, name in enumerate(nw_seq):
        ix, iy = grid_to_iso(0.5, gy + 0.5)
        w_a = load_asset(f"tiles/{name}")
        blit_rgba(bg_d, bg_n, bg_e, w_a[0], w_a[1], w_a[2], ix, iy, -72, -180)
        if name == "wall_nw_window":
            anchors["window"] = (ix - 30, iy - 96)
        elif name == "wall_nw_breaker":
            anchors["breaker"] = (ix - 27, iy - 87)

    for gx, name in enumerate(ne_seq):
        ix, iy = grid_to_iso(gx + 0.5, 0.5)
        w_a = load_asset(f"tiles/{name}")
        blit_rgba(bg_d, bg_n, bg_e, w_a[0], w_a[1], w_a[2], ix, iy, -72, -180)
        if name == "wall_ne_door":
            anchors["door"] = (ix + 8, iy - 63)

    px_i, py_i = grid_to_iso(2.92, 4.15)
    anchors["player_feet"] = (px_i, py_i)
    anchors["player"] = (px_i, py_i - 72)

    prop_layout = [
        ("props/prop_shelf_industrial", 1.55, 1.30, -72, -135),
        ("props/prop_locker_rusted",    0.95, 1.95, -48, -150),
        ("props/prop_barrel_upright",   1.38, 3.85, -39, -81),
        ("props/prop_barrel_tipped",    1.85, 4.15, -53, -59),
        ("props/prop_crate_stack",      1.15, 5.25, -62, -129),
        ("props/prop_crate_wood",       0.80, 5.95, -51, -89),
        ("props/prop_crate_wood",       1.45, 7.65, -51, -89),
        ("props/prop_workbench_lamp",   4.60, 2.35, -71, -96),
        ("props/prop_pillar_rebar",     4.75, 4.75, -45, -177),
        ("props/prop_crate_wood",       4.15, 5.45, -51, -89),
        ("props/prop_shelf_industrial", 6.10, 4.55, -72, -135),
        ("props/prop_crate_wood",       7.45, 5.85, -51, -89),
    ]

    sorted_props = []
    for rel, gx, gy, ox, oy in prop_layout:
        ix, iy = grid_to_iso(gx, gy)
        if "crate" in rel:
            rx_s, ry_s, cy_off = 39, 18, -15
        elif "shelf" in rel or "workbench" in rel:
            rx_s, ry_s, cy_off = 45, 21, -18
        elif "pillar" in rel or "locker" in rel:
            rx_s, ry_s, cy_off = 32, 15, -12
        else:
            rx_s, ry_s, cy_off = 30, 14, -6
        cy_s = iy + cy_off
        for dy in range(-ry_s, ry_s + 1):
            for dx in range(-rx_s, rx_s + 1):
                if (dx / float(rx_s)) ** 2 + (dy / float(ry_s)) ** 2 <= 1.0:
                    sx, sy = ix + dx, cy_s + dy
                    if 0 <= sx < W and 0 <= sy < H:
                        bg_d[sy, sx, :3] = (bg_d[sy, sx, :3].astype(np.float32) * 0.62).astype(np.uint8)
        a = load_asset(rel)
        sorted_props.append((iy, ix, a[0], a[1], a[2], ox, oy))
        if rel == "props/prop_workbench_lamp":
            anchors["lamp"] = (ix + 14, iy - 60)

    sorted_props.sort(key=lambda t: t[0])
    for iy, ix, d, n, e, ox, oy in sorted_props:
        if iy <= py_i:
            blit_rgba(bg_d, bg_n, bg_e, d, n, e, ix, iy, ox, oy)
        else:
            blit_rgba(fg_d, fg_n, fg_e, d, n, e, ix, iy, ox, oy)

    full_d = bg_d.copy()
    full_n = bg_n.copy()
    full_e = bg_e.copy()

    # Sombra eliptica sob as botas da protagonista 160x160
    for dy in range(-11, 12):
        for dx in range(-24, 25):
            if (dx / 24.0) ** 2 + (dy / 11.0) ** 2 <= 1.0:
                sx, sy = px_i + dx, py_i + dy
                if 0 <= sx < W and 0 <= sy < H:
                    full_d[sy, sx, :3] = (full_d[sy, sx, :3].astype(np.float32) * 0.46).astype(np.uint8)

    p_diff_path = assets_root / "sprites/player_iso.png"
    p_norm_path = assets_root / "sprites/player_iso_n.png"
    p_json_path = assets_root / "sprites/player_iso.json"
    if p_diff_path.exists() and p_norm_path.exists():
        p_sheet = np.array(Image.open(p_diff_path).convert("RGBA"))
        p_nsheet = np.array(Image.open(p_norm_path).convert("RGBA"))
        p_meta = json.loads(p_json_path.read_text(encoding="utf-8"))
        cw = int(p_meta["cell_width"])
        ch = int(p_meta["cell_height"])
        piv_x = int(p_meta["pivot"]["x"])
        piv_y = int(p_meta["pivot"]["y"])
        pd = p_sheet[2 * ch:3 * ch, 0:cw]
        pn = p_nsheet[2 * ch:3 * ch, 0:cw]
        blit_rgba(full_d, full_n, full_e, pd, pn, None, px_i, py_i, -piv_x, -piv_y)

    fg_m = fg_d[:, :, 3] == 255
    full_d[fg_m] = fg_d[fg_m]
    full_n[fg_m] = fg_n[fg_m]
    fge_m = fg_e[:, :, 3] == 255
    full_e[fge_m] = fg_e[fge_m]

    return bg_d, bg_n, fg_d, fg_n, full_d, full_n, full_e, anchors


def shade_diorama_25d(
    buf_d: np.ndarray,
    buf_n: np.ndarray,
    buf_e: np.ndarray,
    anchors: Dict[str, Tuple[int, int]],
    aim_target: Tuple[float, float] = (682.0, 447.0),
) -> np.ndarray:
    """Iluminacao 2.5D nitida e limpa em 960x540 (escuridao limpa + cone marcado + pontos raros)."""
    H, W = buf_d.shape[:2]
    diff = buf_d[:, :, :3].astype(np.float32) / 255.0
    nrm = buf_n[:, :, :3].astype(np.float32) / 255.0 * 2.0 - 1.0
    nrm = nrm / np.maximum(np.linalg.norm(nrm, axis=2, keepdims=True), 1e-5)

    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)

    light_rgb = np.zeros((H, W, 3), dtype=np.float32)
    light_rgb[:, :, 0] = 0.145
    light_rgb[:, :, 1] = 0.195
    light_rgb[:, :, 2] = 0.295

    def add_point_light(lx: float, ly: float, lz: float, radius: float, color: Tuple[float, float, float], intensity: float) -> None:
        dx = lx - xx
        dy = ly - yy
        dz = np.full_like(xx, lz)
        dist2d = np.sqrt(dx * dx + dy * dy)
        att = np.clip(1.0 - dist2d / radius, 0.0, 1.0) ** 1.65
        d3 = np.sqrt(dx * dx + dy * dy + dz * dz) + 1e-5
        ndotl = np.clip((nrm[:, :, 0] * dx + nrm[:, :, 1] * dy + nrm[:, :, 2] * dz) / d3, 0.18, 1.0)
        contrib = att * (0.34 + 0.66 * ndotl) * intensity
        for ch in range(3):
            light_rgb[:, :, ch] += contrib * color[ch]

    px_f, py_f = anchors["player_feet"]
    fl_x, fl_y = float(px_f + 22), float(py_f - 66)
    adx = aim_target[0] - fl_x
    ady = aim_target[1] - fl_y
    alen = math.hypot(adx, ady) + 1e-5
    ax, ay = adx / alen, ady / alen

    vx = xx - fl_x
    vy = yy - fl_y
    dist = np.sqrt(vx * vx + vy * vy) + 1e-5
    cos_a = (vx * ax + vy * ay) / dist
    cone = np.clip((cos_a - 0.85) / 0.08, 0.0, 1.0) ** 1.15
    near_spill = np.clip(1.0 - dist / 145.0, 0.0, 1.0) ** 1.85 * 0.78
    cone_att = np.clip(1.0 - dist / 465.0, 0.0, 1.0) ** 1.15 * cone * 1.52

    d3 = np.sqrt(vx * vx + vy * vy + 87.0 * 87.0)
    ndotl_fl = np.clip((-nrm[:, :, 0] * vx - nrm[:, :, 1] * vy + nrm[:, :, 2] * 87.0) / d3, 0.22, 1.0)
    fl_total = (cone_att + near_spill) * (0.36 + 0.64 * ndotl_fl)
    light_rgb[:, :, 0] += fl_total * 1.08
    light_rgb[:, :, 1] += fl_total * 0.80
    light_rgb[:, :, 2] += fl_total * 0.44

    wx, wy = anchors["window"]
    add_point_light(wx + 54, wy + 60, 93.0, 292.0, (0.50, 0.74, 1.00), 0.68)
    bx, by = anchors["breaker"]
    add_point_light(bx + 3, by + 3, 39.0, 102.0, (1.00, 0.18, 0.22), 0.78)
    lx, ly = anchors["lamp"]
    add_point_light(lx, ly + 15, 54.0, 198.0, (1.00, 0.68, 0.30), 0.82)
    dx_d, dy_d = anchors["door"]
    add_point_light(dx_d - 24, dy_d + 12, 33.0, 69.0, (0.98, 0.66, 0.26), 0.38)

    lit = diff * light_rgb

    vol_fl = np.clip(1.0 - dist / 390.0, 0.0, 1.0) * (cone ** 1.35) * 0.16
    lit[:, :, 0] += vol_fl * 1.00
    lit[:, :, 1] += vol_fl * 0.72
    lit[:, :, 2] += vol_fl * 0.34

    mvx = xx - wx
    mvy = yy - wy
    mdist = np.sqrt(mvx * mvx + mvy * mvy) + 1e-5
    mcos = (mvx * 0.72 + mvy * 0.69) / mdist
    mbeam = np.clip((mcos - 0.88) / 0.10, 0.0, 1.0) * np.clip(1.0 - mdist / 255.0, 0.0, 1.0) * 0.12
    lit[:, :, 0] += mbeam * 0.62
    lit[:, :, 1] += mbeam * 0.82
    lit[:, :, 2] += mbeam * 1.00

    em_mask = buf_e[:, :, 3] == 255
    lit[em_mask] = buf_e[:, :, :3][em_mask].astype(np.float32) / 255.0

    for i in range(44):
        px_d = int(fl_x + 26 + (hash2(i, 3, 99) / 255.0) * 315)
        py_d = int(fl_y - 38 + (hash2(i, 7, 99) / 255.0) * 210)
        if 0 <= px_d < W and 0 <= py_d < H and vol_fl[py_d, px_d] > 0.03:
            lit[py_d, px_d] = np.clip(lit[py_d, px_d] + np.array([0.45, 0.36, 0.22]), 0.0, 1.0)

    vnx = (xx - W * 0.5) / (W * 0.60)
    vny = (yy - H * 0.5) / (H * 0.60)
    vig = np.clip(1.0 - (vnx * vnx + vny * vny) * 0.24, 0.58, 1.0)
    lit *= vig[:, :, None]

    out = np.zeros((H, W, 4), dtype=np.uint8)
    out[:, :, :3] = np.clip(lit * 255.0, 0, 255).astype(np.uint8)
    out[:, :, 3] = 255
    return out


def build_atlas_sheet(assets_root: Path) -> None:
    items = [
        ("tiles/tile_slab_a",           "Piso A"),
        ("tiles/tile_slab_b",           "Piso B"),
        ("tiles/tile_slab_cracked",     "Rachado"),
        ("tiles/tile_puddle",           "Poca"),
        ("tiles/tile_drain",            "Ralo"),
        ("tiles/tile_oil_stain",        "Oleo"),
        ("tiles/wall_nw_plaster",       "NW Reboco"),
        ("tiles/wall_nw_brick",         "NW Tijolo"),
        ("tiles/wall_nw_pipes",         "NW Canos"),
        ("tiles/wall_nw_window",        "NW Janela"),
        ("tiles/wall_nw_breaker",       "NW Disjuntor"),
        ("tiles/wall_ne_door",          "NE Porta"),
        ("props/prop_crate_wood",       "Caixote X"),
        ("props/prop_crate_stack",      "Pilha Caixas"),
        ("props/prop_shelf_industrial", "Estante 3N"),
        ("props/prop_pillar_rebar",     "Pilar Vergalhao"),
        ("props/prop_barrel_upright",   "Tambor Pe"),
        ("props/prop_barrel_tipped",    "Tambor Tombado"),
        ("props/prop_locker_rusted",    "Armario"),
        ("props/prop_workbench_lamp",   "Bancada Luz"),
    ]
    cols = 5
    rows = math.ceil(len(items) / cols)
    cell_w, cell_h = 196, 236
    sheet = Image.new("RGBA", (cols * cell_w + 16, rows * cell_h + 16), (13, 18, 29, 255))
    draw = ImageDraw.Draw(sheet)

    for idx, (rel, label) in enumerate(items):
        r, col_i = divmod(idx, cols)
        x0 = 8 + col_i * cell_w
        y0 = 8 + r * cell_h
        draw.rectangle([x0 + 2, y0 + 2, x0 + cell_w - 4, y0 + cell_h - 4], fill=(20, 26, 39, 255), outline=(46, 58, 78, 255))
        im = Image.open(assets_root / f"{rel}.png").convert("RGBA")
        px = x0 + (cell_w - im.width) // 2
        py = y0 + (cell_h - 18 - im.height) // 2
        sheet.alpha_composite(im, (px, py))
        draw.text((x0 + 8, y0 + cell_h - 16), f"{label} ({im.width}x{im.height})", fill=(198, 212, 232, 255))

    sheet.save(assets_root / "tileset_atlas_sheet.png")


def build_protagonist_showcase(assets_root: Path) -> None:
    p_diff = assets_root / "sprites/player_iso.png"
    p_norm = assets_root / "sprites/player_iso_n.png"
    if not p_diff.exists() or not p_norm.exists():
        return
    im_d = Image.open(p_diff).convert("RGBA")
    im_n = Image.open(p_norm).convert("RGBA")
    cw = im_d.width // 8
    ch = im_d.height // 4
    cards = [
        ("Idle Frente (142px)",  0, 2, False),
        ("Passo F #1 *",         1, 0, False),
        ("Meio F #3",            3, 0, False),
        ("Passo F #5 *",         5, 0, False),
        ("Idle Costas (142px)",  0, 3, False),
        ("Passo C #1 *",         1, 1, False),
        ("Passo C #5 *",         5, 1, False),
        ("Normal Map 2.5D",      0, 2, True),
    ]
    cols, rows = 4, 2
    box_w, box_h = 264, 280
    sheet = Image.new("RGBA", (cols * box_w + 16, rows * box_h + 16), (11, 15, 25, 255))
    draw = ImageDraw.Draw(sheet)
    for idx, (label, col_i, row_i, use_n) in enumerate(cards):
        r, c_idx = divmod(idx, cols)
        x0 = 8 + c_idx * box_w
        y0 = 8 + r * box_h
        draw.rectangle([x0 + 2, y0 + 2, x0 + box_w - 4, y0 + box_h - 4], fill=(18, 24, 37, 255), outline=(48, 62, 84, 255))
        src = im_n if use_n else im_d
        crop = src.crop((col_i * cw, row_i * ch, (col_i + 1) * cw, (row_i + 1) * ch))
        zoomed = crop.resize((240, 240), Image.Resampling.NEAREST)
        sheet.alpha_composite(zoomed, (x0 + (box_w - 240) // 2, y0 + 8))
        draw.text((x0 + 10, y0 + box_h - 18), label, fill=(214, 224, 240, 255))
    sheet.save(assets_root / "protagonist_showcase_sheet.png")


def audit_assets(assets_root: Path) -> Dict[str, int]:
    pngs = sorted(list((assets_root / "tiles").glob("*.png")) + list((assets_root / "props").glob("*.png")))
    semi_total = 0
    black_total = 0
    mask_mismatch = 0
    pairs = 0
    for p in pngs:
        arr = np.array(Image.open(p).convert("RGBA"))
        a = arr[:, :, 3]
        semi_total += int(np.sum((a > 0) & (a < 255)))
        if not p.name.endswith("_n.png") and not p.name.endswith("_emit.png"):
            fg = arr[a == 255][:, :3]
            if len(fg) > 0:
                black_total += int(np.sum((fg[:, 0] == 0) & (fg[:, 1] == 0) & (fg[:, 2] == 0)))
            np_ = p.with_name(p.stem + "_n.png")
            if np_.exists():
                pairs += 1
                narr = np.array(Image.open(np_).convert("RGBA"))
                if not np.array_equal(a == 255, narr[:, :, 3] == 255):
                    mask_mismatch += 1
    if semi_total or black_total or mask_mismatch:
        raise RuntimeError(f"Auditoria falhou: semi={semi_total}, black={black_total}, mask_mismatch={mask_mismatch}")
    return {"total_pngs": len(pngs), "diffuse_normal_pairs": pairs, "semi_alpha": semi_total, "pure_black": black_total, "mask_mismatch": mask_mismatch}


def main() -> None:
    repo_root = Path(__file__).resolve().parent.parent
    assets_root = repo_root / "preview/assets"
    tiles_dir = assets_root / "tiles"
    props_dir = assets_root / "props"
    tiles_dir.mkdir(parents=True, exist_ok=True)
    props_dir.mkdir(parents=True, exist_ok=True)

    for old in tiles_dir.glob("wall_cut_*.png"):
        old.unlink()

    # Floor tiles Hi-Bit HD 144x72
    make_floor_base(13, "a").save(tiles_dir, "tile_slab_a")
    make_floor_base(29, "b").save(tiles_dir, "tile_slab_b")
    make_floor_cracked().save(tiles_dir, "tile_slab_cracked")
    make_floor_puddle().save(tiles_dir, "tile_puddle")
    make_floor_drain().save(tiles_dir, "tile_drain")
    make_floor_oil_stain().save(tiles_dir, "tile_oil_stain")

    # Walls Hi-Bit HD 144x216
    make_wall_base("nw", 17).save(tiles_dir, "wall_nw_plaster")
    make_wall_brick("nw").save(tiles_dir, "wall_nw_brick")
    make_wall_pipes("nw").save(tiles_dir, "wall_nw_pipes")
    make_wall_nw_window().save(tiles_dir, "wall_nw_window", save_emit=True)
    make_wall_nw_breaker().save(tiles_dir, "wall_nw_breaker", save_emit=True)

    make_wall_base("ne", 37).save(tiles_dir, "wall_ne_plaster")
    make_wall_brick("ne").save(tiles_dir, "wall_ne_brick")
    make_wall_pipes("ne").save(tiles_dir, "wall_ne_pipes")
    make_wall_ne_door().save(tiles_dir, "wall_ne_door", save_emit=True)

    # Props Hi-Bit HD 3D
    make_prop_crate_wood(False).save(props_dir, "prop_crate_wood")
    make_prop_crate_wood(True).save(props_dir, "prop_crate_stack")
    make_prop_pillar_rebar().save(props_dir, "prop_pillar_rebar")
    make_prop_shelf_industrial().save(props_dir, "prop_shelf_industrial")
    make_prop_barrel_upright().save(props_dir, "prop_barrel_upright")
    make_prop_barrel_tipped().save(props_dir, "prop_barrel_tipped")
    make_prop_locker_rusted().save(props_dir, "prop_locker_rusted")
    make_prop_workbench_lamp().save(props_dir, "prop_workbench_lamp", save_emit=True)

    stats = audit_assets(assets_root)
    build_atlas_sheet(assets_root)
    build_protagonist_showcase(assets_root)

    bg_d, bg_n, fg_d, fg_n, full_d, full_n, full_e, anchors = compose_scene_layers(assets_root)
    Image.fromarray(bg_d, "RGBA").save(assets_root / "diorama_bg_diff.png")
    Image.fromarray(bg_n, "RGBA").save(assets_root / "diorama_bg_norm.png")
    Image.fromarray(fg_d, "RGBA").save(assets_root / "diorama_fg_diff.png")
    Image.fromarray(fg_n, "RGBA").save(assets_root / "diorama_fg_norm.png")
    Image.fromarray(full_d, "RGBA").save(assets_root / "diorama_fullbright.png")
    Image.fromarray(full_n, "RGBA").save(assets_root / "diorama_normals.png")
    Image.fromarray(full_e, "RGBA").save(assets_root / "diorama_emissive.png")
    lit = shade_diorama_25d(full_d, full_n, full_e, anchors)
    Image.fromarray(lit, "RGBA").save(assets_root / "diorama_dark_flashlight.png")

    pal_meta = {
        "version": "3.0.0-hibit-hd",
        "style": "Hi-Bit HD Pixel Art (960x540 — Eastward x Enigma do Medo x Resident Evil)",
        "resolution": [SCENE_W, SCENE_H],
        "tile_iso_size": [TILE_W, TILE_H],
        "protagonist_cell_size": [160, 160],
        "camera_framing": "full-bleed close-up (zero vazio preto ao redor do deposito)",
        "lighting_mood": "Escuridao densa nitida + cone marcado de lanterna quente + pontos de luz raros",
        "anchors": anchors,
        "audit": stats,
        "palette": [
            {"name": k, "rgb": list(v), "hex": "#{:02x}{:02x}{:02x}".format(*v)}
            for k, v in PAL.items()
        ],
    }
    (assets_root / "warehouse_palette.json").write_text(json.dumps(pal_meta, indent=2, ensure_ascii=False), encoding="utf-8")

    print(f"[build_warehouse_art_v2] HI-BIT HD 960x540 (144x72) OK -> {stats}")
    print(f"[build_warehouse_art_v2] Anchors: {anchors}")


if __name__ == "__main__":
    main()
