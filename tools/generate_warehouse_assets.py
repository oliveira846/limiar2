#!/usr/bin/env python3
"""
Gerador artesanal V2 de assets Hi-Bit Pixel Art + Normal Maps (*_n.png) para o Deposito (preview/warehouse_test)

Fiel a direcao de arte do print do criador (Eastward x Resident Evil x Signalis):
  - Piso industrial 64x32 em placas de concreto gasto com juntas escuras, rachaduras, pocinhas e trilha de sangue
  - Paredes altas verde-salvia descascadas com reboco irregular expondo tijolos, canos enferrujados,
    caixas eletricas, janela gradeada NW (brilho dourado) e porta metalica NE com degrau de concreto
  - Props isometricos 100% solidos (sem fendas): pilar central rachado com vergalhoes, estante metalica
    alta com topo enferrujado e latas coloridas, armario metalico alto (locker), caixote de madeira,
    tambor enferrujado tombado e entulho com poca de sangue
  - Zumbi Stalker 64x64 (~52px altura, pivo 32,60, silhueta anatomica corcunda, 16 cores curadas estilo Aseprite,
    sel-out colorido, zero #000000 chapado, alfa 100% binario 0/255) + Normal Map 2.5D
"""

from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
from typing import List, Tuple

import numpy as np
from PIL import Image


def new_canvas(w: int, h: int) -> np.ndarray:
    return np.zeros((h, w, 4), dtype=np.uint8)


def px(img: np.ndarray, x: int, y: int, col: Tuple[int, int, int]) -> None:
    h, w, _ = img.shape
    if 0 <= x < w and 0 <= y < h:
        img[y, x] = (col[0], col[1], col[2], 255)


def rect(img: np.ndarray, x: int, y: int, rw: int, rh: int, col: Tuple[int, int, int]) -> None:
    h, w, _ = img.shape
    x0 = max(0, x)
    y0 = max(0, y)
    x1 = min(w, x + rw)
    y1 = min(h, y + rh)
    if x1 > x0 and y1 > y0:
        img[y0:y1, x0:x1] = (col[0], col[1], col[2], 255)


def in_iso_64x32(x: int, y: int) -> bool:
    return abs(float(x) - 31.5) / 32.0 + abs(float(y) - 15.5) / 16.0 <= 1.0


def clamp_rgb(r: float, g: float, b: float) -> Tuple[int, int, int]:
    return (int(max(0, min(255, round(r)))), int(max(0, min(255, round(g)))), int(max(0, min(255, round(b)))))


def shade(col: Tuple[int, int, int], f: float) -> Tuple[int, int, int]:
    return clamp_rgb(col[0] * f, col[1] * f, col[2] * f)


def encode_normal(nx: np.ndarray, ny: np.ndarray, nz: np.ndarray, fg: np.ndarray) -> np.ndarray:
    h, w = fg.shape
    mag = np.sqrt(nx * nx + ny * ny + nz * nz)
    mag = np.where(mag < 1e-5, 1.0, mag)
    nx /= mag
    ny /= mag
    nz /= mag
    out = np.zeros((h, w, 4), dtype=np.uint8)
    out[:, :, 0] = np.where(fg, np.clip(np.round((nx * 0.5 + 0.5) * 255.0), 0, 255), 0).astype(np.uint8)
    out[:, :, 1] = np.where(fg, np.clip(np.round((ny * 0.5 + 0.5) * 255.0), 0, 255), 0).astype(np.uint8)
    out[:, :, 2] = np.where(fg, np.clip(np.round((nz * 0.5 + 0.5) * 255.0), 0, 255), 0).astype(np.uint8)
    out[:, :, 3] = np.where(fg, 255, 0).astype(np.uint8)
    return out


def make_plane_normal(diff: np.ndarray, mode: str = "floor", relief: float = 0.85, top_cy: float = 14.0, rx: float = 16.0) -> np.ndarray:
    h, w, _ = diff.shape
    fg = diff[:, :, 3] == 255
    lum = (0.299 * diff[:, :, 0] + 0.587 * diff[:, :, 1] + 0.114 * diff[:, :, 2]) / 255.0
    gx = np.zeros_like(lum)
    gy = np.zeros_like(lum)
    gx[:, 1:-1] = (lum[:, 2:] - lum[:, :-2]) * 0.5
    gy[1:-1, :] = (lum[2:, :] - lum[:-2, :]) * 0.5

    if mode == "floor":
        return encode_normal(-gx * relief, -gy * relief - 0.14, np.ones_like(lum) * 0.96, fg)
    if mode == "wall_nw":
        return encode_normal(np.ones_like(lum) * 0.44 - gx * relief, np.ones_like(lum) * 0.14 - gy * relief, np.ones_like(lum) * 0.86, fg)
    if mode == "wall_ne":
        return encode_normal(np.ones_like(lum) * -0.44 - gx * relief, np.ones_like(lum) * 0.14 - gy * relief, np.ones_like(lum) * 0.86, fg)
    if mode == "prism":
        yy, xx = np.mgrid[0:h, 0:w]
        cx = w * 0.5 - 0.5
        ry = rx * 0.5
        front_edge = top_cy + ry - np.abs(xx - cx) * 0.5
        is_top = yy < front_edge
        is_left = (~is_top) & (xx < w * 0.5)
        nx = np.where(is_top, 0.0, np.where(is_left, -0.44, 0.44)) - gx * relief
        ny = np.where(is_top, -0.18, 0.12) - gy * relief
        nz = np.where(is_top, 0.95, 0.85)
        return encode_normal(nx, ny, nz, fg)

    # rounded
    dist = np.zeros((h, w), dtype=np.float32)
    cur = fg.copy()
    step = 0
    while np.any(cur) and step < 12:
        dist += cur.astype(np.float32)
        er = np.zeros_like(cur)
        er[1:-1, 1:-1] = cur[1:-1, 1:-1] & cur[:-2, 1:-1] & cur[2:, 1:-1] & cur[1:-1, :-2] & cur[1:-1, 2:]
        cur = er
        step += 1
    dome = np.sqrt(np.clip(dist / max(1.0, float(dist.max())), 0.0, 1.0))
    height = dome * 0.78 + lum * fg.astype(np.float32) * 0.22
    hx = np.zeros_like(height)
    hy = np.zeros_like(height)
    hx[:, 1:-1] = (height[:, 2:] - height[:, :-2]) * 0.5
    hy[1:-1, :] = (height[2:, :] - height[:-2, :]) * 0.5
    return encode_normal(-hx * 2.3, -hy * 2.1 - 0.12, np.ones_like(height) * 0.88, fg)


