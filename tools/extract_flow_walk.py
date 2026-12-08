#!/usr/bin/env python3
"""
Extrator Google Flow (1080p Chroma Blue) -> Spritesheet Hi-Bit Pixel Art 96x96 (Limiar 2)

Aplica as 5 melhorias de qualidade artesanal:
  1. Zero pixel soup: chroma-key + despill em 1080p, pre-nitidez + reducao mask-weighted, quantizacao
     para paleta fixa curada de 24 cores estilo Aseprite + limpeza de pixels orfaos + sel-out.
  2. Leitura no escuro: realce seletivo quente (cabelo ruivo, oculos de latao/cachecol mostarda, rosto)
     e harmonizacao fria em azul-ardosia nas sombras da calca/jaqueta (preservando mochila marrom).
  3. Proporcao Eastward: reforco horizontal (~1.05x) e altura util 86px em celula 96x96 (escala 1:1 para tiles 96x48).
  4. Ciclo sem giro nos frames 7-8: janelas estacionarias auditadas (ou auto-deteccao estacionaria)
     com passos sincronizados exatamente nos frames [1, 5].
  5. Extensivel para videos dedicados em raw_videos/ (idle, aim, run, crouch, melee).
"""

from __future__ import annotations

import argparse
import glob
import json
import os
import shutil
import subprocess
import tempfile
from pathlib import Path
from typing import Dict, List, Optional, Tuple

import numpy as np
from PIL import Image, ImageFilter

# ==============================================================================
# Paleta Curada Fixa (24 cores exatas — Hi-Bit Aseprite Eastward x Enigma do Medo)
# ==============================================================================
PALETTE_DEF: List[Tuple[str, Tuple[int, int, int], str]] = [
    # 0-3: Cabelo Ruivo (ancora quente luminosa no escuro)
    ("HAIR_HI",      (246, 118,  58), "hair"),
    ("HAIR_MID",     (204,  70,  40), "hair"),
    ("HAIR_SHAD",    (138,  40,  36), "hair"),
    ("HAIR_DARK",    ( 78,  26,  34), "hair"),
    # 4-6: Oculos Vintage & Cachecol Mostarda (ancora ambar)
    ("SCARF_HI",     (248, 208,  84), "scarf"),
    ("SCARF_MID",    (216, 154,  50), "scarf"),
    ("SCARF_SHAD",   (144,  92,  36), "scarf"),
    # 7-9: Pele / Rosto
    ("SKIN_HI",      (250, 218, 188), "skin"),
    ("SKIN_MID",     (224, 170, 138), "skin"),
    ("SKIN_SHAD",    (162, 108,  94), "skin"),
    # 10-12: Jaqueta Militar Verde-Oliva & Saco de Dormir
    ("JACKET_HI",    (140, 154, 100), "jacket"),
    ("JACKET_MID",   ( 92, 108,  76), "jacket"),
    ("JACKET_SHAD",  ( 52,  66,  58), "jacket"),
    # 13-15: Mochila de Lona Marrom & Botas de Combate
    ("PACK_HI",      (176, 126,  82), "pack"),
    ("PACK_MID",     (124,  84,  56), "pack"),
    ("PACK_SHAD",    ( 74,  48,  38), "pack"),
    # 16-18: Calca Cargo Grafite (sombras frias azul-ardosia)
    ("PANTS_HI",     ( 86,  98, 120), "pants"),
    ("PANTS_MID",    ( 52,  62,  84), "pants"),
    ("PANTS_SHAD",   ( 30,  38,  56), "pants"),
    # 19-23: Contornos Seletivos (sel-out, ZERO #000000!) & Detalhes nitidos de rosto/oculos
    ("OUTLINE_WARM", ( 46,  26,  32), "outline"),
    ("OUTLINE_COOL", ( 20,  26,  42), "outline"),
    ("EYE_LIGHT",    (246, 240, 228), "eye"),
    ("EYE_DARK",     ( 34,  22,  30), "eye"),
    ("GOGGLE_LENS",  (124, 156, 172), "goggle"),
]

PAL_RGB = np.array([c[1] for c in PALETTE_DEF], dtype=np.float32)

# Janelas estacionarias auditadas (zero giro nos frames 7-8; passos nos indices 1 e 5)
AUDITED_CYCLES = {
    "walk_front": [75, 79, 83, 87, 90, 94, 98, 102],
    "walk_back":  [75, 78, 82, 85, 88, 91, 94, 98],
}

CELL_SIZE = 96
GRID_COLS = 8
GRID_ROWS = 4
PIVOT = (48, 91)
TARGET_HEIGHT = 86
EASTWARD_WIDTH_BOOST = 1.05


def rgb_to_hex(rgb: Tuple[int, int, int]) -> str:
    return "#{:02x}{:02x}{:02x}".format(rgb[0], rgb[1], rgb[2])


def dilate_bool(mask: np.ndarray, radius: int = 1) -> np.ndarray:
    out = mask.copy()
    for _ in range(radius):
        m = out.copy()
        out[1:, :] |= m[:-1, :]
        out[:-1, :] |= m[1:, :]
        out[:, 1:] |= m[:, :-1]
        out[:, :-1] |= m[:, 1:]
        out[1:, 1:] |= m[:-1, :-1]
        out[1:, :-1] |= m[:-1, 1:]
        out[:-1, 1:] |= m[1:, :-1]
        out[:-1, :-1] |= m[1:, 1:]
    return out


def rgb_to_hsv_np(rgb: np.ndarray) -> Tuple[np.ndarray, np.ndarray, np.ndarray]:
    x = rgb / 255.0
    r, g, b = x[..., 0], x[..., 1], x[..., 2]
    mx = np.maximum(np.maximum(r, g), b)
    mn = np.minimum(np.minimum(r, g), b)
    df = mx - mn
    h = np.zeros_like(mx)
    mask = df > 1e-6
    rm = mask & (mx == r)
    gm = mask & (mx == g)
    bm = mask & (mx == b)
    h[rm] = ((g[rm] - b[rm]) / df[rm]) % 6.0
    h[gm] = ((b[gm] - r[gm]) / df[gm]) + 2.0
    h[bm] = ((r[bm] - g[bm]) / df[bm]) + 4.0
    h = h * 60.0
    s = np.where(mx > 1e-6, df / np.maximum(mx, 1e-6), 0.0)
    return h, s, mx


