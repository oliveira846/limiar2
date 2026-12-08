#!/usr/bin/env python3
"""
Pipeline de Direcao de Arte V2.1 (HI-BIT NITIDO) — Deposito Industrial Sombrio (Limiar 2)
Padrao Hi-Bit Pixel Art (Eastward x Enigma do Medo x Resident Evil)

Escala Hi-Bit de Alta Nitidez (aprovada pelo criador):
  - Viewport nativo: 640x360 (16:9 pixel-perfect, enquadramento proximo preenchendo 100% da tela!)
  - Tiles isometricos 2:1: 96x48 px (1.5x mais detalhe por laje!)
  - Paredes industriais NW/NE: 96x144 px (altura util 94 px — janela gradeada, disjuntor LED, porta rebitada, tijolos e canos super nitidos!)
  - Protagonista: 96x96 px (86 px util, 24 cores curadas Aseprite + Normal Map 2.5D)
  - Props 3D isometricos Hi-Bit com arestas chanfradas, pregos, travas em X, vergalhoes e sel-out nitido!
  - Iluminacao 2.5D limpa e contrastada: escuridao densa indigo-ardosia (sem lama cinza),
    cone nitido de lanterna quente + luar frio na janela NW + LED vermelho + luminaria ambar.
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
    # Contornos seletivos (sel-out) e frestas profundas
    "OUT_INDIGO":   ( 14,  19,  32),
    "OUT_SAGE":     ( 20,  29,  34),
    "OUT_WARM":     ( 36,  22,  20),
    # Concreto desgastado do piso (frio -> neutro -> chanfro claro)
    "CONC_0":       ( 24,  31,  44),
    "CONC_1":       ( 42,  52,  66),
    "CONC_2":       ( 62,  74,  90),
    "CONC_3":       ( 88, 102, 118),
    "CONC_4":       (122, 136, 150),
    # Reboco verde-salvia descascando das paredes
    "WALL_0":       ( 28,  38,  42),
    "WALL_1":       ( 48,  63,  64),
    "WALL_2":       ( 72,  90,  86),
    "WALL_3":       ( 98, 116, 108),
    "WALL_4":       (126, 142, 132),
    # Tijolo ceramico exposto + argamassa
    "MORTAR":       ( 40,  43,  48),
    "BRICK_0":      ( 72,  43,  38),
    "BRICK_1":      (110,  62,  46),
    "BRICK_2":      (144,  84,  58),
    # Aco industrial / canos / porta / estante
    "STEEL_0":      ( 30,  38,  50),
    "STEEL_1":      ( 54,  67,  82),
    "STEEL_2":      ( 86, 102, 118),
    "STEEL_3":      (128, 146, 162),
    # Ferrugem organica
    "RUST_0":       ( 74,  38,  28),
    "RUST_1":       (120,  60,  34),
    "RUST_2":       (164,  90,  48),
    # Madeira de caixotes + papelao
    "WOOD_0":       ( 54,  36,  26),
    "WOOD_1":       ( 90,  62,  40),
    "WOOD_2":       (128,  88,  54),
    "WOOD_3":       (168, 122,  76),
    "CARD_0":       ( 86,  65,  46),
    "CARD_1":       (120,  94,  66),
    "CARD_2":       (156, 124,  88),
    # Poca umida / oleo / tambor petroleo
    "WATER_0":      ( 14,  22,  36),
    "WATER_1":      ( 32,  50,  74),
    "WATER_2":      ( 78, 108, 138),
    "DRUM_0":       ( 26,  46,  54),
    "DRUM_1":       ( 46,  76,  84),
    "DRUM_2":       ( 74, 112, 118),
    # Acentos de suprimentos (latas, cadeado, papel)
    "CAN_OLIVE":    ( 88, 108,  72),
    "CAN_RED":      (156,  56,  54),
    "BRASS":        (206, 162,  70),
    "PAPER":        (192, 188, 172),
    # Pontos raros de luz emissiva (unshaded na escuridao)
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
# 2. TILES DE PISO ISOMETRICOS HI-BIT 96x48 (Chanfros super nitidos!)
# ==============================================================================
TILE_W = 96
TILE_H = 48


def in_iso_diamond(x: int, y: int, cx: float = 47.5, cy: float = 23.5, rx: float = 47.5, ry: float = 23.5) -> bool:
    return (abs(x - cx) / rx + abs(y - cy) / ry) <= 1.012


def make_floor_base(seed: int, variant: str = "a") -> PixelCanvas:
    c = PixelCanvas(TILE_W, TILE_H)
    for y in range(TILE_H):
        for x in range(TILE_W):
            if not in_iso_diamond(x, y):
                continue
            dx = x - 47.5
            dy = y - 23.5
            dist_edge = 1.0 - (abs(dx) / 47.5 + abs(dy) / 23.5)

            # Junta de dilatacao profunda e super nitida (1-2px) + chanfro luminoso
            if dist_edge < 0.036:
                c.px(x, y, "OUT_INDIGO", (0.0, 0.0, 1.0))
                continue
            if dist_edge < 0.078:
                if dy < 0:
                    c.px(x, y, "CONC_4" if dx < 0 else "CONC_3", (-0.28, -0.34, 0.90))
                else:
                    c.px(x, y, "CONC_0", (0.28, 0.34, 0.90))
                continue

            # Superficie limpa de concreto com desgaste amplo e suave (zero ruido borrado!)
            nv = smooth_noise(x / 18.0, y / 9.5, seed) * 0.78 + smooth_noise(x / 8.5, y / 4.5, seed + 19) * 0.22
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

    # Micro lasca / junta transversal nitida (assinatura artesanal Eastward)
    if variant == "a":
        for i in range(8):
            c.px(32 + i * 2, 19 + i // 2, "CONC_1", (0.14, 0.18, 0.97))
            c.px(33 + i * 2, 18 + i // 2, "CONC_3", (-0.14, -0.18, 0.97))
    else:
        for px0, py0 in [(38, 22), (39, 22), (56, 26), (57, 26)]:
            c.px(px0, py0, "CONC_0", (0.12, 0.18, 0.97))
            c.px(px0, py0 - 1, "CONC_3", (-0.12, -0.18, 0.97))
    return c


def make_floor_cracked() -> PixelCanvas:
    c = make_floor_base(33, "a")
    paths = [
        [(20, 23), (28, 21), (36, 24), (47, 22), (57, 25), (67, 23), (75, 26)],
        [(47, 22), (52, 17), (58, 14), (64, 14)],
        [(36, 24), (31, 29), (28, 32)],
    ]
    for path in paths:
        for i in range(len(path) - 1):
            x0, y0 = path[i]
            x1, y1 = path[i + 1]
            c.line(x0, y0 - 1, x1, y1 - 1, "CONC_4", (-0.24, -0.46, 0.85))
            c.line(x0, y0, x1, y1, "OUT_INDIGO", (0.22, 0.44, 0.87))
            if in_iso_diamond(x0, y0 + 1) and in_iso_diamond(x1, y1 + 1):
                c.line(x0, y0 + 1, x1, y1 + 1, "CONC_0", (0.14, 0.28, 0.95))
    # Pequenos fragmentos lascados junto a bifurcacao
    for lx, ly in [(44, 21), (46, 24), (50, 24)]:
        c.rect(lx, ly, lx + 1, ly, "CONC_0", (0.15, 0.22, 0.96))
    return c


def make_floor_puddle() -> PixelCanvas:
    c = make_floor_base(51, "b")
    for y in range(TILE_H):
        for x in range(TILE_W):
            if not in_iso_diamond(x, y):
                continue
            d1 = ((x - 45.0) / 23.0) ** 2 + ((y - 24.0) / 10.5) ** 2
            d2 = ((x - 63.0) / 13.0) ** 2 + ((y - 21.5) / 6.2) ** 2
            d3 = ((x - 29.0) / 10.0) ** 2 + ((y - 27.0) / 5.0) ** 2
            d = min(d1, d2, d3)
            if 0.95 <= d < 1.18:
                c.px(x, y, "CONC_1", (0.0, 0.0, 1.0))
            elif d < 0.95:
                if d > 0.82 and y < 26:
                    c.px(x, y, "WATER_2", (0.0, -0.06, 0.998))
                elif d > 0.64:
                    c.px(x, y, "WATER_1", (0.0, 0.0, 1.0))
                else:
                    c.px(x, y, "WATER_0", (0.0, 0.0, 1.0))
    # Reflexos nitidos horizontais na lamina d'agua
    c.line(35, 20, 48, 20, "WATER_2", (0.0, -0.08, 0.996))
    c.line(38, 22, 44, 22, "WATER_1", (0.0, -0.04, 0.999))
    c.line(55, 21, 64, 21, "WATER_2", (0.0, -0.08, 0.996))
    return c


def make_floor_drain() -> PixelCanvas:
    c = make_floor_base(77, "a")
    for y in range(11, 37):
        for x in range(26, 70):
            rx = abs(x - 47.5) / 18.0
            ry = abs(y - 23.5) / 9.0
            d = rx + ry
            if 0.92 <= d <= 1.12:
                col = "STEEL_3" if y < 24 else "STEEL_0"
                c.px(x, y, col, (-0.25, -0.25, 0.93) if y < 24 else (0.25, 0.25, 0.93))
            elif d < 0.92:
                diag = (x + 2 * y) % 6
                if diag in (0, 1):
                    col = "RUST_1" if (x + y) % 11 == 0 else ("STEEL_2" if diag == 0 else "STEEL_1")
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
            d1 = ((x - 48.0) / 19.0) ** 2 + ((y - 24.0) / 8.5) ** 2
            d2 = ((x - 36.0) / 11.5) ** 2 + ((y - 21.0) / 5.5) ** 2
            d = min(d1, d2)
            if d < 0.86:
                col = "WATER_2" if (0.76 < d < 0.86 and y < 24) else ("OUT_INDIGO" if d < 0.54 else "WATER_0")
                c.px(x, y, col, (0.0, 0.0, 1.0))
            elif d < 1.08:
                c.px(x, y, "CONC_1", (0.0, 0.0, 1.0))
    return c


# ==============================================================================
# 3. PAREDES INDUSTRIAIS HI-BIT 96x144 (pivo em (48, 120), wall_h = 92 px!)
# ==============================================================================
WALL_W = 96
WALL_H_IMG = 144
WALL_PIVOT_Y = 120
WALL_HEIGHT = 92


def wall_y_bottom(x: int, side: str) -> float:
    # NW: de (0, 120) ate (48, 96)  |  NE: de (48, 96) ate (96, 120)
    if side == "nw":
        return 120.0 - x * 0.5
    return 96.0 + (x - 48.0) * 0.5


def make_wall_base(side: str, seed: int) -> PixelCanvas:
    c = PixelCanvas(WALL_W, WALL_H_IMG)
    n_face = N_NW if side == "nw" else N_NE
    x_start, x_end = (0, 48) if side == "nw" else (48, 96)
    thick = 9

    for x in range(x_start, x_end):
        yb = int(round(wall_y_bottom(x, side)))
        yt = yb - WALL_HEIGHT

        for y in range(yt, yb + 1):
            rel_h = (yb - y) / float(WALL_HEIGHT)
            nv = smooth_noise(x / 16.0, (yb - y) / 14.0, seed) * 0.78 + smooth_noise(x / 7.0, (yb - y) / 8.0, seed + 13) * 0.22
            if y >= yb - 1:
                col = "OUT_INDIGO"
            elif rel_h < 0.13:
                # Rodape de concreto/umidade bem definido com linha de transicao limpa
                col = "WALL_0" if rel_h < 0.09 else "WALL_1"
            elif rel_h > 0.95:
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
                # Escorrido vertical sutil de ferrugem/umidade
                streak = smooth_noise(x / 3.0, 0.0, seed + 31)
                if streak < 0.16 and rel_h < 0.44 and bayer2(x, y) < 2:
                    col = "WALL_0" if side == "ne" else "WALL_1"
            c.px(x, y, col, n_face)

        # Tampa arquitetonica espessa da parede
        for ty in range(yt - thick, yt):
            if ty == yt - thick:
                c.px(x, ty, "OUT_INDIGO", N_TOP)
            elif ty == yt - 1:
                c.px(x, ty, "WALL_4" if side == "nw" else "WALL_3", N_TOP)
            else:
                c.px(x, ty, "WALL_0", N_TOP)

    return c


def paint_brick_patch(c: PixelCanvas, side: str, cx: int, cy_rel: int, rx: int, ry: int, seed: int) -> None:
    n_face = N_NW if side == "nw" else N_NE
    x_min = 3 if side == "nw" else 51
    x_max = 45 if side == "nw" else 93
    for x in range(max(x_min, cx - rx - 3), min(x_max, cx + rx + 3)):
        yb = int(round(wall_y_bottom(x, side)))
        yc = yb - cy_rel
        for dy in range(-ry - 3, ry + 4):
            y = yc + dy
            ang_n = (smooth_noise(x / 4.5, y / 4.5, seed) - 0.5) * 0.55
            d = ((x - cx) / float(rx)) ** 2 + (dy / float(ry)) ** 2 + ang_n
            if d < 0.86:
                local_y = int(round(yb - y))
                row = local_y // 5
                brick_u = (x + (row % 2) * 4) % 8
                in_mortar = (local_y % 5 == 0) or (brick_u == 0)
                if in_mortar:
                    c.px(x, y, "MORTAR", (n_face[0] * 0.7, n_face[1] + 0.25, 0.78))
                else:
                    bh = hash2(x // 7, row, seed + 9)
                    col = "BRICK_1"
                    if bh < 75:
                        col = "BRICK_0"
                    elif bh > 175 and side == "nw":
                        col = "BRICK_2"
                    nb = (n_face[0], n_face[1] - 0.16 if (local_y % 5 == 4) else n_face[1], n_face[2])
                    c.px(x, y, col, nb)
            elif d < 1.06:
                col = "WALL_4" if dy > 0 else "OUT_SAGE"
                c.px(x, y, col, n_face)


def make_wall_brick(side: str) -> PixelCanvas:
    c = make_wall_base(side, 11 if side == "nw" else 23)
    cx = 24 if side == "nw" else 72
    paint_brick_patch(c, side, cx, 32, 12, 13, 41 if side == "nw" else 67)
    paint_brick_patch(c, side, cx + (8 if side == "nw" else -9), 66, 8, 8, 83)
    return c


def make_wall_pipes(side: str) -> PixelCanvas:
    c = make_wall_base(side, 31 if side == "nw" else 47)
    n_face = N_NW if side == "nw" else N_NE
    pipe_xs = [14, 26] if side == "nw" else [64, 76]
    for idx, px0 in enumerate(pipe_xs):
        yb = int(round(wall_y_bottom(px0, side)))
        yt = yb - (WALL_HEIGHT - 3)
        # Sombra projetada nitida
        for y in range(yt, yb):
            c.px(px0 + 5, y, "OUT_INDIGO", n_face)
            c.px(px0 + 6, y, "WALL_0", n_face)
        # Corpo cilindrico de 5px com destaque especular nitido + abracadeiras!
        for y in range(yt, yb):
            is_collar = (y - yt) in (18, 19, 50, 51, 76, 77)
            rusty = smooth_noise(px0 / 3.0, y / 7.0, 19 + idx) < 0.34
            if is_collar:
                for ox in range(-1, 6):
                    col = "OUT_INDIGO" if ox in (-1, 5) else ("RUST_2" if ox in (1, 2) else "STEEL_0")
                    c.px(px0 + ox, y, col, (0.0, 0.2, 0.95))
            else:
                c.px(px0,     y, "OUT_INDIGO", (-0.65, 0.20, 0.73))
                c.px(px0 + 1, y, "RUST_1" if rusty else "STEEL_1", (-0.35, 0.20, 0.91))
                c.px(px0 + 2, y, "RUST_2" if rusty else "STEEL_3", ( 0.00, 0.20, 0.98))
                c.px(px0 + 3, y, "RUST_0" if rusty else "STEEL_1", ( 0.40, 0.20, 0.89))
                c.px(px0 + 4, y, "OUT_INDIGO", ( 0.65, 0.20, 0.73))
    return c


def make_wall_nw_window() -> PixelCanvas:
    """Janela alta gradeada Hi-Bit com moldura chanfrada, grades grossas e luar frio cristalino."""
    c = make_wall_base("nw", 59)
    for x in range(6, 43):
        yb = int(round(wall_y_bottom(x, "nw")))
        win_bot = yb - 36
        win_top = yb - 72
        for y in range(win_top - 3, win_bot + 4):
            if x in (6, 42) or y in (win_top - 3, win_bot + 3):
                c.px(x, y, "OUT_INDIGO", N_NW)
            elif x in (7, 8) or y in (win_top - 2, win_top - 1):
                c.px(x, y, "STEEL_0", (-0.25, 0.45, 0.86))
            elif x in (40, 41) or y in (win_bot + 1, win_bot + 2):
                # Peitoril iluminado pelo luar frio
                c.px(x, y, "WALL_4" if y == win_bot + 1 else "STEEL_2", (0.0, -0.35, 0.93))
            else:
                # Grades de ferro de 2px + travessa horizontal!
                is_vbar = ((x - 9) % 6) in (0, 1)
                is_hbar = abs(y - (win_top + win_bot) // 2) <= 1
                if is_vbar or is_hbar:
                    col = "STEEL_1" if ((x - 9) % 6 == 0 or y == (win_top + win_bot) // 2 - 1) else "OUT_INDIGO"
                    c.px(x, y, col, N_NW)
                else:
                    bright = (y < (win_top + win_bot) // 2 + 4) or (x < 26)
                    col = "MOON_HI" if bright else "MOON_LO"
                    c.px(x, y, col, N_NW)
                    c.emit_px(x, y, col)
    # Escorridos sutis de ferrugem/umidade sob o peitoril
    for sx in (11, 22, 34):
        yb = int(round(wall_y_bottom(sx, "nw")))
        for dy in range(18, 34):
            if bayer2(sx, yb - dy) < 2:
                c.px(sx, yb - dy, "RUST_0" if dy > 29 else "WALL_0", N_NW)
    return c


def make_wall_nw_breaker() -> PixelCanvas:
    """Caixa eletrica industrial Hi-Bit com conduites duplos, disjuntores e LED vermelho vivo."""
    c = make_wall_base("nw", 73)
    # Conduites duplos acima e abaixo
    for cx in (20, 27):
        yb = int(round(wall_y_bottom(cx, "nw")))
        for y in range(yb - 90, yb - 4):
            c.px(cx, y, "OUT_INDIGO", N_NW)
            c.px(cx + 1, y, "STEEL_2", N_NW)
            c.px(cx + 2, y, "RUST_0", N_NW)
    # Caixa de aco com profundidade lateral esquerda
    for x in range(13, 36):
        yb = int(round(wall_y_bottom(x, "nw")))
        bt = yb - 62
        bb = yb - 28
        for y in range(bt, bb + 1):
            if x in (13, 35) or y in (bt, bb):
                c.px(x, y, "OUT_INDIGO", N_NW)
            elif x in (14, 15):
                # Lateral esquerda em sombra para volume 3D!
                c.px(x, y, "STEEL_0", N_LEFT)
            elif x == 16 or y == bt + 1:
                c.px(x, y, "STEEL_3", (0.2, -0.3, 0.93))
            else:
                rusty = (y > bb - 8 and smooth_noise(x / 4.0, y / 4.0, 77) < 0.42)
                c.px(x, y, "RUST_1" if rusty else "STEEL_2", N_NW)
    # Chaves disjuntoras nitidas
    for x in (19, 20, 21, 25, 26, 27):
        yb = int(round(wall_y_bottom(x, "nw")))
        for y in range(yb - 46, yb - 36):
            c.px(x, y, "OUT_INDIGO" if x in (19, 25) else "STEEL_0", N_NW)
            if y == yb - 41:
                c.px(x, y, "STEEL_3", N_NW)
    # LED vermelho vivo de emergencia (3x3 emissivo com nucleo brilhante!)
    yb_led = int(round(wall_y_bottom(30, "nw")))
    for lx in (29, 30, 31):
        for ly in (yb_led - 55, yb_led - 54, yb_led - 53):
            col = "LED_RED_HI" if (lx == 30 and ly == yb_led - 54) else "LED_RED_LO"
            c.px(lx, ly, col, N_NW)
            c.emit_px(lx, ly, col)
    return c


def make_wall_ne_door() -> PixelCanvas:
    """Porta industrial pesada de aco rebitado Hi-Bit com dobradicas, ferrolho, cadeado de latao e LED."""
    c = make_wall_base("ne", 89)
    for x in range(55, 90):
        yb = int(round(wall_y_bottom(x, "ne")))
        dt = yb - 70
        db = yb - 1
        for y in range(dt - 3, db + 1):
            is_outer = (x in (55, 89) or y == dt - 3)
            is_frame = (x in (56, 57, 58, 86, 87, 88) or y in (dt - 2, dt - 1, dt))
            if is_outer:
                c.px(x, y, "OUT_INDIGO", N_NE)
            elif is_frame:
                c.px(x, y, "STEEL_2" if x in (56, 57) or y == dt - 2 else "STEEL_0", N_NE)
            else:
                in_panel = (62 <= x <= 82) and (dt + 7 <= y <= db - 10)
                rust_low = (y > db - 15 and smooth_noise(x / 5.0, y / 5.0, 13) < 0.46)
                if rust_low:
                    c.px(x, y, "RUST_1" if (x + y) % 2 == 0 else "RUST_0", N_NE)
                elif in_panel and (x in (62, 82) or y in (dt + 7, db - 10)):
                    c.px(x, y, "OUT_INDIGO" if x == 62 or y == dt + 7 else "STEEL_2", N_NE)
                else:
                    c.px(x, y, "STEEL_1", N_NE)
    # Dobradicas industriais enferrujadas (esquerda)
    for hy_off in (18, 50):
        for x in range(57, 62):
            yb = int(round(wall_y_bottom(x, "ne")))
            for y in range(yb - hy_off - 5, yb - hy_off + 2):
                col = "OUT_INDIGO" if (x in (57, 61) or y in (yb - hy_off - 5, yb - hy_off + 1)) else ("RUST_2" if x == 59 else "RUST_1")
                c.px(x, y, col, N_NE)
    # Trava pesada + cadeado de latao super legivel (direita)
    yb_lk = int(round(wall_y_bottom(79, "ne")))
    for x in range(74, 85):
        for y in range(yb_lk - 38, yb_lk - 33):
            c.px(x, y, "OUT_INDIGO" if y in (yb_lk - 38, yb_lk - 34) else ("STEEL_3" if y == yb_lk - 37 else "STEEL_1"), N_NE)
    # Arco + corpo do cadeado de latao
    c.rect(77, yb_lk - 34, 81, yb_lk - 31, "STEEL_3", N_NE)
    c.rect(78, yb_lk - 33, 80, yb_lk - 31, "OUT_INDIGO", N_NE)
    for x in range(76, 83):
        for y in range(yb_lk - 30, yb_lk - 23):
            col = "OUT_WARM" if (x in (76, 82) or y in (yb_lk - 30, yb_lk - 24)) else ("BRASS" if x < 80 else "RUST_2")
            c.px(x, y, col, N_NE)
    c.px(79, yb_lk - 27, "OUT_INDIGO", N_NE)  # fechadura!
    # Painel leitor ao lado esquerdo da porta + LED ambar
    yb_rd = int(round(wall_y_bottom(51, "ne")))
    for x in (50, 51, 52, 53):
        for y in range(yb_rd - 44, yb_rd - 35):
            c.px(x, y, "OUT_INDIGO" if x in (50, 53) or y in (yb_rd - 44, yb_rd - 36) else "STEEL_1", N_NE)
    c.rect(51, yb_rd - 42, 52, yb_rd - 41, "LAMP_HI", N_NE)
    c.emit_px(51, yb_rd - 42, "LAMP_HI")
    c.emit_px(52, yb_rd - 42, "LAMP_LO")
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
            if abs(dx) / float(rx) + abs(dy) / float(ry) <= 1.018:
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
# 5. PROPS HI-BIT 3D ISOMETRICOS (1.5x mais detalhe — nivel Conceito-Alvo!)
# ==============================================================================
def make_prop_crate_wood(stacked: bool = False) -> PixelCanvas:
    w, h_img = (82, 98) if stacked else (68, 68)
    c = PixelCanvas(w, h_img)

    def paint_crate(cx: int, base_y: int, rx: int, bh: int, seed: int) -> None:
        def top_fn(x: int, y: int, dx: int, dy: int, rx_: int, ry_: int):
            edge = abs(dx) / float(rx_) + abs(dy) / float(ry_)
            if edge > 0.87:
                return ("WOOD_3" if dy < 0 else "WOOD_1", N_TOP)
            if edge > 0.81:
                return ("OUT_WARM", N_TOP)
            u = int(round((dx + 2 * dy) * 0.5))
            if u % 6 == 0:
                return ("WOOD_0", (0.0, 0.25, 0.96))
            nv = smooth_noise(x / 5.0, y / 3.0, seed)
            return ("WOOD_3" if nv > 0.68 else "WOOD_2", N_TOP)

        def left_fn(x: int, y: int, dx: int, k: int, rx_: int, bh_: int):
            frame = (dx <= -rx_ + 3) or (dx >= -2) or (k <= 3) or (k >= bh_ - 3)
            inner_edge = (dx == -rx_ + 4) or (dx == -3) or (k == 4) or (k == bh_ - 4)
            tx = (dx + rx_) / float(max(1, rx_))
            ty = k / float(max(1, bh_))
            in_x = (abs(tx - ty) < 0.13) or (abs((1.0 - tx) - ty) < 0.13)
            if frame:
                col = "WOOD_3" if (k <= 1 or dx >= -1) else "WOOD_2"
                if (dx in (-rx_ + 2, -3)) and (k in (2, bh_ - 3)):
                    col = "STEEL_0"  # pregos nitidos!
                return (col, N_LEFT)
            if inner_edge:
                return ("OUT_WARM", N_LEFT)
            if in_x:
                return ("WOOD_2", (-0.50, 0.25, 0.82))
            if k % 6 == 0:
                return ("OUT_WARM", (-0.64, 0.45, 0.62))
            return ("WOOD_1", N_LEFT)

        def right_fn(x: int, y: int, dx: int, k: int, rx_: int, bh_: int):
            frame = (dx >= rx_ - 3) or (dx <= 2) or (k <= 3) or (k >= bh_ - 3)
            inner_edge = (dx == rx_ - 4) or (dx == 3) or (k == 4) or (k == bh_ - 4)
            tx = dx / float(max(1, rx_))
            ty = k / float(max(1, bh_))
            in_x = (abs(tx - ty) < 0.13) or (abs((1.0 - tx) - ty) < 0.13)
            if frame:
                col = "WOOD_2" if k <= 1 else "WOOD_1"
                if (dx in (3, rx_ - 2)) and (k in (2, bh_ - 3)):
                    col = "STEEL_0"
                return (col, N_RIGHT)
            if inner_edge:
                return ("OUT_WARM", N_RIGHT)
            if in_x:
                return ("WOOD_1", (0.50, 0.25, 0.82))
            if k % 6 == 0:
                return ("OUT_WARM", (0.64, 0.45, 0.62))
            return ("WOOD_0", N_RIGHT)

        draw_iso_box(c, cx, base_y, rx, bh, top_fn, left_fn, right_fn)

    if not stacked:
        paint_crate(34, 59, 24, 26, 101)
    else:
        paint_crate(42, 88, 26, 28, 107)
        paint_crate(37, 56, 21, 22, 113)
    c.add_sel_out(warm=True)
    return c


def make_prop_pillar_rebar() -> PixelCanvas:
    """Pilar estrutural de concreto rachado Hi-Bit com 4 vergalhoes expostos no topo e fenda lateral."""
    c = PixelCanvas(60, 128)
    cx, base_y, rx, bh = 30, 118, 17, 78

    def top_fn(x: int, y: int, dx: int, dy: int, rx_: int, ry_: int):
        if dx > 7 and dy > 1:
            return ("CONC_1", N_TOP)
        return ("CONC_4" if dy < -2 else ("CONC_3" if dy < 2 else "CONC_2"), N_TOP)

    def left_fn(x: int, y: int, dx: int, k: int, rx_: int, bh_: int):
        # Fenda lateral profunda com vergalhao de ferro enferrujado visivel
        if -12 <= dx <= -5 and 35 <= k <= 54:
            if dx in (-9, -8):
                return ("RUST_2" if dx == -9 else "RUST_0", N_LEFT)
            return ("OUT_INDIGO" if (38 <= k <= 51 and -11 <= dx <= -6) else "CONC_0", N_LEFT)
        if k > bh_ - 10:
            return ("CONC_1", N_LEFT)
        if dx == -1:
            return ("CONC_4", (-0.28, 0.18, 0.94))
        nv = smooth_noise(x / 6.0, y / 7.0, 211)
        return ("CONC_3" if nv > 0.62 else "CONC_2", N_LEFT)

    def right_fn(x: int, y: int, dx: int, k: int, rx_: int, bh_: int):
        if k > bh_ - 10:
            return ("CONC_0", N_RIGHT)
        if dx == 1:
            return ("CONC_3", (0.28, 0.18, 0.94))
        nv = smooth_noise(x / 6.0, y / 7.0, 223)
        return ("CONC_2" if nv > 0.66 else "CONC_1", N_RIGHT)

    draw_iso_box(c, cx, base_y, rx, bh, top_fn, left_fn, right_fn)

    # 4 vergalhoes de ferro grossos e nitidos (2px largura) saindo do topo quebrado!
    for rx0, ry_base, rlen in [(21, 30, 16), (29, 27, 20), (37, 30, 15), (31, 34, 13)]:
        for i in range(rlen):
            col_l = "RUST_2" if i % 4 == 0 else "RUST_1"
            col_r = "OUT_INDIGO" if i % 3 == 0 else "RUST_0"
            c.px(rx0, ry_base - i, col_l, (-0.3, 0.0, 0.95))
            c.px(rx0 + 1, ry_base - i, col_r, (0.4, 0.0, 0.91))

    c.add_sel_out(warm=False)
    return c


def make_prop_shelf_industrial() -> PixelCanvas:
    """Estante metalica aberta de 3 niveis Hi-Bit com latas rotuladas e caixas de papelao."""
    c = PixelCanvas(96, 108)

    def draw_tier_plate(y_base: int) -> None:
        pts = [(14, y_base), (36, y_base + 11), (82, y_base - 12), (60, y_base - 23)]
        c.poly(pts, "STEEL_1", N_TOP)
        c.line(14, y_base, 36, y_base + 11, "STEEL_3", N_LEFT)
        c.line(36, y_base + 11, 82, y_base - 12, "STEEL_0", N_RIGHT)
        c.line(14, y_base + 1, 36, y_base + 12, "STEEL_0", N_LEFT)
        c.line(36, y_base + 12, 82, y_base - 11, "OUT_INDIGO", N_RIGHT)
        for rx, ry in [(30, y_base - 2), (52, y_base - 10), (66, y_base - 14)]:
            c.rect(rx, ry, rx + 3, ry + 1, "RUST_1", N_TOP)
            c.px(rx + 1, ry, "RUST_2", N_TOP)

    # Postes traseiros
    for px0, y_bot, y_top in [(60, 66, 12), (82, 77, 23)]:
        c.rect(px0, y_top, px0 + 2, y_bot, "STEEL_0", N_RIGHT)

    tiers = [82, 58, 34]
    for idx, ty in enumerate(tiers):
        draw_tier_plate(ty)
        if idx == 0:
            # Caixa de papelao aberta com suprimentos + caixa fechada
            draw_iso_box(
                c, 40, ty + 2, 11, 11,
                lambda x, y, dx, dy, r, ry: ("OUT_WARM" if abs(dx) < 6 and abs(dy) < 3 else "CARD_2", N_TOP),
                lambda x, y, dx, k, r, h: ("CARD_2" if k == 0 else "CARD_1", N_LEFT),
                lambda x, y, dx, k, r, h: ("CARD_0", N_RIGHT),
            )
            draw_iso_box(
                c, 63, ty - 10, 9, 9,
                lambda x, y, dx, dy, r, ry: ("CARD_2", N_TOP),
                lambda x, y, dx, k, r, h: ("CARD_1", N_LEFT),
                lambda x, y, dx, k, r, h: ("CARD_0", N_RIGHT),
            )
        elif idx == 1:
            for cx0, cy0, can_col in [(32, ty - 1, "CAN_OLIVE"), (41, ty - 6, "CAN_RED"), (51, ty - 11, "CAN_OLIVE"), (63, ty - 16, "BRASS")]:
                c.rect(cx0, cy0 - 8, cx0 + 5, cy0, can_col, N_LEFT)
                c.rect(cx0 + 1, cy0 - 6, cx0 + 4, cy0 - 4, "PAPER", N_LEFT)  # rotulo nitido!
                c.rect(cx0, cy0 - 9, cx0 + 5, cy0 - 9, "STEEL_3", N_TOP)
                c.line(cx0 + 5, cy0 - 8, cx0 + 5, cy0, "OUT_INDIGO", N_RIGHT)
        else:
            for cx0, cy0, can_col in [(29, ty - 1, "CAN_OLIVE"), (38, ty - 6, "STEEL_2")]:
                c.rect(cx0, cy0 - 8, cx0 + 5, cy0, can_col, N_LEFT)
                c.rect(cx0, cy0 - 9, cx0 + 5, cy0 - 9, "STEEL_3", N_TOP)
            draw_iso_box(
                c, 62, ty - 11, 10, 10,
                lambda x, y, dx, dy, r, ry: ("CARD_2", N_TOP),
                lambda x, y, dx, k, r, h: ("CARD_1", N_LEFT),
                lambda x, y, dx, k, r, h: ("CARD_0", N_RIGHT),
            )

    # Postes frontais
    for px0, y_bot, y_top in [(14, 92, 33), (36, 103, 44)]:
        for y in range(y_top, y_bot + 1):
            rusty = (y % 13 in (0, 1))
            c.px(px0, y, "RUST_2" if rusty else "STEEL_3", N_LEFT)
            c.px(px0 + 1, y, "RUST_1" if rusty else "STEEL_1", N_LEFT)
            c.px(px0 + 2, y, "OUT_INDIGO", N_RIGHT)

    c.add_sel_out(warm=False)
    return c


def make_prop_barrel_upright() -> PixelCanvas:
    """Tambor de oleo industrial em pe Hi-Bit com nervuras cilindricas, faixa limpa e Normal Map curvo."""
    c = PixelCanvas(52, 68)
    cx, top_y, bot_y, rx, ry = 26, 16, 54, 15, 7

    for y in range(top_y, bot_y + 1):
        is_rib = (y - top_y) in (10, 11, 24, 25)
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
                rusty = (y < top_y + 7 or y > bot_y - 9) and smooth_noise(x / 4.0, y / 4.0, 307) < 0.36
                if rusty:
                    col = "RUST_2" if t < 0.0 else "RUST_0"
                elif t < -0.35:
                    col = "DRUM_2"
                elif t < 0.35:
                    col = "DRUM_1"
                else:
                    col = "DRUM_0"
                if 16 <= (y - top_y) <= 20:
                    col = "BRASS" if t < -0.25 else ("CARD_1" if t < 0.35 else "RUST_0")
                ny = 0.18
            c.px(x, y, col, (nx, ny, nz))

    for dy in range(-ry, ry + 1):
        for dx in range(-rx, rx + 1):
            d = (dx / float(rx)) ** 2 + (dy / float(ry)) ** 2
            if d <= 1.02:
                col = "DRUM_2" if d > 0.76 else ("RUST_1" if (dx > 3 and dy < 0) else "DRUM_1")
                c.px(cx + dx, top_y + dy, col, N_TOP)
    c.rect(cx - 6, top_y - 2, cx - 3, top_y, "STEEL_3", N_TOP)
    c.add_sel_out(warm=False)
    return c


def make_prop_barrel_tipped() -> PixelCanvas:
    """Tambor tombado Hi-Bit com poca de oleo brilhante."""
    c = PixelCanvas(70, 52)
    for y in range(28, 49):
        for x in range(5, 36):
            d = ((x - 19.0) / 14.0) ** 2 + ((y - 39.0) / 7.2) ** 2
            if d < 1.0:
                col = "WATER_2" if (0.74 < d < 0.90 and y < 39) else ("OUT_INDIGO" if d < 0.6 else "WATER_0")
                c.px(x, y, col, N_FLOOR)
    for i in range(32):
        mx = 22 + i
        my = 32 - i * 0.42
        is_rib = i in (9, 10, 21, 22)
        for dv in range(-10, 11):
            y = int(round(my + dv))
            t = dv / 10.0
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
            if smooth_noise(mx / 4.5, y / 4.5, 331) < 0.28:
                col = "RUST_1" if t < 0.1 else "RUST_0"
            c.px(mx, y, col, (0.15, ny, nz))
    for dy in range(-10, 11):
        for dx in range(-6, 7):
            d = (dx / 6.0) ** 2 + (dy / 10.0) ** 2
            if d <= 1.02:
                c.px(22 + dx, 32 + dy, "DRUM_2" if d > 0.74 else "DRUM_0", N_LEFT)
    c.add_sel_out(warm=False)
    return c


def make_prop_locker_rusted() -> PixelCanvas:
    """Armario metalico industrial alto Hi-Bit com venezianas nitidas e ferrugem."""
    c = PixelCanvas(64, 112)

    def top_fn(x: int, y: int, dx: int, dy: int, rx_: int, ry_: int):
        return ("STEEL_3" if dy < -2 else ("STEEL_2" if dy < 2 else "STEEL_1"), N_TOP)

    def left_fn(x: int, y: int, dx: int, k: int, rx_: int, bh_: int):
        if k > bh_ - 14 and smooth_noise(x / 4.0, y / 4.0, 401) < 0.48:
            return ("RUST_1" if k % 2 == 0 else "RUST_0", N_LEFT)
        return ("STEEL_1" if dx < -3 else "STEEL_2", N_LEFT)

    def right_fn(x: int, y: int, dx: int, k: int, rx_: int, bh_: int):
        if dx == 9:
            return ("OUT_INDIGO", N_RIGHT)
        if 9 <= k <= 19 and k % 3 == 0 and (2 <= dx <= 7 or 11 <= dx <= 16):
            return ("OUT_INDIGO", (0.5, 0.5, 0.7))
        if 36 <= k <= 43 and dx in (6, 12):
            return ("STEEL_3", N_RIGHT)
        if k > bh_ - 12 and smooth_noise(x / 4.0, y / 4.0, 419) < 0.50:
            return ("RUST_1", N_RIGHT)
        return ("STEEL_2" if dx <= 2 else "STEEL_1", N_RIGHT)

    draw_iso_box(c, 32, 102, 18, 72, top_fn, left_fn, right_fn)
    c.add_sel_out(warm=False)
    return c


def make_prop_workbench_lamp() -> PixelCanvas:
    """Bancada industrial Hi-Bit com documentos e luminaria de mesa ambar."""
    c = PixelCanvas(94, 80)
    for lx, ly_bot in [(16, 65), (41, 77), (78, 59), (53, 47)]:
        c.rect(lx, ly_bot - 22, lx + 2, ly_bot, "STEEL_0", N_LEFT)
        c.line(lx, ly_bot - 22, lx, ly_bot, "STEEL_2", N_LEFT)
    pts = [(14, 43), (41, 56), (80, 37), (53, 24)]
    c.poly(pts, "WOOD_1", N_TOP)
    c.line(14, 43, 41, 56, "WOOD_3", N_LEFT)
    c.line(14, 44, 41, 57, "WOOD_1", N_LEFT)
    c.line(14, 45, 41, 58, "OUT_WARM", N_LEFT)
    c.line(41, 56, 80, 37, "WOOD_2", N_RIGHT)
    c.line(41, 57, 80, 38, "WOOD_0", N_RIGHT)
    c.line(41, 58, 80, 39, "OUT_WARM", N_RIGHT)
    # Prancheta / documento sobre a bancada
    c.poly([(35, 42), (46, 47), (56, 42), (45, 37)], "PAPER", N_TOP)
    c.line(40, 42, 49, 42, "CONC_1", N_TOP)
    c.line(42, 44, 48, 44, "CONC_2", N_TOP)
    # Luminaria industrial de mesa
    c.rect(59, 31, 65, 34, "STEEL_2", N_TOP)
    c.line(62, 31, 64, 19, "STEEL_3", N_LEFT)
    c.line(63, 31, 65, 19, "STEEL_1", N_RIGHT)
    c.line(64, 19, 57, 18, "STEEL_3", N_LEFT)
    c.poly([(53, 19), (60, 17), (62, 22), (52, 24)], "STEEL_1", N_TOP)
    c.line(53, 19, 60, 17, "STEEL_3", N_TOP)
    for bx in (54, 55, 56, 57, 58):
        col = "LAMP_HI" if bx in (55, 56, 57) else "LAMP_LO"
        c.px(bx, 24, col, N_FLOOR)
        c.emit_px(bx, 24, col)
    for bx in (55, 56, 57):
        c.px(bx, 25, "LAMP_LO", N_FLOOR)
        c.emit_px(bx, 25, "LAMP_LO")
    c.add_sel_out(warm=False)
    return c


# ==============================================================================
# 6. COMPOSITOR FULL-BLEED 640x360 (100% DA TELA PREENCHIDA — ZERO VAZIO PRETO!)
# ==============================================================================
MAP_COLS = 13
MAP_ROWS = 13
ORIGIN_X = 368
ORIGIN_Y = 30


def grid_to_iso(gx: float, gy: float) -> Tuple[int, int]:
    ix = ORIGIN_X + int(round((gx - gy) * 48.0))
    iy = ORIGIN_Y + int(round((gx + gy) * 24.0))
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
    """Compoe o deposito Hi-Bit 96x48 preenchendo 100% da tela 640x360 (BG + Protagonista 96x96 + FG)."""
    H, W = 360, 640
    bg_d = np.zeros((H, W, 4), dtype=np.uint8)
    bg_n = np.zeros((H, W, 4), dtype=np.uint8)
    bg_e = np.zeros((H, W, 4), dtype=np.uint8)
    fg_d = np.zeros((H, W, 4), dtype=np.uint8)
    fg_n = np.zeros((H, W, 4), dtype=np.uint8)
    fg_e = np.zeros((H, W, 4), dtype=np.uint8)

    # Fundo inicial de deteccao (sera 100% coberto por piso 13x13, paredes NW/NE e laje de corte do teto!)
    bg_d[:, :, :3] = (7, 11, 20)
    bg_d[:, :, 3] = 255
    bg_n[:, :, :3] = (128, 128, 255)
    bg_n[:, :, 3] = 255

    # Laje arquitetonica escura de corte do teto acima das paredes NW/NE (zero vazio morto nos cantos superiores)
    for y in range(H):
        for x in range(W):
            y_roof = ORIGIN_Y + abs(x - ORIGIN_X) * 0.5 - 88.0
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
            blit_rgba(bg_d, bg_n, bg_e, tile[0], tile[1], tile[2], ix, iy, -48, -24)

    # Paredes NW e NE estendidas (10 modulos cada) cobrindo 100% da borda esquerda e direita!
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
        blit_rgba(bg_d, bg_n, bg_e, w_a[0], w_a[1], w_a[2], ix, iy, -48, -120)
        if name == "wall_nw_window":
            anchors["window"] = (ix - 20, iy - 64)
        elif name == "wall_nw_breaker":
            anchors["breaker"] = (ix - 18, iy - 58)

    for gx, name in enumerate(ne_seq):
        ix, iy = grid_to_iso(gx + 0.5, 0.5)
        w_a = load_asset(f"tiles/{name}")
        blit_rgba(bg_d, bg_n, bg_e, w_a[0], w_a[1], w_a[2], ix, iy, -48, -120)
        if name == "wall_ne_door":
            anchors["door"] = (ix + 5, iy - 42)

    # Posicao heroica centro-esquerda da protagonista em piso aberto (silhueta 100% limpa!)
    px_i, py_i = grid_to_iso(2.92, 4.15)
    anchors["player_feet"] = (px_i, py_i)
    anchors["player"] = (px_i, py_i - 44)

    # Layout inspirado diretamente no warehouse_mood_concept (incluindo cantos inferiores)!
    prop_layout = [
        ("props/prop_shelf_industrial", 1.55, 1.30, -48, -90),   # Estante fundo
        ("props/prop_locker_rusted",    0.95, 1.95, -32, -100),  # Armario fundo esq
        ("props/prop_barrel_upright",   1.38, 3.85, -26, -54),   # Tambor em pe atras-esq
        ("props/prop_barrel_tipped",    1.85, 4.15, -35, -39),   # Tambor tombado ao lado
        ("props/prop_crate_stack",      1.15, 5.25, -41, -86),   # Pilha de caixotes esq
        ("props/prop_crate_wood",       0.80, 5.95, -34, -59),   # Caixote lateral esq
        ("props/prop_crate_wood",       1.45, 7.65, -34, -59),   # Caixote canto inferior esquerdo
        ("props/prop_workbench_lamp",   4.60, 2.35, -47, -64),   # Bancada c/ luminaria perto da porta NE
        ("props/prop_pillar_rebar",     4.75, 4.75, -30, -118),  # Pilar quebrado c/ vergalhoes em 1o plano dir!
        ("props/prop_crate_wood",       4.15, 5.45, -34, -59),   # Caixote ao pe do pilar
        ("props/prop_shelf_industrial", 6.10, 4.55, -48, -90),   # Estante 1o plano canto direito
        ("props/prop_crate_wood",       7.45, 5.85, -34, -59),   # Caixote canto inferior direito
    ]

    sorted_props = []
    for rel, gx, gy, ox, oy in prop_layout:
        ix, iy = grid_to_iso(gx, gy)
        # Sombra de contato ancorada sob a base real do prop (centro do losango, sem efeito flutuante!)
        if "crate" in rel:
            rx_s, ry_s, cy_off = 26, 12, -10
        elif "shelf" in rel or "workbench" in rel:
            rx_s, ry_s, cy_off = 30, 14, -12
        elif "pillar" in rel or "locker" in rel:
            rx_s, ry_s, cy_off = 21, 10, -8
        else:
            rx_s, ry_s, cy_off = 20, 9, -4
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
            anchors["lamp"] = (ix + 9, iy - 40)

    sorted_props.sort(key=lambda t: t[0])
    for iy, ix, d, n, e, ox, oy in sorted_props:
        if iy <= py_i:
            blit_rgba(bg_d, bg_n, bg_e, d, n, e, ix, iy, ox, oy)
        else:
            blit_rgba(fg_d, fg_n, fg_e, d, n, e, ix, iy, ox, oy)

    # Full composite com protagonista 96x96 (row 2 col 0 = idle_front)
    full_d = bg_d.copy()
    full_n = bg_n.copy()
    full_e = bg_e.copy()

    # Sombra eliptica sob as botas da protagonista
    for dy in range(-7, 8):
        for dx in range(-15, 16):
            if (dx / 15.0) ** 2 + (dy / 7.0) ** 2 <= 1.0:
                sx, sy = px_i + dx, py_i + dy
                if 0 <= sx < W and 0 <= sy < H:
                    full_d[sy, sx, :3] = (full_d[sy, sx, :3].astype(np.float32) * 0.46).astype(np.uint8)

    p_diff_path = assets_root / "sprites/player_iso.png"
    p_norm_path = assets_root / "sprites/player_iso_n.png"
    if p_diff_path.exists() and p_norm_path.exists():
        p_sheet = np.array(Image.open(p_diff_path).convert("RGBA"))
        p_nsheet = np.array(Image.open(p_norm_path).convert("RGBA"))
        cw = p_sheet.shape[1] // 8
        ch = p_sheet.shape[0] // 4
        pd = p_sheet[2 * ch:3 * ch, 0:cw]
        pn = p_nsheet[2 * ch:3 * ch, 0:cw]
        blit_rgba(full_d, full_n, full_e, pd, pn, None, px_i, py_i, -(cw // 2), -(ch - 5))

    # Aplica camada FG (pilar, caixote frontal e estante direita na frente da protagonista!)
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
    aim_target: Tuple[float, float] = (455.0, 298.0),
) -> np.ndarray:
    """Iluminacao 2.5D nitida e limpa (Enigma do Medo x RE x Eastward): escuridao limpa + cone marcado + pontos raros."""
    H, W = buf_d.shape[:2]
    diff = buf_d[:, :, :3].astype(np.float32) / 255.0
    nrm = buf_n[:, :, :3].astype(np.float32) / 255.0 * 2.0 - 1.0
    nrm = nrm / np.maximum(np.linalg.norm(nrm, axis=2, keepdims=True), 1e-5)

    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)

    # Ambiente azul-ardosia escuro mas NITIDO (preserva todas as silhuetas e detalhes sem virar lama)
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

    # Cone direcional NITIDO da lanterna quente saindo exatamente da lente na mao estendida (dx=+26, dy=-39 dos pes)!
    px_f, py_f = anchors["player_feet"]
    fl_x, fl_y = float(px_f + 26), float(py_f - 39)
    adx = aim_target[0] - fl_x
    ady = aim_target[1] - fl_y
    alen = math.hypot(adx, ady) + 1e-5
    ax, ay = adx / alen, ady / alen

    vx = xx - fl_x
    vy = yy - fl_y
    dist = np.sqrt(vx * vx + vy * vy) + 1e-5
    cos_a = (vx * ax + vy * ay) / dist
    # Borda do cone bem mais nitida (0.86..0.93) em vez de gradiente borrado!
    cone = np.clip((cos_a - 0.85) / 0.08, 0.0, 1.0) ** 1.15
    near_spill = np.clip(1.0 - dist / 88.0, 0.0, 1.0) ** 1.85 * 0.72
    cone_att = np.clip(1.0 - dist / 310.0, 0.0, 1.0) ** 1.15 * cone * 1.52

    d3 = np.sqrt(vx * vx + vy * vy + 58.0 * 58.0)
    ndotl_fl = np.clip((-nrm[:, :, 0] * vx - nrm[:, :, 1] * vy + nrm[:, :, 2] * 58.0) / d3, 0.22, 1.0)
    fl_total = (cone_att + near_spill) * (0.36 + 0.64 * ndotl_fl)
    light_rgb[:, :, 0] += fl_total * 1.08
    light_rgb[:, :, 1] += fl_total * 0.80
    light_rgb[:, :, 2] += fl_total * 0.44

    # Pontos raros de luz (luar frio janela NW, LED vermelho disjuntor, luminaria ambar, trava porta)
    wx, wy = anchors["window"]
    add_point_light(wx + 36, wy + 40, 62.0, 195.0, (0.50, 0.74, 1.00), 0.68)
    bx, by = anchors["breaker"]
    add_point_light(bx + 2, by + 2, 26.0, 68.0, (1.00, 0.18, 0.22), 0.78)
    lx, ly = anchors["lamp"]
    add_point_light(lx, ly + 10, 36.0, 132.0, (1.00, 0.68, 0.30), 0.82)
    dx_d, dy_d = anchors["door"]
    add_point_light(dx_d - 16, dy_d + 8, 22.0, 46.0, (0.98, 0.66, 0.26), 0.38)

    lit = diff * light_rgb

    # Feixe volumetrico limpo da lanterna + luar frio
    vol_fl = np.clip(1.0 - dist / 260.0, 0.0, 1.0) * (cone ** 1.35) * 0.16
    lit[:, :, 0] += vol_fl * 1.00
    lit[:, :, 1] += vol_fl * 0.72
    lit[:, :, 2] += vol_fl * 0.34

    mvx = xx - wx
    mvy = yy - wy
    mdist = np.sqrt(mvx * mvx + mvy * mvy) + 1e-5
    mcos = (mvx * 0.72 + mvy * 0.69) / mdist
    mbeam = np.clip((mcos - 0.88) / 0.10, 0.0, 1.0) * np.clip(1.0 - mdist / 170.0, 0.0, 1.0) * 0.12
    lit[:, :, 0] += mbeam * 0.62
    lit[:, :, 1] += mbeam * 0.82
    lit[:, :, 2] += mbeam * 1.00

    # Emissivos puros unshaded
    em_mask = buf_e[:, :, 3] == 255
    lit[em_mask] = buf_e[:, :, :3][em_mask].astype(np.float32) / 255.0

    # Poeira fina nos feixes
    for i in range(36):
        px_d = int(fl_x + 18 + (hash2(i, 3, 99) / 255.0) * 210)
        py_d = int(fl_y - 25 + (hash2(i, 7, 99) / 255.0) * 140)
        if 0 <= px_d < W and 0 <= py_d < H and vol_fl[py_d, px_d] > 0.03:
            lit[py_d, px_d] = np.clip(lit[py_d, px_d] + np.array([0.45, 0.36, 0.22]), 0.0, 1.0)

    # Vinheta discreta so nas bordas extremas (sem escurecer o centro!)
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
    cell_w, cell_h = 180, 166
    sheet = Image.new("RGBA", (cols * cell_w + 16, rows * cell_h + 16), (13, 18, 29, 255))
    draw = ImageDraw.Draw(sheet)

    for idx, (rel, label) in enumerate(items):
        r, col_i = divmod(idx, cols)
        x0 = 8 + col_i * cell_w
        y0 = 8 + r * cell_h
        draw.rectangle([x0 + 2, y0 + 2, x0 + cell_w - 4, y0 + cell_h - 4], fill=(20, 26, 39, 255), outline=(46, 58, 78, 255))
        im = Image.open(assets_root / f"{rel}.png").convert("RGBA")
        sc = 2 if (im.width * 2 <= cell_w - 14 and im.height * 2 <= cell_h - 26) else 1
        im_s = im.resize((im.width * sc, im.height * sc), Image.Resampling.NEAREST)
        px = x0 + (cell_w - im_s.width) // 2
        py = y0 + (cell_h - 18 - im_s.height) // 2
        sheet.alpha_composite(im_s, (px, py))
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
        ("Idle + Lanterna", 0, 2, False),
        ("Passo F #1 *",    1, 0, False),
        ("Meio F #3",       3, 0, False),
        ("Passo F #5 *",    5, 0, False),
        ("Idle Costas",     0, 3, False),
        ("Passo C #1 *",    1, 1, False),
        ("Mira Tatica",     4, 2, False),
        ("Normal Map 2.5D", 0, 2, True),
    ]
    cols, rows = 4, 2
    box_w, box_h = 216, 224
    sheet = Image.new("RGBA", (cols * box_w + 16, rows * box_h + 16), (11, 15, 25, 255))
    draw = ImageDraw.Draw(sheet)
    for idx, (label, col_i, row_i, use_n) in enumerate(cards):
        r, c_idx = divmod(idx, cols)
        x0 = 8 + c_idx * box_w
        y0 = 8 + r * box_h
        draw.rectangle([x0 + 2, y0 + 2, x0 + box_w - 4, y0 + box_h - 4], fill=(18, 24, 37, 255), outline=(48, 62, 84, 255))
        src = im_n if use_n else im_d
        crop = src.crop((col_i * cw, row_i * ch, (col_i + 1) * cw, (row_i + 1) * ch))
        zoomed = crop.resize((192, 192), Image.Resampling.NEAREST)
        sheet.alpha_composite(zoomed, (x0 + (box_w - 192) // 2, y0 + 8))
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

    # Remove muretas antigas wall_cut_* (no enquadramento full-bleed proximo, as lajes preenchem 100% da tela!)
    for old in tiles_dir.glob("wall_cut_*.png"):
        old.unlink()

    # Floor tiles Hi-Bit 96x48
    make_floor_base(13, "a").save(tiles_dir, "tile_slab_a")
    make_floor_base(29, "b").save(tiles_dir, "tile_slab_b")
    make_floor_cracked().save(tiles_dir, "tile_slab_cracked")
    make_floor_puddle().save(tiles_dir, "tile_puddle")
    make_floor_drain().save(tiles_dir, "tile_drain")
    make_floor_oil_stain().save(tiles_dir, "tile_oil_stain")

    # Walls Hi-Bit 96x144
    make_wall_base("nw", 17).save(tiles_dir, "wall_nw_plaster")
    make_wall_brick("nw").save(tiles_dir, "wall_nw_brick")
    make_wall_pipes("nw").save(tiles_dir, "wall_nw_pipes")
    make_wall_nw_window().save(tiles_dir, "wall_nw_window", save_emit=True)
    make_wall_nw_breaker().save(tiles_dir, "wall_nw_breaker", save_emit=True)

    make_wall_base("ne", 37).save(tiles_dir, "wall_ne_plaster")
    make_wall_brick("ne").save(tiles_dir, "wall_ne_brick")
    make_wall_pipes("ne").save(tiles_dir, "wall_ne_pipes")
    make_wall_ne_door().save(tiles_dir, "wall_ne_door", save_emit=True)

    # Props Hi-Bit 3D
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
        "version": "2.1.0-hibit-sharp",
        "style": "Hi-Bit Pixel Art Nitido (Eastward x Enigma do Medo x Resident Evil)",
        "resolution": [640, 360],
        "tile_iso_size": [TILE_W, TILE_H],
        "protagonist_cell_size": [96, 96],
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

    print(f"[build_warehouse_art_v2] HI-BIT 96x48 OK -> {stats}")
    print(f"[build_warehouse_art_v2] Anchors: {anchors}")


if __name__ == "__main__":
    main()
