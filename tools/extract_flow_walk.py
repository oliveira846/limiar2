#!/usr/bin/env python3
"""
Extrator Google Flow (1080p Chroma Blue) -> Spritesheet Hi-Bit Pixel Art 96x96 (Limiar 2 — V2.2 Artesanal)

Pipeline artesanal anti-"AI slop":
  1. FFmpeg automatico (PATH ou fallback imageio_ffmpeg) + despill azul estendido em 1080p.
  2. Inpainting de cromaticidade nas linhas pretas internas em 1080p antes do downscale:
     costuras/dobras herdam o matiz do proprio material (jaqueta -> verde escuro, mochila -> marrom escuro),
     eliminando 100% das manchas azuis e granulacao de video.
  3. Quantizacao travada por material na paleta fixa de 24 cores Aseprite:
     botas marrons de combate preservadas abaixo da calca, sacos de dormir verde-oliva coerentes,
     pele limpa nas maos e no perfil de costas, zero pixel verde no rosto.
  4. Refino artesanal Hi-Bit da cabeca (ancorado no centro real da face por frame):
     oculos vintage de latao dourado com 2 lentes azul-gelo nitidas na testa + rosto expressivo 3/4
     estilo Eastward (e perfil dos oculos + orelha nas costas).
  5. Poses reais de idle_front (com lanterna tatica acesa na mao estendida), aim_front (mira tatica com
     pistola/lanterna erguida), idle_back e aim_back (braço erguido para NE), mais sel-out colorido
     sem #000000 e Normal Map 2.5D unitario.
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

# ==============================================================================
# Paleta Curada Fixa (24 cores exatas — Hi-Bit Aseprite Eastward x Enigma do Medo)
# ==============================================================================
PALETTE_DEF: List[Tuple[str, Tuple[int, int, int], str]] = [
    # 0-3: Cabelo Ruivo (ancora quente luminosa no escuro)
    ("HAIR_HI",      (246, 118,  58), "hair"),
    ("HAIR_MID",     (204,  70,  40), "hair"),
    ("HAIR_SHAD",    (138,  40,  36), "hair"),
    ("HAIR_DARK",    ( 78,  26,  34), "hair"),
    # 4-6: Oculos Vintage de Latao & Cachecol Mostarda (ancora ambar)
    ("SCARF_HI",     (248, 208,  84), "scarf"),
    ("SCARF_MID",    (216, 154,  50), "scarf"),
    ("SCARF_SHAD",   (144,  92,  36), "scarf"),
    # 7-9: Pele / Rosto / Maos
    ("SKIN_HI",      (250, 218, 188), "skin"),
    ("SKIN_MID",     (224, 170, 138), "skin"),
    ("SKIN_SHAD",    (162, 108,  94), "skin"),
    # 10-12: Jaqueta Militar Verde-Oliva & Sacos de Dormir
    ("JACKET_HI",    (140, 154, 100), "jacket"),
    ("JACKET_MID",   ( 92, 108,  76), "jacket"),
    ("JACKET_SHAD",  ( 52,  66,  58), "jacket"),
    # 13-15: Mochila de Lona Marrom & Botas de Combate
    ("PACK_HI",      (176, 126,  82), "pack"),
    ("PACK_MID",     (124,  84,  56), "pack"),
    ("PACK_SHAD",    ( 74,  48,  38), "pack"),
    # 16-18: Calca Cargo Grafite & Metal Tatico (lanterna / pistola)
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

# Indices nomeados para clareza no refino artesanal
HAIR_HI, HAIR_MID, HAIR_SHAD, HAIR_DARK = 0, 1, 2, 3
SCARF_HI, SCARF_MID, SCARF_SHAD = 4, 5, 6
SKIN_HI, SKIN_MID, SKIN_SHAD = 7, 8, 9
JACKET_HI, JACKET_MID, JACKET_SHAD = 10, 11, 12
PACK_HI, PACK_MID, PACK_SHAD = 13, 14, 15
PANTS_HI, PANTS_MID, PANTS_SHAD = 16, 17, 18
OUT_W, OUT_C, EYE_LIGHT, EYE_DARK, GOGGLE_LENS = 19, 20, 21, 22, 23

# Familia semantica de cada cor da paleta
COLOR_GROUP = {i: grp for i, (_, _, grp) in enumerate(PALETTE_DEF)}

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


def extract_chroma_fg_crop(
    im_rgb: Image.Image,
    bbox: Tuple[int, int, int, int],
    is_back: bool = False,
) -> Tuple[np.ndarray, np.ndarray]:
    x0, y0, x1, y1 = bbox
    crop = im_rgb.crop((x0, y0, x1, y1))
    arr = np.array(crop, dtype=np.float32)
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]

    blue_excess = b - np.maximum(r * 1.15, g * 1.05)
    is_bg = (b > 115.0) & (blue_excess > 28.0) & (r < 95.0)
    fringe = (b > 95.0) & (b - np.maximum(r, g) > 18.0) & (r < 90.0)

    near_bg1 = dilate_bool(is_bg, radius=1)
    is_bg = is_bg | (near_bg1 & (~is_bg) & fringe)
    fg = ~is_bg
    alpha = fg.astype(np.float32)

    out = arr.copy()
    max_rg = np.maximum(r, g)

    # 1. Despill forte na borda de 5px adjacente ao fundo Chroma Blue
    near_bg5 = dilate_bool(is_bg, radius=5)
    despill_edge = near_bg5 & fg & (b > max_rg)
    out[:, :, 2] = np.where(despill_edge, np.minimum(b, max_rg * 0.86 + 6.0), out[:, :, 2])

    # 2. Despill suave de reflexo azul ambiente nas zonas quentes/escuras (mochila, saco de dormir e botas!)
    ys = np.where(fg)[0]
    if len(ys):
        y_min, y_max = int(ys.min()), int(ys.max())
        y_norm = (np.arange(arr.shape[0])[:, None] - y_min) / max(1.0, float(y_max - y_min))
        # Fora da regiao pura de calca grafite (0.62..0.78), neutraliza reflexo azul do chroma
        non_pants_zone = (y_norm < 0.62) | (y_norm >= 0.78)
        ambient_blue = fg & non_pants_zone & (out[:, :, 2] > max_rg + 2.0)
        out[:, :, 2] = np.where(ambient_blue, np.minimum(out[:, :, 2], max_rg * 0.94 + 3.0), out[:, :, 2])

    # 3. Propagacao de cromaticidade nas linhas pretas internas em 1080p:
    #    Evita que o lineart preto do desenho 1080p vire mancha cinza/azul no downscale!
    out = inpaint_internal_lineart_1080p(out, fg, is_back=is_back)
    return out, alpha


def inpaint_internal_lineart_1080p(rgb: np.ndarray, fg: np.ndarray, is_back: bool = False) -> np.ndarray:
    """Faz com que linhas pretas internas em 1080p herdem o matiz do material vizinho mantendo a sombra."""
    h, w, _ = rgb.shape
    ys = np.where(fg)[0]
    if len(ys) == 0:
        return rgb
    y_min, y_max = int(ys.min()), int(ys.max())
    y_norm = (np.arange(h)[:, None] - y_min) / max(1.0, float(y_max - y_min))

    mx = rgb.max(axis=2) / 255.0
    # Pixels reais de preenchimento de material (nao-lineart preta)
    is_fill = fg & (mx >= 0.21)
    # Protege olhos/rosto na frente para nao perder detalhes faciais antes do refino
    protect_face = (not is_back) & (y_norm >= 0.14) & (y_norm <= 0.28)
    is_dark_line = fg & (~is_fill) & (~protect_face)

    if not np.any(is_dark_line) or not np.any(is_fill):
        return rgb

    # Media local do material vizinho via reducao/reexpansao rapida (raio efetivo ~10px em 1080p)
    sw = max(8, w // 9)
    sh = max(8, h // 9)
    fill_f = is_fill.astype(np.float32)
    den = (
        np.array(
            Image.fromarray((fill_f * 255.0).astype(np.uint8)).resize((sw, sh), Image.Resampling.BOX).resize(
                (w, h), Image.Resampling.BILINEAR
            ),
            dtype=np.float32,
        )
        / 255.0
    )
    local_rgb = np.zeros_like(rgb)
    for c in range(3):
        num = np.array(
            Image.fromarray(np.clip(rgb[:, :, c] * fill_f, 0, 255).astype(np.uint8))
            .resize((sw, sh), Image.Resampling.BOX)
            .resize((w, h), Image.Resampling.BILINEAR),
            dtype=np.float32,
        )
        local_rgb[:, :, c] = np.where(den > 0.04, np.clip(num / np.maximum(den, 0.04), 0, 255), rgb[:, :, c])

    # Linha interna recebe o matiz do vizinho escurecido (preserva dobra/bolso no mesmo material!)
    out = rgb.copy()
    valid_replace = is_dark_line & (den > 0.08)
    for c in range(3):
        out[:, :, c] = np.where(valid_replace, np.clip(local_rgb[:, :, c] * 0.48, 0, 255), out[:, :, c])
    return out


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


def downsample_masked(rgb: np.ndarray, alpha: np.ndarray, out_w: int, out_h: int) -> Tuple[np.ndarray, np.ndarray]:
    """Reduz usando pre-nitidez moderada + media de area ponderada pelo alfa."""
    sharp_rgb = np.array(
        Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)).filter(
            ImageFilter.UnsharpMask(radius=2.0, percent=120, threshold=5)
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
    """Quantizacao rigorosa por material na paleta de 24 cores (botas marrons, zero manchas azuis/verdes)."""
    h_img, w_img = fg_mask.shape
    H, S, V = rgb_to_hsv_np(rgb)
    r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]
    adj = rgb.copy()

    ys, xs = np.where(fg_mask)
    y_min, y_max = (int(ys.min()), int(ys.max())) if len(ys) else (0, h_img - 1)
    x_min, x_max = (int(xs.min()), int(xs.max())) if len(xs) else (0, w_img - 1)
    y_norm = np.broadcast_to(
        (np.arange(h_img)[:, None] - y_min) / max(1.0, float(y_max - y_min)),
        (h_img, w_img),
    )
    x_norm = np.broadcast_to(
        (np.arange(w_img)[None, :] - x_min) / max(1.0, float(x_max - x_min)),
        (h_img, w_img),
    )

    # 1. Botas marrons de combate (y_norm >= 0.78 onde couro tem R >= G-3, ou sola >= 0.85)
    is_boot = fg_mask & (
        ((y_norm >= 0.78) & (r >= g - 3.5))
        | (y_norm >= 0.855)
    )

    # 2. Cabelo ruivo
    is_hair = fg_mask & ((H <= 26) | (H >= 340)) & (S > 0.30) & (V > 0.16) & (y_norm < 0.34)

    # 3. Cachecol mostarda & oculos de latao
    is_goggle_zone = fg_mask & (y_norm >= 0.05) & (y_norm <= 0.19) & (x_norm >= 0.44) & (~is_hair)
    is_scarf = (
        fg_mask & (H >= 28) & (H <= 62) & (S > 0.28) & (V > 0.24) & (y_norm >= 0.20) & (y_norm < 0.54)
    )

    # 4. Pele (rosto frente, maos frente, orelha/perfil e mao direita nas costas!)
    if not is_back:
        is_face_skin = fg_mask & (H >= 5) & (H <= 36) & (S >= 0.10) & (S <= 0.58) & (V > 0.42) & (y_norm < 0.34) & (x_norm > 0.44)
        is_hand_skin = fg_mask & (H >= 4) & (H <= 38) & (r > g + 12.0) & (V > 0.40) & (y_norm >= 0.50) & (y_norm <= 0.67)
        is_skin = is_face_skin | is_hand_skin
    else:
        is_ear_skin = fg_mask & (H >= 4) & (H <= 36) & (r > g + 12.0) & (V > 0.42) & (y_norm >= 0.13) & (y_norm <= 0.28) & (x_norm > 0.60)
        is_hand_skin = fg_mask & (H >= 4) & (H <= 38) & (r > g + 12.0) & (V > 0.38) & (y_norm >= 0.52) & (y_norm <= 0.66) & (x_norm > 0.70)
        is_skin = is_ear_skin | is_hand_skin

    # 5. Mochila de lona marrom (preservada sem manchas azuis!)
    is_pack_brown = (
        fg_mask
        & (~is_hair)
        & (~is_scarf)
        & (~is_skin)
        & (~is_boot)
        & (y_norm >= 0.24)
        & (y_norm <= 0.65)
        & (
            ((H >= 12) & (H <= 44) & (S >= 0.15))
            | (is_back & (y_norm >= 0.31) & (y_norm <= 0.56) & (x_norm < 0.64) & (r >= g - 2.0))
        )
    )

    # 6. Jaqueta militar verde-oliva & sacos de dormir (topo e base da mochila!)
    is_sleeping_bag_bot = (
        fg_mask
        & (~is_pack_brown)
        & (~is_skin)
        & (y_norm >= 0.46)
        & (y_norm <= 0.65)
        & (x_norm < (0.58 if is_back else 0.38))
    )
    is_olive = (
        fg_mask
        & (~is_hair)
        & (~is_scarf)
        & (~is_skin)
        & (~is_pack_brown)
        & (~is_boot)
        & (~is_goggle_zone)
        & (
            ((H >= 48) & (H <= 165) & (S >= 0.08) & (V > 0.12) & (y_norm >= 0.16) & (y_norm <= 0.67))
            | is_sleeping_bag_bot
        )
    )

    # 7. Calca cargo grafite (somente abaixo da cintura ou faixa interna da camisa na frente)
    if not is_back:
        pants_allowed = (y_norm >= 0.56) | ((y_norm >= 0.43) & (x_norm >= 0.54) & (x_norm <= 0.76) & (b > r + 4.0) & (S < 0.25))
    else:
        pants_allowed = y_norm >= 0.61
    is_pants = fg_mask & pants_allowed & (~is_boot) & (~is_olive) & (~is_pack_brown) & (~is_skin) & (~is_scarf) & (~is_hair)

    # Realces seletivos por material para leitura cristalina no escuro
    hair_peak = is_hair & (V > 0.52) & (y_norm < 0.24)
    scarf_peak = is_scarf & (V > 0.50)
    jacket_peak = is_olive & (V > 0.38) & (y_norm < 0.58)

    adj[:, :, 0] = np.where(is_hair, np.clip(adj[:, :, 0] * 1.18 + 14, 0, 255), adj[:, :, 0])
    adj[:, :, 1] = np.where(is_hair, np.clip(adj[:, :, 1] * 1.10 + 6, 0, 255), adj[:, :, 1])
    adj[:, :, 0] = np.where(hair_peak, np.clip(adj[:, :, 0] + 24, 0, 255), adj[:, :, 0])
    adj[:, :, 1] = np.where(hair_peak, np.clip(adj[:, :, 1] + 22, 0, 255), adj[:, :, 1])

    adj[:, :, 0] = np.where(is_scarf, np.clip(adj[:, :, 0] * 1.18 + 14, 0, 255), adj[:, :, 0])
    adj[:, :, 1] = np.where(is_scarf, np.clip(adj[:, :, 1] * 1.16 + 12, 0, 255), adj[:, :, 1])
    adj[:, :, 0] = np.where(scarf_peak, np.clip(adj[:, :, 0] + 20, 0, 255), adj[:, :, 0])
    adj[:, :, 1] = np.where(scarf_peak, np.clip(adj[:, :, 1] + 24, 0, 255), adj[:, :, 1])

    adj[:, :, 0] = np.where(jacket_peak, np.clip(adj[:, :, 0] * 1.12 + 8, 0, 255), adj[:, :, 0])
    adj[:, :, 1] = np.where(jacket_peak, np.clip(adj[:, :, 1] * 1.15 + 10, 0, 255), adj[:, :, 1])
    adj[:, :, 2] = np.where(jacket_peak, np.clip(adj[:, :, 2] * 1.04 + 4, 0, 255), adj[:, :, 2])

    adj[:, :, 0] = np.where(is_skin, np.clip(adj[:, :, 0] * 1.08 + 8, 0, 255), adj[:, :, 0])
    adj[:, :, 1] = np.where(is_skin, np.clip(adj[:, :, 1] * 1.05 + 4, 0, 255), adj[:, :, 1])
    adj[:, :, 2] = np.where(is_skin, np.clip(adj[:, :, 2] * 1.02 + 2, 0, 255), adj[:, :, 2])

    adj[:, :, 0] = np.where(is_pack_brown, np.clip(adj[:, :, 0] * 1.18 + 14, 0, 255), adj[:, :, 0])
    adj[:, :, 1] = np.where(is_pack_brown, np.clip(adj[:, :, 1] * 1.08 + 6, 0, 255), adj[:, :, 1])
    adj[:, :, 2] = np.where(is_pack_brown, np.clip(adj[:, :, 2] * 0.88, 0, 255), adj[:, :, 2])

    # Botas de couro marrom (realce quente nitido para destacar da calca grafite!)
    adj[:, :, 0] = np.where(is_boot, np.clip(adj[:, :, 0] * 1.78 + 26, 0, 255), adj[:, :, 0])
    adj[:, :, 1] = np.where(is_boot, np.clip(adj[:, :, 1] * 1.32 + 12, 0, 255), adj[:, :, 1])
    adj[:, :, 2] = np.where(is_boot, np.clip(adj[:, :, 2] * 0.78, 0, 255), adj[:, :, 2])

    # Sombras frias azul-ardosia EXCLUSIVAMENTE na calca cargo grafite (nunca na jaqueta/mochila!)
    cool_pants = is_pants & (V < 0.45)
    adj[:, :, 2] = np.where(cool_pants, np.clip(adj[:, :, 2] * 1.16 + 8, 0, 255), adj[:, :, 2])
    adj[:, :, 0] = np.where(cool_pants, np.clip(adj[:, :, 0] * 0.90, 0, 255), adj[:, :, 0])

    # Distancia perceptual ponderada para a paleta fixa de 24 cores
    diff = adj[:, :, None, :] - PAL_RGB[None, None, :, :]
    dist2 = diff[..., 0] ** 2 * 2.3 + diff[..., 1] ** 2 * 3.8 + diff[..., 2] ** 2 * 1.7

    HAIR_IDS = [HAIR_HI, HAIR_MID, HAIR_SHAD, HAIR_DARK]
    SCARF_IDS = [SCARF_HI, SCARF_MID, SCARF_SHAD]
    SKIN_IDS = [SKIN_HI, SKIN_MID, SKIN_SHAD]
    JACKET_IDS = [JACKET_HI, JACKET_MID, JACKET_SHAD]
    PACK_IDS = [PACK_HI, PACK_MID, PACK_SHAD]
    PANTS_IDS = [PANTS_HI, PANTS_MID, PANTS_SHAD]

    # Travas estritas por material (impede contaminacao entre familias!)
    for idx in range(len(PALETTE_DEF)):
        if idx not in SCARF_IDS:
            dist2[:, :, idx] += np.where(is_scarf, 6500.0, 0.0)
        if idx not in PACK_IDS and idx != OUT_W:
            dist2[:, :, idx] += np.where(is_pack_brown, 7500.0, 0.0)
            dist2[:, :, idx] += np.where(is_boot, 18000.0, 0.0)
        if idx not in JACKET_IDS:
            dist2[:, :, idx] += np.where(is_olive, 6500.0, 0.0)
        if idx not in SKIN_IDS:
            dist2[:, :, idx] += np.where(is_skin, 7500.0, 0.0)
        if idx not in PANTS_IDS and idx != OUT_C:
            dist2[:, :, idx] += np.where(is_pants, 5500.0, 0.0)

    # Bloqueios zonais absolutos
    for idx in PANTS_IDS:
        dist2[:, :, idx] += np.where(~pants_allowed, 25000.0, 0.0)
        dist2[:, :, idx] += np.where(is_boot, 30000.0, 0.0)
    for idx in JACKET_IDS:
        # Proibe verde-oliva dentro do rosto/oculos!
        dist2[:, :, idx] += np.where((y_norm < 0.29) & (x_norm > 0.44), 25000.0, 0.0)
        dist2[:, :, idx] += np.where(y_norm > 0.69, 25000.0, 0.0)
    for idx in HAIR_IDS:
        dist2[:, :, idx] += np.where(y_norm > 0.38, 18000.0, 0.0)
    for idx in SKIN_IDS:
        dist2[:, :, idx] += np.where(~is_skin, 18000.0, 0.0)

    # Olhos e lentes so nas zonas proprias (serao refinados com precisao artesanal logo depois)
    allow_eye = (y_norm < 0.27) & (V > 0.72) & (S < 0.28) & (not is_back)
    allow_eye_dark = (y_norm >= 0.12) & (y_norm <= 0.27) & (V < 0.28) & (not is_back)
    allow_goggle = is_goggle_zone & (S < 0.34) & (V >= 0.34)
    dist2[:, :, EYE_LIGHT] += np.where(allow_eye, 0.0, 1e8)
    dist2[:, :, EYE_DARK] += np.where(allow_eye_dark, -400.0, 1e8)
    dist2[:, :, GOGGLE_LENS] += np.where(allow_goggle, -600.0, 1e8)
    dist2[:, :, OUT_W] += np.where(V > 0.24, 5500.0, 0.0)
    dist2[:, :, OUT_C] += np.where(V > 0.24, 5500.0, 0.0)

    idx_map = np.argmin(dist2, axis=-1)
    idx_map = np.where(fg_mask, idx_map, -1)
    return idx_map, y_norm


def cleanup_material_clusters(idx_map: np.ndarray, fg_mask: np.ndarray, y_norm: np.ndarray) -> np.ndarray:
    """Limpa manchas isoladas de material estranho e pixels orfaos, formando blocos limpos estilo Eastward."""
    h, w = idx_map.shape
    cur = idx_map.copy()
    protect_head = (y_norm >= 0.04) & (y_norm <= 0.29)

    # Passada 1: remove manchas de 1-2px de outra familia de material no corpo (elimina ruido/granulacao)
    for _ in range(2):
        nxt = cur.copy()
        for y in range(1, h - 1):
            for x in range(1, w - 1):
                c = int(cur[y, x])
                if c < 0 or protect_head[y, x]:
                    continue
                grp = COLOR_GROUP[c]
                # Protege detalhes reais de pele (maos) e cachecol
                if grp in ("skin", "scarf"):
                    continue
                n8 = [
                    int(cur[y - 1, x - 1]), int(cur[y - 1, x]), int(cur[y - 1, x + 1]),
                    int(cur[y, x - 1]),                         int(cur[y, x + 1]),
                    int(cur[y + 1, x - 1]), int(cur[y + 1, x]), int(cur[y + 1, x + 1]),
                ]
                vn8 = [v for v in n8 if v >= 0]
                if len(vn8) < 5:
                    continue
                same_grp = sum(1 for v in vn8 if COLOR_GROUP[v] == grp)
                if same_grp <= 1:
                    other = [v for v in vn8 if COLOR_GROUP[v] != grp]
                    if other:
                        vals, cnts = np.unique(other, return_counts=True)
                        nxt[y, x] = int(vals[np.argmax(cnts)])
        cur = nxt

    # Passada 2: remove pixels orfaos isolados (0 vizinhos 4-conectados iguais)
    for _ in range(2):
        nxt = cur.copy()
        for y in range(1, h - 1):
            for x in range(1, w - 1):
                c = int(cur[y, x])
                if c < 0:
                    continue
                if protect_head[y, x] and c in (EYE_LIGHT, EYE_DARK, GOGGLE_LENS, SCARF_HI, SCARF_MID, SKIN_HI, OUT_W, OUT_C):
                    continue
                n4 = [int(cur[y - 1, x]), int(cur[y + 1, x]), int(cur[y, x - 1]), int(cur[y, x + 1])]
                valid_n4 = [v for v in n4 if v >= 0]
                if len(valid_n4) < 3:
                    continue
                if sum(1 for v in valid_n4 if v == c) == 0:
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


def _set_px(idx_cell: np.ndarray, fg_cell: np.ndarray, x: int, y: int, col: int, add_fg: bool = False) -> None:
    if 0 <= x < CELL_SIZE and 0 <= y < CELL_SIZE:
        if add_fg or fg_cell[y, x]:
            idx_cell[y, x] = col
            fg_cell[y, x] = True


def refine_head_front(idx_cell: np.ndarray, fg_cell: np.ndarray) -> None:
    """Refino artesanal Hi-Bit do rosto 3/4 expressivo e dos oculos de latao dourado na testa."""
    # Localiza a pele real do rosto na celula 96x96
    skin_mask = fg_cell & np.isin(idx_cell, [SKIN_HI, SKIN_MID, SKIN_SHAD])
    skin_mask[:13, :] = False
    skin_mask[33:, :] = False
    skin_mask[:, :44] = False
    skin_mask[:, 64:] = False
    ys, xs = np.where(skin_mask)
    if len(xs) < 6:
        return

    fx = int(round(float(np.median(xs))))
    fy = int(round(float(np.median(ys))))
    # Mantem ancora dentro de limites anatomicos seguros
    fx = max(52, min(58, fx))
    fy = max(24, min(29, fy))

    # 1. Remove qualquer resquicio de verde-oliva na cabeca/rosto (exceto saco de dormir bem a esquerda)
    for y in range(max(10, fy - 13), min(34, fy + 5)):
        for x in range(max(44, fx - 7), min(64, fx + 7)):
            if fg_cell[y, x] and idx_cell[y, x] in (JACKET_HI, JACKET_MID, JACKET_SHAD):
                if y >= fy - 3 and x >= fx - 4:
                    idx_cell[y, x] = SKIN_MID
                else:
                    idx_cell[y, x] = HAIR_SHAD

    # 2. Oculos Vintage de Latao Dourado na testa (perspectiva 3/4 SE: aro esq 5x5 + ponte + aro dir 4x5)
    #    Template relativo a (fx, fy) — ocupa y = fy-10..fy-5, x = fx-7..fx+5
    goggles_art = [
        # (dx, dy, color, allow_extend_silhouette)
        # Tira lateral escura descendo sobre o cabelo ruivo
        (-7, -5, OUT_W, False), (-6, -5, PACK_SHAD, False), (-6, -6, OUT_W, False),
        (-5, -6, PACK_SHAD, False), (-5, -7, OUT_W, False),
        # Contorno superior fino dos dois aros
        (-3, -10, OUT_W, True), (-2, -10, OUT_W, True), (-1, -10, OUT_W, True),
        ( 2, -10, OUT_W, True), ( 3, -10, OUT_W, True), ( 4, -10, OUT_W, True),
        # Aro esquerdo (maior, mais frontal) — latao dourado + lente azul-gelo com brilho
        (-4, -9, SCARF_MID, True), (-3, -9, SCARF_HI, True), (-2, -9, SCARF_HI, True), (-1, -9, SCARF_HI, True), (0, -9, SCARF_MID, True),
        (-4, -8, SCARF_MID, True), (-3, -8, EYE_LIGHT, True), (-2, -8, EYE_LIGHT, True), (-1, -8, GOGGLE_LENS, True), (0, -8, SCARF_MID, True),
        (-4, -7, SCARF_MID, True), (-3, -7, EYE_LIGHT, True), (-2, -7, GOGGLE_LENS, True), (-1, -7, GOGGLE_LENS, True), (0, -7, SCARF_MID, True),
        (-4, -6, SCARF_SHAD, True), (-3, -6, GOGGLE_LENS, True), (-2, -6, GOGGLE_LENS, True), (-1, -6, SCARF_SHAD, True), (0, -6, SCARF_SHAD, True),
        (-3, -5, OUT_W, True), (-2, -5, SCARF_SHAD, True), (-1, -5, SCARF_SHAD, True), (0, -5, OUT_W, True),
        # Ponte nasal metalica
        (1, -8, OUT_W, True), (1, -7, SCARF_MID, True), (1, -6, OUT_W, True),
        # Aro direito (em 3/4, levemente mais estreito)
        (2, -9, SCARF_MID, True), (3, -9, SCARF_HI, True), (4, -9, SCARF_HI, True), (5, -9, SCARF_MID, True),
        (2, -8, SCARF_MID, True), (3, -8, EYE_LIGHT, True), (4, -8, GOGGLE_LENS, True), (5, -8, SCARF_SHAD, True),
        (2, -7, SCARF_MID, True), (3, -7, GOGGLE_LENS, True), (4, -7, GOGGLE_LENS, True), (5, -7, SCARF_SHAD, True),
        (2, -6, SCARF_SHAD, True), (3, -6, GOGGLE_LENS, True), (4, -6, SCARF_SHAD, True), (5, -6, OUT_W, True),
        (2, -5, OUT_W, True), (3, -5, SCARF_SHAD, True), (4, -5, OUT_W, True),
    ]
    for dx, dy, col, ext in goggles_art:
        _set_px(idx_cell, fg_cell, fx + dx, fy + dy, col, add_fg=ext)

    # 3. Franja ruiva emoldurando a testa (separa claramente os oculos do rosto!)
    fringe_art = [
        (-5, -4, HAIR_SHAD, False), (-4, -4, HAIR_MID, False), (-3, -4, HAIR_HI, False),
        (-2, -4, HAIR_HI, False), (-1, -4, HAIR_MID, False), (0, -4, HAIR_HI, False),
        ( 1, -4, HAIR_MID, False), ( 2, -4, HAIR_HI, False), ( 3, -4, HAIR_HI, False),
        ( 4, -4, HAIR_MID, True),  ( 5, -4, HAIR_SHAD, True),
        (-5, -3, HAIR_SHAD, False), (-4, -3, HAIR_MID, False), (0, -3, HAIR_MID, False),
        ( 4, -3, HAIR_MID, False),  ( 5, -3, OUT_W, False),
        # Mecha lateral esquerda ao lado da orelha
        (-4, -2, HAIR_MID, False), (-4, -1, HAIR_SHAD, False), (-4, 0, HAIR_MID, False), (-4, 1, HAIR_SHAD, False),
    ]
    for dx, dy, col, ext in fringe_art:
        _set_px(idx_cell, fg_cell, fx + dx, fy + dy, col, add_fg=ext)

    # 4. Rosto 3/4 expressivo estilo Eastward (olhos definidos, sobrancelhas, bochecha limpa e queixo!)
    face_art = [
        # Orelha esquerda
        (-6, -1, SKIN_MID, False), (-5, -1, SKIN_HI, False), (-5, 0, SKIN_SHAD, False),
        # Linha das sobrancelhas + testa limpa
        (-3, -3, SKIN_MID, False), (-2, -3, HAIR_DARK, False), (-1, -3, HAIR_DARK, False),
        ( 1, -3, SKIN_MID, False), ( 2, -3, HAIR_DARK, False), ( 3, -3, HAIR_DARK, False),
        # Linha superior dos olhos (olho esquerdo 2x2 + brilho branco, olho direito 3/4)
        (-3, -2, SKIN_HI, False),  (-2, -2, EYE_LIGHT, False), (-1, -2, EYE_DARK, False),
        ( 0, -2, SKIN_HI, False),  ( 1, -2, SKIN_HI, False),   ( 2, -2, EYE_LIGHT, False), ( 3, -2, EYE_DARK, False),
        # Linha inferior dos olhos
        (-3, -1, SKIN_HI, False),  (-2, -1, EYE_DARK, False),  (-1, -1, EYE_DARK, False),
        ( 0, -1, SKIN_HI, False),  ( 1, -1, SKIN_HI, False),   ( 2, -1, EYE_DARK, False),  ( 3, -1, SKIN_MID, False),
        # Bochechas e narizinho sutil
        (-3,  0, SKIN_MID, False), (-2,  0, SKIN_HI, False),   (-1,  0, SKIN_HI, False),
        ( 0,  0, SKIN_HI, False),  ( 1,  0, SKIN_HI, False),   ( 2,  0, SKIN_MID, False),  ( 3,  0, SKIN_MID, False),
        # Parte inferior da bochecha + sombra quente sutil
        (-3,  1, SKIN_SHAD, False), (-2,  1, SKIN_HI, False),  (-1,  1, SKIN_HI, False),
        ( 0,  1, SKIN_HI, False),   ( 1,  1, SKIN_HI, False),  ( 2,  1, SKIN_MID, False),  ( 3,  1, SKIN_SHAD, False),
        # Boca determinada e linha da mandibula
        (-2,  2, SKIN_MID, False), (-1,  2, SKIN_MID, False),  ( 0,  2, SKIN_HI, False),
        ( 1,  2, SKIN_SHAD, False), ( 2,  2, SKIN_SHAD, False), ( 3,  2, OUT_W, False),
        # Queixo limpo acima do cachecol
        (-1,  3, SKIN_SHAD, False), ( 0,  3, SKIN_MID, False), ( 1,  3, SKIN_MID, False), ( 2,  3, OUT_W, False),
    ]
    for dx, dy, col, ext in face_art:
        _set_px(idx_cell, fg_cell, fx + dx, fy + dy, col, add_fg=ext)


def refine_head_back(idx_cell: np.ndarray, fg_cell: np.ndarray) -> None:
    """Refino artesanal da vista de costas 3/4 NE: tira e lateral dourada dos oculos bem encaixada + orelha/perfil."""
    head_fg = fg_cell[10:28, 38:64]
    ys, xs = np.where(head_fg)
    if len(xs) < 20:
        return
    top_y = int(ys.min()) + 10
    band_fg = fg_cell[top_y + 3:top_y + 11, 40:64]
    bys, bxs = np.where(band_fg)
    if len(bxs) == 0:
        return
    rx = int(bxs.max()) + 40
    ry = top_y + 6

    # Remove qualquer mancha verde-oliva no topo da cabeca/oculos de costas
    for y in range(max(10, top_y), min(26, top_y + 14)):
        for x in range(max(44, rx - 10), min(64, rx + 2)):
            if fg_cell[y, x] and idx_cell[y, x] in (JACKET_HI, JACKET_MID, JACKET_SHAD):
                idx_cell[y, x] = HAIR_MID

    # Tira diagonal dos oculos cruzando o cabelo ruivo + aro de latao compacto e rente a testa (sem pontas soltas!)
    back_goggles = [
        # Tira diagonal escura sobre a parte de tras da cabeca
        (-7, 4, OUT_W, False), (-6, 4, PACK_SHAD, False), (-6, 3, OUT_W, False),
        (-5, 3, PACK_SHAD, False), (-5, 2, OUT_W, False), (-4, 2, PACK_SHAD, False),
        (-4, 1, OUT_W, False), (-3, 1, PACK_SHAD, False), (-3, 0, OUT_W, False),
        # Fivela lateral
        (-2, 0, SCARF_SHAD, False), (-2, -1, SCARF_MID, False),
        # Aro lateral compacto de latao encaixado na curva superior-direita da testa
        (-2, -3, OUT_W, False), (-1, -3, OUT_W, True), (0, -3, OUT_W, True),
        (-2, -2, SCARF_MID, False), (-1, -2, SCARF_HI, True), (0, -2, SCARF_HI, True),
        (-1, -1, SCARF_HI, False), (0, -1, GOGGLE_LENS, True), (1, -1, SCARF_MID, True),
        (-1,  0, SCARF_MID, False), (0,  0, SCARF_SHAD, False), (1,  0, OUT_W, False),
        # Orelha e bochecha de perfil direito abaixo da tira
        (-2,  4, SKIN_SHAD, False), (-1,  4, SKIN_MID, False), (0,  4, SKIN_HI, False),
        (-2,  5, SKIN_MID, False),  (-1,  5, SKIN_HI, False),  (0,  5, SKIN_HI, False),
        (-1,  6, SKIN_MID, False),  (0,  6, SKIN_SHAD, False),
    ]
    for dx, dy, col, ext in back_goggles:
        _set_px(idx_cell, fg_cell, rx + dx, ry + dy, col, add_fg=ext)


def fill_tiny_holes(idx_cell: np.ndarray, fg_cell: np.ndarray) -> None:
    """Fecha furos transparentes isolados de 1px totalmente cercados por pixels do sprite."""
    h, w = fg_cell.shape
    to_fill = []
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            if not fg_cell[y, x]:
                if fg_cell[y - 1, x] and fg_cell[y + 1, x] and fg_cell[y, x - 1] and fg_cell[y, x + 1]:
                    n4 = [int(idx_cell[y - 1, x]), int(idx_cell[y + 1, x]), int(idx_cell[y, x - 1]), int(idx_cell[y, x + 1])]
                    vals, cnts = np.unique(n4, return_counts=True)
                    to_fill.append((y, x, int(vals[np.argmax(cnts)])))
    for y, x, col in to_fill:
        fg_cell[y, x] = True
        idx_cell[y, x] = col


def apply_sel_out_cell(idx_cell: np.ndarray, fg_cell: np.ndarray) -> np.ndarray:
    """Aplica contorno colorido seletivo nitido (sel-out) em toda a silhueta 96x96 sem usar #000000."""
    fill_tiny_holes(idx_cell, fg_cell)
    h, w = idx_cell.shape
    SEL_OUT_MAP = {
        HAIR_HI: HAIR_DARK, HAIR_MID: HAIR_DARK, HAIR_SHAD: OUT_W, HAIR_DARK: OUT_W,
        SCARF_HI: SCARF_MID, SCARF_MID: SCARF_SHAD, SCARF_SHAD: OUT_W,
        SKIN_HI: SKIN_SHAD, SKIN_MID: SKIN_SHAD, SKIN_SHAD: OUT_W,
        JACKET_HI: JACKET_SHAD, JACKET_MID: JACKET_SHAD, JACKET_SHAD: OUT_C,
        PACK_HI: PACK_SHAD, PACK_MID: PACK_SHAD, PACK_SHAD: OUT_W,
        PANTS_HI: PANTS_MID, PANTS_MID: PANTS_SHAD, PANTS_SHAD: OUT_C,
        OUT_W: OUT_W, OUT_C: OUT_C, EYE_LIGHT: EYE_LIGHT, EYE_DARK: OUT_W, GOGGLE_LENS: GOGGLE_LENS,
    }
    WARM_SET = {HAIR_HI, HAIR_MID, HAIR_SHAD, HAIR_DARK, SCARF_HI, SCARF_MID, SCARF_SHAD,
                SKIN_HI, SKIN_MID, SKIN_SHAD, PACK_HI, PACK_MID, PACK_SHAD, OUT_W, EYE_DARK}
    out = idx_cell.copy()
    for y in range(h):
        for x in range(w):
            if not fg_cell[y, x]:
                continue
            is_top = (y == 0) or (not fg_cell[y - 1, x])
            is_bot = (y == h - 1) or (not fg_cell[y + 1, x])
            is_left = (x == 0) or (not fg_cell[y, x - 1])
            is_right = (x == w - 1) or (not fg_cell[y, x + 1])
            if not (is_top or is_bot or is_left or is_right):
                continue
            c = int(idx_cell[y, x])
            # Preserva lente acesa da lanterna e brilho metalico superior da arma/lanterna na mao estendida
            if x >= 66 and 30 <= y <= 58 and c in (EYE_LIGHT, SCARF_HI, PANTS_HI):
                continue
            if is_bot or is_left:
                out[y, x] = OUT_W if c in WARM_SET else OUT_C
            else:
                out[y, x] = SEL_OUT_MAP.get(c, OUT_C)
    return out