def extract_chroma_fg_crop(im_rgb: Image.Image, bbox: Tuple[int, int, int, int]) -> Tuple[np.ndarray, np.ndarray]:
    x0, y0, x1, y1 = bbox
    crop = im_rgb.crop((x0, y0, x1, y1))
    arr = np.array(crop, dtype=np.float32)
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]

    blue_excess = b - np.maximum(r * 1.15, g * 1.05)
    is_bg = (b > 115.0) & (blue_excess > 28.0) & (r < 95.0)
    fringe = (b > 95.0) & (b - np.maximum(r, g) > 18.0) & (r < 90.0)

    near_bg1 = dilate_bool(is_bg, radius=1)
    is_bg = is_bg | (near_bg1 & (~is_bg) & fringe)
    alpha = (~is_bg).astype(np.float32)

    # Despill cirurgico apenas no contorno de 3px adjacente ao fundo azul
    near_bg3 = dilate_bool(is_bg, radius=3)
    despill = near_bg3 & (~is_bg) & (b > np.maximum(r, g))
    out = arr.copy()
    max_rg = np.maximum(r, g)
    out[:, :, 2] = np.where(despill, np.minimum(b, max_rg * 0.90 + 8.0), b)
    return out, alpha


def detect_global_bbox(frame_paths: List[str], indices: List[int]) -> Tuple[int, int, int, int]:
    xs0, ys0, xs1, ys1 = [], [], [], []
    w_full, h_full = Image.open(frame_paths[0]).size
    for idx in indices:
        im = Image.open(frame_paths[idx]).convert("RGB")
        # Deteccao rapida em 1/2 escala para bbox preciso
        small = im.resize((w_full // 2, h_full // 2), Image.Resampling.BILINEAR)
        arr = np.array(small, dtype=np.float32)
        r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
        bg = (b > 120.0) & (b - np.maximum(r * 1.15, g * 1.05) > 30.0) & (r < 95.0)
        ys, xs = np.where(~bg)
        if len(xs):
            xs0.append(int(xs.min()) * 2)
            xs1.append(int(xs.max()) * 2)
            ys0.append(int(ys.min()) * 2)
            ys1.append(int(ys.max()) * 2)
    pad = 12
    return (
        max(0, min(xs0) - pad),
        max(0, min(ys0) - pad),
        min(w_full, max(xs1) + pad),
        min(h_full, max(ys1) + pad),
    )


def auto_select_cycle(frame_paths: List[str]) -> List[int]:
    """Seleciona automaticamente janela estacionaria de 8 frames com menor giro e passos em [1, 5]."""
    n = len(frame_paths)
    if n <= 8:
        return [min(i, n - 1) for i in range(8)]
    crops, masks, foot_spans, head_cxs = [], [], [], []
    for f in frame_paths:
        im = Image.open(f).convert("RGB").crop((660, 100, 1260, 1000)).resize((120, 180), Image.Resampling.BILINEAR)
        arr = np.array(im, dtype=np.float32)
        r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
        fg = ~((b > 130) & (b - np.maximum(r, g) > 45))
        crops.append(arr * fg[:, :, None])
        masks.append(fg.astype(np.float32))
        ys, xs = np.where(fg)
        if len(xs):
            y0, y1 = int(ys.min()), int(ys.max())
            h = max(1, y1 - y0)
            fxs = np.where(fg[y0 + int(h * 0.86):y1 + 1])[1]
            foot_spans.append(int(fxs.max() - fxs.min()) if len(fxs) else 0)
            hxs = np.where(fg[y0:y0 + int(h * 0.24)])[1]
            head_cxs.append(float(hxs.mean()) if len(hxs) else 60.0)
        else:
            foot_spans.append(0)
            head_cxs.append(60.0)

    crops_np = np.array(crops)
    masks_np = np.array(masks)
    best_score = 1e18
    best_idxs = list(range(8))
    start_lo = max(12, int(n * 0.12))
    start_hi = min(n - 34, int(n * 0.72))
    for start in range(start_lo, max(start_lo + 1, start_hi)):
        for period in range(24, 33):
            end = start + period
            if end >= n - 8:
                continue
            diff_rgb = float(np.abs(crops_np[start] - crops_np[end]).mean())
            diff_m = float(np.abs(masks_np[start] - masks_np[end]).mean() * 100.0)
            idxs = [int(round(start + k * period / 8.0)) for k in range(8)]
            fs = [foot_spans[i] for i in idxs]
            contact_score = (fs[1] + fs[5]) - (fs[3] + fs[7])
            hc_std = float(np.std([head_cxs[i] for i in idxs]))
            score = diff_rgb * 2.5 + diff_m * 3.0 + hc_std * 4.0 - contact_score * 0.08
            if score < best_score:
                best_score = score
                best_idxs = idxs
    return best_idxs


def downsample_masked(rgb: np.ndarray, alpha: np.ndarray, out_w: int, out_h: int) -> Tuple[np.ndarray, np.ndarray]:
    """Reduz usando pre-nitidez + media de area ponderada pelo alfa (impede borrão e sangramento do chroma-blue)."""
    # Reforca nitidez de contornos internos (olhos, oculos, dobras do cachecol/jaqueta) antes da reducao
    sharp_rgb = np.array(
        Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)).filter(
            ImageFilter.UnsharpMask(radius=2.2, percent=145, threshold=4)
        ),
        dtype=np.float32,
    )
    w_rgb = sharp_rgb * alpha[:, :, None]
    res_a = (
        np.array(
            Image.fromarray((alpha * 255).astype(np.uint8)).resize((out_w, out_h), Image.Resampling.BOX),
            dtype=np.float32,
        )
        / 255.0
    )
    res_rgb = np.zeros((out_h, out_w, 3), dtype=np.float32)
    for c in range(3):
        ch = np.clip(w_rgb[:, :, c], 0, 255).astype(np.uint8)
        res_rgb[:, :, c] = np.array(
            Image.fromarray(ch).resize((out_w, out_h), Image.Resampling.BOX),
            dtype=np.float32,
        )
    valid = res_a > 0.05
    for c in range(3):
        res_rgb[:, :, c] = np.where(valid, np.clip(res_rgb[:, :, c] / np.maximum(res_a, 0.05), 0, 255), 0)
    return res_rgb, res_a


