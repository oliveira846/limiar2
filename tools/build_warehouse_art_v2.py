#!/usr/bin/env python3
"""
Pipeline de Direcao de Arte V2 — Deposito Industrial Sombrio (Limiar 2)
Padrão Hi-Bit Pixel Art (Eastward x Enigma do Medo x Resident Evil)

Gera:
  - Paleta mestre curada (sem #000000, sem ruido aleatorio, sel-out colorido)
  - Tiles de piso isometricos 64x32 + Normal Maps 2.5D (*_n.png)
  - Paredes industriais NW/NE 64x96 (reboco verde-salvia, tijolos expostos,
    canos enferrujados, janela gradeada com luar frio, caixa de disjuntores
    com LED vermelho de emergencia, porta metalica rebitada com cadeado) + overlays emissivos
  - Props isometricos 3D artesanais (caixotes com trava em X, pilha de caixotes,
    estante metalica 3 niveis com latas e caixas, pilar com vergalhoes expostos,
    tambores de oleo em pe e tombado, armario metalico, bancada com luminaria ambar)
  - Folha de inspecao (tileset_atlas_sheet.png) e 3 renders 640x360 reais
    (Escuridao + Lanterna 2.5D, Luz de Inspecao, Mapa de Normais) usando a
    protagonista real extraida de raw_videos/.
"""

from __future__ import annotations

import json
import math
from pathlib import Path
from typing import Dict, List, Optional, Tuple

import numpy as np
from PIL import Image, ImageDraw

# ==============================================================================
# 1. PALETA MESTRE UNIFICADA (Zero #000000 — Sombras frias indigo/ardosia)
# ==============================================================================
PAL: Dict[str, Tuple[int, int, int]] = {
    # Contornos seletivos (sel-out) e frestas profundas
    "OUT_INDIGO":   ( 15,  20,  32),
    "OUT_SAGE":     ( 21,  30,  34),
    "OUT_WARM":     ( 36,  23,  22),
    # Concreto desgastado do piso (frio -> neutro)
    "CONC_0":       ( 26,  33,  46),
    "CONC_1":       ( 43,  52,  66),
    "CONC_2":       ( 62,  73,  88),
    "CONC_3":       ( 86,  98, 112),
    "CONC_4":       (112, 124, 136),
    # Reboco verde-salvia descascando das paredes
    "WALL_0":       ( 28,  38,  41),
    "WALL_1":       ( 46,  60,  60),
    "WALL_2":       ( 68,  84,  80),
    "WALL_3":       ( 94, 110, 102),
    "WALL_4":       (118, 132, 122),
    # Tijolo ceramico exposto + argamassa
    "MORTAR":       ( 40,  43,  48),
    "BRICK_0":      ( 70,  42,  38),
    "BRICK_1":      (106,  60,  46),
    "BRICK_2":      (138,  80,  56),
    # Aco industrial / canos / porta / estante
    "STEEL_0":      ( 31,  39,  50),
    "STEEL_1":      ( 53,  65,  78),
    "STEEL_2":      ( 82,  96, 112),
    "STEEL_3":      (120, 136, 152),
    # Ferrugem organica
    "RUST_0":       ( 72,  37,  27),
    "RUST_1":       (116,  58,  34),
    "RUST_2":       (156,  86,  46),
    # Madeira de caixotes + papelao
    "WOOD_0":       ( 54,  37,  27),
    "WOOD_1":       ( 88,  60,  40),
    "WOOD_2":       (124,  86,  54),
    "WOOD_3":       (162, 118,  74),
    "CARD_0":       ( 84,  64,  46),
    "CARD_1":       (116,  90,  64),
    "CARD_2":       (148, 118,  84),
    # Poca umida / oleo / tambor petroleo
    "WATER_0":      ( 16,  24,  38),
    "WATER_1":      ( 32,  48,  70),
    "WATER_2":      ( 72,  98, 126),
    "DRUM_0":       ( 26,  45,  52),
    "DRUM_1":       ( 44,  72,  78),
    "DRUM_2":       ( 70, 104, 110),
    # Acentos de suprimentos (latas, cadeado, papel)
    "CAN_OLIVE":    ( 84, 102,  70),
    "CAN_RED":      (148,  54,  52),
    "BRASS":        (194, 152,  66),
    "PAPER":        (182, 178, 162),
    # Pontos raros de luz emissiva (unshaded na escuridao)
    "MOON_LO":      (120, 156, 190),
    "MOON_HI":      (188, 220, 244),
    "LED_RED_LO":   (156,  28,  38),
    "LED_RED_HI":   (255,  72,  82),
    "LAMP_LO":      (192, 122,  42),
    "LAMP_HI":      (255, 212, 122),
}

# Normais padrao em espaco tangente (Godot 2D: +X direita, +Y baixo ou cima -> padrao +X dir, -Y cima, +Z camera)
N_FLOOR = (0.00,  0.00, 1.00)
N_NW    = (0.58,  0.34, 0.74)   # Parede NW (face voltada para SE)
N_NE    = (-0.58, 0.34, 0.74)   # Parede NE (face voltada para SW)
N_TOP   = (0.00, -0.18, 0.98)   # Topo de props/caixas/paredes
N_LEFT  = (-0.64, 0.34, 0.69)   # Face esquerda SW de prisma isometrico
N_RIGHT = (0.64,  0.34, 0.69)   # Face direita SE de prisma isometrico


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
    """Ruido de valor bilinear suave (0..1) para manchas organicas sem blocos 4x4."""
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
    """Buffer de pixel art com Diffuse + Normal Map sincronizados e alfa estritamente binario."""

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

    def is_solid(self, x: int, y: int) -> bool:
        return 0 <= x < self.w and 0 <= y < self.h and self.diff[y, x, 3] == 255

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
        """Aplica contorno externo fino de 1px em cor harmonizada (zero #000000)."""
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
# 2. TILES DE PISO ISOMETRICOS 64x32 (Concreto industrial detalhado)
# ==============================================================================
def in_iso_diamond(x: int, y: int, cx: float = 31.5, cy: float = 15.5, rx: float = 31.5, ry: float = 15.5) -> bool:
    return (abs(x - cx) / rx + abs(y - cy) / ry) <= 1.015