def idx_to_rgba(idx_cell: np.ndarray, fg_cell: np.ndarray) -> np.ndarray:
    out_arr = np.zeros((CELL_SIZE, CELL_SIZE, 4), dtype=np.uint8)
    ys, xs = np.where(fg_cell)
    for y, x in zip(ys, xs):
        c = int(idx_cell[y, x])
        if 0 <= c < len(PALETTE_DEF):
            r, g, b = PALETTE_DEF[c][1]
            out_arr[y, x] = (r, g, b, 255)
    return out_arr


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
    ny = -gy * 2.2 - 0.12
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


def extract_indexed_cell(
    im_rgb: Image.Image,
    ref_bbox: Tuple[int, int, int, int],
    target_h: int = TARGET_HEIGHT,
    width_boost: float = EASTWARD_WIDTH_BOOST,
    is_back: bool = False,
) -> Tuple[np.ndarray, np.ndarray]:
    """Extrai um frame para matriz indexada 96x96 + mascara booleana, ja refinada artesanalmente."""
    rgb, alpha = extract_chroma_fg_crop(im_rgb, ref_bbox, is_back=is_back)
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
    idx_map = cleanup_material_clusters(idx_map, fg, y_norm)

    idx_cell = np.full((CELL_SIZE, CELL_SIZE), -1, dtype=np.int32)
    fg_cell = np.zeros((CELL_SIZE, CELL_SIZE), dtype=bool)
    ys, xs = np.where(fg)
    if len(ys) == 0:
        return idx_cell, fg_cell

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
            if fg[y, x]:
                idx_cell[ty, tx] = int(idx_map[y, x])
                fg_cell[ty, tx] = True

    # Refino artesanal da cabeca, oculos de latao e rosto
    if is_back:
        refine_head_back(idx_cell, fg_cell)
    else:
        refine_head_front(idx_cell, fg_cell)

    return idx_cell, fg_cell