def quantize_curated(rgb: np.ndarray, fg_mask: np.ndarray, is_back: bool = False) -> Tuple[np.ndarray, np.ndarray]:
    """Quantizacao travada por rampa de material na paleta de 24 cores + contraste quente/frio nitido."""
    h_img, w_img = fg_mask.shape
    H, S, V = rgb_to_hsv_np(rgb)
    adj = rgb.copy()

    ys = np.where(fg_mask)[0]
    y_min, y_max = (int(ys.min()), int(ys.max())) if len(ys) else (0, h_img - 1)
    y_norm = (np.arange(h_img)[:, None] - y_min) / max(1.0, float(y_max - y_min))
    y_norm = np.broadcast_to(y_norm, (h_img, w_img))

    # Classificacao semantica por matiz/zona (incluindo oculos vintage de latao amarelo na testa!)
    is_hair = fg_mask & ((H <= 24) | (H >= 342)) & (S > 0.36) & (V > 0.20) & (y_norm < 0.34)
    is_goggle_frame = fg_mask & (H >= 30) & (H <= 82) & (S > 0.22) & (V > 0.30) & (y_norm >= 0.05) & (y_norm <= 0.17) & (not is_back)
    is_scarf = (fg_mask & (H >= 32) & (H <= 62) & (S > 0.34) & (V > 0.28) & (y_norm < 0.54)) | is_goggle_frame
    is_skin = fg_mask & (H >= 8) & (H <= 34) & (S >= 0.14) & (S <= 0.56) & (V > 0.46) & (y_norm < 0.34) & (not is_back)
    is_brown = fg_mask & (H >= 14) & (H <= 38) & (S >= 0.22) & (~is_hair) & (~is_scarf) & (~is_skin)
    is_olive = fg_mask & (H >= 58) & (H <= 135) & (S >= 0.14) & (V > 0.16) & (~is_goggle_frame)
    is_cool_neutral = fg_mask & (~is_hair) & (~is_scarf) & (~is_skin) & (~is_brown) & (~is_olive)

    # Realce seletivo dos pontos focais quentes para leitura cristalina no escuro
    hair_peak = is_hair & (V > 0.54) & (y_norm < 0.24)
    scarf_peak = is_scarf & (V > 0.52)
    jacket_peak = is_olive & (V > 0.40) & (y_norm < 0.52)

    adj[:, :, 0] = np.where(is_hair, np.clip(adj[:, :, 0] * 1.18 + 14, 0, 255), adj[:, :, 0])
    adj[:, :, 1] = np.where(is_hair, np.clip(adj[:, :, 1] * 1.10 + 6, 0, 255), adj[:, :, 1])
    adj[:, :, 0] = np.where(hair_peak, np.clip(adj[:, :, 0] + 24, 0, 255), adj[:, :, 0])
    adj[:, :, 1] = np.where(hair_peak, np.clip(adj[:, :, 1] + 22, 0, 255), adj[:, :, 1])

    adj[:, :, 0] = np.where(is_scarf, np.clip(adj[:, :, 0] * 1.18 + 14, 0, 255), adj[:, :, 0])
    adj[:, :, 1] = np.where(is_scarf, np.clip(adj[:, :, 1] * 1.16 + 12, 0, 255), adj[:, :, 1])
    adj[:, :, 0] = np.where(scarf_peak, np.clip(adj[:, :, 0] + 20, 0, 255), adj[:, :, 0])
    adj[:, :, 1] = np.where(scarf_peak, np.clip(adj[:, :, 1] + 24, 0, 255), adj[:, :, 1])

    adj[:, :, 0] = np.where(jacket_peak, np.clip(adj[:, :, 0] * 1.14 + 10, 0, 255), adj[:, :, 0])
    adj[:, :, 1] = np.where(jacket_peak, np.clip(adj[:, :, 1] * 1.16 + 12, 0, 255), adj[:, :, 1])
    adj[:, :, 2] = np.where(jacket_peak, np.clip(adj[:, :, 2] * 1.10 + 6, 0, 255), adj[:, :, 2])

    adj[:, :, 0] = np.where(is_skin, np.clip(adj[:, :, 0] * 1.07 + 6, 0, 255), adj[:, :, 0])
    adj[:, :, 1] = np.where(is_skin, np.clip(adj[:, :, 1] * 1.05 + 4, 0, 255), adj[:, :, 1])
    adj[:, :, 2] = np.where(is_skin, np.clip(adj[:, :, 2] * 1.03 + 2, 0, 255), adj[:, :, 2])

    adj[:, :, 0] = np.where(is_brown, np.clip(adj[:, :, 0] * 1.12 + 8, 0, 255), adj[:, :, 0])
    adj[:, :, 1] = np.where(is_brown, np.clip(adj[:, :, 1] * 1.04 + 2, 0, 255), adj[:, :, 1])
    adj[:, :, 2] = np.where(is_brown, np.clip(adj[:, :, 2] * 0.94, 0, 255), adj[:, :, 2])

    cool_shift = is_cool_neutral & (V < 0.42)
    adj[:, :, 2] = np.where(cool_shift, np.clip(adj[:, :, 2] * 1.16 + 6, 0, 255), adj[:, :, 2])
    adj[:, :, 0] = np.where(cool_shift, np.clip(adj[:, :, 0] * 0.92, 0, 255), adj[:, :, 0])

    # Distancia perceptual ponderada para a paleta fixa de 24 cores
    diff = adj[:, :, None, :] - PAL_RGB[None, None, :, :]
    dist2 = diff[..., 0] ** 2 * 2.3 + diff[..., 1] ** 2 * 3.8 + diff[..., 2] ** 2 * 1.7

    HAIR = [0, 1, 2, 3]
    SCARF = [4, 5, 6]
    SKIN = [7, 8, 9]
    JACKET = [10, 11, 12]
    PACK = [13, 14, 15]
    PANTS = [16, 17, 18]
    OUT_W, OUT_C, EYE, EYE_D, GOGGLE = 19, 20, 21, 22, 23

    for idx in range(len(PALETTE_DEF)):
        if idx not in SCARF:
            dist2[:, :, idx] += np.where(is_scarf, 3800.0, 0.0)
        if idx not in PACK and idx != OUT_W:
            dist2[:, :, idx] += np.where(is_brown & (y_norm > 0.24) & (y_norm < 0.72), 3400.0, 0.0)
        if idx not in JACKET and idx != OUT_C:
            dist2[:, :, idx] += np.where(is_olive & (y_norm > 0.22) & (y_norm < 0.72), 2800.0, 0.0)

    allow_eye = (y_norm < 0.26) & (V > 0.74) & (S < 0.26) & (not is_back)
    allow_eye_dark = (y_norm >= 0.12) & (y_norm <= 0.26) & (V < 0.28) & (not is_back)
    allow_goggle = (y_norm >= 0.05) & (y_norm <= 0.18) & (S < 0.34) & (V >= 0.32) & (V <= 0.76) & (not is_back)

    dist2[:, :, EYE] += np.where(allow_eye, 0.0, 1e8)
    dist2[:, :, EYE_D] += np.where(allow_eye_dark, -600.0, 1e8)
    dist2[:, :, GOGGLE] += np.where(allow_goggle, -400.0, 1e8)

    for idx in HAIR:
        dist2[:, :, idx] += np.where(y_norm > 0.44, 12000.0, 0.0)
    for idx in SKIN:
        dist2[:, :, idx] += np.where((y_norm > 0.62) | is_back, 14000.0, 0.0)
    for idx in PANTS:
        dist2[:, :, idx] += np.where(y_norm < 0.32, 9000.0, 0.0)
    dist2[:, :, OUT_W] += np.where(V > 0.26, 4000.0, 0.0)
    dist2[:, :, OUT_C] += np.where(V > 0.26, 4000.0, 0.0)

    idx_map = np.argmin(dist2, axis=-1)
    idx_map = np.where(fg_mask, idx_map, -1)
    return idx_map, y_norm


