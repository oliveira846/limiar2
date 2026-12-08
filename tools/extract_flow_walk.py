#!/usr/bin/env python3
"""
Extrator Google Flow (1080p Chroma Blue) -> Spritesheet Hi-Bit HD 160x160 (Limiar 2 — V3)

Padrao Hi-Bit HD (960x540 nativo, protagonista 160x160 / 150px util, paleta global fixa de 64 cores):
  1. Preserva 100% da arte original dos videos 1080p (rosto expressivo, oculos de latao, mechas finas
     de cabelo, cachecol mostarda, fivelas da mochila, dobras da jaqueta e botas marrons com cadarcos),
     sem esmagar em pixelao de 24 cores e sem sobrescrever o rosto em codigo.
  2. Chroma-key cirurgico em 1080p + dilatacao de cor fg antes do Lanczos -> ZERO halo azul nas bordas.
  3. Paleta global fixa de 64 cores (16 ancoras curadas para pele rosada/cachecol mostarda/olhos/contorno
     + 48 cores adaptativas MEDIANCUT sobre todos os frames) -> ZERO color flicker entre frames e ZERO #000000.
  4. Alfa estritamente binario (0/255), pivo travado (80, 155), passos sincronizados [1, 5] e
     Normal Map 2.5D volumetrico unitario.
  5. Pronto para videos dedicados futuros em raw_videos/ (idle_*, aim_*, run_*, crouch_*, melee_*).
"""

from __future__ import annotations

import argparse
import glob
import json
import shutil
import subprocess
import tempfile
from pathlib import Path
from typing import Dict, List, Optional, Tuple

import numpy as np
from PIL import Image, ImageFilter

# 16 cores ancora curadas garantidas (pele rosada/quente sem esverdeado, cachecol dourado-mostarda,
# olhos e contornos finos sem #000000) + 48 cores adaptativas = 64 cores globais fixas!
ANCHOR_PALETTE_16: List[Tuple[str, Tuple[int, int, int], str]] = [
    # Pele (6 tons limpos quentes/rosados)
    ("SKIN_HI",      (248, 214, 190), "skin"),
    ("SKIN_MID_HI",  (234, 186, 158), "skin"),
    ("SKIN_MID",     (212, 156, 130), "skin"),
    ("SKIN_SHAD_1",  (184, 126, 108), "skin"),
    ("SKIN_SHAD_2",  (148,  96,  86), "skin"),
    ("SKIN_DARK",    (108,  68,  66), "skin"),
    # Cachecol & oculos de latao (6 tons mostarda/dourado vivos)
    ("SCARF_HI",     (232, 190,  86), "scarf"),
    ("SCARF_MID_HI", (208, 162,  64), "scarf"),
    ("SCARF_MID",    (182, 136,  52), "scarf"),
    ("SCARF_SHAD_1", (150, 108,  42), "scarf"),
    ("SCARF_SHAD_2", (116,  82,  34), "scarf"),
    ("GOGGLE_BRASS", (166, 174, 118), "goggle"),
    # Olhos, brilho e contornos finos (zero #000000)
    ("EYE_LIGHT",    (244, 240, 234), "eye"),
    ("EYE_IRIS",     ( 58,  72,  52), "eye"),
    ("OUTLINE_WARM", ( 36,  24,  28), "outline"),
    ("OUTLINE_COOL", ( 20,  22,  32), "outline"),
]

ADAPTIVE_COLOR_COUNT = 48
TOTAL_PALETTE_COLORS = len(ANCHOR_PALETTE_16) + ADAPTIVE_COLOR_COUNT  # 64 exatas

# Janelas estacionarias auditadas (zero giro nos frames 7-8; passos nos indices 1 e 5)
AUDITED_CYCLES = {
    "walk_front": [75, 79, 83, 87, 90, 94, 98, 102],
    "walk_back":  [75, 78, 82, 85, 88, 91, 94, 98],
}

CELL_SIZE = 160
GRID_COLS = 8
GRID_ROWS = 4
PIVOT = (80, 155)
TARGET_HEIGHT = 150
EASTWARD_WIDTH_BOOST = 1.00