def finalize_cell(idx_cell: np.ndarray, fg_cell: np.ndarray) -> Tuple[np.ndarray, np.ndarray]:
    final_idx = apply_sel_out_cell(idx_cell, fg_cell)
    rgba = idx_to_rgba(final_idx, fg_cell)
    return rgba, generate_normal_map_cell(rgba)


def process_artisanal_frame(
    im_rgb: Image.Image,
    ref_bbox: Tuple[int, int, int, int],
    target_h: int = TARGET_HEIGHT,
    width_boost: float = EASTWARD_WIDTH_BOOST,
    is_back: bool = False,
) -> Tuple[np.ndarray, np.ndarray]:
    idx_cell, fg_cell = extract_indexed_cell(im_rgb, ref_bbox, target_h, width_boost, is_back=is_back)
    return finalize_cell(idx_cell, fg_cell)


def _shift_upper_indexed(idx_cell: np.ndarray, fg_cell: np.ndarray, shift_y: int, shift_x: int = 0) -> Tuple[np.ndarray, np.ndarray]:
    """Desloca tronco/cabeca suavemente mantendo pes travados no pivo e fechando eventual fenda de 1px."""
    if shift_y == 0 and shift_x == 0:
        return idx_cell.copy(), fg_cell.copy()
    out_i = idx_cell.copy()
    out_f = fg_cell.copy()
    ys = np.where(fg_cell)[0]
    if len(ys) == 0:
        return out_i, out_f
    split_y = int(ys.min()) + int((int(ys.max()) - int(ys.min())) * 0.56)
    out_i[:split_y, :] = -1
    out_f[:split_y, :] = False
    for y in range(split_y):
        ty = y + shift_y
        if not (0 <= ty < split_y):
            continue
        for x in range(CELL_SIZE):
            tx = x + shift_x
            if 0 <= tx < CELL_SIZE and fg_cell[y, x]:
                out_i[ty, tx] = idx_cell[y, x]
                out_f[ty, tx] = True
    # Fecha fenda de 1px na cintura com o material adjacente (sem buraco)
    for x in range(CELL_SIZE):
        if out_f[split_y, x] and (not out_f[split_y - 1, x]) and (split_y >= 2 and out_f[split_y - 2, x]):
            out_i[split_y - 1, x] = out_i[split_y, x]
            out_f[split_y - 1, x] = True
    return out_i, out_f