def cleanup_clusters(idx_map: np.ndarray, fg_mask: np.ndarray, y_norm: np.ndarray) -> np.ndarray:
    """Remove pixels orfaos isolados formando blocos solidos estilo Aseprite (preserva rosto/olhos/oculos)."""
    h, w = idx_map.shape
    cur = idx_map.copy()
    protect_head = (y_norm >= 0.06) & (y_norm <= 0.28)
    for _ in range(2):
        nxt = cur.copy()
        for y in range(1, h - 1):
            for x in range(1, w - 1):
                c = int(cur[y, x])
                if c < 0:
                    continue
                n4 = [int(cur[y - 1, x]), int(cur[y + 1, x]), int(cur[y, x - 1]), int(cur[y, x + 1])]
                valid_n4 = [v for v in n4 if v >= 0]
                if len(valid_n4) < 3:
                    continue
                if sum(1 for v in valid_n4 if v == c) == 0:
                    if protect_head[y, x] and c in (21, 22, 23, 4, 5, 7, 19, 20):
                        continue
                    n8 = [
                        int(cur[y - 1, x - 1]), int(cur[y - 1, x]), int(cur[y - 1, x + 1]),
                        int(cur[y, x - 1]),                         int(cur[y, x + 1]),
                        int(cur[y + 1, x - 1]), int(cur[y + 1, x]), int(cur[y + 1, x + 1]),
                    ]
                    vn8 = [v for v in n8 if v >= 0 and v != c]
                    if vn8:
                        vals, cnts = np.unique(vn8, return_counts=True)
                        if cnts.max() >= 3:
                            nxt[y, x] = int(vals[np.argmax(cnts)])
        cur = nxt
    return cur


def apply_sel_out(idx_map: np.ndarray, fg_mask: np.ndarray) -> np.ndarray:
    """Aplica contorno colorido seletivo nitido (sel-out) em toda a silhueta sem usar #000000."""
    h, w = idx_map.shape
    SEL_OUT_MAP = {
        0: 3, 1: 3, 2: 19, 3: 19,
        4: 6, 5: 6, 6: 19,
        7: 9, 8: 9, 9: 19,
        10: 12, 11: 12, 12: 20,
        13: 15, 14: 15, 15: 19,
        16: 18, 17: 18, 18: 20,
        19: 19, 20: 20, 21: 9, 22: 19, 23: 20,
    }
    out = idx_map.copy()
    for y in range(h):
        for x in range(w):
            if not fg_mask[y, x]:
                continue
            is_top = (y == 0) or (not fg_mask[y - 1, x])
            is_bot = (y == h - 1) or (not fg_mask[y + 1, x])
            is_left = (x == 0) or (not fg_mask[y, x - 1])
            is_right = (x == w - 1) or (not fg_mask[y, x + 1])
            if not (is_top or is_bot or is_left or is_right):
                continue
            c = int(idx_map[y, x])
            # Toda borda externa recebe contorno colorido nitido para leitura cristalina no escuro
            if is_bot or is_left:
                out[y, x] = 19 if c in (0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 13, 14, 15, 19, 22) else 20
            else:
                out[y, x] = SEL_OUT_MAP.get(c, 20)
    return out