# ==============================================================================
# Paleta Curada do Deposito (fiel ao print: piso concreto gasto, paredes verde-salvia, tijolo, ferrugem)
# ==============================================================================
FL_HI     = (132, 134, 124)
FL_A      = (108, 112, 106)
FL_B      = ( 96, 102, 100)
FL_SHAD   = ( 74,  80,  84)
FL_JOINT  = ( 24,  30,  40)
FL_GRIME  = ( 42,  48,  56)
FL_PUDDLE = ( 22,  28,  38)
FL_PUD_HI = ( 66,  78,  92)

BLOOD_HI  = (148,  30,  36)
BLOOD_MID = ( 96,  18,  26)
BLOOD_DK  = ( 54,  12,  20)

SAGE_HI   = (108, 138, 126)
SAGE_MID  = ( 82, 108, 100)
SAGE_SHAD = ( 56,  76,  76)
SAGE_DK   = ( 32,  44,  50)
BRICK_HI  = (118, 114, 104)
BRICK_MID = ( 88,  84,  80)
BRICK_DK  = ( 46,  48,  52)
PIPE_HI   = (150,  96,  66)
PIPE_MID  = (106,  64,  48)
PIPE_DK   = ( 58,  38,  34)
BOX_HI    = (122, 138, 134)
BOX_MID   = ( 78,  94,  96)
BOX_DK    = ( 38,  46,  54)

WIN_CORE  = (255, 240, 178)
WIN_WARM  = (246, 202, 106)
WIN_EDGE  = (220, 158,  70)
WIN_FRAME = ( 44,  48,  54)

STEEL_HI  = (118, 128, 140)
STEEL_MID = ( 76,  84,  96)
STEEL_DK  = ( 44,  50,  62)
STEEL_OUT = ( 22,  28,  38)

WOOD_HI   = (146, 108,  74)
WOOD_MID  = (108,  76,  52)
WOOD_SHAD = ( 70,  48,  36)
WOOD_OUT  = ( 38,  26,  24)

RUST_HI   = (162,  80,  48)
RUST_MID  = (112,  52,  34)
RUST_DK   = ( 64,  32,  28)


# ==============================================================================
# 1. TILES DE PISO 64x32
# ==============================================================================
def make_floor_tile(variant: str) -> Tuple[np.ndarray, np.ndarray]:
    img = new_canvas(64, 32)
    base = FL_A if variant in ("concrete_a", "cracked", "blood_trail") else FL_B
    for y in range(32):
        for x in range(64):
            if not in_iso_64x32(x, y):
                continue
            border = (
                not in_iso_64x32(x - 1, y)
                or not in_iso_64x32(x + 1, y)
                or not in_iso_64x32(x, y - 1)
                or not in_iso_64x32(x, y + 1)
            )
            col = base
            h = (x * 73856093) ^ (y * 19349663)
            if border:
                col = FL_JOINT
            elif (not in_iso_64x32(x, y - 2)) and y < 16:
                col = FL_HI
            elif (not in_iso_64x32(x, y + 2)) and y >= 16:
                col = FL_SHAD
            else:
                if (x * 7 + y * 13) % 37 == 0 and (h & 3) == 0:
                    col = FL_JOINT
                elif (x * 5 + y * 11) % 29 == 0:
                    col = FL_SHAD
                elif (x * 3 + y * 7) % 31 == 0:
                    col = FL_HI

                if variant == "cracked":
                    if abs((x - 16) * 0.45 - (y - 8)) < 0.85 and 16 <= x <= 46:
                        col = FL_JOINT
                    elif abs((x - 32) * -0.52 - (y - 16)) < 0.75 and 26 <= x <= 42 and y >= 14:
                        col = FL_JOINT
                    elif abs((x - 16) * 0.45 - (y - 7)) < 0.85 and 18 <= x <= 44:
                        col = FL_HI
                elif variant == "puddle":
                    dx = (x - 32.0) / 17.0
                    dy = (y - 16.0) / 8.5
                    d2 = dx * dx + dy * dy + 0.14 * math.sin(x * 0.35) * math.cos(y * 0.4)
                    if d2 < 0.72:
                        col = FL_PUD_HI if (0.36 < d2 < 0.56 and x < 35 and y < 17) else FL_PUDDLE
                    elif d2 < 0.92:
                        col = FL_GRIME
                elif variant == "blood_trail":
                    d_line = abs((x - 32.0) * 0.5 + (y - 16.0))
                    if d_line < 2.2:
                        col = BLOOD_HI if (d_line < 0.8 and (h & 3) != 0) else BLOOD_MID
                    elif d_line < 3.6 and ((x + y * 3) % 3 != 0):
                        col = BLOOD_DK
                    if abs(d_line - 5.5) < 0.9 and ((x * 5 + y) % 7 == 0):
                        col = BLOOD_DK
                elif variant == "grate":
                    in_in = abs(float(x) - 31.5) / 20.0 + abs(float(y) - 15.5) / 10.0 <= 1.0
                    if in_in:
                        col = STEEL_MID if ((x - 2 * y) % 5 in (0, 1)) else FL_PUDDLE
            px(img, x, y, col)
    return img, make_plane_normal(img, "floor", relief=0.90)