def _draw_thick_arm(
    idx_cell: np.ndarray,
    fg_cell: np.ndarray,
    x0: float,
    y0: float,
    x1: float,
    y1: float,
    half_thick: float = 2.0,
) -> None:
    """Desenha manga verde-oliva com volume 2.5D (luz em cima, meio no centro, sombra embaixo)."""
    steps = max(12, int(round(max(abs(x1 - x0), abs(y1 - y0)) * 3.0)))
    dx = x1 - x0
    dy = y1 - y0
    length = max(1e-5, float(np.hypot(dx, dy)))
    # Normal perpendicular apontando "para cima" da manga
    nx = -dy / length
    ny = dx / length
    if ny > 0:
        nx, ny = -nx, -ny
    for s in range(steps + 1):
        t = s / float(steps)
        cx = x0 + dx * t
        cy = y0 + dy * t
        for off_i in range(-int(round(half_thick * 2)), int(round(half_thick * 2)) + 1):
            off = off_i * 0.5
            px = int(round(cx + nx * off))
            py = int(round(cy + ny * off))
            if off > half_thick * 0.35:
                col = JACKET_HI
            elif off >= -half_thick * 0.35:
                col = JACKET_MID
            else:
                col = JACKET_SHAD
            _set_px(idx_cell, fg_cell, px, py, col, add_fg=True)