def generate_normal_map_cell(rgba_arr: np.ndarray) -> np.ndarray:
    """Normal Map 2.5D volumétrico (Godot 4 CanvasTexture: +X direita, +Y baixo, +Z camera)."""
    h, w, _ = rgba_arr.shape
    fg = rgba_arr[:, :, 3] > 127
    out = np.zeros((h, w, 4), dtype=np.uint8)
    if not np.any(fg):
        return out

    dist = np.zeros((h, w), dtype=np.float32)
    cur = fg.copy()
    step = 0
    while np.any(cur) and step < 12:
        dist += cur.astype(np.float32)
        eroded = cur.copy()
        eroded[0, :] = False
        eroded[-1, :] = False
        eroded[:, 0] = False
        eroded[:, -1] = False
        eroded[1:-1, 1:-1] = (
            cur[1:-1, 1:-1] & cur[:-2, 1:-1] & cur[2:, 1:-1] & cur[1:-1, :-2] & cur[1:-1, 2:]
        )
        cur = eroded
        step += 1

    dome = np.sqrt(np.clip(dist / max(1.0, float(dist.max())), 0.0, 1.0))
    lum = (0.299 * rgba_arr[:, :, 0] + 0.587 * rgba_arr[:, :, 1] + 0.114 * rgba_arr[:, :, 2]) / 255.0
    height = dome * 0.78 + lum * fg.astype(np.float32) * 0.22

    gx = np.zeros_like(height)
    gy = np.zeros_like(height)
    gx[:, 1:-1] = (height[:, 2:] - height[:, :-2]) * 0.5
    gy[1:-1, :] = (height[2:, :] - height[:-2, :]) * 0.5

    nx = -gx * 2.4
    ny = -gy * 2.2 - 0.12  # Viés suave para cima (-Y) para captar luz de teto/luminaria
    nz = np.ones_like(height) * 0.88
    mag = np.sqrt(nx * nx + ny * ny + nz * nz)
    nx /= mag
    ny /= mag
    nz /= mag

    out[:, :, 0] = np.where(fg, np.clip(np.round((nx * 0.5 + 0.5) * 255.0), 0, 255), 0).astype(np.uint8)
    out[:, :, 1] = np.where(fg, np.clip(np.round((ny * 0.5 + 0.5) * 255.0), 0, 255), 0).astype(np.uint8)
    out[:, :, 2] = np.where(fg, np.clip(np.round((nz * 0.5 + 0.5) * 255.0), 0, 255), 0).astype(np.uint8)
    out[:, :, 3] = np.where(fg, 255, 0).astype(np.uint8)
    return out


def process_artisanal_frame(
    im_rgb: Image.Image,
    ref_bbox: Tuple[int, int, int, int],
    target_h: int = TARGET_HEIGHT,
    width_boost: float = EASTWARD_WIDTH_BOOST,
    is_back: bool = False,
) -> Tuple[np.ndarray, np.ndarray]:
    rgb, alpha = extract_chroma_fg_crop(im_rgb, ref_bbox)
    bh, bw = alpha.shape
    scale_y = target_h / float(bh)
    scale_x = scale_y * width_boost
    nw = max(1, int(round(bw * scale_x)))
    nh = max(1, int(round(bh * scale_y)))

    ds_rgb, ds_a = downsample_masked(rgb, alpha, nw, nh)
    fg = ds_a >= 0.42
    # Remove pontas isoladas de 1px na silhueta
    fg_clean = fg.copy()
    for y in range(nh):
        for x in range(nw):
            if fg[y, x]:
                cnt = sum(
                    1
                    for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1))
                    if 0 <= y + dy < nh and 0 <= x + dx < nw and fg[y + dy, x + dx]
                )
                if cnt <= 1:
                    fg_clean[y, x] = False
    fg = fg_clean

    idx_map, y_norm = quantize_curated(ds_rgb, fg, is_back=is_back)
    idx_map = cleanup_clusters(idx_map, fg, y_norm)
    idx_map = apply_sel_out(idx_map, fg)

    out_arr = np.zeros((CELL_SIZE, CELL_SIZE, 4), dtype=np.uint8)
    ys, xs = np.where(fg)
    if len(ys) == 0:
        return out_arr, generate_normal_map_cell(out_arr)

    foot_y = int(ys.max())
    ty0 = int(ys.min()) + int((int(ys.max()) - int(ys.min())) * 0.30)
    ty1 = int(ys.min()) + int((int(ys.max()) - int(ys.min())) * 0.65)
    txs = np.where(fg[ty0:ty1 + 1, :])[1]
    cx = int(round(float(np.median(txs)))) if len(txs) else int(round((int(xs.min()) + int(xs.max())) * 0.5))

    ox = PIVOT[0] - cx
    oy = (PIVOT[1] - 1) - foot_y
    for y in range(nh):
        ty = y + oy
        if ty < 0 or ty >= CELL_SIZE:
            continue
        for x in range(nw):
            tx = x + ox
            if tx < 0 or tx >= CELL_SIZE:
                continue
            c = int(idx_map[y, x])
            if c >= 0:
                r, g, b = PALETTE_DEF[c][1]
                out_arr[ty, tx] = (r, g, b, 255)
    return out_arr, generate_normal_map_cell(out_arr)


def process_raw_baseline_frame(
    im_rgb: Image.Image,
    ref_bbox: Tuple[int, int, int, int],
    target_h: int = TARGET_HEIGHT,
) -> np.ndarray:
    """Extracao bruta (antes das 5 melhorias) usada apenas no comparador Antes x Depois do preview."""
    rgb, alpha = extract_chroma_fg_crop(im_rgb, ref_bbox)
    bh, bw = alpha.shape
    scale = target_h / float(bh)
    nw = max(1, int(round(bw * scale)))
    nh = max(1, int(round(bh * scale)))
    rgba = np.dstack([np.clip(rgb, 0, 255).astype(np.uint8), (alpha * 255).astype(np.uint8)])
    small = np.array(Image.fromarray(rgba, "RGBA").resize((nw, nh), Image.Resampling.LANCZOS))
    out = np.zeros((CELL_SIZE, CELL_SIZE, 4), dtype=np.uint8)
    ys, xs = np.where(small[:, :, 3] > 64)
    if len(ys) == 0:
        return out
    ox = PIVOT[0] - int(round((int(xs.min()) + int(xs.max())) * 0.5))
    oy = (PIVOT[1] - 1) - int(ys.max())
    for y in range(nh):
        ty = y + oy
        if 0 <= ty < CELL_SIZE:
            for x in range(nw):
                tx = x + ox
                if 0 <= tx < CELL_SIZE:
                    out[ty, tx] = small[y, x]
    return out