def rgb_to_hex(rgb: Tuple[int, int, int]) -> str:
    return "#{:02x}{:02x}{:02x}".format(int(rgb[0]), int(rgb[1]), int(rgb[2]))


def find_ffmpeg_exe() -> str:
    exe = shutil.which("ffmpeg")
    if exe:
        return exe
    try:
        import imageio_ffmpeg  # type: ignore

        return imageio_ffmpeg.get_ffmpeg_exe()
    except Exception as exc:
        raise RuntimeError(
            "ffmpeg nao encontrado no PATH nem via imageio_ffmpeg. Instale ffmpeg ou `pip install imageio-ffmpeg`."
        ) from exc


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


def classify_color_group(rgb: Tuple[int, int, int]) -> str:
    r, g, b = rgb
    arr = np.array([[[r, g, b]]], dtype=np.float32)
    h, s, v = rgb_to_hsv_np(arr)
    hv, sv, vv = float(h[0, 0]), float(s[0, 0]), float(v[0, 0])
    if vv < 0.16:
        return "outline"
    if (hv <= 24 or hv >= 342) and sv > 0.35:
        return "hair"
    if 32 <= hv <= 60 and sv > 0.25:
        return "scarf"
    if 6 <= hv <= 32 and sv <= 0.45 and vv > 0.48:
        return "skin"
    if 58 <= hv <= 155 and sv > 0.12:
        return "jacket"
    if 14 <= hv <= 42 and sv > 0.16:
        return "pack"
    return "pants"


def extract_chroma_fg_crop(
    im_rgb: Image.Image,
    bbox: Tuple[int, int, int, int],
) -> Tuple[np.ndarray, np.ndarray]:
    """Chroma-key cirurgico em 1080p com despill de borda e neutralizacao de reflexo azul ambiente."""
    x0, y0, x1, y1 = bbox
    crop = im_rgb.crop((x0, y0, x1, y1))
    arr = np.array(crop, dtype=np.float32)
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]

    blue_excess = b - np.maximum(r * 1.12, g * 1.05)
    is_bg = (b > 115.0) & (blue_excess > 28.0) & (r < 95.0)
    fringe = (b > 90.0) & (b - np.maximum(r, g) > 16.0) & (r < 95.0)

    near_bg1 = dilate_bool(is_bg, radius=1)
    is_bg = is_bg | (near_bg1 & (~is_bg) & fringe)
    fg = ~is_bg

    out = arr.copy()
    max_rg = np.maximum(r, g)

    # Despill de 4px na borda adjacente ao Chroma Blue
    near_bg4 = dilate_bool(is_bg, radius=4)
    despill = near_bg4 & fg & (b > max_rg)
    out[:, :, 2] = np.where(despill, np.minimum(b, max_rg * 0.88 + 4.0), out[:, :, 2])

    # Neutralizacao sutil de reflexo azul do chroma nas botas (y > 79%) e na mochila/sacos de dormir (y < 62%)
    ys = np.where(fg)[0]
    if len(ys):
        y_min, y_max = int(ys.min()), int(ys.max())
        y_norm = (np.arange(arr.shape[0])[:, None] - y_min) / max(1.0, float(y_max - y_min))
        amb_blue = fg & ((y_norm < 0.62) | (y_norm > 0.79)) & (out[:, :, 2] > max_rg + 3.0)
        out[:, :, 2] = np.where(amb_blue, np.minimum(out[:, :, 2], max_rg * 0.95 + 3.0), out[:, :, 2])

    return out, fg


def detect_global_bbox(frame_paths: List[str], indices: List[int]) -> Tuple[int, int, int, int]:
    xs0, ys0, xs1, ys1 = [], [], [], []
    w_full, h_full = Image.open(frame_paths[0]).size
    for idx in indices:
        im = Image.open(frame_paths[idx]).convert("RGB")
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