def make_idle_flashlight_front(
    base_idx: np.ndarray,
    base_fg: np.ndarray,
    breathe_y: int = 0,
) -> Tuple[np.ndarray, np.ndarray]:
    """Idle Frente (SE): protagonista segurando a lanterna tatica acesa apontada para frente-direita (estilo Conceito-Alvo!)."""
    idx_c, fg_c = _shift_upper_indexed(base_idx, base_fg, shift_y=breathe_y, shift_x=0)

    # 1. Remove o braço esquerdo (lado direito na tela) pendurado para baixo
    for y in range(41 + breathe_y, 60):
        for x in range(59, 68):
            idx_c[y, x] = -1
            fg_c[y, x] = False

    # Garante fechamento limpo da lateral direita da jaqueta onde o braco saia
    for y in range(42 + breathe_y, 56 + breathe_y):
        if fg_c[y, 57] and not fg_c[y, 58]:
            idx_c[y, 58] = JACKET_SHAD
            fg_c[y, 58] = True

    # 2. Braço esquerdo estendido para baixo-direita (SE) segurando a lanterna!
    by = breathe_y
    _draw_thick_arm(idx_c, fg_c, 58.0, 39.0 + by, 65.5, 49.0 + by, half_thick=2.1)
    # Punho da manga
    for dy in (-2, -1, 0, 1):
        _set_px(idx_c, fg_c, 65, 49 + by + dy, JACKET_SHAD if dy > 0 else JACKET_MID, add_fg=True)

    # 3. Mao segurando o cabo da lanterna tatica (cor de pele nitida!)
    hand_px = [
        (65, 48, SKIN_HI),  (66, 48, SKIN_HI),  (67, 48, SKIN_MID),
        (65, 49, SKIN_MID), (66, 49, SKIN_HI),  (67, 49, SKIN_HI),  (68, 49, SKIN_MID),
        (65, 50, SKIN_SHAD), (66, 50, SKIN_MID), (67, 50, SKIN_MID), (68, 50, SKIN_SHAD),
        (66, 51, OUT_W),    (67, 51, OUT_W),
    ]
    for x, y, col in hand_px:
        _set_px(idx_c, fg_c, x, y + by, col, add_fg=True)

    # 4. Lanterna tatica metalica robusta e reta inclinada ~22 graus para SE com lente acesa!
    flashlight_px = [
        # Corpo cilindrico saindo reto da mao
        (67, 50, PANTS_HI),  (68, 50, PANTS_HI),  (69, 50, PANTS_HI),  (70, 51, PANTS_HI),  (71, 51, PANTS_HI),
        (67, 51, PANTS_MID), (68, 51, PANTS_MID), (69, 51, PANTS_MID), (70, 52, PANTS_MID), (71, 52, PANTS_MID),
        (68, 52, PANTS_SHAD), (69, 52, OUT_C),    (70, 53, PANTS_SHAD), (71, 53, OUT_C),
        # Cabeca refletora alargada com aro de latao + lente acesa brilhante (2x3)
        (72, 50, PANTS_HI),  (73, 50, SCARF_MID),
        (72, 51, PANTS_HI),  (73, 51, SCARF_HI),  (74, 51, EYE_LIGHT),
        (72, 52, PANTS_MID), (73, 52, EYE_LIGHT), (74, 52, EYE_LIGHT),
        (72, 53, PANTS_SHAD), (73, 53, SCARF_HI), (74, 53, SCARF_HI),
        (72, 54, OUT_C),     (73, 54, SCARF_SHAD),
    ]
    for x, y, col in flashlight_px:
        _set_px(idx_c, fg_c, x, y + by, col, add_fg=True)

    return finalize_cell(idx_c, fg_c)