def make_breathing_variant(base_rgba: np.ndarray, shift_upper_px: int) -> Tuple[np.ndarray, np.ndarray]:
    """Cria frame sutil de respiracao pixel-perfect (desloca tronco/cabeca 1px mantendo pes fixos)."""
    if shift_upper_px == 0:
        return base_rgba.copy(), generate_normal_map_cell(base_rgba)
    out = base_rgba.copy()
    fg = base_rgba[:, :, 3] > 127
    ys = np.where(fg)[0]
    if len(ys) == 0:
        return out, generate_normal_map_cell(out)
    split_y = int(ys.min()) + int((int(ys.max()) - int(ys.min())) * 0.56)
    out[:split_y, :, :] = 0
    if shift_upper_px > 0:
        out[shift_upper_px:split_y, :, :] = base_rgba[:split_y - shift_upper_px, :, :]
        # Preenche eventual fenda de 1px na cintura com linha adjacente
        gap = (out[split_y - 1, :, 3] == 0) & (base_rgba[split_y, :, 3] > 127)
        out[split_y - 1, gap, :] = base_rgba[split_y, gap, :]
    else:
        k = -shift_upper_px
        out[:split_y - k, :, :] = base_rgba[k:split_y, :, :]
        out[split_y - k:split_y, :, :] = base_rgba[split_y - k:split_y, :, :]
    return out, generate_normal_map_cell(out)


def make_aim_stance(base_rgba: np.ndarray, lean_x: int = 1, breathe_y: int = 0) -> Tuple[np.ndarray, np.ndarray]:
    """Postura firme de mira (baseada na pose alerta real ate haver video dedicado aim_*.mp4)."""
    out, _ = make_breathing_variant(base_rgba, breathe_y)
    fg = out[:, :, 3] > 127
    ys = np.where(fg)[0]
    if len(ys) and lean_x != 0:
        split_y = int(ys.min()) + int((int(ys.max()) - int(ys.min())) * 0.52)
        shifted = np.zeros_like(out[:split_y, :, :])
        if lean_x > 0:
            shifted[:, lean_x:, :] = out[:split_y, :-lean_x, :]
        else:
            k = -lean_x
            shifted[:, :-k, :] = out[:split_y, k:, :]
        out[:split_y, :, :] = shifted
    return out, generate_normal_map_cell(out)


def decode_video_to_dir(video_path: Path, out_dir: Path) -> List[str]:
    out_dir.mkdir(parents=True, exist_ok=True)
    cmd = ["ffmpeg", "-y", "-v", "error", "-i", str(video_path), str(out_dir / "f_%04d.png")]
    subprocess.run(cmd, check=True)
    return sorted(glob.glob(str(out_dir / "f_*.png")))


def find_video(search_dirs: List[Path], patterns: List[str]) -> Optional[Path]:
    for d in search_dirs:
        if not d.exists():
            continue
        for pat in patterns:
            matches = sorted(d.glob(pat))
            if matches:
                return matches[0]
    return None


def paste_cell(sheet: np.ndarray, cell: np.ndarray, col: int, row: int) -> None:
    x0 = col * CELL_SIZE
    y0 = row * CELL_SIZE
    sheet[y0:y0 + CELL_SIZE, x0:x0 + CELL_SIZE, :] = cell