def downsample_hi_bit_frame(
    im_rgb: Image.Image,
    ref_bbox: Tuple[int, int, int, int],
    target_h: int = TARGET_HEIGHT,
    width_boost: float = EASTWARD_WIDTH_BOOST,
) -> Tuple[np.ndarray, np.ndarray]:
    """Reduz 1080p -> ~150px preservando lineart fino, rosto real e cores ricas, com ZERO halo azul."""
    rgb_crop, fg_crop = extract_chroma_fg_crop(im_rgb, ref_bbox)
    bh, bw = fg_crop.shape
    scale_y = target_h / float(bh)
    scale_x = scale_y * width_boost
    nw = max(1, int(round(bw * scale_x)))
    nh = max(1, int(round(bh * scale_y)))

    # Dilata cor fg 3px sobre o fundo transparente antes do Lanczos (elimina halo escuro/azul na borda!)
    filled = rgb_crop.copy()
    cur_fg = fg_crop.copy()
    for _ in range(3):
        inv = ~cur_fg
        acc = np.zeros_like(filled)
        cnt = np.zeros((bh, bw), dtype=np.float32)
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            sy0, sy1 = max(0, -dy), min(bh, bh - dy)
            sx0, sx1 = max(0, -dx), min(bw, bw - dx)
            ty0, ty1 = max(0, dy), min(bh, bh + dy)
            tx0, tx1 = max(0, dx), min(bw, bw + dx)
            m = cur_fg[sy0:sy1, sx0:sx1]
            acc[ty0:ty1, tx0:tx1] += filled[sy0:sy1, sx0:sx1] * m[:, :, None]
            cnt[ty0:ty1, tx0:tx1] += m.astype(np.float32)
        upd = inv & (cnt > 0)
        for c in range(3):
            filled[:, :, c] = np.where(upd, acc[:, :, c] / np.maximum(cnt, 1.0), filled[:, :, c])
        cur_fg = cur_fg | upd

    small_im = Image.fromarray(np.clip(filled, 0, 255).astype(np.uint8)).resize((nw, nh), Image.Resampling.LANCZOS)
    # Nitidez bem sutil (15%) para preservar a suavidade natural do rosto e o lineart limpo
    small_im = small_im.filter(ImageFilter.UnsharpMask(radius=0.7, percent=15, threshold=4))
    small_rgb = np.array(small_im, dtype=np.float32)

    alpha = fg_crop.astype(np.float32)
    small_a = (
        np.array(Image.fromarray((alpha * 255.0).astype(np.uint8)).resize((nw, nh), Image.Resampling.BOX), dtype=np.float32)
        / 255.0
    )
    fg_s = small_a >= 0.46

    # Remove pontas isoladas de 1px na silhueta
    fg_clean = fg_s.copy()
    for y in range(nh):
        for x in range(nw):
            if fg_s[y, x]:
                cnt = sum(
                    1
                    for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1))
                    if 0 <= y + dy < nh and 0 <= x + dx < nw and fg_s[y + dy, x + dx]
                )
                if cnt <= 1:
                    fg_clean[y, x] = False
    fg_s = fg_clean

    # Realce sutil de saturacao (+12%) + leve aquecimento no mostarda do cachecol
    H, S, V = rgb_to_hsv_np(small_rgb)
    gray = 0.299 * small_rgb[:, :, 0] + 0.587 * small_rgb[:, :, 1] + 0.114 * small_rgb[:, :, 2]
    small_rgb = np.clip(gray[:, :, None] + (small_rgb - gray[:, :, None]) * 1.12, 0.0, 255.0)
    is_scarf = fg_s & (H >= 32.0) & (H <= 58.0) & (S > 0.22) & (V > 0.22)
    small_rgb[:, :, 0] = np.where(is_scarf, np.clip(small_rgb[:, :, 0] * 1.08 + 6.0, 0, 255), small_rgb[:, :, 0])
    small_rgb[:, :, 1] = np.where(is_scarf, np.clip(small_rgb[:, :, 1] * 1.06 + 4.0, 0, 255), small_rgb[:, :, 1])
    small_rgb[:, :, 2] = np.where(is_scarf, np.clip(small_rgb[:, :, 2] * 0.88, 0, 255), small_rgb[:, :, 2])

    # Eleva preto puro (#000000) para sel-out escuro (#141620) preservando a forca do lineart
    dark = (small_rgb[:, :, 0] < 18) & (small_rgb[:, :, 1] < 18) & (small_rgb[:, :, 2] < 22)
    small_rgb[:, :, 0] = np.where(dark, np.maximum(small_rgb[:, :, 0], 20), small_rgb[:, :, 0])
    small_rgb[:, :, 1] = np.where(dark, np.maximum(small_rgb[:, :, 1], 22), small_rgb[:, :, 1])
    small_rgb[:, :, 2] = np.where(dark, np.maximum(small_rgb[:, :, 2], 32), small_rgb[:, :, 2])

    return small_rgb.astype(np.uint8), fg_s