def make_floor_base(seed: int, variant: str = "a") -> PixelCanvas:
    c = PixelCanvas(64, 32)
    for y in range(32):
        for x in range(64):
            if not in_iso_diamond(x, y):
                continue
            dx = x - 31.5
            dy = y - 15.5
            dist_edge = 1.0 - (abs(dx) / 31.5 + abs(dy) / 15.5)

            # Borda da junta de dilatacao chanfrada (bevel NW claro, SE escuro)
            if dist_edge < 0.048:
                c.px(x, y, "CONC_0", (0.0, 0.0, 1.0))
                continue
            if dist_edge < 0.098:
                if dy < 0:
                    c.px(x, y, "CONC_3", (-0.26, -0.32, 0.91))
                else:
                    c.px(x, y, "CONC_1", (0.26, 0.32, 0.91))
                continue

            # Manchas organicas suaves de desgaste no concreto (zero quadradinhos 4x2!)
            n_val = smooth_noise(x / 11.0, y / 6.0, seed) * 0.72 + smooth_noise(x / 5.5, y / 3.5, seed + 19) * 0.28
            base_col = "CONC_2"
            n_vec = (0.0, 0.0, 1.0)
            if n_val < 0.35:
                base_col = "CONC_1"
                n_vec = (0.07, 0.09, 0.99)
            elif n_val < 0.41 and bayer2(x, y) < 2:
                base_col = "CONC_1"
            elif n_val > 0.73:
                base_col = "CONC_3"
                n_vec = (-0.07, -0.09, 0.99)
            elif variant == "b" and n_val > 0.67 and bayer2(x, y) == 0:
                base_col = "CONC_3"

            c.px(x, y, base_col, n_vec)

    # Micro desgaste linear sutil na laje A (marca de arraste/junta)
    if variant == "a":
        for i in range(5):
            c.px(23 + i * 2, 13 + i // 2, "CONC_1", (0.12, 0.16, 0.98))
            c.px(24 + i * 2, 13 + i // 2, "CONC_3", (-0.12, -0.16, 0.98))
    return c


def make_floor_cracked() -> PixelCanvas:
    c = make_floor_base(33, "a")
    # Fissura principal ramificada com labio chanfrado (Normal Map de relevo real!)
    main_pts = [(16, 15), (20, 14), (25, 16), (31, 15), (37, 17), (44, 16), (49, 18)]
    branch_pts = [(31, 15), (34, 12), (38, 10), (42, 10)]
    branch2 = [(25, 16), (22, 19), (20, 21)]
    for path in (main_pts, branch_pts, branch2):
        for i in range(len(path) - 1):
            x0, y0 = path[i]
            x1, y1 = path[i + 1]
            # Labio iluminado acima da fissura
            c.line(x0, y0 - 1, x1, y1 - 1, "CONC_4", (-0.22, -0.45, 0.86))
            # Interior escuro da rachadura
            c.line(x0, y0, x1, y1, "OUT_INDIGO", (0.20, 0.42, 0.88))
            # Sombra inferior
            if in_iso_diamond(x0, y0 + 1) and in_iso_diamond(x1, y1 + 1):
                c.line(x0, y0 + 1, x1, y1 + 1, "CONC_1", (0.12, 0.25, 0.96))
    # Lascas de concreto quebrado perto da bifurcacao
    for lx, ly in [(29, 14), (30, 16), (33, 16)]:
        c.px(lx, ly, "CONC_0", (0.15, 0.20, 0.96))
    return c


def make_floor_puddle() -> PixelCanvas:
    c = make_floor_base(51, "b")
    # Poca organica escura espelhada (dois lobos + reflexo frio de lua/lanterna)
    for y in range(32):
        for x in range(64):
            if not in_iso_diamond(x, y):
                continue
            d1 = ((x - 30.0) / 14.5) ** 2 + ((y - 16.0) / 6.8) ** 2
            d2 = ((x - 41.0) / 8.5) ** 2 + ((y - 14.5) / 4.2) ** 2
            d3 = ((x - 21.0) / 6.5) ** 2 + ((y - 18.0) / 3.2) ** 2
            d = min(d1, d2, d3)
            if d < 1.24 and d >= 0.96:
                # Anel umido escuro ao redor da poca
                c.px(x, y, "CONC_1", (0.0, 0.0, 1.0))
            elif d < 0.96:
                if d > 0.78 and y < 17:
                    # Borda especular refletindo luz fria
                    c.px(x, y, "WATER_2", (0.0, -0.05, 0.998))
                elif d > 0.62:
                    c.px(x, y, "WATER_1", (0.0, 0.0, 1.0))
                else:
                    c.px(x, y, "WATER_0", (0.0, 0.0, 1.0))
    # Dois reflexos suaves de superficie da agua (horizontal pixel clusters)
    for rx in range(25, 32):
        c.px(rx, 14, "WATER_2", (0.0, -0.08, 0.996))
    for rx in range(36, 41):
        c.px(rx, 15, "WATER_1", (0.0, -0.05, 0.998))
    return c


def make_floor_drain() -> PixelCanvas:
    c = make_floor_base(77, "a")
    # Ralo industrial embutido de ferro fundido (losango interno + barras + pouco ferrugem)
    for y in range(8, 25):
        for x in range(18, 46):
            rx = abs(x - 31.5) / 12.0
            ry = abs(y - 15.5) / 6.0
            d = rx + ry
            if 0.92 <= d <= 1.12:
                col = "STEEL_2" if y < 16 else "STEEL_0"
                c.px(x, y, col, (-0.25, -0.25, 0.93) if y < 16 else (0.25, 0.25, 0.93))
            elif d < 0.92:
                # Barras paralelas ao eixo isometrico
                diag = (x + 2 * y) % 5
                if diag in (0, 1):
                    col = "RUST_0" if (x + y) % 7 == 0 else ("STEEL_1" if diag == 0 else "STEEL_2")
                    c.px(x, y, col, (0.0, -0.15, 0.98))
                else:
                    c.px(x, y, "OUT_INDIGO", (0.0, 0.0, 1.0))
    return c


def make_floor_oil_stain() -> PixelCanvas:
    c = make_floor_base(91, "b")
    for y in range(32):
        for x in range(64):
            if not in_iso_diamond(x, y):
                continue
            d1 = ((x - 32.0) / 12.0) ** 2 + ((y - 16.0) / 5.6) ** 2
            d2 = ((x - 24.0) / 7.5) ** 2 + ((y - 14.0) / 3.8) ** 2
            d = min(d1, d2)
            if d < 0.85:
                col = "OUT_INDIGO" if d < 0.52 else ("WATER_0" if bayer2(x, y) < 3 else "CONC_0")
                c.px(x, y, col, (0.0, 0.0, 1.0))
            elif d < 1.12 and bayer2(x, y) < 2:
                c.px(x, y, "CONC_1", (0.0, 0.0, 1.0))
    return c


# ==============================================================================
# 3. PAREDES INDUSTRIAIS NW / NE (64x96, pivo em (32, 80))
#    Reboco verde-salvia, manchas de umidade, tijolo exposto, canos, janela luar,
#    caixa de disjuntores com LED vermelho, porta metalica pesada com cadeado!
# ==============================================================================
def wall_y_bottom(x: int, side: str) -> float:
    # Em 64x96 com pivo (32, 80):
    # Parede NW fica na borda superior-esquerda do losango: vai de (0, 80) ate (32, 64)
    # Parede NE fica na borda superior-direita do losango: vai de (32, 64) ate (64, 80)
    if side == "nw":
        return 80.0 - x * 0.5
    else:
        return 64.0 + (x - 32.0) * 0.5


def make_wall_base(side: str, seed: int, wall_h: int = 58) -> PixelCanvas:
    c = PixelCanvas(64, 96)
    n_face = N_NW if side == "nw" else N_NE
    x_start, x_end = (0, 32) if side == "nw" else (32, 64)
    # Espessura superior da parede (tampa chanfrada 6px)
    thick = 6

    for x in range(x_start, x_end):
        yb = int(round(wall_y_bottom(x, side)))
        yt = yb - wall_h

        # Face frontal da parede (reboco verde-salvia organico com umidade ascendente — zero blocos 4x4!)
        for y in range(yt, yb + 1):
            rel_h = (yb - y) / float(wall_h)  # 0 = rodape, 1 = topo
            nv = smooth_noise(x / 10.0, (yb - y) / 9.0, seed) * 0.75 + smooth_noise(x / 4.5, (yb - y) / 6.0, seed + 13) * 0.25
            if y == yb or y == yb - 1:
                col = "OUT_SAGE"
            elif rel_h < 0.14:
                col = "WALL_0" if (rel_h < 0.08 or bayer2(x, y) < 2) else "WALL_1"
            elif rel_h > 0.94:
                col = "WALL_3" if side == "nw" else "WALL_2"
            else:
                if side == "nw":
                    col = "WALL_2"
                    if nv < 0.34 or (rel_h < 0.24 and nv < 0.52):
                        col = "WALL_1"
                    elif nv > 0.72 and rel_h > 0.42:
                        col = "WALL_3"
                else:
                    col = "WALL_1"
                    if nv < 0.36 or (rel_h < 0.24 and nv < 0.52):
                        col = "WALL_0"
                    elif nv > 0.76 and rel_h > 0.45:
                        col = "WALL_2"
                # Escorrido vertical sutil de umidade
                streak = smooth_noise(x / 2.2, 0.0, seed + 31)
                if streak < 0.18 and rel_h < 0.48 and bayer2(x, y) < 2:
                    col = "WALL_0" if side == "ne" else "WALL_1"
            c.px(x, y, col, n_face)

        # Tampa superior escura da parede (espessura arquitetonica)
        for ty in range(yt - thick, yt):
            if ty == yt - thick:
                c.px(x, ty, "OUT_INDIGO", N_TOP)
            elif ty == yt - 1:
                c.px(x, ty, "WALL_4" if side == "nw" else "WALL_3", N_TOP)
            else:
                c.px(x, ty, "WALL_0", N_TOP)

    return c


def paint_brick_patch(c: PixelCanvas, side: str, cx: int, cy_rel: int, rx: int, ry: int, seed: int) -> None:
    """Desenha rasgo organico no reboco revelando tijolos ceramica + argamassa + Normal Map."""
    n_face = N_NW if side == "nw" else N_NE
    x_min = 2 if side == "nw" else 34
    x_max = 30 if side == "nw" else 62
    for x in range(max(x_min, cx - rx - 2), min(x_max, cx + rx + 2)):
        yb = int(round(wall_y_bottom(x, side)))
        yc = yb - cy_rel
        for dy in range(-ry - 2, ry + 3):
            y = yc + dy
            # Contorno organico denteado
            ang_n = (hash2(x // 2, y // 2, seed) - 128) / 220.0
            d = ((x - cx) / float(rx)) ** 2 + (dy / float(ry)) ** 2 + ang_n
            if d < 0.88:
                # Tijolos alinhados a inclinacao da parede isometrica
                local_y = int(round(yb - y))
                row = local_y // 4
                brick_u = (x + (row % 2) * 3) % 6
                in_mortar = (local_y % 4 == 0) or (brick_u == 0)
                if in_mortar:
                    c.px(x, y, "MORTAR", (n_face[0] * 0.7, n_face[1] + 0.25, 0.78))
                else:
                    bh = hash2(x // 5, row, seed + 9)
                    col = "BRICK_1"
                    if bh < 75:
                        col = "BRICK_0"
                    elif bh > 185 and side == "nw":
                        col = "BRICK_2"
                    # Topo do tijolo pega luz
                    nb = (n_face[0], n_face[1] - 0.14 if (local_y % 4 == 3) else n_face[1], n_face[2])
                    c.px(x, y, col, nb)
            elif d < 1.06:
                # Labio de reboco rasgado (claro em baixo, escuro em cima)
                col = "WALL_3" if dy > 0 else "WALL_0"
                c.px(x, y, col, n_face)


def make_wall_brick(side: str) -> PixelCanvas:
    c = make_wall_base(side, 11 if side == "nw" else 23)
    cx = 16 if side == "nw" else 48
    paint_brick_patch(c, side, cx, 22, 8, 9, 41 if side == "nw" else 67)
    paint_brick_patch(c, side, cx + (5 if side == "nw" else -6), 44, 5, 5, 83)
    return c


def make_wall_pipes(side: str) -> PixelCanvas:
    c = make_wall_base(side, 31 if side == "nw" else 47)
    n_face = N_NW if side == "nw" else N_NE
    pipe_xs = [10, 17] if side == "nw" else [44, 51]
    for idx, px0 in enumerate(pipe_xs):
        yb = int(round(wall_y_bottom(px0, side)))
        yt = yb - 56
        # Sombra projetada do cano na parede
        for y in range(yt, yb):
            c.px(px0 + 3, y, "OUT_SAGE", n_face)
        # Corpo cilindrico do cano (3px largura com normal cilindrica!)
        for y in range(yt, yb):
            is_collar = (y - yt) in (12, 34, 50)
            rusty = hash2(px0, y // 4, 19 + idx) < 95
            if is_collar:
                for ox in range(-1, 4):
                    c.px(px0 + ox, y, "RUST_1" if ox in (1, 2) else "STEEL_0", (0.0, 0.2, 0.95))
            else:
                c.px(px0,     y, "RUST_0" if rusty else "STEEL_0", (-0.55, 0.25, 0.80))
                c.px(px0 + 1, y, "RUST_2" if rusty else "STEEL_3", ( 0.00, 0.25, 0.96))
                c.px(px0 + 2, y, "RUST_1" if rusty else "STEEL_1", ( 0.55, 0.25, 0.80))
    # Pequena mancha de ferrugem escorrendo
    rx = pipe_xs[0] + 1
    yb0 = int(round(wall_y_bottom(rx, side)))
    for y in range(yb0 - 16, yb0 - 2):
        if bayer2(rx, y) < 2:
            c.px(rx, y, "RUST_0", n_face)
    return c


def make_wall_nw_window() -> PixelCanvas:
    """Janela alta gradeada com luar frio palido (ponto de luz raro estilo Enigma do Medo)."""
    c = make_wall_base("nw", 59)
    # Recorte da janela acompanhando inclinacao NW (x de 6 a 25)
    for x in range(5, 27):
        yb = int(round(wall_y_bottom(x, "nw")))
        win_bot = yb - 24
        win_top = yb - 45
        for y in range(win_top - 2, win_bot + 3):
            # Moldura externa de concreto/ferro
            if x in (5, 26) or y in (win_top - 2, win_bot + 2):
                c.px(x, y, "OUT_INDIGO", N_NW)
            elif x == 6 or y == win_top - 1:
                c.px(x, y, "STEEL_0", (-0.2, 0.45, 0.87))
            elif x == 25 or y == win_bot + 1:
                # Peitoril pega luar frio
                c.px(x, y, "WALL_4" if y == win_bot + 1 else "STEEL_2", (0.0, -0.35, 0.93))
            else:
                # Interior iluminado por luar azul-prateado frio + grades verticais e barra central
                is_vbar = (x - 7) % 4 == 0
                is_hbar = abs(y - (win_top + win_bot) // 2) <= 0
                if is_vbar or is_hbar:
                    c.px(x, y, "STEEL_0", N_NW)
                else:
                    # Gradiente frio de luar (mais brilhante no topo-esquerdo)
                    bright = (y < (win_top + win_bot) // 2 + 2) or (x < 18)
                    col = "MOON_HI" if bright else "MOON_LO"
                    c.px(x, y, col, N_NW)
                    c.emit_px(x, y, col)
    # Escorridos de umidade abaixo do peitoril
    for sx in (8, 15, 22):
        yb = int(round(wall_y_bottom(sx, "nw")))
        for dy in range(12, 23):
            if bayer2(sx, yb - dy) < 2:
                c.px(sx, yb - dy, "WALL_0", N_NW)
    return c


def make_wall_nw_breaker() -> PixelCanvas:
    """Caixa eletrica enferrujada com conduites e LED vermelho de emergencia (ponto de luz raro!)."""
    c = make_wall_base("nw", 73)
    # Conduites acima e abaixo
    for cx in (14, 18):
        yb = int(round(wall_y_bottom(cx, "nw")))
        for y in range(yb - 56, yb - 3):
            c.px(cx, y, "STEEL_1", N_NW)
            c.px(cx + 1, y, "RUST_0", N_NW)
    # Caixa metalica projetada da parede (x=10..22)
    for x in range(10, 23):
        yb = int(round(wall_y_bottom(x, "nw")))
        bt = yb - 38
        bb = yb - 18
        for y in range(bt, bb + 1):
            if x == 10 or x == 22 or y == bt or y == bb:
                c.px(x, y, "OUT_INDIGO", N_NW)
            elif x == 11 or y == bt + 1:
                c.px(x, y, "STEEL_3", (0.2, -0.3, 0.93))
            else:
                rusty = (y > bb - 5 and (x + y) % 3 == 0)
                c.px(x, y, "RUST_1" if rusty else "STEEL_2", N_NW)
    # Disjuntores internos escuros
    for x in (13, 14, 16, 17):
        yb = int(round(wall_y_bottom(x, "nw")))
        for y in range(yb - 28, yb - 22):
            c.px(x, y, "STEEL_0", N_NW)
    # LED vermelho vivo de emergencia (2x2 emissivo!)
    yb_led = int(round(wall_y_bottom(19, "nw")))
    for lx in (19, 20):
        for ly in (yb_led - 34, yb_led - 33):
            col = "LED_RED_HI" if (lx == 19 and ly == yb_led - 34) else "LED_RED_LO"
            c.px(lx, ly, col, N_NW)
            c.emit_px(lx, ly, col)
    return c


def make_wall_ne_door() -> PixelCanvas:
    """Porta industrial pesada de aco rebitado com dobradicas enferrujadas, cadeado latao e LED de trava."""
    c = make_wall_base("ne", 89)
    for x in range(37, 59):
        yb = int(round(wall_y_bottom(x, "ne")))
        dt = yb - 48
        db = yb - 1
        for y in range(dt - 2, db + 1):
            is_outer = (x in (37, 58) or y == dt - 2)
            is_frame = (x in (38, 39, 56, 57) or y in (dt - 1, dt))
            if is_outer:
                c.px(x, y, "OUT_INDIGO", N_NE)
            elif is_frame:
                c.px(x, y, "STEEL_2" if x in (38, 39) or y == dt - 1 else "STEEL_0", N_NE)
            else:
                # Folha de aco da porta + painel rebaixado + ferrugem na base
                in_panel = (42 <= x <= 53) and (dt + 4 <= y <= db - 6)
                rust_low = (y > db - 9 and hash2(x // 2, y // 2, 13) < 115)
                if rust_low:
                    c.px(x, y, "RUST_1" if (x + y) % 2 == 0 else "RUST_0", N_NE)
                elif in_panel and (x in (42, 53) or y in (dt + 4, db - 6)):
                    c.px(x, y, "STEEL_0" if x == 42 or y == dt + 4 else "STEEL_2", N_NE)
                else:
                    c.px(x, y, "STEEL_1", N_NE)
    # Dobradicas enferrujadas na esquerda da porta (x=39..41)
    for hy_off in (12, 34):
        for x in (39, 40, 41):
            yb = int(round(wall_y_bottom(x, "ne")))
            for y in range(yb - hy_off - 3, yb - hy_off + 1):
                c.px(x, y, "RUST_2" if x == 40 else "RUST_0", N_NE)
    # Ferrolho + cadeado de latao na direita (x=51..54)
    yb_lk = int(round(wall_y_bottom(53, "ne")))
    for x in range(50, 56):
        c.px(x, yb_lk - 23, "STEEL_3", N_NE)
        c.px(x, yb_lk - 22, "STEEL_0", N_NE)
    for x in (52, 53, 54):
        for y in range(yb_lk - 20, yb_lk - 16):
            c.px(x, y, "BRASS" if x < 54 else "RUST_2", N_NE)
    # Arco do cadeado
    c.px(52, yb_lk - 21, "STEEL_3", N_NE)
    c.px(54, yb_lk - 21, "STEEL_2", N_NE)
    # Mini leitor / LED ambar de trava ao lado esquerdo da porta (x=34..35)
    yb_rd = int(round(wall_y_bottom(35, "ne")))
    for x in (34, 35):
        for y in range(yb_rd - 27, yb_rd - 22):
            c.px(x, y, "STEEL_0", N_NE)
    c.px(35, yb_rd - 26, "LAMP_HI", N_NE)
    c.emit_px(35, yb_rd - 26, "LAMP_HI")
    return c


def make_wall_cutaway(side: str) -> PixelCanvas:
    """Borda de corte/fundacao frontal do piso (64x40, pivo em (32, 16) rente as lajes, zero vao!)."""
    c = PixelCanvas(64, 40)
    h = 9
    if side == "sw":
        # Borda SW do tile: de (0, 16) ate (32, 32), descendo 9px como espessura da laje
        for x in range(0, 32):
            yt = int(round(16.0 + x * 0.5))
            for k in range(0, h + 1):
                y = yt + k
                col = "OUT_INDIGO" if (k == h) else ("CONC_2" if k == 0 else ("WALL_1" if k <= 2 else "WALL_0"))
                c.px(x, y, col, N_LEFT)
    else:
        # Borda SE do tile: de (32, 32) ate (64, 16), descendo 9px como espessura da laje
        for x in range(32, 64):
            yt = int(round(32.0 - (x - 32.0) * 0.5))
            for k in range(0, h + 1):
                y = yt + k
                col = "OUT_INDIGO" if (k == h) else ("CONC_1" if k == 0 else ("CONC_0" if k <= 3 else "OUT_INDIGO"))
                c.px(x, y, col, N_RIGHT)
    return c


# ==============================================================================
# 4. PRIMITIVA EXATA DE PRISMA ISOMETRICO (Zero V-gap, faces 2:1 perfeitas!)
# ==============================================================================
def draw_iso_box(
    c: PixelCanvas,
    cx: int,
    base_y: int,
    rx: int,
    h: int,
    top_fn,
    left_fn,
    right_fn,
) -> None:
    """Desenha prisma isometrico 2:1 exato com base em (cx, base_y), meia-largura rx e altura h."""
    ry = rx // 2
    top_cy = base_y - ry - h

    # 1. Tampa superior (losango)
    for y in range(top_cy - ry, top_cy + ry + 1):
        for x in range(cx - rx, cx + rx + 1):
            dx = x - cx
            dy = y - top_cy
            if abs(dx) / float(rx) + abs(dy) / float(ry) <= 1.02:
                col, n = top_fn(x, y, dx, dy, rx, ry)
                c.px(x, y, col, n)

    # 2. Faces frontais esquerda (SW) e direita (SE) — inicio exato na aresta inferior do topo!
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
# 5. PROPS INDUSTRIAIS ARTESANAIS (Fieis ao conceito Eastward x Enigma do Medo)
# ==============================================================================
def make_prop_crate_wood(stacked: bool = False) -> PixelCanvas:
    w, h_img = (56, 68) if stacked else (48, 48)
    c = PixelCanvas(w, h_img)

    def paint_crate(cx: int, base_y: int, rx: int, bh: int, seed: int) -> None:
        ry = rx // 2

        def top_fn(x: int, y: int, dx: int, dy: int, rx_: int, ry_: int):
            edge = abs(dx) / float(rx_) + abs(dy) / float(ry_)
            if edge > 0.86:
                return ("WOOD_3" if dy < 0 else "WOOD_1", N_TOP)
            # Tabuas paralelas ao eixo SW-NE + junta
            u = int(round((dx + 2 * dy) * 0.5))
            if u % 5 == 0:
                return ("WOOD_0", (0.0, 0.25, 0.96))
            grain = hash2(x // 3, y // 2, seed)
            return ("WOOD_3" if grain > 175 else "WOOD_2", N_TOP)

        def left_fn(x: int, y: int, dx: int, k: int, rx_: int, bh_: int):
            # Moldura + trava diagonal em X!
            border = (dx <= -rx_ + 2) or (dx >= -1) or (k <= 2) or (k >= bh_ - 2)
            # Diagonal da face esquerda (dx em [-rx_, 0], k em [0, bh_])
            t_x = (dx + rx_) / float(max(1, rx_))
            t_y = k / float(max(1, bh_))
            in_xbrace = (abs(t_x - t_y) < 0.14) or (abs((1.0 - t_x) - t_y) < 0.14)
            if border:
                col = "WOOD_3" if (k == 0 or dx == -1) else "WOOD_2"
                if (dx in (-rx_ + 1, -2)) and (k in (1, bh_ - 2)):
                    col = "STEEL_0"  # prego de ferro nos cantos!
                return (col, N_LEFT)
            if in_xbrace:
                return ("WOOD_2", (-0.52, 0.28, 0.80))
            # Tabuas internas mais fundas
            if k % 5 == 0:
                return ("WOOD_0", (-0.64, 0.45, 0.62))
            return ("WOOD_1", N_LEFT)

        def right_fn(x: int, y: int, dx: int, k: int, rx_: int, bh_: int):
            border = (dx >= rx_ - 2) or (dx <= 1) or (k <= 2) or (k >= bh_ - 2)
            t_x = dx / float(max(1, rx_))
            t_y = k / float(max(1, bh_))
            in_xbrace = (abs(t_x - t_y) < 0.14) or (abs((1.0 - t_x) - t_y) < 0.14)
            if border:
                col = "WOOD_2" if k == 0 else "WOOD_1"
                if (dx in (2, rx_ - 1)) and (k in (1, bh_ - 2)):
                    col = "STEEL_0"
                return (col, N_RIGHT)
            if in_xbrace:
                return ("WOOD_1", (0.52, 0.28, 0.80))
            if k % 5 == 0:
                return ("OUT_WARM", (0.64, 0.45, 0.62))
            return ("WOOD_0", N_RIGHT)

        draw_iso_box(c, cx, base_y, rx, bh, top_fn, left_fn, right_fn)

    if not stacked:
        paint_crate(24, 41, 16, 17, 101)
    else:
        paint_crate(28, 60, 18, 19, 107)
        paint_crate(25, 39, 14, 15, 113)
    c.add_sel_out(warm=True)
    return c


def make_prop_pillar_rebar() -> PixelCanvas:
    """Pilar estrutural de concreto rachado com 4 vergalhoes enferrujados no topo (fiel ao conceito!)."""
    c = PixelCanvas(44, 88)
    cx, base_y, rx, bh = 22, 80, 12, 54

    def top_fn(x: int, y: int, dx: int, dy: int, rx_: int, ry_: int):
        # Topo quebrado irregular (omite alguns cantos lascados)
        if dx > 5 and dy > 1:
            return ("CONC_1", N_TOP)
        return ("CONC_3" if dy < 0 else "CONC_2", N_TOP)

    def left_fn(x: int, y: int, dx: int, k: int, rx_: int, bh_: int):
        # Fenda lateral expondo concreto escuro + vergalhao no meio
        if -8 <= dx <= -4 and 24 <= k <= 36:
            if dx == -6:
                return ("RUST_1", N_LEFT)
            return ("OUT_INDIGO" if (26 <= k <= 34 and -7 <= dx <= -5) else "CONC_0", N_LEFT)
        if k > bh_ - 7:
            return ("CONC_1", N_LEFT)
        if dx == -1:
            return ("CONC_4", (-0.30, 0.20, 0.93))
        h_cl = hash2(x // 3, y // 4, 211)
        return ("CONC_3" if h_cl > 170 else "CONC_2", N_LEFT)

    def right_fn(x: int, y: int, dx: int, k: int, rx_: int, bh_: int):
        if k > bh_ - 7:
            return ("CONC_0", N_RIGHT)
        if dx == 1:
            return ("CONC_3", (0.30, 0.20, 0.93))
        h_cl = hash2(x // 3, y // 4, 223)
        return ("CONC_2" if h_cl > 195 else "CONC_1", N_RIGHT)

    draw_iso_box(c, cx, base_y, rx, bh, top_fn, left_fn, right_fn)

    # 4 vergalhoes de ferro retorcidos/enferrujados saindo do topo do pilar!
    rebar_specs = [(16, 20, 10), (21, 18, 12), (26, 20, 9), (22, 23, 8)]
    for rx0, ry_base, rlen in rebar_specs:
        for i in range(rlen):
            col = "RUST_2" if i % 3 == 0 else ("RUST_1" if i % 2 == 0 else "STEEL_0")
            c.px(rx0, ry_base - i, col, (0.0, 0.0, 1.0))
            if i < rlen - 2:
                c.px(rx0 + 1, ry_base - i, "RUST_0", (0.45, 0.1, 0.88))

    c.add_sel_out(warm=False)
    return c


def make_prop_shelf_industrial() -> PixelCanvas:
    """Estante metalica aberta de 3 niveis (alinhada ao eixo NE) com latas e caixas de papelao."""
    c = PixelCanvas(64, 72)

    def draw_tier_plate(y_base: int, is_top: bool = False) -> None:
        # Prateleira em paralelogramo isometrico exato (comprimento SW->NE = 36px, prof NW->SE = 14px)
        # Vertices: frente-esq (10, y_base), frente-dir (24, y_base+7), tras-dir (54, y_base-8), tras-esq (40, y_base-15)
        pts = [(10, y_base), (24, y_base + 7), (54, y_base - 8), (40, y_base - 15)]
        c.poly(pts, "STEEL_1", N_TOP)
        # Borda frontal chanfrada + manchas de ferrugem
        c.line(10, y_base, 24, y_base + 7, "STEEL_2", N_LEFT)
        c.line(24, y_base + 7, 54, y_base - 8, "STEEL_0", N_RIGHT)
        c.line(10, y_base + 1, 24, y_base + 8, "STEEL_0", N_LEFT)
        c.line(24, y_base + 8, 54, y_base - 7, "OUT_INDIGO", N_RIGHT)
        # Ferrugem organica na chapa
        for rx, ry in [(22, y_base - 1), (36, y_base - 7), (44, y_base - 9)]:
            c.rect(rx, ry, rx + 2, ry + 1, "RUST_1", N_TOP)
            c.px(rx + 1, ry, "RUST_2", N_TOP)

    # 1. Postes traseiros
    for px0, y_bot, y_top in [(40, 44, 8), (54, 51, 15)]:
        c.rect(px0, y_top, px0 + 1, y_bot, "STEEL_0", N_RIGHT)

    # 2. Tres prateleiras de baixo para cima + itens em cima de cada uma
    tiers = [55, 39, 23]
    for idx, ty in enumerate(tiers):
        draw_tier_plate(ty, is_top=(idx == 2))
        if idx == 0:
            # Caixa de papelao aberta na base esquerda + lata
            draw_iso_box(
                c, 27, ty + 1, 7, 7,
                lambda x, y, dx, dy, r, ry: ("OUT_WARM" if abs(dx) < 4 and abs(dy) < 2 else "CARD_2", N_TOP),
                lambda x, y, dx, k, r, h: ("CARD_1", N_LEFT),
                lambda x, y, dx, k, r, h: ("CARD_0", N_RIGHT),
            )
            # Caixa fechada na direita
            draw_iso_box(
                c, 42, ty - 6, 6, 6,
                lambda x, y, dx, dy, r, ry: ("CARD_2", N_TOP),
                lambda x, y, dx, k, r, h: ("CARD_1", N_LEFT),
                lambda x, y, dx, k, r, h: ("CARD_0", N_RIGHT),
            )
        elif idx == 1:
            # Fileira de latas de mantimentos (oliva, vermelho, latao)
            for cx0, cy0, can_col in [(22, ty - 1, "CAN_OLIVE"), (28, ty - 4, "CAN_RED"), (34, ty - 7, "CAN_OLIVE"), (42, ty - 10, "BRASS")]:
                c.rect(cx0, cy0 - 5, cx0 + 3, cy0, can_col, N_LEFT)
                c.rect(cx0, cy0 - 6, cx0 + 3, cy0 - 6, "STEEL_3", N_TOP)
                c.line(cx0 + 3, cy0 - 5, cx0 + 3, cy0, "STEEL_0", N_RIGHT)
        else:
            # Prateleira superior: 2 latas + caixa de papelao no canto direito
            for cx0, cy0, can_col in [(20, ty - 1, "CAN_OLIVE"), (26, ty - 4, "STEEL_2")]:
                c.rect(cx0, cy0 - 5, cx0 + 3, cy0, can_col, N_LEFT)
                c.rect(cx0, cy0 - 6, cx0 + 3, cy0 - 6, "STEEL_3", N_TOP)
            draw_iso_box(
                c, 41, ty - 7, 7, 7,
                lambda x, y, dx, dy, r, ry: ("CARD_2", N_TOP),
                lambda x, y, dx, k, r, h: ("CARD_1", N_LEFT),
                lambda x, y, dx, k, r, h: ("CARD_0", N_RIGHT),
            )

    # 3. Postes frontais (na frente dos objetos!)
    for px0, y_bot, y_top in [(10, 61, 22), (24, 68, 29)]:
        for y in range(y_top, y_bot + 1):
            rusty = (y % 11 in (0, 1))
            c.px(px0, y, "RUST_1" if rusty else "STEEL_2", N_LEFT)
            c.px(px0 + 1, y, "STEEL_0", N_RIGHT)

    c.add_sel_out(warm=False)
    return c


def make_prop_barrel_upright() -> PixelCanvas:
    """Tambor de oleo industrial em pe com nervuras cilindricas, ferrugem e Normal Map curvo."""
    c = PixelCanvas(36, 46)
    cx, top_y, bot_y, rx, ry = 18, 12, 36, 10, 5

    # Corpo cilindrico
    for y in range(top_y, bot_y + 1):
        is_rib = (y - top_y) in (7, 16)
        for dx in range(-rx, rx + 1):
            x = cx + dx
            t = dx / float(rx)  # -1..+1
            # Curva inferior eliptica
            if y > bot_y - ry:
                if t * t + ((y - (bot_y - ry)) / float(ry)) ** 2 > 1.04:
                    continue
            nx = t * 0.78
            nz = math.sqrt(max(0.25, 1.0 - nx * nx))
            if is_rib:
                col = "DRUM_2" if t < 0.1 else "DRUM_0"
                ny = -0.35
            else:
                rusty = (y < top_y + 5 or y > bot_y - 6) and hash2(x // 2, y // 2, 307) < 95
                if rusty:
                    col = "RUST_2" if t < 0.0 else "RUST_0"
                elif t < -0.35:
                    col = "DRUM_2"
                elif t < 0.35:
                    col = "DRUM_1"
                else:
                    col = "DRUM_0"
                # Faixa industrial desgastada envolvendo o cilindro (zero cara de 'olhos')
                if 11 <= (y - top_y) <= 13:
                    if t < -0.25:
                        col = "BRASS"
                    elif t < 0.35:
                        col = "CARD_1"
                    else:
                        col = "RUST_0"
                ny = 0.18
            c.px(x, y, col, (nx, ny, nz))

    # Tampa superior eliptica com aro elevado e tampa de bocal
    for dy in range(-ry, ry + 1):
        for dx in range(-rx, rx + 1):
            d = (dx / float(rx)) ** 2 + (dy / float(ry)) ** 2
            if d <= 1.02:
                col = "DRUM_2" if d > 0.72 else ("RUST_1" if (dx > 2 and dy < 0) else "DRUM_1")
                c.px(cx + dx, top_y + dy, col, N_TOP)
    c.rect(cx - 4, top_y - 1, cx - 2, top_y, "STEEL_3", N_TOP)
    c.add_sel_out(warm=False)
    return c


def make_prop_barrel_tipped() -> PixelCanvas:
    """Tambor de oleo tombado com mancha viscosa escura."""
    c = PixelCanvas(48, 36)
    # Poca de oleo escorrendo da boca
    for y in range(20, 34):
        for x in range(4, 24):
            d = ((x - 13.0) / 9.5) ** 2 + ((y - 27.0) / 5.0) ** 2
            if d < 1.0:
                col = "WATER_2" if (0.72 < d < 0.90 and y < 27) else ("OUT_INDIGO" if d < 0.6 else "WATER_0")
                c.px(x, y, col, N_FLOOR)
    # Corpo horizontal inclinado (de (15, 22) ate (35, 14))
    for i in range(21):
        mx = 16 + i
        my = 22 - i * 0.40
        is_rib = i in (6, 14)
        for dv in range(-7, 8):
            y = int(round(my + dv))
            t = dv / 7.0
            ny = t * 0.72
            nz = math.sqrt(max(0.28, 1.0 - ny * ny))
            if is_rib:
                col = "DRUM_2" if t < 0 else "DRUM_0"
            elif t < -0.30:
                col = "DRUM_2"
            elif t < 0.35:
                col = "DRUM_1"
            else:
                col = "DRUM_0"
            if hash2(mx // 2, y // 2, 331) < 55:
                col = "RUST_1" if t < 0.1 else "RUST_0"
            c.px(mx, y, col, (0.15, ny, nz))
    # Boca frontal eliptica escura na esquerda
    for dy in range(-7, 8):
        for dx in range(-4, 5):
            d = (dx / 4.0) ** 2 + (dy / 7.0) ** 2
            if d <= 1.02:
                c.px(16 + dx, 22 + dy, "DRUM_2" if d > 0.70 else "DRUM_0", N_LEFT)
    c.add_sel_out(warm=False)
    return c


def make_prop_locker_rusted() -> PixelCanvas:
    """Armario metalico industrial alto com venezianas de ventilacao e ferrugem na base."""
    c = PixelCanvas(44, 76)

    def top_fn(x: int, y: int, dx: int, dy: int, rx_: int, ry_: int):
        return ("STEEL_2" if dy < 0 else "STEEL_1", N_TOP)

    def left_fn(x: int, y: int, dx: int, k: int, rx_: int, bh_: int):
        if k > bh_ - 9 and hash2(x // 2, y // 2, 401) < 120:
            return ("RUST_1" if k % 2 == 0 else "RUST_0", N_LEFT)
        return ("STEEL_1" if dx < -2 else "STEEL_2", N_LEFT)

    def right_fn(x: int, y: int, dx: int, k: int, rx_: int, bh_: int):
        # Porta frontal na face direita (SE): linha central, venezianas no topo e puxador
        if dx == 6:
            return ("OUT_INDIGO", N_RIGHT)  # divisoria das 2 portas
        if 6 <= k <= 12 and k % 2 == 0 and dx in (2, 3, 4, 8, 9, 10):
            return ("OUT_INDIGO", (0.5, 0.5, 0.7))  # frestas de ventilacao!
        if 25 <= k <= 29 and dx in (4, 8):
            return ("STEEL_3", N_RIGHT)  # puxadores
        if k > bh_ - 8 and hash2(x // 2, y // 2, 419) < 130:
            return ("RUST_1", N_RIGHT)
        return ("STEEL_2" if dx == 1 else "STEEL_1", N_RIGHT)

    draw_iso_box(c, 22, 68, 12, 48, top_fn, left_fn, right_fn)
    c.add_sel_out(warm=False)
    return c


def make_prop_workbench_lamp() -> PixelCanvas:
    """Bancada industrial com documentos/ferramentas e luminaria ambar rara (ponto de luz focal!)."""
    c = PixelCanvas(64, 56)
    # Pernas de ferro (4 cantos)
    for lx, ly_bot in [(12, 44), (28, 52), (52, 40), (36, 32)]:
        c.rect(lx, ly_bot - 14, lx + 1, ly_bot, "STEEL_0", N_LEFT)
    # Tampo de madeira/metal (paralelogramo SW->NE)
    pts = [(10, 30), (28, 39), (54, 26), (36, 17)]
    c.poly(pts, "WOOD_1", N_TOP)
    c.line(10, 30, 28, 39, "WOOD_2", N_LEFT)
    c.line(10, 31, 28, 40, "WOOD_0", N_LEFT)
    c.line(28, 39, 54, 26, "WOOD_1", N_RIGHT)
    c.line(28, 40, 54, 27, "OUT_WARM", N_RIGHT)
    # Folha de registro / prancheta sobre a mesa
    c.poly([(24, 30), (31, 33), (38, 30), (31, 27)], "PAPER", N_TOP)
    c.line(27, 30, 33, 30, "CONC_1", N_TOP)
    # Luminaria de mesa industrial no canto superior-direito da bancada
    c.rect(40, 22, 44, 24, "STEEL_1", N_TOP)          # base
    c.line(42, 22, 43, 14, "STEEL_2", N_LEFT)         # haste
    c.line(43, 14, 39, 13, "STEEL_2", N_LEFT)         # braco
    # Cupula metalica da lampada
    c.poly([(36, 14), (41, 13), (42, 16), (35, 17)], "STEEL_1", N_TOP)
    c.line(36, 14, 41, 13, "STEEL_3", N_TOP)
    # Bulbo brilhante ambar (emissivo!)
    for bx in (37, 38, 39):
        col = "LAMP_HI" if bx == 38 else "LAMP_LO"
        c.px(bx, 17, col, N_FLOOR)
        c.emit_px(bx, 17, col)
    c.px(38, 18, "LAMP_LO", N_FLOOR)
    c.emit_px(38, 18, "LAMP_LO")
    c.add_sel_out(warm=False)
    return c


# ==============================================================================
# 6. COMPOSITOR DE DIORAMA REAL 640x360 COM ILUMINACAO 2.5D (NORMAL MAP + CONE)
# ==============================================================================
MAP_COLS = 8
MAP_ROWS = 6
ORIGIN_X = 320
ORIGIN_Y = 104


def grid_to_iso(gx: float, gy: float) -> Tuple[int, int]:
    ix = ORIGIN_X + int(round((gx - gy) * 32.0))
    iy = ORIGIN_Y + int(round((gx + gy) * 16.0))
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


def render_diorama_buffers(assets_root: Path) -> Tuple[np.ndarray, np.ndarray, np.ndarray, Dict[str, Tuple[int, int]]]:
    H, W = 360, 640
    buf_d = np.zeros((H, W, 4), dtype=np.uint8)
    buf_n = np.zeros((H, W, 4), dtype=np.uint8)
    buf_e = np.zeros((H, W, 4), dtype=np.uint8)

    # Fundo abissal #060910
    buf_d[:, :, :3] = (6, 9, 16)
    buf_d[:, :, 3] = 255
    buf_n[:, :, :3] = (128, 128, 255)
    buf_n[:, :, 3] = 255

    def load_asset(rel: str) -> Tuple[np.ndarray, np.ndarray, Optional[np.ndarray]]:
        dp = assets_root / f"{rel}.png"
        np_ = assets_root / f"{rel}_n.png"
        ep = assets_root / f"{rel}_emit.png"
        d = np.array(Image.open(dp).convert("RGBA"))
        n = np.array(Image.open(np_).convert("RGBA"))
        e = np.array(Image.open(ep).convert("RGBA")) if ep.exists() else None
        return d, n, e

    # 1. Piso 8x6
    t_a = load_asset("tiles/tile_slab_a")
    t_b = load_asset("tiles/tile_slab_b")
    t_cr = load_asset("tiles/tile_slab_cracked")
    t_pu = load_asset("tiles/tile_puddle")
    t_dr = load_asset("tiles/tile_drain")
    t_oi = load_asset("tiles/tile_oil_stain")

    for gy in range(MAP_ROWS):
        for gx in range(MAP_COLS):
            ix, iy = grid_to_iso(gx + 0.5, gy + 0.5)
            tile = t_a if (gx + gy) % 2 == 0 else t_b
            if (gx, gy) in ((2, 3), (5, 1), (4, 4)):
                tile = t_cr
            elif (gx, gy) in ((4, 2), (2, 4)):
                tile = t_pu
            elif (gx, gy) == (3, 3):
                tile = t_dr
            elif (gx, gy) == (1, 3):
                tile = t_oi
            blit_rgba(buf_d, buf_n, buf_e, tile[0], tile[1], tile[2], ix, iy, -32, -16)

    # 2. Paredes altas NW (gx=0) e NE (gy=0)
    nw_seq = ["wall_nw_brick", "wall_nw_breaker", "wall_nw_window", "wall_nw_pipes", "wall_nw_plaster", "wall_nw_brick"]
    ne_seq = ["wall_ne_plaster", "wall_ne_brick", "wall_ne_plaster", "wall_ne_pipes", "wall_ne_door", "wall_ne_brick", "wall_ne_plaster", "wall_ne_pipes"]
    anchors: Dict[str, Tuple[int, int]] = {}

    for gy, name in enumerate(nw_seq):
        ix, iy = grid_to_iso(0.5, gy + 0.5)
        w_a = load_asset(f"tiles/{name}")
        blit_rgba(buf_d, buf_n, buf_e, w_a[0], w_a[1], w_a[2], ix, iy, -32, -80)
        if name == "wall_nw_window":
            anchors["window"] = (ix - 12, iy - 42)
        elif name == "wall_nw_breaker":
            anchors["breaker"] = (ix - 12, iy - 36)

    for gx, name in enumerate(ne_seq):
        ix, iy = grid_to_iso(gx + 0.5, 0.5)
        w_a = load_asset(f"tiles/{name}")
        blit_rgba(buf_d, buf_n, buf_e, w_a[0], w_a[1], w_a[2], ix, iy, -32, -80)
        if name == "wall_ne_door":
            anchors["door"] = (ix + 4, iy - 28)

    # 3. Props + Protagonista em Y-Sort rigoroso
    y_items = []
    prop_layout = [
        ("props/prop_locker_rusted",    1.15, 0.85, -22, -68),
        ("props/prop_shelf_industrial", 2.70, 0.90, -32, -58),
        ("props/prop_workbench_lamp",   5.95, 1.35, -32, -44),
        ("props/prop_crate_stack",      1.05, 4.10, -28, -56),
        ("props/prop_barrel_upright",   1.75, 2.85, -18, -36),
        ("props/prop_barrel_tipped",    1.30, 3.30, -24, -26),
        ("props/prop_pillar_rebar",     4.25, 3.30, -22, -76),
        ("props/prop_shelf_industrial", 6.65, 3.55, -32, -58),
        ("props/prop_crate_wood",       3.45, 4.70, -24, -38),
        ("props/prop_crate_wood",       5.15, 4.85, -24, -38),
    ]
    for rel, gx, gy, ox, oy in prop_layout:
        ix, iy = grid_to_iso(gx, gy)
        # Sombra sutil de contato (AO) no chao para assentar fisicamente cada prop
        rx_s = 16 if "shelf" in rel or "workbench" in rel or "stack" in rel else 12
        ry_s = max(5, rx_s // 2)
        for dy in range(-ry_s, ry_s + 1):
            for dx in range(-rx_s, rx_s + 1):
                if (dx / float(rx_s)) ** 2 + (dy / float(ry_s)) ** 2 <= 1.0:
                    sx, sy = ix + dx, iy + dy
                    if 0 <= sx < W and 0 <= sy < H:
                        buf_d[sy, sx, :3] = (buf_d[sy, sx, :3].astype(np.float32) * 0.62).astype(np.uint8)
        a = load_asset(rel)
        y_items.append((iy, ix, a[0], a[1], a[2], ox, oy))
        if rel == "props/prop_workbench_lamp":
            anchors["lamp"] = (ix + 6, iy - 26)

    # Protagonista real extraida de raw_videos/ (idle_front col 0 row 2 -> pose alerta!)
    p_diff_path = assets_root / "sprites/player_iso.png"
    p_norm_path = assets_root / "sprites/player_iso_n.png"
    px_i, py_i = grid_to_iso(2.65, 2.70)
    anchors["player"] = (px_i, py_i - 26)
    if p_diff_path.exists() and p_norm_path.exists():
        p_sheet = np.array(Image.open(p_diff_path).convert("RGBA"))
        p_nsheet = np.array(Image.open(p_norm_path).convert("RGBA"))
        # Row 2, Col 0 (idle_front)
        pd = p_sheet[128:192, 0:64]
        pn = p_nsheet[128:192, 0:64]
        # Sombra eliptica no chao sob os pes da protagonista
        for dy in range(-5, 6):
            for dx in range(-10, 11):
                if (dx / 10.0) ** 2 + (dy / 5.0) ** 2 <= 1.0:
                    sx, sy = px_i + dx, py_i + dy
                    if 0 <= sx < W and 0 <= sy < H:
                        buf_d[sy, sx, :3] = (buf_d[sy, sx, :3].astype(np.float32) * 0.48).astype(np.uint8)
        y_items.append((py_i, px_i, pd, pn, None, -32, -60))

    y_items.sort(key=lambda t: t[0])
    for iy, ix, d, n, e, ox, oy in y_items:
        blit_rgba(buf_d, buf_n, buf_e, d, n, e, ix, iy, ox, oy)

    # 4. Bordas de corte/fundacao frontais rente as lajes externas (zero vao!)
    cut_sw = load_asset("tiles/wall_cut_sw")
    cut_se = load_asset("tiles/wall_cut_se")
    for gx in range(MAP_COLS):
        ix, iy = grid_to_iso(gx + 0.5, MAP_ROWS - 0.5)
        blit_rgba(buf_d, buf_n, buf_e, cut_sw[0], cut_sw[1], None, ix, iy, -32, -16)
    for gy in range(MAP_ROWS):
        ix, iy = grid_to_iso(MAP_COLS - 0.5, gy + 0.5)
        blit_rgba(buf_d, buf_n, buf_e, cut_se[0], cut_se[1], None, ix, iy, -32, -16)

    return buf_d, buf_n, buf_e, anchors


def shade_diorama_25d(
    buf_d: np.ndarray,
    buf_n: np.ndarray,
    buf_e: np.ndarray,
    anchors: Dict[str, Tuple[int, int]],
    aim_target: Tuple[float, float] = (430.0, 214.0),
) -> np.ndarray:
    """Iluminacao 2.5D estilo Enigma do Medo x Resident Evil: escuridao densa + lanterna quente + pontos raros."""
    H, W = buf_d.shape[:2]
    diff = buf_d[:, :, :3].astype(np.float32) / 255.0
    nrm = buf_n[:, :, :3].astype(np.float32) / 255.0 * 2.0 - 1.0
    n_len = np.linalg.norm(nrm, axis=2, keepdims=True)
    nrm = nrm / np.maximum(n_len, 1e-5)

    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)

    # 1. Ambiente abissal frio (Enigma do Medo — escuridao densa mas preservando silhuetas)
    light_rgb = np.zeros((H, W, 3), dtype=np.float32)
    light_rgb[:, :, 0] = 0.095
    light_rgb[:, :, 1] = 0.130
    light_rgb[:, :, 2] = 0.215

    # Helper para ponto de luz 2.5D com Normal Map
    def add_point_light(lx: float, ly: float, lz: float, radius: float, color: Tuple[float, float, float], intensity: float) -> None:
        dx = lx - xx
        dy = ly - yy
        dz = np.full_like(xx, lz)
        dist2d = np.sqrt(dx * dx + dy * dy)
        att = np.clip(1.0 - dist2d / radius, 0.0, 1.0) ** 1.85
        d3 = np.sqrt(dx * dx + dy * dy + dz * dz) + 1e-5
        ndotl = np.clip((nrm[:, :, 0] * dx + nrm[:, :, 1] * dy + nrm[:, :, 2] * dz) / d3, 0.12, 1.0)
        contrib = att * (0.28 + 0.72 * ndotl) * intensity
        for ch in range(3):
            light_rgb[:, :, ch] += contrib * color[ch]

    # 2. Cone direcional da lanterna quente saindo da mao da protagonista
    px, py = anchors["player"]
    fl_x, fl_y = float(px + 8), float(py + 2)
    adx = aim_target[0] - fl_x
    ady = aim_target[1] - fl_y
    alen = math.hypot(adx, ady) + 1e-5
    ax, ay = adx / alen, ady / alen

    vx = xx - fl_x
    vy = yy - fl_y
    dist = np.sqrt(vx * vx + vy * vy) + 1e-5
    cos_a = (vx * ax + vy * ay) / dist
    cone = np.clip((cos_a - 0.80) / 0.17, 0.0, 1.0) ** 1.45
    # Suave spill circular muito proximo da lanterna + protagonista (leitura da ruiva no escuro!)
    near_spill = np.clip(1.0 - dist / 64.0, 0.0, 1.0) ** 2.0 * 0.58
    cone_att = np.clip(1.0 - dist / 245.0, 0.0, 1.0) ** 1.35 * cone * 1.45

    d3 = np.sqrt(vx * vx + vy * vy + 46.0 * 46.0)
    ndotl_fl = np.clip((-nrm[:, :, 0] * vx - nrm[:, :, 1] * vy + nrm[:, :, 2] * 46.0) / d3, 0.15, 1.0)
    fl_total = (cone_att + near_spill) * (0.30 + 0.70 * ndotl_fl)
    light_rgb[:, :, 0] += fl_total * 1.05
    light_rgb[:, :, 1] += fl_total * 0.80
    light_rgb[:, :, 2] += fl_total * 0.46

    # 3. Pontos raros de luz ambiental (luar frio da janela NW, LED vermelho, luminaria ambar)
    wx, wy = anchors["window"]
    add_point_light(wx + 24, wy + 26, 48.0, 132.0, (0.48, 0.70, 0.96), 0.58)
    bx, by = anchors["breaker"]
    add_point_light(bx + 2, by + 2, 22.0, 44.0, (1.00, 0.18, 0.22), 0.62)
    lx, ly = anchors["lamp"]
    add_point_light(lx, ly + 8, 28.0, 96.0, (1.00, 0.66, 0.28), 0.78)
    dx_d, dy_d = anchors["door"]
    add_point_light(dx_d - 12, dy_d + 6, 18.0, 34.0, (0.95, 0.64, 0.24), 0.34)

    lit = diff * light_rgb

    # 4. Feixe volumetrico sutil de poeira na lanterna + luar frio da janela
    vol_fl = np.clip(1.0 - dist / 215.0, 0.0, 1.0) * (cone ** 1.7) * 0.13
    lit[:, :, 0] += vol_fl * 1.00
    lit[:, :, 1] += vol_fl * 0.76
    lit[:, :, 2] += vol_fl * 0.40

    # Feixe diagonal frio do luar entrando pela janela NW
    mvx = xx - wx
    mvy = yy - wy
    mdist = np.sqrt(mvx * mvx + mvy * mvy) + 1e-5
    mcos = (mvx * 0.78 + mvy * 0.62) / mdist
    mbeam = np.clip((mcos - 0.88) / 0.11, 0.0, 1.0) * np.clip(1.0 - mdist / 120.0, 0.0, 1.0) * 0.11
    lit[:, :, 0] += mbeam * 0.62
    lit[:, :, 1] += mbeam * 0.82
    lit[:, :, 2] += mbeam * 1.00

    # 5. Camada emissiva unshaded (vidro do luar, LED vermelho, bulbo da luminaria)
    em_mask = buf_e[:, :, 3] == 255
    lit[em_mask] = buf_e[:, :, :3][em_mask].astype(np.float32) / 255.0

    # 6. Particulas sutis de poeira dentro dos feixes de luz
    for i in range(28):
        px_d = int(fl_x + 22 + (hash2(i, 3, 99) / 255.0) * 155)
        py_d = int(fl_y - 18 + (hash2(i, 7, 99) / 255.0) * 85)
        if 0 <= px_d < W and 0 <= py_d < H and vol_fl[py_d, px_d] > 0.025:
            lit[py_d, px_d] = np.clip(lit[py_d, px_d] + np.array([0.45, 0.36, 0.22]), 0.0, 1.0)

    # 7. Vinheta cinematografica sutil
    vnx = (xx - W * 0.5) / (W * 0.55)
    vny = (yy - H * 0.5) / (H * 0.55)
    vig = np.clip(1.0 - (vnx * vnx + vny * vny) * 0.36, 0.45, 1.0)
    lit *= vig[:, :, None]

    out = np.zeros((H, W, 4), dtype=np.uint8)
    out[:, :, :3] = np.clip(lit * 255.0, 0, 255).astype(np.uint8)
    out[:, :, 3] = 255
    return out


def build_atlas_sheet(assets_root: Path) -> None:
    """Gera folha de inspecao limpa (2x zoom nearest) de todos os tiles e props."""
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
    cell_w, cell_h = 156, 132
    sheet = Image.new("RGBA", (cols * cell_w + 16, rows * cell_h + 16), (13, 18, 29, 255))
    draw = ImageDraw.Draw(sheet)

    for idx, (rel, label) in enumerate(items):
        r, col_i = divmod(idx, cols)
        x0 = 8 + col_i * cell_w
        y0 = 8 + r * cell_h
        draw.rectangle([x0 + 2, y0 + 2, x0 + cell_w - 4, y0 + cell_h - 4], fill=(20, 26, 39, 255), outline=(46, 58, 78, 255))
        im = Image.open(assets_root / f"{rel}.png").convert("RGBA")
        # Escala 2x se couber, senao 1x (sempre Nearest!)
        sc = 2 if (im.width * 2 <= cell_w - 14 and im.height * 2 <= cell_h - 26) else 1
        im_s = im.resize((im.width * sc, im.height * sc), Image.Resampling.NEAREST)
        px = x0 + (cell_w - im_s.width) // 2
        py = y0 + (cell_h - 18 - im_s.height) // 2
        sheet.alpha_composite(im_s, (px, py))
        draw.text((x0 + 8, y0 + cell_h - 16), f"{label} ({im.width}x{im.height})", fill=(198, 212, 232, 255))

    sheet.save(assets_root / "tileset_atlas_sheet.png")


def audit_assets(assets_root: Path) -> Dict[str, int]:
    """Audita rigorosamente 100% dos PNGs gerados (alfa binario, zero #000000, Normal Map alinhado)."""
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


def build_protagonist_showcase(assets_root: Path) -> None:
    """Gera folha de inspecao 3x Nearest da protagonista (Difuso + Normal Map + Passos [1, 5])."""
    p_diff = assets_root / "sprites/player_iso.png"
    p_norm = assets_root / "sprites/player_iso_n.png"
    if not p_diff.exists() or not p_norm.exists():
        return
    im_d = Image.open(p_diff).convert("RGBA")
    im_n = Image.open(p_norm).convert("RGBA")
    cards = [
        ("Idle Frente",    0, 2, False),
        ("Passo F #1 *",   1, 0, False),
        ("Meio F #3",      3, 0, False),
        ("Passo F #5 *",   5, 0, False),
        ("Idle Costas",    0, 3, False),
        ("Passo C #1 *",   1, 1, False),
        ("Mira Frente",    4, 2, False),
        ("Normal Map 2.5D", 0, 2, True),
    ]
    cols, rows = 4, 2
    cw, ch = 196, 198
    sheet = Image.new("RGBA", (cols * cw + 16, rows * ch + 16), (11, 15, 25, 255))
    draw = ImageDraw.Draw(sheet)
    for idx, (label, col_i, row_i, use_n) in enumerate(cards):
        r, c_idx = divmod(idx, cols)
        x0 = 8 + c_idx * cw
        y0 = 8 + r * ch
        draw.rectangle([x0 + 2, y0 + 2, x0 + cw - 4, y0 + ch - 4], fill=(18, 24, 37, 255), outline=(48, 62, 84, 255))
        src = im_n if use_n else im_d
        crop = src.crop((col_i * 64, row_i * 64, (col_i + 1) * 64, (row_i + 1) * 64))
        zoomed = crop.resize((160, 160), Image.Resampling.NEAREST)
        sheet.alpha_composite(zoomed, (x0 + (cw - 160) // 2, y0 + 10))
        draw.text((x0 + 10, y0 + ch - 18), label, fill=(214, 224, 240, 255))
    sheet.save(assets_root / "protagonist_showcase_sheet.png")


def export_layered_diorama(assets_root: Path) -> Dict[str, Tuple[int, int]]:
    """Exporta camadas BG (atras da protagonista) e FG (frente da protagonista) para animacao ao vivo no HTML."""
    H, W = 360, 640
    bg_d = np.zeros((H, W, 4), dtype=np.uint8)
    bg_n = np.zeros((H, W, 4), dtype=np.uint8)
    bg_e = np.zeros((H, W, 4), dtype=np.uint8)
    fg_d = np.zeros((H, W, 4), dtype=np.uint8)
    fg_n = np.zeros((H, W, 4), dtype=np.uint8)
    fg_e = np.zeros((H, W, 4), dtype=np.uint8)

    bg_d[:, :, :3] = (6, 9, 16)
    bg_d[:, :, 3] = 255
    bg_n[:, :, :3] = (128, 128, 255)
    bg_n[:, :, 3] = 255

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
            if (gx, gy) in ((2, 3), (5, 1), (4, 4)):
                tile = t_cr
            elif (gx, gy) in ((4, 2), (2, 4)):
                tile = t_pu
            elif (gx, gy) == (3, 3):
                tile = t_dr
            elif (gx, gy) == (1, 3):
                tile = t_oi
            blit_rgba(bg_d, bg_n, bg_e, tile[0], tile[1], tile[2], ix, iy, -32, -16)

    nw_seq = ["wall_nw_brick", "wall_nw_breaker", "wall_nw_window", "wall_nw_pipes", "wall_nw_plaster", "wall_nw_brick"]
    ne_seq = ["wall_ne_plaster", "wall_ne_brick", "wall_ne_plaster", "wall_ne_pipes", "wall_ne_door", "wall_ne_brick", "wall_ne_plaster", "wall_ne_pipes"]
    anchors: Dict[str, Tuple[int, int]] = {}
    for gy, name in enumerate(nw_seq):
        ix, iy = grid_to_iso(0.5, gy + 0.5)
        w_a = load_asset(f"tiles/{name}")
        blit_rgba(bg_d, bg_n, bg_e, w_a[0], w_a[1], w_a[2], ix, iy, -32, -80)
        if name == "wall_nw_window":
            anchors["window"] = (ix - 12, iy - 42)
        elif name == "wall_nw_breaker":
            anchors["breaker"] = (ix - 12, iy - 36)
    for gx, name in enumerate(ne_seq):
        ix, iy = grid_to_iso(gx + 0.5, 0.5)
        w_a = load_asset(f"tiles/{name}")
        blit_rgba(bg_d, bg_n, bg_e, w_a[0], w_a[1], w_a[2], ix, iy, -32, -80)
        if name == "wall_ne_door":
            anchors["door"] = (ix + 4, iy - 28)

    px_i, py_i = grid_to_iso(2.65, 2.70)
    anchors["player_feet"] = (px_i, py_i)
    anchors["player"] = (px_i, py_i - 26)

    prop_layout = [
        ("props/prop_locker_rusted",    1.15, 0.85, -22, -68),
        ("props/prop_shelf_industrial", 2.70, 0.90, -32, -58),
        ("props/prop_workbench_lamp",   5.95, 1.35, -32, -44),
        ("props/prop_crate_stack",      1.05, 4.10, -28, -56),
        ("props/prop_barrel_upright",   1.75, 2.85, -18, -36),
        ("props/prop_barrel_tipped",    1.30, 3.30, -24, -26),
        ("props/prop_pillar_rebar",     4.25, 3.30, -22, -76),
        ("props/prop_shelf_industrial", 6.65, 3.55, -32, -58),
        ("props/prop_crate_wood",       3.45, 4.70, -24, -38),
        ("props/prop_crate_wood",       5.15, 4.85, -24, -38),
    ]
    sorted_props = []
    for rel, gx, gy, ox, oy in prop_layout:
        ix, iy = grid_to_iso(gx, gy)
        rx_s = 16 if "shelf" in rel or "workbench" in rel or "stack" in rel else 12
        ry_s = max(5, rx_s // 2)
        for dy in range(-ry_s, ry_s + 1):
            for dx in range(-rx_s, rx_s + 1):
                if (dx / float(rx_s)) ** 2 + (dy / float(ry_s)) ** 2 <= 1.0:
                    sx, sy = ix + dx, iy + dy
                    if 0 <= sx < W and 0 <= sy < H:
                        bg_d[sy, sx, :3] = (bg_d[sy, sx, :3].astype(np.float32) * 0.62).astype(np.uint8)
        a = load_asset(rel)
        sorted_props.append((iy, ix, a[0], a[1], a[2], ox, oy))
        if rel == "props/prop_workbench_lamp":
            anchors["lamp"] = (ix + 6, iy - 26)
    sorted_props.sort(key=lambda t: t[0])

    for iy, ix, d, n, e, ox, oy in sorted_props:
        if iy <= py_i:
            blit_rgba(bg_d, bg_n, bg_e, d, n, e, ix, iy, ox, oy)
        else:
            blit_rgba(fg_d, fg_n, fg_e, d, n, e, ix, iy, ox, oy)

    cut_sw = load_asset("tiles/wall_cut_sw")
    cut_se = load_asset("tiles/wall_cut_se")
    for gx in range(MAP_COLS):
        ix, iy = grid_to_iso(gx + 0.5, MAP_ROWS - 0.5)
        blit_rgba(fg_d, fg_n, fg_e, cut_sw[0], cut_sw[1], None, ix, iy, -32, -16)
    for gy in range(MAP_ROWS):
        ix, iy = grid_to_iso(MAP_COLS - 0.5, gy + 0.5)
        blit_rgba(fg_d, fg_n, fg_e, cut_se[0], cut_se[1], None, ix, iy, -32, -16)

    Image.fromarray(bg_d, "RGBA").save(assets_root / "diorama_bg_diff.png")
    Image.fromarray(bg_n, "RGBA").save(assets_root / "diorama_bg_norm.png")
    Image.fromarray(fg_d, "RGBA").save(assets_root / "diorama_fg_diff.png")
    Image.fromarray(fg_n, "RGBA").save(assets_root / "diorama_fg_norm.png")
    return anchors


def main() -> None:
    repo_root = Path(__file__).resolve().parent.parent
    assets_root = repo_root / "preview/assets"
    tiles_dir = assets_root / "tiles"
    props_dir = assets_root / "props"
    tiles_dir.mkdir(parents=True, exist_ok=True)
    props_dir.mkdir(parents=True, exist_ok=True)

    # Floor tiles 64x32
    make_floor_base(13, "a").save(tiles_dir, "tile_slab_a")
    make_floor_base(29, "b").save(tiles_dir, "tile_slab_b")
    make_floor_cracked().save(tiles_dir, "tile_slab_cracked")
    make_floor_puddle().save(tiles_dir, "tile_puddle")
    make_floor_drain().save(tiles_dir, "tile_drain")
    make_floor_oil_stain().save(tiles_dir, "tile_oil_stain")

    # Walls 64x96 + Cutaway 64x40
    make_wall_base("nw", 17).save(tiles_dir, "wall_nw_plaster")
    make_wall_brick("nw").save(tiles_dir, "wall_nw_brick")
    make_wall_pipes("nw").save(tiles_dir, "wall_nw_pipes")
    make_wall_nw_window().save(tiles_dir, "wall_nw_window", save_emit=True)
    make_wall_nw_breaker().save(tiles_dir, "wall_nw_breaker", save_emit=True)

    make_wall_base("ne", 37).save(tiles_dir, "wall_ne_plaster")
    make_wall_brick("ne").save(tiles_dir, "wall_ne_brick")
    make_wall_pipes("ne").save(tiles_dir, "wall_ne_pipes")
    make_wall_ne_door().save(tiles_dir, "wall_ne_door", save_emit=True)

    make_wall_cutaway("sw").save(tiles_dir, "wall_cut_sw")
    make_wall_cutaway("se").save(tiles_dir, "wall_cut_se")

    # Props 3D isometricos
    make_prop_crate_wood(False).save(props_dir, "prop_crate_wood")
    make_prop_crate_wood(True).save(props_dir, "prop_crate_stack")
    make_prop_pillar_rebar().save(props_dir, "prop_pillar_rebar")
    make_prop_shelf_industrial().save(props_dir, "prop_shelf_industrial")
    make_prop_barrel_upright().save(props_dir, "prop_barrel_upright")
    make_prop_barrel_tipped().save(props_dir, "prop_barrel_tipped")
    make_prop_locker_rusted().save(props_dir, "prop_locker_rusted")
    make_prop_workbench_lamp().save(props_dir, "prop_workbench_lamp", save_emit=True)

    # Auditoria estrita
    stats = audit_assets(assets_root)

    # Folhas de inspecao + 3 renders reais 640x360 + camadas BG/FG para o preview HTML interativo
    build_atlas_sheet(assets_root)
    build_protagonist_showcase(assets_root)
    buf_d, buf_n, buf_e, anchors = render_diorama_buffers(assets_root)
    Image.fromarray(buf_d, "RGBA").save(assets_root / "diorama_fullbright.png")
    Image.fromarray(buf_n, "RGBA").save(assets_root / "diorama_normals.png")
    Image.fromarray(buf_e, "RGBA").save(assets_root / "diorama_emissive.png")
    lit = shade_diorama_25d(buf_d, buf_n, buf_e, anchors)
    Image.fromarray(lit, "RGBA").save(assets_root / "diorama_dark_flashlight.png")
    layered_anchors = export_layered_diorama(assets_root)

    # Manifest da paleta mestre
    pal_meta = {
        "version": "2.0.0-art-first",
        "style": "Hi-Bit Pixel Art (Eastward x Enigma do Medo x Resident Evil)",
        "resolution": [640, 360],
        "tile_iso_size": [64, 32],
        "lighting_mood": "Escuridao densa indigo-ardosia + cone de lanterna quente + pontos de luz raros (luar frio, LED vermelho, luminaria ambar)",
        "anchors": layered_anchors,
        "audit": stats,
        "palette": [
            {"name": k, "rgb": list(v), "hex": "#{:02x}{:02x}{:02x}".format(*v)}
            for k, v in PAL.items()
        ],
    }
    (assets_root / "warehouse_palette.json").write_text(json.dumps(pal_meta, indent=2, ensure_ascii=False), encoding="utf-8")

    print(f"[build_warehouse_art_v2] OK -> {stats}")
    print(f"[build_warehouse_art_v2] Anchors: {layered_anchors}")


if __name__ == "__main__":
    main()