# ==============================================================================
# 2. PAREDES VERDE-SALVIA DESCASCADAS (64x96 e cutaway 64x48)
# ==============================================================================
def make_wall_panel(side: str, variant: str = "plain") -> Tuple[np.ndarray, np.ndarray]:
    is_cut = side.startswith("cut_")
    wall_h = 12 if is_cut else 62
    total_h = 34 + wall_h
    img = new_canvas(64, total_h)
    base_y_mid = total_h - 16

    if side in ("nw", "cut_se"):
        for x in range(0, 34):
            y_bot = int(round(base_y_mid - x * 0.5))
            for dh in range(wall_h):
                py = y_bot - dh
                if is_cut:
                    col = STEEL_HI if dh == wall_h - 1 else (STEEL_MID if dh >= wall_h - 4 else (STEEL_DK if dh > 1 else STEEL_OUT))
                    px(img, x, py, col)
                    continue

                col = SAGE_MID
                if dh < 8:
                    col = SAGE_DK if dh < 3 else SAGE_SHAD
                elif dh == 8:
                    col = STEEL_OUT
                elif dh >= wall_h - 3:
                    col = SAGE_HI if dh == wall_h - 2 else STEEL_OUT
                else:
                    if ((x * 5 + dh * 3) % 29 == 0) or (dh < 14 and (x % 3 == 0)):
                        col = SAGE_SHAD
                    elif (x + dh * 7) % 41 == 0:
                        col = SAGE_HI

                if variant == "brick":
                    # Rasgo irregular organico no reboco (nao circulo perfeito!)
                    nx = (x - 16.0) / 11.5
                    ny = (dh - 31.0) / 12.5
                    jagged = 0.24 * math.sin(x * 0.85 + dh * 0.22) + 0.16 * math.cos(dh * 0.65 - x * 0.3)
                    r2 = nx * nx + ny * ny + jagged
                    if r2 < 0.82:
                        if r2 > 0.62:
                            col = STEEL_OUT
                        else:
                            row_b = dh // 4
                            off_b = (row_b % 2) * 3
                            if (dh % 4 == 0) or ((x + off_b) % 6 == 0):
                                col = BRICK_DK
                            else:
                                col = BRICK_HI if ((x + row_b) % 3 == 0) else BRICK_MID

                elif variant == "pipes":
                    if x in (7, 8, 9, 14, 15, 16, 21, 22):
                        col = PIPE_HI if x in (7, 14, 21) else (PIPE_DK if x in (9, 16) else PIPE_MID)
                        if dh in (18, 36, 52):
                            col = STEEL_OUT

                elif variant == "breaker":
                    if 10 <= x <= 24 and 18 <= dh <= 38:
                        if x in (10, 24) or dh in (18, 38):
                            col = STEEL_OUT
                        elif x <= 14:
                            col = BOX_HI
                        else:
                            col = BOX_MID
                        if 15 <= x <= 21 and 27 <= dh <= 33:
                            col = BOX_DK
                        if x == 17 and dh == 30:
                            col = BLOOD_HI
                        if x == 19 and dh == 30:
                            col = (102, 217, 184)
                    elif x in (16, 18) and dh > 38:
                        col = PIPE_MID

                elif variant == "window_nw":
                    if 4 <= x <= 29 and 20 <= dh <= 48:
                        if x in (4, 5, 28, 29) or dh in (20, 21, 47, 48):
                            col = WIN_FRAME
                        elif x in (11, 17, 23) or dh in (29, 38):
                            col = WIN_FRAME
                        else:
                            col = WIN_CORE if dh >= 34 else (WIN_WARM if dh >= 25 else WIN_EDGE)

                px(img, x, py, col)

            # Topo solido sem buracos
            for t in range(1, 6):
                tx = max(0, x - t)
                ty = y_bot - wall_h - (t // 2)
                px(img, tx, ty, STEEL_OUT if t == 5 else (STEEL_DK if is_cut else SAGE_DK))
                px(img, tx, ty + 1, STEEL_DK if is_cut else SAGE_DK)

        return img, make_plane_normal(img, "wall_nw", relief=0.85)

    # side in ("ne", "cut_sw")
    for x in range(30, 64):
        y_bot = int(round(base_y_mid - 16 + (x - 32) * 0.5))
        for dh in range(wall_h):
            py = y_bot - dh
            if is_cut:
                col = STEEL_MID if dh == wall_h - 1 else (STEEL_DK if dh >= wall_h - 4 else STEEL_OUT)
                px(img, x, py, col)
                continue

            col = SAGE_SHAD
            if dh < 8:
                col = STEEL_OUT if dh < 3 else SAGE_DK
            elif dh == 8:
                col = STEEL_OUT
            elif dh >= wall_h - 3:
                col = SAGE_MID if dh == wall_h - 2 else STEEL_OUT
            else:
                if ((x * 5 + dh * 3) % 27 == 0) or (dh < 15 and (x % 3 == 0)):
                    col = SAGE_DK
                elif (x + dh * 5) % 43 == 0:
                    col = SAGE_MID

            if variant == "brick":
                nx = (x - 46.0) / 11.5
                ny = (dh - 32.0) / 12.5
                jagged = 0.22 * math.cos(x * 0.8 - dh * 0.25) + 0.16 * math.sin(dh * 0.7)
                r2 = nx * nx + ny * ny + jagged
                if r2 < 0.82:
                    if r2 > 0.62:
                        col = STEEL_OUT
                    else:
                        row_b = dh // 4
                        off_b = (row_b % 2) * 3
                        if (dh % 4 == 0) or ((x + off_b) % 6 == 0):
                            col = STEEL_OUT
                        else:
                            col = BRICK_MID if ((x + row_b) % 3 == 0) else BRICK_DK

            elif variant == "breaker":
                if 39 <= x <= 53 and 18 <= dh <= 38:
                    if x in (39, 53) or dh in (18, 38):
                        col = STEEL_OUT
                    elif x >= 49:
                        col = BOX_MID
                    else:
                        col = BOX_DK
                    if 42 <= x <= 48 and 27 <= dh <= 33:
                        col = STEEL_OUT
                elif x in (45, 47) and dh > 38:
                    col = PIPE_DK

            elif variant == "door_ne":
                if 35 <= x <= 58 and 0 <= dh <= 48:
                    if x in (35, 36, 57, 58) or dh in (47, 48):
                        col = STEEL_OUT
                    elif dh in (24, 25):
                        col = STEEL_HI
                    elif 41 <= x <= 51 and 31 <= dh <= 41:
                        col = (26, 34, 46) if ((x + dh) % 2 == 0) else STEEL_DK
                    elif 52 <= x <= 55 and 20 <= dh <= 25:
                        col = BLOOD_HI if (x in (53, 54) and dh in (22, 23)) else WIN_EDGE
                    else:
                        col = STEEL_MID if (x % 4 != 0) else STEEL_DK

            px(img, x, py, col)

        for t in range(1, 6):
            tx = min(63, x + t)
            ty = y_bot - wall_h - (t // 2)
            px(img, tx, ty, STEEL_OUT if t == 5 else (STEEL_OUT if is_cut else SAGE_DK))
            px(img, tx, ty + 1, STEEL_OUT if is_cut else SAGE_DK)

    if variant == "door_ne":
        for x in range(34, 60):
            yb = int(round(base_y_mid - 16 + (x - 32) * 0.5))
            for dy in range(0, 8):
                px(img, x - dy, yb + (dy // 2), FL_HI if dy < 3 else (FL_B if dy < 6 else FL_JOINT))
                px(img, x - dy, yb + (dy // 2) + 1, FL_B if dy < 5 else FL_JOINT)

    return img, make_plane_normal(img, "wall_ne", relief=0.85)


def make_window_glow_overlay() -> np.ndarray:
    """Mascara unshaded brilhante dos vidros da janela NW (sempre quente/dourada mesmo no escuro!)."""
    img = new_canvas(64, 96)
    base_y_mid = 80
    for x in range(5, 29):
        y_bot = int(round(base_y_mid - x * 0.5))
        for dh in range(21, 47):
            if x in (11, 17, 23) or dh in (29, 38):
                continue
            py = y_bot - dh
            col = WIN_CORE if dh >= 35 else (WIN_WARM if dh >= 26 else WIN_EDGE)
            px(img, x, py, col)
    return img


# ==============================================================================
# 3. PROPS ISOMETRICOS 100% SOLIDOS (corrigido front_edge = top_cy + ry - abs(x-cx)*0.5!)
# ==============================================================================
def make_pillar_cracked() -> Tuple[np.ndarray, np.ndarray]:
    """Pilar central alto de concreto rachado (40x86, pivo 20, 78) — prisma solido sem fendas!"""
    img = new_canvas(40, 86)
    cx, top_cy, rx, ry, h = 20.0, 14.0, 12.0, 6.0, 58

    # Faces frontais (esquerda SW e direita SE) alinhadas EXATAMENTE a aresta inferior do losango!
    for x in range(8, 32):
        y_front = int(round(top_cy + ry - abs(float(x) - 19.5) * 0.5))
        is_left = x < 20
        base = FL_A if is_left else FL_SHAD
        for dh in range(h):
            py = y_front + dh
            # Altura relativa de baixo para cima: u = h - 1 - dh
            u = h - 1 - dh
            col = base
            if x in (8, 31) or dh == h - 1:
                col = STEEL_OUT
            elif dh == 0:
                col = FL_HI if is_left else FL_JOINT
            elif x in (19, 20):
                col = FL_HI if is_left else FL_JOINT
            elif u < 16:
                col = FL_GRIME if is_left else STEEL_OUT
            elif u == 16:
                col = FL_JOINT
            elif (x * 3 + dh * 5) % 23 == 0:
                col = shade(base, 0.88)

            # Concreto quebrado expondo vergalhoes no meio (u in 32..46)
            bx = (x - 19.5) / 5.2
            by = (u - 39.0) / 7.5
            r2 = bx * bx + by * by + 0.16 * math.sin(u * 0.7 + x * 0.4)
            if r2 < 0.85:
                if r2 > 0.56:
                    col = FL_JOINT
                else:
                    col = RUST_HI if (x in (17, 21) and u % 3 == 0) else (RUST_DK if x in (17, 21) else (24, 28, 38))
            px(img, x, py, col)

    # Topo isometrico fechado
    for y in range(6, 22):
        for x in range(8, 32):
            d = abs(float(x) - 19.5) / rx + abs(float(y) - (top_cy - 0.5)) / ry
            if d <= 1.0:
                px(img, x, y, STEEL_OUT if d > 0.84 else FL_HI)
    return img, make_plane_normal(img, "prism", relief=0.90, top_cy=top_cy, rx=rx)


def make_locker_tall() -> Tuple[np.ndarray, np.ndarray]:
    """Armario metalico alto (locker industrial, 44x78, pivo 22, 70) — prisma solido!"""
    img = new_canvas(44, 78)
    top_cy, rx, ry, h = 12.0, 15.0, 7.5, 50

    for x in range(7, 37):
        y_front = int(round(top_cy + ry - abs(float(x) - 21.5) * 0.5))
        is_left = x < 22
        base = STEEL_MID if is_left else STEEL_DK
        for dh in range(h):
            py = y_front + dh
            u = h - 1 - dh
            col = base
            if x in (7, 36) or dh == h - 1:
                col = STEEL_OUT
            elif dh == 0:
                col = STEEL_HI if is_left else STEEL_MID
            elif x in (21, 22):
                col = STEEL_HI if is_left else STEEL_OUT
            elif (not is_left) and (25 <= x <= 33):
                if u in (38, 41, 44, 9, 12):
                    col = STEEL_OUT  # frestas de ventilacao
                elif x == 25 and u in (24, 25, 26):
                    col = WIN_EDGE   # puxador metalico
            elif is_left and ((x + dh * 3) % 29 == 0):
                col = RUST_DK
            px(img, x, py, col)

    for y in range(4, 22):
        for x in range(7, 37):
            d = abs(float(x) - 21.5) / rx + abs(float(y) - (top_cy - 0.5)) / ry
            if d <= 1.0:
                px(img, x, y, STEEL_OUT if d > 0.85 else STEEL_HI)
    return img, make_plane_normal(img, "prism", relief=0.88, top_cy=top_cy, rx=rx)


def make_crate_wood() -> Tuple[np.ndarray, np.ndarray]:
    """Caixote de madeira solido (48x46, pivo 24, 40) — zero fendas!"""
    img = new_canvas(48, 46)
    top_cy, rx, ry, h = 12.0, 17.0, 8.5, 20

    for x in range(7, 41):
        y_front = int(round(top_cy + ry - abs(float(x) - 23.5) * 0.5))
        is_left = x < 24
        base = WOOD_MID if is_left else WOOD_SHAD
        for dh in range(h):
            py = y_front + dh
            col = base
            if x in (7, 8, 23, 24, 39, 40) or dh in (0, 1, h - 1, h - 2):
                col = WOOD_OUT
            elif x in (9, 25) and dh == 2:
                col = WOOD_HI if is_left else WOOD_MID
            else:
                # Travessa diagonal + tabuas horizontais
                local_x = (x - 9) if is_left else (x - 25)
                if abs(local_x - dh * 0.72) <= 1.1:
                    col = WOOD_HI if is_left else WOOD_MID
                elif dh in (6, 12):
                    col = WOOD_OUT
            px(img, x, py, col)

    for y in range(3, 22):
        for x in range(7, 41):
            d = abs(float(x) - 23.5) / rx + abs(float(y) - (top_cy - 0.5)) / ry
            if d <= 1.0:
                if d > 0.86:
                    col = WOOD_OUT
                elif ((x + y * 2) % 7) == 0:
                    col = WOOD_MID
                else:
                    col = WOOD_HI
                px(img, x, y, col)
    return img, make_plane_normal(img, "prism", relief=0.88, top_cy=top_cy, rx=rx)


def make_shelf_cans() -> Tuple[np.ndarray, np.ndarray]:
    """Estante metalica industrial ALTA 100% solida com topo enferrujado e latas coloridas (64x72, pivo 32, 62)."""
    img = new_canvas(64, 72)

    # 4 postes traseiros/laterais
    for x, y0, y1 in [(11, 20, 56), (37, 7, 43), (53, 15, 51)]:
        rect(img, x - 1, y0, 3, y1 - y0, STEEL_OUT)
        rect(img, x, y0, 1, y1 - y0, STEEL_MID)

    # Funcao auxiliar: desenha prateleira isometrica SOLIDA (paralelogramo sem fendas!)
    # Paralelogramo alinhado ao eixo NW (comprimento L=28 ao longo de (+1, -0.5) e profundidade D=16 ao longo de (+1, +0.5))
    def draw_solid_shelf(x_orig: int, y_orig: int, rusty: bool) -> None:
        for py in range(y_orig - 18, y_orig + 14):
            for px_i in range(x_orig - 1, x_orig + 46):
                # Resolve (px_i - x_orig) = u + v; (py - y_orig) = -0.5*u + 0.5*v
                dx = float(px_i - x_orig)
                dy = float(py - y_orig)
                u = 0.5 * dx - dy       # 0..27 (comprimento NW)
                v = 0.5 * dx + dy       # 0..15 (profundidade SE)
                if 0.0 <= u <= 27.0 and 0.0 <= v <= 15.0:
                    edge = (u < 1.3 or u > 25.7 or v < 1.3 or v > 13.7)
                    if edge:
                        col = STEEL_OUT
                    elif rusty:
                        h = (px_i * 11 + py * 7) % 13
                        col = RUST_HI if h < 4 else (RUST_MID if h < 8 else STEEL_MID)
                    else:
                        col = STEEL_HI if v < 4.0 else STEEL_MID
                    px(img, px_i, py, col)
                    # Borda frontal vertical 2px de espessura
                    if v > 13.0 or u < 1.6:
                        px(img, px_i, py + 1, STEEL_DK)
                        px(img, px_i, py + 2, STEEL_OUT)

    can_cols = [(194, 72, 52), (222, 170, 56), (94, 148, 138), (168, 86, 54), (178, 180, 172)]

    # 3 prateleiras de baixo para cima
    for idx_s, y_orig in enumerate((48, 34, 20)):
        draw_solid_shelf(11, y_orig, rusty=(idx_s == 2))
        if idx_s < 2:
            # 5 latas/potes bem solidos sobre cada prateleira
            for c_i in range(5):
                cx = 16 + c_i * 5 + idx_s
                cy = y_orig + 2 - int(round(c_i * 2.5))
                cc = can_cols[(c_i + idx_s * 2) % len(can_cols)]
                rect(img, cx - 1, cy - 7, 5, 7, STEEL_OUT)
                rect(img, cx, cy - 6, 3, 5, cc)
                rect(img, cx, cy - 6, 3, 1, shade(cc, 1.25))

    # Postes frontais (na frente das prateleiras)
    for x, y0, y1 in [(27, 28, 63), (53, 15, 51)]:
        rect(img, x - 1, y0, 2, y1 - y0, STEEL_OUT)
        px(img, x, y0, STEEL_HI)
    return img, make_plane_normal(img, "rounded", relief=0.88)


def make_barrel_tipped() -> Tuple[np.ndarray, np.ndarray]:
    img = new_canvas(44, 32)
    for y in range(6, 26):
        for x in range(8, 36):
            u = (x - 22.0) * 0.85 + (y - 16.0) * 0.45
            v = -(x - 22.0) * 0.42 + (y - 16.0) * 0.90
            if abs(u) <= 11.0 and abs(v) <= 6.2:
                if abs(u) > 9.8 or abs(v) > 5.2:
                    col = STEEL_OUT
                elif abs(u) < 1.2:
                    col = RUST_DK
                elif v < -1.5:
                    col = RUST_HI
                elif v < 2.2:
                    col = RUST_MID
                else:
                    col = RUST_DK
                px(img, x, y, col)
    for y in range(14, 27):
        for x in range(7, 19):
            dx = (x - 13.0) / 5.0
            dy = (y - 20.5) / 5.0
            d2 = dx * dx + dy * dy
            if d2 <= 1.0:
                px(img, x, y, STEEL_OUT if d2 > 0.65 else FL_PUDDLE)
    return img, make_plane_normal(img, "rounded", relief=0.90)


def make_rubble_blood() -> Tuple[np.ndarray, np.ndarray]:
    img = new_canvas(48, 34)
    for y in range(10, 31):
        for x in range(6, 42):
            dx = (x - 24.0) / 16.0
            dy = (y - 21.0) / 8.0
            d2 = dx * dx + dy * dy + 0.18 * math.sin(x * 0.5) * math.cos(y * 0.6)
            if d2 < 0.88:
                px(img, x, y, BLOOD_HI if d2 < 0.35 else (BLOOD_MID if d2 < 0.65 else BLOOD_DK))
    for y in range(6, 23):
        for x in range(15, 34):
            if y >= 8 + abs(x - 23) // 2 and y <= 22 - abs(x - 24) // 4:
                is_edge = (x in (15, 33) or y == 22 - abs(x - 24) // 4)
                col = STEEL_OUT if is_edge else (FL_HI if x < 23 and y < 15 else (FL_A if x < 24 else FL_SHAD))
                px(img, x, y, col)
    rect(img, 20, 16, 5, 4, BLOOD_MID)
    rect(img, 22, 17, 2, 2, BLOOD_HI)
    return img, make_plane_normal(img, "rounded", relief=0.90)


# ==============================================================================
# 4. ZUMBI STALKER 64x64 (silhueta anatomica artesanal, ~52px altura, 16 cores Aseprite)
# ==============================================================================
Z_PAL = {
    "SKIN_HI":   (168, 170, 152),
    "SKIN_MID":  (124, 128, 112),
    "SKIN_SHAD": ( 78,  84,  76),
    "COAT_HI":   (114, 104,  90),
    "COAT_MID":  ( 78,  72,  64),
    "COAT_SHAD": ( 48,  46,  48),
    "PANTS_HI":  ( 66,  68,  76),
    "PANTS_DK":  ( 36,  40,  50),
    "BLOOD_HI":  (154,  38,  44),
    "BLOOD_DK":  ( 88,  20,  28),
    "HAIR_DK":   ( 44,  40,  42),
    "BOOT_MID":  ( 74,  56,  46),
    "BOOT_DK":   ( 42,  32,  32),
    "EYE_GLOW":  (232,  92,  64),
    "OUT_COOL":  ( 22,  26,  38),
    "OUT_WARM":  ( 46,  26,  30),
}


def draw_capsule(
    img: np.ndarray,
    x0: float,
    y0: float,
    x1: float,
    y1: float,
    r0: float,
    r1: float,
    c_hi: Tuple[int, int, int],
    c_mid: Tuple[int, int, int],
    c_sh: Tuple[int, int, int],
) -> None:
    rmax = max(r0, r1)
    min_x = max(0, int(math.floor(min(x0, x1) - rmax - 1)))
    max_x = min(img.shape[1] - 1, int(math.ceil(max(x0, x1) + rmax + 1)))
    min_y = max(0, int(math.floor(min(y0, y1) - rmax - 1)))
    max_y = min(img.shape[0] - 1, int(math.ceil(max(y0, y1) + rmax + 1)))
    vx, vy = x1 - x0, y1 - y0
    l2 = vx * vx + vy * vy
    for y in range(min_y, max_y + 1):
        for x in range(min_x, max_x + 1):
            t = 0.0 if l2 < 1e-4 else max(0.0, min(1.0, ((x - x0) * vx + (y - y0) * vy) / l2))
            r = r0 + (r1 - r0) * t
            dx = x - (x0 + t * vx)
            dy = y - (y0 + t * vy)
            if dx * dx + dy * dy <= r * r:
                col = c_hi if (dx > 0.22 * r or dy < -0.35 * r) else (c_sh if (dx < -0.28 * r or dy > 0.38 * r) else c_mid)
                px(img, x, y, col)


def apply_sel_out_zombie(cell: np.ndarray) -> np.ndarray:
    h, w, _ = cell.shape
    fg = cell[:, :, 3] == 255
    out = cell.copy()
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            if fg[y, x]:
                continue
            if not (fg[y - 1, x] or fg[y + 1, x] or fg[y, x - 1] or fg[y, x + 1]):
                continue
            warm = False
            for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                if fg[y + dy, x + dx]:
                    if int(cell[y + dy, x + dx, 0]) > int(cell[y + dy, x + dx, 2]) + 28:
                        warm = True
                        break
            px(out, x, y, Z_PAL["OUT_WARM"] if warm else Z_PAL["OUT_COOL"])
    return out


def draw_zombie_frame(pose: str, k: int, is_back: bool) -> np.ndarray:
    """Silhueta organica corcunda com joelhos dobrados, casaco rasgado e bracos articulados (cotovelo + mao)."""
    cell = new_canvas(64, 64)
    bob = 0.0
    l_foot, r_foot = (-4.0, 58.0), (5.0, 58.0)
    l_knee, r_knee = (-1.0, 48.0), (5.0, 47.0)
    la_reach, ra_reach = (11.0, 3.0), (15.0, 1.0)
    lean_x = 4.5
    head_fwd = 3.5

    if pose == "walk":
        # 6 frames de caminhada arrastada com joelhos flexionados (mancar pesado!)
        steps = [
            ((-6, 58), ( 7, 57), (-2, 48), ( 6, 47),  1.0, (10, 3), (14, 1)),
            ((-8, 57), ( 8, 58), (-4, 48), ( 6, 48),  0.0, (12, 2), (16, 0)),  # CONTATO 1
            ((-2, 58), ( 3, 57), ( 0, 47), ( 4, 47), -1.0, ( 9, 4), (13, 2)),
            (( 5, 57), (-5, 58), ( 5, 47), (-2, 48),  1.0, (11, 3), (15, 1)),
            (( 8, 58), (-7, 57), ( 6, 48), (-4, 48),  1.8, (13, 2), (16, 0)),  # CONTATO 2
            (( 3, 57), (-1, 58), ( 3, 47), ( 0, 48),  0.0, (10, 4), (13, 2)),
        ]
        l_foot, r_foot, l_knee, r_knee, bob, la_reach, ra_reach = steps[k % 6]
    elif pose == "idle":
        bob = 0.0 if (k % 2 == 0) else 1.5
        la_reach, ra_reach = (8.0, 5.0 + bob), (12.0, 3.0 + bob)
    elif pose == "attack":
        atk = [
            (1.5, 1.0, ( 3, -3), ( 7, -2), (-5, 58), (6, 58)),
            (8.0, 5.0, (16,  0), (19,  2), (-7, 58), (8, 58)),
            (5.0, 3.5, (12,  4), (14,  5), (-5, 58), (7, 58)),
        ][k % 3]
        lean_x, head_fwd, la_reach, ra_reach, l_foot, r_foot = atk
        l_knee, r_knee = (l_foot[0] * 0.4 + 1, 48.0), (r_foot[0] * 0.5 + 2, 47.0)
    elif pose == "stagger":
        lean_x, head_fwd, bob = -2.5, -2.5, -1.0
        la_reach, ra_reach = (4.0, -5.0), (8.0, -4.0)
    elif pose == "down":
        draw_capsule(cell, 15, 54, 45, 56, 4.4, 4.8, Z_PAL["COAT_HI"], Z_PAL["COAT_MID"], Z_PAL["COAT_SHAD"])
        draw_capsule(cell, 11, 55, 22, 57, 3.4, 3.6, Z_PAL["PANTS_HI"], Z_PAL["PANTS_DK"], Z_PAL["PANTS_DK"])
        draw_capsule(cell, 43, 52, 48, 54, 4.2, 3.6, Z_PAL["SKIN_HI"], Z_PAL["SKIN_MID"], Z_PAL["SKIN_SHAD"])
        rect(cell, 25, 53, 9, 4, Z_PAL["BLOOD_DK"])
        rect(cell, 27, 54, 5, 2, Z_PAL["BLOOD_HI"])
        return apply_sel_out_zombie(cell)

    cx = 29.0
    hip_x = cx + lean_x * 0.22
    hip_y = 37.5 + bob
    sh_x = cx + lean_x
    sh_y = 21.0 + bob

    # 1. Braco de tras (cotovelo articulado + antebraco + mao)
    if not is_back:
        ra_elx = sh_x + 3 + ra_reach[0] * 0.52
        ra_ely = sh_y + 5 + ra_reach[1] * 0.65
        ra_hx = sh_x + 3 + ra_reach[0]
        ra_hy = sh_y + 4 + ra_reach[1]
        draw_capsule(cell, sh_x + 3, sh_y + 2, ra_elx, ra_ely, 2.3, 2.0, Z_PAL["COAT_MID"], Z_PAL["COAT_SHAD"], Z_PAL["COAT_SHAD"])
        draw_capsule(cell, ra_elx, ra_ely, ra_hx, ra_hy, 1.9, 1.7, Z_PAL["COAT_MID"], Z_PAL["COAT_SHAD"], Z_PAL["COAT_SHAD"])
        draw_capsule(cell, ra_hx, ra_hy, ra_hx + 2.2, ra_hy + 1.0, 1.8, 1.5, Z_PAL["SKIN_HI"], Z_PAL["SKIN_MID"], Z_PAL["SKIN_SHAD"])

    # 2. Pernas articuladas (coxa -> joelho -> bota)
    # Perna direita (fundo)
    draw_capsule(cell, hip_x + 2, hip_y, cx + r_knee[0], r_knee[1], 3.1, 2.6, Z_PAL["PANTS_HI"], Z_PAL["PANTS_DK"], Z_PAL["PANTS_DK"])
    draw_capsule(cell, cx + r_knee[0], r_knee[1], cx + r_foot[0], r_foot[1] - 1, 2.5, 2.1, Z_PAL["PANTS_HI"], Z_PAL["PANTS_DK"], Z_PAL["PANTS_DK"])
    rect(cell, int(round(cx + r_foot[0])) - 2, int(round(r_foot[1])) - 2, 6, 3, Z_PAL["BOOT_DK"])
    rect(cell, int(round(cx + r_foot[0])) - 1, int(round(r_foot[1])) - 2, 4, 1, Z_PAL["BOOT_MID"])

    # Perna esquerda (frente)
    draw_capsule(cell, hip_x - 2, hip_y, cx + l_knee[0], l_knee[1], 3.2, 2.7, Z_PAL["PANTS_HI"], Z_PAL["PANTS_DK"], Z_PAL["PANTS_DK"])
    draw_capsule(cell, cx + l_knee[0], l_knee[1], cx + l_foot[0], l_foot[1] - 1, 2.6, 2.2, Z_PAL["PANTS_HI"], Z_PAL["PANTS_DK"], Z_PAL["PANTS_DK"])
    rect(cell, int(round(cx + l_foot[0])) - 2, int(round(l_foot[1])) - 2, 6, 3, Z_PAL["BOOT_DK"])
    rect(cell, int(round(cx + l_foot[0])) - 1, int(round(l_foot[1])) - 2, 4, 1, Z_PAL["BOOT_MID"])

    # 3. Torso corcunda com casaco rasgado (barra irregular sobre o quadril)
    draw_capsule(cell, hip_x - 1, hip_y + 2, sh_x - 1, sh_y + 1, 5.2, 6.4, Z_PAL["COAT_HI"], Z_PAL["COAT_MID"], Z_PAL["COAT_SHAD"])
    # Corcunda nos ombros / gola rasgada
    draw_capsule(cell, sh_x - 3, sh_y + 1, sh_x + 2, sh_y, 3.6, 3.2, Z_PAL["COAT_HI"], Z_PAL["COAT_MID"], Z_PAL["COAT_SHAD"])
    # Manchas de sangue no peito/costas
    rect(cell, int(sh_x) - 3, int(sh_y) + 6, 5, 5, Z_PAL["BLOOD_DK"])
    rect(cell, int(sh_x) - 1, int(sh_y) + 7, 2, 3, Z_PAL["BLOOD_HI"])

    # 4. Cabeca anatomica oval inclinada para frente (cranio + queixo, sem bloco quadrado!)
    hx = sh_x + head_fwd
    hy = sh_y - 5.5
    # Cranio superior arredondado + mandibula mais estreita embaixo
    draw_capsule(cell, hx - 0.5, hy - 2.0, hx + 0.8, hy + 2.2, 4.6, 3.3, Z_PAL["SKIN_HI"], Z_PAL["SKIN_MID"], Z_PAL["SKIN_SHAD"])
    if is_back:
        draw_capsule(cell, hx - 1.0, hy - 2.5, hx - 0.5, hy + 1.0, 4.2, 3.5, Z_PAL["HAIR_DK"], Z_PAL["HAIR_DK"], Z_PAL["OUT_COOL"])
    else:
        # Cabelo ralo no topo/nuca
        draw_capsule(cell, hx - 2.0, hy - 4.0, hx + 1.0, hy - 4.2, 2.2, 1.8, Z_PAL["HAIR_DK"], Z_PAL["HAIR_DK"], Z_PAL["OUT_COOL"])
        # Orbitas oculares fundas + brilho sutil + boca entreaberta
        px(cell, int(hx) + 1, int(hy) - 1, Z_PAL["OUT_COOL"])
        px(cell, int(hx) + 2, int(hy) - 1, Z_PAL["EYE_GLOW"])
        px(cell, int(hx) + 3, int(hy) - 1, Z_PAL["OUT_COOL"])
        px(cell, int(hx) + 1, int(hy) + 2, Z_PAL["BLOOD_DK"])
        px(cell, int(hx) + 2, int(hy) + 2, Z_PAL["BLOOD_HI"])

    # 5. Braco frontal articulado (ombro -> cotovelo -> antebraco -> garra)
    la_elx = sh_x - 2 + la_reach[0] * 0.50
    la_ely = sh_y + 6 + la_reach[1] * 0.65
    la_hx = sh_x - 1 + la_reach[0]
    la_hy = sh_y + 5 + la_reach[1]
    draw_capsule(cell, sh_x - 3, sh_y + 2, la_elx, la_ely, 2.5, 2.1, Z_PAL["COAT_HI"], Z_PAL["COAT_MID"], Z_PAL["COAT_SHAD"])
    draw_capsule(cell, la_elx, la_ely, la_hx, la_hy, 2.0, 1.7, Z_PAL["COAT_HI"], Z_PAL["COAT_MID"], Z_PAL["COAT_SHAD"])
    draw_capsule(cell, la_hx, la_hy, la_hx + 2.4, la_hy + 1.2, 1.8, 1.4, Z_PAL["SKIN_HI"], Z_PAL["SKIN_MID"], Z_PAL["SKIN_SHAD"])
    px(cell, int(la_hx + 2), int(la_hy + 2), Z_PAL["BLOOD_HI"])

    return apply_sel_out_zombie(cell)


def build_zombie_sheet(out_sprites: Path) -> None:
    cols, rows, cell_sz = 8, 4, 64
    diff = np.zeros((rows * cell_sz, cols * cell_sz, 4), dtype=np.uint8)
    norm = np.zeros((rows * cell_sz, cols * cell_sz, 4), dtype=np.uint8)

    def place(c_arr: np.ndarray, col: int, row: int) -> None:
        ys = np.where(c_arr[:, :, 3] == 255)[0]
        shifted = c_arr
        if len(ys) and not (row == 3 and col == 7):
            dy = 59 - int(ys.max())
            if dy != 0:
                shifted = np.zeros_like(c_arr)
                if dy > 0:
                    shifted[dy:, :, :] = c_arr[:-dy, :, :]
                else:
                    shifted[:dy, :, :] = c_arr[-dy:, :, :]
        n_arr = make_plane_normal(shifted, "rounded", relief=0.82)
        diff[row * cell_sz:(row + 1) * cell_sz, col * cell_sz:(col + 1) * cell_sz] = shifted
        norm[row * cell_sz:(row + 1) * cell_sz, col * cell_sz:(col + 1) * cell_sz] = n_arr

    for k in range(6):
        place(draw_zombie_frame("walk", k, False), k, 0)
        place(draw_zombie_frame("walk", k, True), k, 1)
    for k in range(2):
        place(draw_zombie_frame("idle", k, False), 6 + k, 0)
        place(draw_zombie_frame("idle", k, True), 6 + k, 1)
    for k in range(3):
        place(draw_zombie_frame("attack", k, False), k, 2)
        place(draw_zombie_frame("attack", k, True), 3 + k, 2)
    place(draw_zombie_frame("stagger", 0, False), 0, 3)
    place(draw_zombie_frame("stagger", 0, True), 1, 3)
    place(draw_zombie_frame("down", 0, False), 7, 3)

    Image.fromarray(diff, "RGBA").save(out_sprites / "zombie_stalker.png", optimize=True)
    Image.fromarray(norm, "RGBA").save(out_sprites / "zombie_stalker_n.png", optimize=True)

    meta = {
        "schema_version": 1,
        "character": "Zumbi Stalker (Deposito)",
        "cell_width": 64,
        "cell_height": 64,
        "sheet_width": 512,
        "sheet_height": 256,
        "columns": 8,
        "rows": 4,
        "pivot": {"x": 32, "y": 60},
        "alpha_mode": "binary_0_255",
        "palette_count": len(Z_PAL),
        "palette": [{"name": k, "rgb": list(v), "hex": "#{:02x}{:02x}{:02x}".format(*v)} for k, v in Z_PAL.items()],
        "animations": {
            "walk_front":    {"row": 0, "start_col": 0, "frames": 6, "fps": 6.5, "footstep_frames": [1, 4]},
            "idle_front":    {"row": 0, "start_col": 6, "frames": 2, "fps": 2.4, "footstep_frames": []},
            "walk_back":     {"row": 1, "start_col": 0, "frames": 6, "fps": 6.5, "footstep_frames": [1, 4]},
            "idle_back":     {"row": 1, "start_col": 6, "frames": 2, "fps": 2.4, "footstep_frames": []},
            "attack_front":  {"row": 2, "start_col": 0, "frames": 3, "fps": 7.5, "footstep_frames": []},
            "attack_back":   {"row": 2, "start_col": 3, "frames": 3, "fps": 7.5, "footstep_frames": []},
            "stagger_front": {"row": 3, "start_col": 0, "frames": 1, "fps": 1.0, "footstep_frames": []},
            "stagger_back":  {"row": 3, "start_col": 1, "frames": 1, "fps": 1.0, "footstep_frames": []},
            "down":          {"row": 3, "start_col": 7, "frames": 1, "fps": 1.0, "footstep_frames": []},
        },
    }
    (out_sprites / "zombie_stalker.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")


def save_pair(base_dir: Path, name: str, pair: Tuple[np.ndarray, np.ndarray]) -> None:
    d, n = pair
    Image.fromarray(d, "RGBA").save(base_dir / f"{name}.png", optimize=True)
    Image.fromarray(n, "RGBA").save(base_dir / f"{name}_n.png", optimize=True)


def main() -> None:
    parser = argparse.ArgumentParser(description="Gera assets V2 do Deposito fiel ao print + Zumbi Stalker")
    parser.add_argument("--out-dir", type=str, default="preview/warehouse_test/assets")
    args = parser.parse_args()

    repo = Path(__file__).resolve().parent.parent
    out_root = Path(args.out_dir)
    if not out_root.is_absolute():
        out_root = repo / out_root

    tiles = out_root / "tiles"
    props = out_root / "props"
    sprites = out_root / "sprites"
    for d in (tiles, props, sprites):
        d.mkdir(parents=True, exist_ok=True)

    # Piso 64x32
    save_pair(tiles, "tile_concrete_a", make_floor_tile("concrete_a"))
    save_pair(tiles, "tile_concrete_b", make_floor_tile("concrete_b"))
    save_pair(tiles, "tile_concrete_cracked", make_floor_tile("cracked"))
    save_pair(tiles, "tile_puddle", make_floor_tile("puddle"))
    save_pair(tiles, "tile_blood_trail", make_floor_tile("blood_trail"))
    save_pair(tiles, "tile_grate", make_floor_tile("grate"))

    # Paredes verde-salvia NW/NE + janela NW + brilho unshaded da janela + porta NE + muretas cutaway
    save_pair(tiles, "wall_nw_plain", make_wall_panel("nw", "plain"))
    save_pair(tiles, "wall_nw_brick", make_wall_panel("nw", "brick"))
    save_pair(tiles, "wall_nw_pipes", make_wall_panel("nw", "pipes"))
    save_pair(tiles, "wall_nw_breaker", make_wall_panel("nw", "breaker"))
    save_pair(tiles, "wall_nw_window", make_wall_panel("nw", "window_nw"))
    Image.fromarray(make_window_glow_overlay(), "RGBA").save(tiles / "wall_nw_window_glow.png", optimize=True)
    save_pair(tiles, "wall_ne_plain", make_wall_panel("ne", "plain"))
    save_pair(tiles, "wall_ne_brick", make_wall_panel("ne", "brick"))
    save_pair(tiles, "wall_ne_breaker", make_wall_panel("ne", "breaker"))
    save_pair(tiles, "wall_ne_door", make_wall_panel("ne", "door_ne"))
    save_pair(tiles, "wall_cut_se", make_wall_panel("cut_se", "plain"))
    save_pair(tiles, "wall_cut_sw", make_wall_panel("cut_sw", "plain"))

    # Props solidos sem fendas
    save_pair(props, "prop_pillar_cracked", make_pillar_cracked())
    save_pair(props, "prop_shelf_cans", make_shelf_cans())
    save_pair(props, "prop_locker_tall", make_locker_tall())
    save_pair(props, "prop_crate_wood", make_crate_wood())
    save_pair(props, "prop_barrel_tipped", make_barrel_tipped())
    save_pair(props, "prop_rubble_blood", make_rubble_blood())

    # Zumbi Stalker 64x64
    build_zombie_sheet(sprites)

    print(f"[generate_warehouse_assets] OK V2 -> 24 pares Diffuse+Normal + window_glow + zombie_stalker.json em {out_root}")


if __name__ == "__main__":
    main()