def build_global_palette_64(samples: List[Tuple[np.ndarray, np.ndarray]]) -> List[Tuple[str, Tuple[int, int, int], str]]:
    """Constroi paleta global fixa de 64 cores (16 ancoras curadas + 48 adaptativas MEDIANCUT)."""
    all_px = [rgb_s[fg_s] for rgb_s, fg_s in samples if np.any(fg_s)]
    pool = np.concatenate(all_px, axis=0)
    q_im = Image.fromarray(pool.reshape(1, -1, 3), "RGB").quantize(
        colors=ADAPTIVE_COLOR_COUNT,
        method=Image.Quantize.MEDIANCUT,
        dither=Image.Dither.NONE,
    )
    raw_pal = np.array(q_im.getpalette()[:ADAPTIVE_COLOR_COUNT * 3], dtype=np.int32).reshape(-1, 3)

    palette: List[Tuple[str, Tuple[int, int, int], str]] = list(ANCHOR_PALETTE_16)
    seen = {c[1] for c in palette}
    adapt_idx = 0
    for row in raw_pal:
        r, g, b = int(row[0]), int(row[1]), int(row[2])
        if r < 16 and g < 16 and b < 20:
            r, g, b = 20, 22, 32
        rgb = (r, g, b)
        if rgb in seen:
            continue
        seen.add(rgb)
        grp = classify_color_group(rgb)
        palette.append((f"HIBIT_{adapt_idx:02d}", rgb, grp))
        adapt_idx += 1
        if len(palette) >= TOTAL_PALETTE_COLORS:
            break
    return palette


def generate_normal_map_cell(rgba_arr: np.ndarray) -> np.ndarray:
    """Normal Map 2.5D volumetrico (Godot 4 CanvasTexture: +X direita, +Y baixo, +Z camera)."""
    h, w, _ = rgba_arr.shape
    fg = rgba_arr[:, :, 3] > 127
    out = np.zeros((h, w, 4), dtype=np.uint8)
    if not np.any(fg):
        return out

    dist = np.zeros((h, w), dtype=np.float32)
    cur = fg.copy()
    step = 0
    while np.any(cur) and step < 18:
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

    nx = -gx * 2.5
    ny = -gy * 2.3 - 0.12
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


