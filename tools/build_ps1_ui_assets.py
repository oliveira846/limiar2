#!/usr/bin/env python3
"""
Extrai e prepara os assets de UI da HUD RE4 + Retratos de Saúde da Miriam (`preview/ps1_3d_preview/assets/ui/`):
  1. 4 retratos de saúde da Miriam (128x128 PNG) com sangue progressivo:
       - portrait_miriam_3_normal.png
       - portrait_miriam_2_injured.png
       - portrait_miriam_1_critical.png
       - portrait_miriam_0_dead.png
  2. 11 ícones ilustrados transparentes da Maleta RE4 (sem halo magenta, despill limpo + margem uniforme):
       - icon_glock.png, icon_rifle.png, icon_shotgun.png
       - icon_flashlight.png, icon_first_aid_spray.png, icon_green_herb.png, icon_combat_knife.png
       - icon_warehouse_key.png, icon_ammo_9mm.png, icon_ammo_rifle.png, icon_ammo_shotgun.png
"""

from __future__ import annotations

import argparse
from pathlib import Path

import numpy as np
from PIL import Image


def chroma_key_magenta(im: Image.Image) -> Image.Image:
    """Remove fundo magenta #FF00FF com despill limpo nas bordas anti-aliased (zero franja rosa!)."""
    arr = np.array(im.convert("RGBA"), dtype=np.float32)
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]

    # Mede o quanto o pixel é magenta puro (R e B altos, G baixo)
    rb_min = np.minimum(r, b)
    magenta_score = rb_min - g  # 255 em #FF00FF puro, <= 0 em cores sem excesso magenta
    chroma_dist = np.sqrt((r - 255.0) ** 2 + (g - 0.0) ** 2 + (b - 255.0) ** 2)

    # Alfa suave nas bordas para eliminar pixels serrilhados do JPEG sem perder o objeto
    # Totalmente transparente quando muito próximo do magenta; totalmente opaco quando distante
    alpha = np.clip((chroma_dist - 55.0) / 85.0, 0.0, 1.0)
    # Também elimina vazamento onde R>175, B>175 e G<95
    hard_bg = (r > 180.0) & (b > 180.0) & (g < 85.0) & (magenta_score > 115.0)
    alpha = np.where(hard_bg, 0.0, alpha)

    # Despill de borda: reduz excesso magenta (R e B acima de G) nos pixels de transição sem afetar vermelho/marrom
    # Apenas quando R e B são ambos altos em relação a G (magenta/violeta, nunca vermelho puro ou dourado)
    spill = np.maximum(0.0, np.minimum(r, b) - np.maximum(g, np.abs(r - b) * 0.55))
    edge_mask = (alpha > 0.0) & (alpha < 0.99)
    despill_amt = np.where(edge_mask, spill * 0.95, spill * 0.35)
    r_out = np.clip(r - despill_amt, 0.0, 255.0)
    b_out = np.clip(b - despill_amt, 0.0, 255.0)

    # Zera RGB de pixels totalmente transparentes e limpa resíduo de alfa mínimo
    alpha = np.where(alpha < 0.08, 0.0, alpha)
    alpha = np.where(alpha > 0.92, 1.0, alpha)

    out = np.zeros_like(arr, dtype=np.uint8)
    out[:, :, 0] = np.where(alpha > 0, r_out, 0).astype(np.uint8)
    out[:, :, 1] = np.where(alpha > 0, g, 0).astype(np.uint8)
    out[:, :, 2] = np.where(alpha > 0, b_out, 0).astype(np.uint8)
    out[:, :, 3] = np.clip(np.round(alpha * 255.0), 0, 255).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def crop_tight_and_fit(im: Image.Image, target_w: int, target_h: int, pad: int = 8) -> Image.Image:
    """Recorta o bounding box opaco e centraliza com proporção preservada em (target_w, target_h)."""
    arr = np.array(im)
    ys, xs = np.where(arr[:, :, 3] > 20)
    if len(xs) == 0 or len(ys) == 0:
        return Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0))
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    y0, y1 = int(ys.min()), int(ys.max()) + 1
    cropped = im.crop((x0, y0, x1, y1))

    avail_w = max(8, target_w - pad * 2)
    avail_h = max(8, target_h - pad * 2)
    scale = min(avail_w / cropped.width, avail_h / cropped.height)
    nw = max(1, int(round(cropped.width * scale)))
    nh = max(1, int(round(cropped.height * scale)))
    resized = cropped.resize((nw, nh), Image.Resampling.LANCZOS)

    canvas = Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0))
    canvas.paste(resized, ((target_w - nw) // 2, (target_h - nh) // 2), resized)
    # Limpeza final pos-resize: elimina qualquer pixel residual com excesso magenta (min(R,B) - G > 28)
    carr = np.array(canvas, dtype=np.int32)
    vis = carr[:, :, 3] > 0
    rb_min = np.minimum(carr[:, :, 0], carr[:, :, 2])
    excess = np.maximum(0, rb_min - carr[:, :, 1] - 24)
    fix = vis & (excess > 0)
    carr[:, :, 0] = np.where(fix, np.maximum(0, carr[:, :, 0] - excess), carr[:, :, 0])
    carr[:, :, 2] = np.where(fix, np.maximum(0, carr[:, :, 2] - excess), carr[:, :, 2])
    return Image.fromarray(carr.astype(np.uint8), "RGBA")


def extract_portraits(src_path: Path, out_dir: Path) -> None:
    im = Image.open(src_path).convert("RGB")
    arr = np.array(im)
    h, w, _ = arr.shape
    # Detecta fundo escuro #0b1019 (soma RGB < 65) para achar os 4 blocos de retratos com precisão
    bg_color = arr[8, 8].astype(np.int32)
    diff = np.abs(arr.astype(np.int32) - bg_color).sum(axis=2)
    fg = diff > 24

    col_has = fg.sum(axis=0) > (h * 0.12)
    # Encontra os 4 intervalos contíguos horizontais dos retratos
    spans = []
    in_span = False
    start = 0
    for x in range(w):
        if col_has[x] and not in_span:
            in_span = True
            start = x
        elif not col_has[x] and in_span:
            in_span = False
            if x - start > w * 0.08:
                spans.append((start, x))
    if in_span and (w - start > w * 0.08):
        spans.append((start, w))

    if len(spans) != 4:
        # Fallback: divide em 4 fatias iguais
        step = w // 4
        spans = [(i * step, (i + 1) * step) for i in range(4)]

    # Acha y_min / y_max global para os 4 retratos terem EXATAMENTE o mesmo enquadramento
    ys_all = np.where(fg.any(axis=1))[0]
    gy0 = max(0, int(ys_all.min()) - 12) if len(ys_all) else 0
    gy1 = min(h, int(ys_all.max()) + 4) if len(ys_all) else h

    names = [
        "portrait_miriam_3_normal.png",
        "portrait_miriam_2_injured.png",
        "portrait_miriam_1_critical.png",
        "portrait_miriam_0_dead.png",
    ]
    out_dir.mkdir(parents=True, exist_ok=True)
    for (x0, x1), fname in zip(spans, names):
        # Recorta estritamente dentro do span [x0, x1] para nunca invadir retratos vizinhos!
        crop = im.crop((x0, gy0, x1, gy1))
        # Pad quadrado com a cor exata do fundo escuro (#0b1019) e pequena margem superior
        side = max(crop.width + 16, crop.height + 8)
        sq = Image.new("RGB", (side, side), tuple(int(v) for v in bg_color))
        sq.paste(crop, ((side - crop.width) // 2, side - crop.height))
        final_p = sq.resize((128, 128), Image.Resampling.LANCZOS)
        final_p.save(out_dir / fname, optimize=True)
        print(f"  [portrait] {fname} ({final_p.size})")


def extract_items(src_path: Path, out_dir: Path) -> None:
    im = Image.open(src_path).convert("RGBA")
    w, h = im.size
    cw, ch = w // 4, h // 2
    specs = [
        (0, 0, "icon_flashlight.png", 160, 96),
        (1, 0, "icon_first_aid_spray.png", 96, 160),
        (2, 0, "icon_green_herb.png", 112, 112),
        (3, 0, "icon_combat_knife.png", 96, 200),
        (0, 1, "icon_warehouse_key.png", 112, 112),
        (1, 1, "icon_ammo_9mm.png", 144, 96),
        (2, 1, "icon_ammo_rifle.png", 144, 96),
        (3, 1, "icon_ammo_shotgun.png", 144, 96),
    ]
    out_dir.mkdir(parents=True, exist_ok=True)
    for gx, gy, fname, tw, th in specs:
        cell = im.crop((gx * cw, gy * ch, (gx + 1) * cw, (gy + 1) * ch))
        keyed = chroma_key_magenta(cell)
        fitted = crop_tight_and_fit(keyed, tw, th, pad=6)
        fitted.save(out_dir / fname, optimize=True)
        print(f"  [icon] {fname} ({fitted.size})")


def extract_weapons(src_path: Path, out_dir: Path) -> None:
    im = Image.open(src_path).convert("RGBA")
    w, h = im.size
    keyed_full = chroma_key_magenta(im)
    arr = np.array(keyed_full)
    row_has = (arr[:, :, 3] > 24).sum(axis=1) > 20

    # Encontra as 3 faixas horizontais (Glock topo, Rifle meio, Escopeta baixo)
    spans = []
    in_span = False
    start = 0
    for y in range(h):
        if row_has[y] and not in_span:
            in_span = True
            start = y
        elif not row_has[y] and in_span:
            in_span = False
            if y - start > 30:
                spans.append((start, y))
    if in_span and (h - start > 30):
        spans.append((start, h))

    if len(spans) != 3:
        rh = h // 3
        spans = [(0, rh), (rh, 2 * rh), (2 * rh, h)]

    specs = [
        ("icon_glock.png", 216, 136),
        ("icon_rifle.png", 296, 136),
        ("icon_shotgun.png", 296, 112),
    ]
    out_dir.mkdir(parents=True, exist_ok=True)
    for (y0, y1), (fname, tw, th) in zip(spans, specs):
        band = keyed_full.crop((0, max(0, y0 - 4), w, min(h, y1 + 4)))
        fitted = crop_tight_and_fit(band, tw, th, pad=6)
        fitted.save(out_dir / fname, optimize=True)
        print(f"  [weapon icon] {fname} ({fitted.size})")


def build_contact_sheet(ui_dir: Path, dst_path: Path) -> None:
    sheet = Image.new("RGB", (880, 440), (14, 21, 32))
    # Linha 1: 4 retratos
    for i, pname in enumerate([
        "portrait_miriam_3_normal.png",
        "portrait_miriam_2_injured.png",
        "portrait_miriam_1_critical.png",
        "portrait_miriam_0_dead.png",
    ]):
        p = Image.open(ui_dir / pname).convert("RGB")
        sheet.paste(p, (24 + i * 150, 16))
    # Linhas 2-3: 11 ícones
    icons = sorted((ui_dir / "icons").glob("icon_*.png"))
    for idx, ipath in enumerate(icons):
        im = Image.open(ipath).convert("RGBA")
        thumb = crop_tight_and_fit(im, 132, 92, pad=6)
        col = idx % 6
        row = idx // 6
        x = 24 + col * 142
        y = 172 + row * 124
        # Card fundo escuro para validar ausência de halo magenta
        card = Image.new("RGBA", (132, 92), (24, 34, 48, 255))
        card.alpha_composite(thumb)
        sheet.paste(card.convert("RGB"), (x, y))
    sheet.save(dst_path, optimize=True)
    print(f"  [contact] {dst_path}")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--portraits", required=True)
    parser.add_argument("--items", required=True)
    parser.add_argument("--weapons", required=True)
    parser.add_argument("--contact", default="")
    args = parser.parse_args()

    repo = Path(__file__).resolve().parent.parent
    ui_dir = repo / "preview/ps1_3d_preview/assets/ui"
    extract_portraits(Path(args.portraits), ui_dir)
    extract_items(Path(args.items), ui_dir / "icons")
    extract_weapons(Path(args.weapons), ui_dir / "icons")
    if args.contact:
        build_contact_sheet(ui_dir, Path(args.contact))


if __name__ == "__main__":
    main()