def make_aim_front(
    base_idx: np.ndarray,
    base_fg: np.ndarray,
    breathe_y: int = 0,
) -> Tuple[np.ndarray, np.ndarray]:
    """Postura firme de Mira Frente (SE): tronco firme + bracos erguidos segurando pistola tatica reta com lanterna!"""
    idx_c, fg_c = _shift_upper_indexed(base_idx, base_fg, shift_y=breathe_y, shift_x=1)
    by = breathe_y

    # 1. Remove o braco direito na tela (abaixado)
    for y in range(41 + by, 60):
        for x in range(59, 69):
            idx_c[y, x] = -1
            fg_c[y, x] = False

    # 2. Recolhe levemente a mao esquerda na borda do quadril (sobe para apoiar a empunhadura!)
    for y in range(53 + by, 62):
        for x in range(42, 48):
            if fg_c[y, x] and idx_c[y, x] in (SKIN_HI, SKIN_MID, SKIN_SHAD, JACKET_HI, JACKET_MID, JACKET_SHAD):
                idx_c[y, x] = PANTS_SHAD if y >= 57 else JACKET_SHAD

    # 3. Braco frontal de apoio atravessando o peito + braco principal estendido a altura do ombro (SE)!
    _draw_thick_arm(idx_c, fg_c, 49.0, 44.0 + by, 62.0, 42.0 + by, half_thick=1.9)
    _draw_thick_arm(idx_c, fg_c, 58.0, 39.0 + by, 65.5, 42.0 + by, half_thick=2.0)

    # 4. Maos unidas segurando a empunhadura da pistola
    hands = [
        (63, 41, SKIN_HI),  (64, 41, SKIN_HI),  (65, 41, SKIN_HI),  (66, 41, SKIN_MID),
        (63, 42, SKIN_MID), (64, 42, SKIN_HI),  (65, 42, SKIN_MID), (66, 42, SKIN_MID), (67, 42, SKIN_SHAD),
        (64, 43, SKIN_MID), (65, 43, SKIN_SHAD), (66, 43, SKIN_SHAD),
    ]
    for x, y, col in hands:
        _set_px(idx_c, fg_c, x, y + by, col, add_fg=True)

    # 5. Pistola tatica compacta RETA com ferrolho nitido + lanterna acoplada sob o cano!
    gun_px = [
        # Ferrolho superior reto e firme (brilho metalico PANTS_HI preservado no topo!)
        (66, 39, PANTS_HI),  (67, 39, PANTS_HI),  (68, 39, PANTS_HI),  (69, 39, PANTS_HI),
        (70, 39, PANTS_HI),  (71, 39, PANTS_HI),  (72, 39, PANTS_HI),  (73, 39, PANTS_HI),  (74, 39, PANTS_HI),
        # Corpo principal do ferrolho / cano
        (66, 40, PANTS_MID), (67, 40, PANTS_MID), (68, 40, PANTS_MID), (69, 40, PANTS_MID),
        (70, 40, PANTS_MID), (71, 40, PANTS_MID), (72, 40, PANTS_MID), (73, 40, PANTS_MID), (74, 40, PANTS_SHAD),
        # Armacao inferior + guarda-mato + empunhadura
        (66, 41, PANTS_SHAD), (67, 41, PANTS_SHAD), (68, 41, OUT_C),   (69, 41, PANTS_SHAD), (70, 41, OUT_C),
        (67, 42, OUT_C),      (68, 42, OUT_C),
        # Lanterna tatica acoplada sob o cano com lente acesa
        (71, 41, PANTS_SHAD), (72, 41, SCARF_MID), (73, 41, SCARF_HI), (74, 41, EYE_LIGHT),
        (72, 42, OUT_C),      (73, 42, SCARF_SHAD),
    ]
    for x, y, col in gun_px:
        _set_px(idx_c, fg_c, x, y + by, col, add_fg=True)

    return finalize_cell(idx_c, fg_c)