def main() -> None:
    parser = argparse.ArgumentParser(description="Extrator Google Flow -> Spritesheet Hi-Bit 96x96 (Limiar 2)")
    parser.add_argument("--videos-dir", type=str, default="", help="Pasta com .mp4 (padrao: raw_videos/, videos_flow/ e raiz do repo)")
    parser.add_argument("--out-dir", type=str, default="preview/assets/sprites", help="Diretorio de saida para player_iso.*")
    parser.add_argument("--auto-cycle", action="store_true", help="Forca auto-deteccao de ciclo ao inves das janelas auditadas")
    parser.add_argument("--emit-raw-baseline", action="store_true", help="Salva raw_before.png (1x8 walk_front bruto) para comparacao Antes x Depois")
    args = parser.parse_args()

    repo_root = Path(__file__).resolve().parent.parent
    search_dirs: List[Path] = []
    if args.videos_dir:
        search_dirs.append(Path(args.videos_dir))
    search_dirs.extend([repo_root / "raw_videos", repo_root / "videos_flow", repo_root])

    front_mp4 = find_video(search_dirs, ["walk_front*.mp4", "Woman_walking_in_place*.mp4", "*front*.mp4"])
    back_mp4 = find_video(search_dirs, ["walk_back*.mp4", "Redheaded_survivor_walking_in_place*.mp4", "*back*.mp4"])
    if not front_mp4 or not back_mp4:
        raise FileNotFoundError(
            f"Nao foram encontrados os videos walk_front e walk_back em: {[str(d) for d in search_dirs]}"
        )

    # Videos dedicados opcionais futuros (Melhoria #5)
    opt_idle_front = find_video(search_dirs, ["idle_front*.mp4"])
    opt_idle_back = find_video(search_dirs, ["idle_back*.mp4"])
    opt_aim_front = find_video(search_dirs, ["aim_front*.mp4"])
    opt_aim_back = find_video(search_dirs, ["aim_back*.mp4"])

    out_dir = Path(args.out_dir)
    if not out_dir.is_absolute():
        out_dir = repo_root / out_dir
    out_dir.mkdir(parents=True, exist_ok=True)

    print(f"[extract_flow_walk] Front: {front_mp4.name}")
    print(f"[extract_flow_walk] Back : {back_mp4.name}")
    print(f"[extract_flow_walk] Saida: {out_dir}")

    with tempfile.TemporaryDirectory(prefix="limiar2_flow_") as tmp_str:
        tmp = Path(tmp_str)
        front_frames = decode_video_to_dir(front_mp4, tmp / "front")
        back_frames = decode_video_to_dir(back_mp4, tmp / "back")

        if args.auto_cycle or len(front_frames) <= max(AUDITED_CYCLES["walk_front"]):
            f_idxs = auto_select_cycle(front_frames)
        else:
            f_idxs = list(AUDITED_CYCLES["walk_front"])

        if args.auto_cycle or len(back_frames) <= max(AUDITED_CYCLES["walk_back"]):
            b_idxs = auto_select_cycle(back_frames)
        else:
            b_idxs = list(AUDITED_CYCLES["walk_back"])

        f_bbox = detect_global_bbox(front_frames, f_idxs + [0])
        b_bbox = detect_global_bbox(back_frames, b_idxs + [0])
        print(f"[extract_flow_walk] walk_front frames={f_idxs} bbox={f_bbox}")
        print(f"[extract_flow_walk] walk_back  frames={b_idxs} bbox={b_bbox}")

        sheet_diff = np.zeros((GRID_ROWS * CELL_SIZE, GRID_COLS * CELL_SIZE, 4), dtype=np.uint8)
        sheet_norm = np.zeros((GRID_ROWS * CELL_SIZE, GRID_COLS * CELL_SIZE, 4), dtype=np.uint8)
        raw_strip = np.zeros((CELL_SIZE, GRID_COLS * CELL_SIZE, 4), dtype=np.uint8)

        # Linha 0: walk_front (8 frames, SE 3/4)
        for col, fidx in enumerate(f_idxs):
            im = Image.open(front_frames[fidx]).convert("RGB")
            d_cell, n_cell = process_artisanal_frame(im, f_bbox, is_back=False)
            paste_cell(sheet_diff, d_cell, col, 0)
            paste_cell(sheet_norm, n_cell, col, 0)
            if args.emit_raw_baseline:
                paste_cell(raw_strip, process_raw_baseline_frame(im, f_bbox), col, 0)

        # Linha 1: walk_back (8 frames, NE 3/4)
        for col, bidx in enumerate(b_idxs):
            im = Image.open(back_frames[bidx]).convert("RGB")
            d_cell, n_cell = process_artisanal_frame(im, b_bbox, is_back=True)
            paste_cell(sheet_diff, d_cell, col, 1)
            paste_cell(sheet_norm, n_cell, col, 1)

        # Linha 2: idle_front (cols 0..3) + aim_front (cols 4..5)
        if opt_idle_front:
            idle_f_paths = decode_video_to_dir(opt_idle_front, tmp / "idle_front")
            step = max(1, len(idle_f_paths) // 4)
            ib = detect_global_bbox(idle_f_paths, [min(i * step, len(idle_f_paths) - 1) for i in range(4)])
            for col in range(4):
                im = Image.open(idle_f_paths[min(col * step, len(idle_f_paths) - 1)]).convert("RGB")
                d_cell, n_cell = process_artisanal_frame(im, ib, is_back=False)
                paste_cell(sheet_diff, d_cell, col, 2)
                paste_cell(sheet_norm, n_cell, col, 2)
            idle_front_source = opt_idle_front.name
        else:
            # Pose real de alerta em pe presente em f000 + respiracao sutil de 1px
            im_idle_f = Image.open(front_frames[0]).convert("RGB")
            base_if, _ = process_artisanal_frame(im_idle_f, f_bbox, is_back=False)
            for col, shift in enumerate([0, 0, 1, 0]):
                d_cell, n_cell = make_breathing_variant(base_if, shift)
                paste_cell(sheet_diff, d_cell, col, 2)
                paste_cell(sheet_norm, n_cell, col, 2)
            idle_front_source = f"{front_mp4.name}#f000_breathing"

        if opt_aim_front:
            aim_f_paths = decode_video_to_dir(opt_aim_front, tmp / "aim_front")
            ab = detect_global_bbox(aim_f_paths, [0, len(aim_f_paths) // 2])
            for col, idx in enumerate([0, len(aim_f_paths) // 2]):
                im = Image.open(aim_f_paths[idx]).convert("RGB")
                d_cell, n_cell = process_artisanal_frame(im, ab, is_back=False)
                paste_cell(sheet_diff, d_cell, 4 + col, 2)
                paste_cell(sheet_norm, n_cell, 4 + col, 2)
            aim_front_source = opt_aim_front.name
        else:
            im_idle_f = Image.open(front_frames[0]).convert("RGB")
            base_if, _ = process_artisanal_frame(im_idle_f, f_bbox, is_back=False)
            for col, (lx, by) in enumerate([(1, 0), (1, 1)]):
                d_cell, n_cell = make_aim_stance(base_if, lean_x=lx, breathe_y=by)
                paste_cell(sheet_diff, d_cell, 4 + col, 2)
                paste_cell(sheet_norm, n_cell, 4 + col, 2)
            aim_front_source = f"{front_mp4.name}#f000_aim_stance"

        # Linha 3: idle_back (cols 0..3) + aim_back (cols 4..5)
        if opt_idle_back:
            idle_b_paths = decode_video_to_dir(opt_idle_back, tmp / "idle_back")
            step = max(1, len(idle_b_paths) // 4)
            ib = detect_global_bbox(idle_b_paths, [min(i * step, len(idle_b_paths) - 1) for i in range(4)])
            for col in range(4):
                im = Image.open(idle_b_paths[min(col * step, len(idle_b_paths) - 1)]).convert("RGB")
                d_cell, n_cell = process_artisanal_frame(im, ib, is_back=True)
                paste_cell(sheet_diff, d_cell, col, 3)
                paste_cell(sheet_norm, n_cell, col, 3)
            idle_back_source = opt_idle_back.name
        else:
            im_idle_b = Image.open(back_frames[0]).convert("RGB")
            base_ib, _ = process_artisanal_frame(im_idle_b, b_bbox, is_back=True)
            for col, shift in enumerate([0, 0, 1, 0]):
                d_cell, n_cell = make_breathing_variant(base_ib, shift)
                paste_cell(sheet_diff, d_cell, col, 3)
                paste_cell(sheet_norm, n_cell, col, 3)
            idle_back_source = f"{back_mp4.name}#f000_breathing"

        if opt_aim_back:
            aim_b_paths = decode_video_to_dir(opt_aim_back, tmp / "aim_back")
            ab = detect_global_bbox(aim_b_paths, [0, len(aim_b_paths) // 2])
            for col, idx in enumerate([0, len(aim_b_paths) // 2]):
                im = Image.open(aim_b_paths[idx]).convert("RGB")
                d_cell, n_cell = process_artisanal_frame(im, ab, is_back=True)
                paste_cell(sheet_diff, d_cell, 4 + col, 3)
                paste_cell(sheet_norm, n_cell, 4 + col, 3)
            aim_back_source = opt_aim_back.name
        else:
            im_idle_b = Image.open(back_frames[0]).convert("RGB")
            base_ib, _ = process_artisanal_frame(im_idle_b, b_bbox, is_back=True)
            for col, (lx, by) in enumerate([(1, 0), (1, 1)]):
                d_cell, n_cell = make_aim_stance(base_ib, lean_x=lx, breathe_y=by)
                paste_cell(sheet_diff, d_cell, 4 + col, 3)
                paste_cell(sheet_norm, n_cell, 4 + col, 3)
            aim_back_source = f"{back_mp4.name}#f000_aim_stance"

    # Salva PNGs + JSON de metadados
    diff_path = out_dir / "player_iso.png"
    norm_path = out_dir / "player_iso_n.png"
    json_path = out_dir / "player_iso.json"

    Image.fromarray(sheet_diff, "RGBA").save(diff_path, optimize=True)
    Image.fromarray(sheet_norm, "RGBA").save(norm_path, optimize=True)
    if args.emit_raw_baseline:
        raw_path = out_dir / "raw_before.png"
        Image.fromarray(raw_strip, "RGBA").save(raw_path, optimize=True)
        print(f"[extract_flow_walk] Gerado baseline Antes x Depois: {raw_path}")

    meta = {
        "schema_version": 2,
        "character": "Miriam (Sobrevivente Ruiva — Limiar 2)",
        "cell_width": CELL_SIZE,
        "cell_height": CELL_SIZE,
        "sheet_width": GRID_COLS * CELL_SIZE,
        "sheet_height": GRID_ROWS * CELL_SIZE,
        "columns": GRID_COLS,
        "rows": GRID_ROWS,
        "pivot": {"x": PIVOT[0], "y": PIVOT[1]},
        "target_visual_height_px": TARGET_HEIGHT,
        "eastward_width_boost": EASTWARD_WIDTH_BOOST,
        "alpha_mode": "binary_0_255",
        "texture_filter": "nearest",
        "palette_count": len(PALETTE_DEF),
        "palette": [
            {"index": i, "name": name, "hex": rgb_to_hex(rgb), "rgb": list(rgb), "group": grp}
            for i, (name, rgb, grp) in enumerate(PALETTE_DEF)
        ],
        "animations": {
            "walk_front": {
                "row": 0,
                "start_col": 0,
                "frames": 8,
                "fps": 10.0,
                "loop": True,
                "footstep_frames": [1, 5],
                "facing": "SE",
                "flip_h_facing": "SW",
                "source_video": front_mp4.name,
                "source_frames": f_idxs,
            },
            "walk_back": {
                "row": 1,
                "start_col": 0,
                "frames": 8,
                "fps": 10.0,
                "loop": True,
                "footstep_frames": [1, 5],
                "facing": "NE",
                "flip_h_facing": "NW",
                "source_video": back_mp4.name,
                "source_frames": b_idxs,
            },
            "idle_front": {
                "row": 2,
                "start_col": 0,
                "frames": 4,
                "fps": 4.5,
                "loop": True,
                "footstep_frames": [],
                "facing": "SE",
                "flip_h_facing": "SW",
                "source_video": idle_front_source,
            },
            "aim_front": {
                "row": 2,
                "start_col": 4,
                "frames": 2,
                "fps": 3.5,
                "loop": True,
                "footstep_frames": [],
                "facing": "SE",
                "flip_h_facing": "SW",
                "source_video": aim_front_source,
            },
            "idle_back": {
                "row": 3,
                "start_col": 0,
                "frames": 4,
                "fps": 4.5,
                "loop": True,
                "footstep_frames": [],
                "facing": "NE",
                "flip_h_facing": "NW",
                "source_video": idle_back_source,
            },
            "aim_back": {
                "row": 3,
                "start_col": 4,
                "frames": 2,
                "fps": 3.5,
                "loop": True,
                "footstep_frames": [],
                "facing": "NE",
                "flip_h_facing": "NW",
                "source_video": aim_back_source,
            },
        },
        "future_dedicated_slots": [
            "videos_flow/idle_front.mp4",
            "videos_flow/idle_back.mp4",
            "videos_flow/aim_front.mp4",
            "videos_flow/aim_back.mp4",
            "videos_flow/run_front.mp4",
            "videos_flow/run_back.mp4",
            "videos_flow/crouch_front.mp4",
            "videos_flow/melee_front.mp4",
        ],
    }

    with open(json_path, "w", encoding="utf-8") as fh:
        json.dump(meta, fh, indent=2, ensure_ascii=False)

    print(f"[extract_flow_walk] OK -> {diff_path.name}, {norm_path.name}, {json_path.name}")


if __name__ == "__main__":
    main()
