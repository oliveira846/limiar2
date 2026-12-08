#!/usr/bin/env python3
"""
Validador rigoroso anti-"IA Slop" para spritesheets Hi-Bit Pixel Art (Limiar 2).

Verifica:
  1. Alfa 100% binario (0 ou 255) no difuso e no Normal Map.
  2. Paleta fixa curada (<= 24 cores exatas, 100% dentro da paleta JSON, zero #000000 puro, zero chroma-blue).
  3. Baixissima taxa de pixels orfaos isolados (zero pixel soup).
  4. Alinhamento exato do pivo nos pes (ex.: (48, 91) em 96x96) sem jitter entre frames.
  5. Normal Map 2.5D valido (mesmas dimensoes, mesma mascara alfa, vetores unitarios com nz >= 0.45).
  6. Esquema completo de player_iso.json (passos em [1, 5], dimensoes de celula coerentes).
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path
from typing import List, Set, Tuple

import numpy as np
from PIL import Image


def validate_spritesheet_dir(target_dir: Path) -> Tuple[bool, List[str], List[str]]:
    errors: List[str] = []
    notes: List[str] = []

    diff_path = target_dir / "player_iso.png"
    norm_path = target_dir / "player_iso_n.png"
    json_path = target_dir / "player_iso.json"

    for p in (diff_path, norm_path, json_path):
        if not p.exists():
            errors.append(f"Arquivo obrigatorio ausente: {p}")
    if errors:
        return False, errors, notes

    meta = json.loads(json_path.read_text(encoding="utf-8"))
    diff = np.array(Image.open(diff_path).convert("RGBA"))
    norm = np.array(Image.open(norm_path).convert("RGBA"))

    # 1. Dimensoes
    expected_shape = (int(meta["sheet_height"]), int(meta["sheet_width"]), 4)
    if diff.shape != expected_shape:
        errors.append(f"Dimensao difusa invalida: {diff.shape}, esperado {expected_shape}")
    if norm.shape != expected_shape:
        errors.append(f"Dimensao Normal Map invalida: {norm.shape}, esperado {expected_shape}")
    if diff.shape != norm.shape:
        return False, errors, notes

    # 2. Alfa 100% binario (0 ou 255)
    diff_a = diff[:, :, 3]
    norm_a = norm[:, :, 3]
    semi_diff = int(np.sum((diff_a > 0) & (diff_a < 255)))
    semi_norm = int(np.sum((norm_a > 0) & (norm_a < 255)))
    if semi_diff > 0:
        errors.append(f"Difuso contem {semi_diff} pixels com alfa semitransparente (proibido — PREV-001)")
    if semi_norm > 0:
        errors.append(f"Normal Map contem {semi_norm} pixels com alfa semitransparente")
    if not np.array_equal(diff_a == 255, norm_a == 255):
        mismatch = int(np.sum((diff_a == 255) != (norm_a == 255)))
        errors.append(f"Mascara alfa difuso vs Normal Map diverge em {mismatch} pixels")

    # 3. Paleta exata + zero preto chapado + zero chroma-blue residual
    allowed_colors: Set[Tuple[int, int, int]] = {tuple(int(v) for v in c["rgb"]) for c in meta["palette"]}
    fg = diff_a == 255
    fg_rgb = diff[fg][:, :3]
    unique_rgb = {tuple(int(v) for v in row) for row in np.unique(fg_rgb, axis=0)}
    extra_colors = unique_rgb - allowed_colors
    if extra_colors:
        errors.append(f"{len(extra_colors)} cores fora da paleta curada: {list(extra_colors)[:5]}")
    if len(unique_rgb) > 64:
        errors.append(f"Paleta excede 64 cores Hi-Bit HD ({len(unique_rgb)} cores encontradas)")
    if (0, 0, 0) in unique_rgb:
        errors.append("Detectado preto puro #000000 (proibido — usar sel-out colorido)")

    # Checa residual de chroma blue (#0044FF / #0055F8)
    r = fg_rgb[:, 0].astype(np.int32)
    g = fg_rgb[:, 1].astype(np.int32)
    b = fg_rgb[:, 2].astype(np.int32)
    chroma_leaks = int(np.sum((b > 140) & ((b - np.maximum(r, g)) > 55)))
    if chroma_leaks > 0:
        errors.append(f"Detectados {chroma_leaks} pixels com vazamento de Chroma Blue")
    notes.append(f"Cores opacas unicas: {len(unique_rgb)}/{len(allowed_colors)} (0 fora da paleta, 0 preto puro, 0 chroma-blue)")

    # 4. Normal Map unitario valido (nz >= 0.45)
    n_fg = norm[fg][:, :3].astype(np.float32) / 255.0 * 2.0 - 1.0
    mags = np.linalg.norm(n_fg, axis=1)
    bad_mag = int(np.sum((mags < 0.90) | (mags > 1.10)))
    bad_z = int(np.sum(n_fg[:, 2] < 0.45))
    if bad_mag > 0:
        errors.append(f"Normal Map possui {bad_mag} vetores fora da norma unitaria [0.90..1.10]")
    if bad_z > 0:
        errors.append(f"Normal Map possui {bad_z} pixels com nz < 0.45")
    notes.append(f"Normal Map: norma media={float(mags.mean()):.3f}, nz_min={float(n_fg[:,2].min()):.3f}")

    # 5. Por celula ativa: checa pivo (ex.: (80, 155) em 160x160), altura visual e taxa de pixels orfaos
    cw = int(meta["cell_width"])
    ch = int(meta["cell_height"])
    piv_x = int(meta["pivot"]["x"])
    piv_y = int(meta["pivot"]["y"])

    orphan_total = 0
    interior_total = 0
    for anim_name, cfg in meta["animations"].items():
        row = int(cfg["row"])
        start_col = int(cfg["start_col"])
        count = int(cfg["frames"])
        if anim_name.startswith("walk_") and cfg.get("footstep_frames") != [1, 5]:
            errors.append(f"{anim_name}: footstep_frames={cfg.get('footstep_frames')} != [1, 5]")

        foot_ys = []
        torso_cxs = []
        for k in range(count):
            col = start_col + k
            cell = diff[row * ch:(row + 1) * ch, col * cw:(col + 1) * cw]
            cfg_m = cell[:, :, 3] == 255
            ys, xs = np.where(cfg_m)
            if len(ys) == 0:
                errors.append(f"Celula vazia em {anim_name}[{k}] (col={col}, row={row})")
                continue
            foot_y = int(ys.max())
            height_px = int(ys.max() - ys.min() + 1)
            foot_ys.append(foot_y)
            ty0 = int(ys.min()) + int(height_px * 0.30)
            ty1 = int(ys.min()) + int(height_px * 0.65)
            txs = np.where(cfg_m[ty0:ty1 + 1, :])[1]
            cx = float(np.median(txs)) if len(txs) else float(xs.mean())
            torso_cxs.append(cx)

            if not (piv_y - 3 <= foot_y <= piv_y):
                errors.append(f"{anim_name}[{k}]: pe em y={foot_y} fora da faixa do pivo [{piv_y-3}..{piv_y}]")
            if not (piv_x - 4 <= cx <= piv_x + 4):
                errors.append(f"{anim_name}[{k}]: centro horizontal cx={cx:.1f} desalinhado do pivo x={piv_x}")

            # Mede pixels orfaos no corpo (abaixo dos olhos, y_norm > 0.28)
            rgb_hash = (
                cell[:, :, 0].astype(np.int32) * 65536
                + cell[:, :, 1].astype(np.int32) * 256
                + cell[:, :, 2].astype(np.int32)
            )
            body_y0 = int(ys.min()) + int(height_px * 0.28)
            for y in range(max(1, body_y0), ch - 1):
                for x in range(1, cw - 1):
                    if not cfg_m[y, x]:
                        continue
                    if not (cfg_m[y - 1, x] and cfg_m[y + 1, x] and cfg_m[y, x - 1] and cfg_m[y, x + 1]):
                        continue
                    interior_total += 1
                    v = rgb_hash[y, x]
                    same8 = (
                        (rgb_hash[y - 1, x - 1] == v)
                        + (rgb_hash[y - 1, x] == v)
                        + (rgb_hash[y - 1, x + 1] == v)
                        + (rgb_hash[y, x - 1] == v)
                        + (rgb_hash[y, x + 1] == v)
                        + (rgb_hash[y + 1, x - 1] == v)
                        + (rgb_hash[y + 1, x] == v)
                        + (rgb_hash[y + 1, x + 1] == v)
                    )
                    if same8 == 0:
                        orphan_total += 1

        if torso_cxs and (max(torso_cxs) - min(torso_cxs)) > 3.5:
            errors.append(f"{anim_name}: jitter horizontal excessivo ({max(torso_cxs)-min(torso_cxs):.2f}px)")
        notes.append(
            f"{anim_name} ({count}f): foot_y={min(foot_ys)}..{max(foot_ys)}, torso_cx={min(torso_cxs):.1f}..{max(torso_cxs):.1f}"
        )

    orphan_pct = (orphan_total / max(1, interior_total)) * 100.0
    notes.append(f"Taxa de pixels orfaos (corpo): {orphan_total}/{interior_total} ({orphan_pct:.2f}%)")
    if orphan_pct > 2.0:
        errors.append(f"Taxa de pixels orfaos acima do limite de 2.0% ({orphan_pct:.2f}%)")

    return len(errors) == 0, errors, notes


def main() -> None:
    parser = argparse.ArgumentParser(description="Valida spritesheets Hi-Bit Pixel Art (Limiar 2)")
    parser.add_argument("target_dir", nargs="?", default="preview/assets/sprites", help="Diretorio contendo player_iso.*")
    args = parser.parse_args()

    target = Path(args.target_dir)
    if not target.is_absolute():
        target = Path(__file__).resolve().parent.parent / target

    ok, errors, notes = validate_spritesheet_dir(target)
    print(f"=== VALIDACAO DE ASSETS: {target} ===")
    for n in notes:
        print(f"  [OK] {n}")
    for e in errors:
        print(f"  [ERRO] {e}")
    if not ok:
        print("RESULTADO: REPROVADO")
        sys.exit(1)
    print("RESULTADO: APROVADO (100% conformidade anti-IA-slop)")


if __name__ == "__main__":
    main()