def make_idle_back(
    base_idx: np.ndarray,
    base_fg: np.ndarray,
    breathe_y: int = 0,
) -> Tuple[np.ndarray, np.ndarray]:
    idx_c, fg_c = _shift_upper_indexed(base_idx, base_fg, shift_y=breathe_y, shift_x=0)
    return finalize_cell(idx_c, fg_c)


def make_aim_back(
    base_idx: np.ndarray,
    base_fg: np.ndarray,
    breathe_y: int = 0,
) -> Tuple[np.ndarray, np.ndarray]:
    """Postura firme de Mira Costas (NE): braco direito erguido apontando pistola tatica reta para NE."""
    idx_c, fg_c = _shift_upper_indexed(base_idx, base_fg, shift_y=breathe_y, shift_x=1)
    by = breathe_y

    # 1. Remove o braco direito abaixado na borda direita e suaviza lateral da jaqueta
    for y in range(43 + by, 63):
        for x in range(58, 68):
            idx_c[y, x] = -1
            fg_c[y, x] = False

    # 2. Desenha braco direito erguido e estendido em diagonal NE com junção limpa no ombro
    _draw_thick_arm(idx_c, fg_c, 56.5, 40.0 + by, 66.5, 36.0 + by, half_thick=2.0)

    # 3. Mao e pistola tatica apontando limpa para NE (+X, -Y)
    aim_ne = [
        (66, 35, SKIN_HI),  (67, 35, SKIN_HI),  (67, 36, SKIN_MID), (68, 36, SKIN_SHAD),
        # Ferrolho superior nitido (PANTS_HI preservado!)
        (68, 33, PANTS_HI), (69, 33, PANTS_HI), (70, 32, PANTS_HI), (71, 32, PANTS_HI), (72, 31, PANTS_HI), (73, 31, PANTS_HI),
        # Corpo da pistola
        (68, 34, PANTS_MID), (69, 34, PANTS_MID), (70, 33, PANTS_MID), (71, 33, PANTS_MID), (72, 32, PANTS_MID), (73, 32, PANTS_SHAD),
        (68, 35, PANTS_SHAD), (69, 35, OUT_C), (70, 34, OUT_C),
        # Brilho da lanterna tatica sob o cano
        (71, 34, SCARF_MID), (72, 33, SCARF_HI), (73, 33, EYE_LIGHT),
    ]
    for x, y, col in aim_ne:
        _set_px(idx_c, fg_c, x, y + by, col, add_fg=True)

    return finalize_cell(idx_c, fg_c)