def quantize_and_place_cell(
    rgb_s: np.ndarray,
    fg_s: np.ndarray,
    pal_rgb: np.ndarray,
    pal_rgb_u8: np.ndarray,
) -> Tuple[np.ndarray, np.ndarray]:
    """Quantiza na paleta global fixa de 64 cores, fecha micro-furos e ancora no pivo (80, 155)."""
    nh, nw = fg_s.shape
    diff = rgb_s.astype(np.float32)[:, :, None, :] - pal_rgb[None, None, :, :]
    d2 = diff[..., 0] ** 2 * 2.2 + diff[..., 1] ** 2 * 3.8 + diff[..., 2] ** 2 * 1.6
    idx_map = np.argmin(d2, axis=-1)
    idx_map = np.where(fg_s, idx_map, -1)

    # Limpa pixels totalmente isolados (0 vizinhos 8-conectados iguais no interior abaixo da cabeca, 2 passadas)
    # Preserva 100% das linhas finas continuas (lineart), eliminando apenas pontinhos soltos!
    ys_f = np.where(fg_s)[0]
    if len(ys_f):
        body_y0 = int(ys_f.min()) + int((int(ys_f.max()) - int(ys_f.min())) * 0.27)
        for _ in range(2):
            nxt = idx_map.copy()
            for y in range(max(1, body_y0), nh - 1):
                for x in range(1, nw - 1):
                    c = int(idx_map[y, x])
                    if c < 0:
                        continue
                    if not (fg_s[y - 1, x] and fg_s[y + 1, x] and fg_s[y, x - 1] and fg_s[y, x + 1]):
                        continue
                    n8 = [
                        int(idx_map[y - 1, x - 1]), int(idx_map[y - 1, x]), int(idx_map[y - 1, x + 1]),
                        int(idx_map[y, x - 1]),                             int(idx_map[y, x + 1]),
                        int(idx_map[y + 1, x - 1]), int(idx_map[y + 1, x]), int(idx_map[y + 1, x + 1]),
                    ]
                    if all(v != c for v in n8):
                        vn8 = [v for v in n8 if v >= 0]
                        if vn8:
                            vals, cnts = np.unique(vn8, return_counts=True)
                            nxt[y, x] = int(vals[np.argmax(cnts)])
            idx_map = nxt

    out_arr = np.zeros((CELL_SIZE, CELL_SIZE, 4), dtype=np.uint8)
    ys, xs = np.where(fg_s)
    if len(ys) == 0:
        return out_arr, generate_normal_map_cell(out_arr)

    foot_y = int(ys.max())
    ty0 = int(ys.min()) + int((int(ys.max()) - int(ys.min())) * 0.30)
    ty1 = int(ys.min()) + int((int(ys.max()) - int(ys.min())) * 0.65)
    txs = np.where(fg_s[ty0:ty1 + 1, :])[1]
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
            if fg_s[y, x]:
                c = int(idx_map[y, x])
                if c >= 0:
                    r, g, b = pal_rgb_u8[c]
                    out_arr[ty, tx] = (int(r), int(g), int(b), 255)

    # Fecha furos transparentes isolados de 1px cercados por 4 vizinhos opacos
    a = out_arr[:, :, 3] == 255
    for y in range(1, CELL_SIZE - 1):
        for x in range(1, CELL_SIZE - 1):
            if (not a[y, x]) and a[y - 1, x] and a[y + 1, x] and a[y, x - 1] and a[y, x + 1]:
                out_arr[y, x] = out_arr[y - 1, x]

    return out_arr, generate_normal_map_cell(out_arr)


def make_breathing_variant(base_rgba: np.ndarray, shift_upper_px: int, shift_x: int = 0) -> Tuple[np.ndarray, np.ndarray]:
    """Cria frame sutil de respiracao/prontidao preservando 100% do traco 1080p e pes travados no pivo."""
    if shift_upper_px == 0 and shift_x == 0:
        return base_rgba.copy(), generate_normal_map_cell(base_rgba)
    out = base_rgba.copy()
    fg = base_rgba[:, :, 3] > 127
    ys = np.where(fg)[0]
    if len(ys) == 0:
        return out, generate_normal_map_cell(out)
    split_y = int(ys.min()) + int((int(ys.max()) - int(ys.min())) * 0.56)
    out[:split_y, :, :] = 0
    for y in range(split_y):
        ty = y + shift_upper_px
        if not (0 <= ty < split_y):
            continue
        for x in range(CELL_SIZE):
            tx = x + shift_x
            if 0 <= tx < CELL_SIZE and base_rgba[y, x, 3] == 255:
                out[ty, tx, :] = base_rgba[y, x, :]
    # Preenche eventual fenda de 1px na cintura com linha adjacente
    for x in range(CELL_SIZE):
        if out[split_y, x, 3] == 255 and out[split_y - 1, x, 3] == 0 and split_y >= 2 and out[split_y - 2, x, 3] == 255:
            out[split_y - 1, x, :] = out[split_y, x, :]
    return out, generate_normal_map_cell(out)