def process_raw_baseline_frame(
    im_rgb: Image.Image,
    ref_bbox: Tuple[int, int, int, int],
    target_h: int = TARGET_HEIGHT,
) -> np.ndarray:
    """Extracao bruta usada apenas no comparador Antes x Depois do preview."""
    x0, y0, x1, y1 = ref_bbox
    crop = im_rgb.crop((x0, y0, x1, y1))
    arr = np.array(crop, dtype=np.float32)
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
    is_bg = (b > 115.0) & (b - np.maximum(r * 1.15, g * 1.05) > 28.0) & (r < 95.0)
    alpha = (~is_bg).astype(np.float32)
    bh, bw = alpha.shape
    scale = target_h / float(bh)
    nw = max(1, int(round(bw * scale)))
    nh = max(1, int(round(bh * scale)))
    rgba = np.dstack([np.clip(arr, 0, 255).astype(np.uint8), (alpha * 255).astype(np.uint8)])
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
    parser = argparse.ArgumentParser(description="Extrator Google Flow -> Spritesheet Hi-Bit 96x96 V2.2 Artesanal (Limiar 2)")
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

        # Base indexada para poses idle e aim (evita reprocessar f000)
        im_idle_f = Image.open(front_frames[0]).convert("RGB")
        base_if_idx, base_if_fg = extract_indexed_cell(im_idle_f, f_bbox, is_back=False)

        im_idle_b = Image.open(back_frames[0]).convert("RGB")
        base_ib_idx, base_ib_fg = extract_indexed_cell(im_idle_b, b_bbox, is_back=True)

        # Linha 2: idle_front (cols 0..3, segurando lanterna tatica!) + aim_front (cols 4..5, mira tatica!)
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
            for col, shift in enumerate([0, 0, 1, 0]):
                d_cell, n_cell = make_idle_flashlight_front(base_if_idx, base_if_fg, breathe_y=shift)
                paste_cell(sheet_diff, d_cell, col, 2)
                paste_cell(sheet_norm, n_cell, col, 2)
            idle_front_source = f"{front_mp4.name}#f000_flashlight_idle"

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
            for col, by in enumerate([0, 1]):
                d_cell, n_cell = make_aim_front(base_if_idx, base_if_fg, breathe_y=by)
                paste_cell(sheet_diff, d_cell, 4 + col, 2)
                paste_cell(sheet_norm, n_cell, 4 + col, 2)
            aim_front_source = f"{front_mp4.name}#f000_aim_pistol"

        # Linha 3: idle_back (cols 0..3) + aim_back (cols 4..5, mira NE!)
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
            for col, shift in enumerate([0, 0, 1, 0]):
                d_cell, n_cell = make_idle_back(base_ib_idx, base_ib_fg, breathe_y=shift)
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
            for col, by in enumerate([0, 1]):
                d_cell, n_cell = make_aim_back(base_ib_idx, base_ib_fg, breathe_y=by)
                paste_cell(sheet_diff, d_cell, 4 + col, 3)
                paste_cell(sheet_norm, n_cell, 4 + col, 3)
            aim_back_source = f"{back_mp4.name}#f000_aim_ne"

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