def decode_video_to_dir(video_path: Path, out_dir: Path) -> List[str]:
    out_dir.mkdir(parents=True, exist_ok=True)
    ffmpeg_exe = find_ffmpeg_exe()
    cmd = [ffmpeg_exe, "-y", "-v", "error", "-i", str(video_path), str(out_dir / "f_%04d.png")]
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
    parser = argparse.ArgumentParser(description="Extrator Google Flow -> Spritesheet Hi-Bit HD 160x160 V3 (Limiar 2)")
    parser.add_argument("--videos-dir", type=str, default="", help="Pasta com .mp4 (padrao: raw_videos/, videos_flow/ e raiz do repo)")
    parser.add_argument("--out-dir", type=str, default="preview/assets/sprites", help="Diretorio de saida para player_iso.*")
    parser.add_argument("--auto-cycle", action="store_true", help="Forca auto-deteccao de ciclo ao inves das janelas auditadas")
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

    opt_idle_front = find_video(search_dirs, ["idle_front*.mp4"])
    opt_idle_back = find_video(search_dirs, ["idle_back*.mp4"])
    opt_aim_front = find_video(search_dirs, ["aim_front*.mp4"])
    opt_aim_back = find_video(search_dirs, ["aim_back*.mp4"])

    out_dir = Path(args.out_dir)
    if not out_dir.is_absolute():
        out_dir = repo_root / out_dir
    out_dir.mkdir(parents=True, exist_ok=True)

    print(f"[extract_flow_walk V3] Front: {front_mp4.name}")
    print(f"[extract_flow_walk V3] Back : {back_mp4.name}")
    print(f"[extract_flow_walk V3] Saida: {out_dir}")

    with tempfile.TemporaryDirectory(prefix="limiar2_flow_v3_") as tmp_str:
        tmp = Path(tmp_str)
        front_frames = decode_video_to_dir(front_mp4, tmp / "front")
        back_frames = decode_video_to_dir(back_mp4, tmp / "back")

        f_idxs = auto_select_cycle(front_frames) if (args.auto_cycle or len(front_frames) <= max(AUDITED_CYCLES["walk_front"])) else list(AUDITED_CYCLES["walk_front"])
        b_idxs = auto_select_cycle(back_frames) if (args.auto_cycle or len(back_frames) <= max(AUDITED_CYCLES["walk_back"])) else list(AUDITED_CYCLES["walk_back"])

        f_bbox = detect_global_bbox(front_frames, f_idxs + [0])
        b_bbox = detect_global_bbox(back_frames, b_idxs + [0])
        print(f"[extract_flow_walk V3] walk_front frames={f_idxs} bbox={f_bbox}")
        print(f"[extract_flow_walk V3] walk_back  frames={b_idxs} bbox={b_bbox}")

        # 1. Pre-reduz todos os frames necessarios para ~150px limpos (sem halo azul!)
        wf_raw = [downsample_hi_bit_frame(Image.open(front_frames[idx]).convert("RGB"), f_bbox) for idx in f_idxs]
        wb_raw = [downsample_hi_bit_frame(Image.open(back_frames[idx]).convert("RGB"), b_bbox) for idx in b_idxs]
        if0_raw = downsample_hi_bit_frame(Image.open(front_frames[0]).convert("RGB"), f_bbox)
        ib0_raw = downsample_hi_bit_frame(Image.open(back_frames[0]).convert("RGB"), b_bbox)

        # Videos opcionais dedicados
        opt_sets: Dict[str, Tuple[str, List[Tuple[np.ndarray, np.ndarray]]]] = {}
        for key, vid, count in [
            ("idle_front", opt_idle_front, 4),
            ("idle_back",  opt_idle_back,  4),
            ("aim_front",  opt_aim_front,  2),
            ("aim_back",   opt_aim_back,   2),
        ]:
            if vid:
                paths = decode_video_to_dir(vid, tmp / key)
                step = max(1, len(paths) // count)
                idxs = [min(i * step, len(paths) - 1) for i in range(count)]
                bb = detect_global_bbox(paths, idxs)
                opt_sets[key] = (vid.name, [downsample_hi_bit_frame(Image.open(paths[i]).convert("RGB"), bb) for i in idxs])

        # 2. Constroi a paleta global fixa de 64 cores sobre todos os frames (ZERO flicker de cor!)
        palette_pool = [if0_raw, ib0_raw] + wf_raw + wb_raw
        for _, lst in opt_sets.values():
            palette_pool.extend(lst)
        palette_def = build_global_palette_64(palette_pool)
        pal_rgb = np.array([c[1] for c in palette_def], dtype=np.float32)
        pal_rgb_u8 = np.array([c[1] for c in palette_def], dtype=np.uint8)

        sheet_diff = np.zeros((GRID_ROWS * CELL_SIZE, GRID_COLS * CELL_SIZE, 4), dtype=np.uint8)
        sheet_norm = np.zeros((GRID_ROWS * CELL_SIZE, GRID_COLS * CELL_SIZE, 4), dtype=np.uint8)

        # Linha 0: walk_front (8f)
        for col, (rgb_s, fg_s) in enumerate(wf_raw):
            d_cell, n_cell = quantize_and_place_cell(rgb_s, fg_s, pal_rgb, pal_rgb_u8)
            paste_cell(sheet_diff, d_cell, col, 0)
            paste_cell(sheet_norm, n_cell, col, 0)

        # Linha 1: walk_back (8f)
        for col, (rgb_s, fg_s) in enumerate(wb_raw):
            d_cell, n_cell = quantize_and_place_cell(rgb_s, fg_s, pal_rgb, pal_rgb_u8)
            paste_cell(sheet_diff, d_cell, col, 1)
            paste_cell(sheet_norm, n_cell, col, 1)

        # Linha 2: idle_front (cols 0..3) + aim_front (cols 4..5)
        base_if_d, _ = quantize_and_place_cell(if0_raw[0], if0_raw[1], pal_rgb, pal_rgb_u8)
        if "idle_front" in opt_sets:
            idle_front_source, lst = opt_sets["idle_front"]
            for col, (rgb_s, fg_s) in enumerate(lst):
                d_cell, n_cell = quantize_and_place_cell(rgb_s, fg_s, pal_rgb, pal_rgb_u8)
                paste_cell(sheet_diff, d_cell, col, 2)
                paste_cell(sheet_norm, n_cell, col, 2)
        else:
            for col, shift in enumerate([0, 0, 1, 0]):
                d_cell, n_cell = make_breathing_variant(base_if_d, shift_upper_px=shift, shift_x=0)
                paste_cell(sheet_diff, d_cell, col, 2)
                paste_cell(sheet_norm, n_cell, col, 2)
            idle_front_source = f"{front_mp4.name}#f000_hibit_idle"

        if "aim_front" in opt_sets:
            aim_front_source, lst = opt_sets["aim_front"]
            for col, (rgb_s, fg_s) in enumerate(lst):
                d_cell, n_cell = quantize_and_place_cell(rgb_s, fg_s, pal_rgb, pal_rgb_u8)
                paste_cell(sheet_diff, d_cell, 4 + col, 2)
                paste_cell(sheet_norm, n_cell, 4 + col, 2)
        else:
            for col, by in enumerate([0, 1]):
                d_cell, n_cell = make_breathing_variant(base_if_d, shift_upper_px=by, shift_x=1)
                paste_cell(sheet_diff, d_cell, 4 + col, 2)
                paste_cell(sheet_norm, n_cell, 4 + col, 2)
            aim_front_source = f"{front_mp4.name}#f000_alert_stance"

        # Linha 3: idle_back (cols 0..3) + aim_back (cols 4..5)
        base_ib_d, _ = quantize_and_place_cell(ib0_raw[0], ib0_raw[1], pal_rgb, pal_rgb_u8)
        if "idle_back" in opt_sets:
            idle_back_source, lst = opt_sets["idle_back"]
            for col, (rgb_s, fg_s) in enumerate(lst):
                d_cell, n_cell = quantize_and_place_cell(rgb_s, fg_s, pal_rgb, pal_rgb_u8)
                paste_cell(sheet_diff, d_cell, col, 3)
                paste_cell(sheet_norm, n_cell, col, 3)
        else:
            for col, shift in enumerate([0, 0, 1, 0]):
                d_cell, n_cell = make_breathing_variant(base_ib_d, shift_upper_px=shift, shift_x=0)
                paste_cell(sheet_diff, d_cell, col, 3)
                paste_cell(sheet_norm, n_cell, col, 3)
            idle_back_source = f"{back_mp4.name}#f000_hibit_idle"

        if "aim_back" in opt_sets:
            aim_back_source, lst = opt_sets["aim_back"]
            for col, (rgb_s, fg_s) in enumerate(lst):
                d_cell, n_cell = quantize_and_place_cell(rgb_s, fg_s, pal_rgb, pal_rgb_u8)
                paste_cell(sheet_diff, d_cell, 4 + col, 3)
                paste_cell(sheet_norm, n_cell, 4 + col, 3)
        else:
            for col, by in enumerate([0, 1]):
                d_cell, n_cell = make_breathing_variant(base_ib_d, shift_upper_px=by, shift_x=1)
                paste_cell(sheet_diff, d_cell, 4 + col, 3)
                paste_cell(sheet_norm, n_cell, 4 + col, 3)
            aim_back_source = f"{back_mp4.name}#f000_alert_stance"

    diff_path = out_dir / "player_iso.png"
    norm_path = out_dir / "player_iso_n.png"
    json_path = out_dir / "player_iso.json"

    Image.fromarray(sheet_diff, "RGBA").save(diff_path, optimize=True)
    Image.fromarray(sheet_norm, "RGBA").save(norm_path, optimize=True)

    meta = {
        "schema_version": 3,
        "character": "Miriam (Sobrevivente Ruiva — Limiar 2 Hi-Bit HD)",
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
        "palette_count": len(palette_def),
        "palette": [
            {"index": i, "name": name, "hex": rgb_to_hex(rgb), "rgb": [int(rgb[0]), int(rgb[1]), int(rgb[2])], "group": grp}
            for i, (name, rgb, grp) in enumerate(palette_def)
        ],
        "animations": {
            "walk_front": {
                "row": 0, "start_col": 0, "frames": 8, "fps": 10.0, "loop": True,
                "footstep_frames": [1, 5], "facing": "SE", "flip_h_facing": "SW",
                "source_video": front_mp4.name, "source_frames": f_idxs,
            },
            "walk_back": {
                "row": 1, "start_col": 0, "frames": 8, "fps": 10.0, "loop": True,
                "footstep_frames": [1, 5], "facing": "NE", "flip_h_facing": "NW",
                "source_video": back_mp4.name, "source_frames": b_idxs,
            },
            "idle_front": {
                "row": 2, "start_col": 0, "frames": 4, "fps": 4.5, "loop": True,
                "footstep_frames": [], "facing": "SE", "flip_h_facing": "SW",
                "source_video": idle_front_source,
            },
            "aim_front": {
                "row": 2, "start_col": 4, "frames": 2, "fps": 3.5, "loop": True,
                "footstep_frames": [], "facing": "SE", "flip_h_facing": "SW",
                "source_video": aim_front_source,
            },
            "idle_back": {
                "row": 3, "start_col": 0, "frames": 4, "fps": 4.5, "loop": True,
                "footstep_frames": [], "facing": "NE", "flip_h_facing": "NW",
                "source_video": idle_back_source,
            },
            "aim_back": {
                "row": 3, "start_col": 4, "frames": 2, "fps": 3.5, "loop": True,
                "footstep_frames": [], "facing": "NE", "flip_h_facing": "NW",
                "source_video": aim_back_source,
            },
        },
        "future_dedicated_slots": [
            "raw_videos/idle_front.mp4",
            "raw_videos/idle_back.mp4",
            "raw_videos/aim_front.mp4",
            "raw_videos/aim_back.mp4",
            "raw_videos/run_front.mp4",
            "raw_videos/run_back.mp4",
            "raw_videos/crouch_front.mp4",
            "raw_videos/melee_front.mp4",
        ],
    }

    with open(json_path, "w", encoding="utf-8") as fh:
        json.dump(meta, fh, indent=2, ensure_ascii=False)

    print(f"[extract_flow_walk V3] OK -> {diff_path.name} ({GRID_COLS*CELL_SIZE}x{GRID_ROWS*CELL_SIZE}), {len(palette_def)} cores fixas")


if __name__ == "__main__":
    main()
