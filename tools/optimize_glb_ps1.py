#!/usr/bin/env python3
"""
Otimizador de modelos .glb para estetica PS1 / Signalis e Web Single-Threaded (Limiar 2).

O que faz:
  1. Preserva 100% da geometria, skin (esqueleto Mixamo 24 ossos) e animacoes do .glb.
  2. Redimensiona texturas embutidas gigantes (ex.: 4096x4096 / 2048x2048) para 512x512 PNG otimizado
     (derrubando ~17 MB -> < 1 MB para carregamento instantaneo no WebGL2/GitHub Pages).
  3. Re-normaliza o Normal Map apos o downscale para vetores unitarios perfeitos.
  4. Configura samplers glTF para NEAREST (9728) e acabamento fosco PS1 (roughnessFactor=0.88).
  5. Re-empacota o chunk BIN respeitando alinhamento de 4 bytes da especificacao glTF 2.0.
"""

from __future__ import annotations

import argparse
import io
import json
import struct
from pathlib import Path
from typing import Set

import numpy as np
from PIL import Image


def pad4(buf: bytes, pad_byte: bytes = b"\x00") -> bytes:
    rem = len(buf) % 4
    return buf if rem == 0 else buf + pad_byte * (4 - rem)


def renormalize_normal_map(im: Image.Image) -> Image.Image:
    arr = np.array(im.convert("RGB"), dtype=np.float32)
    n = arr / 255.0 * 2.0 - 1.0
    mag = np.maximum(np.linalg.norm(n, axis=2, keepdims=True), 1e-5)
    n /= mag
    n[:, :, 2] = np.maximum(n[:, :, 2], 0.35)
    n /= np.maximum(np.linalg.norm(n, axis=2, keepdims=True), 1e-5)
    out = np.clip(np.round((n * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8)
    return Image.fromarray(out, "RGB")


def optimize_glb(src_path: Path, dst_path: Path, albedo_size: int = 512, normal_size: int = 512) -> None:
    data = src_path.read_bytes()
    magic, version, total_len = struct.unpack("<4sII", data[:12])
    if magic != b"glTF":
        raise ValueError(f"Arquivo nao e um GLB valido: {src_path}")

    j_len, j_type = struct.unpack("<I4s", data[12:20])
    if j_type != b"JSON":
        raise ValueError("Chunk JSON nao encontrado no GLB.")
    gltf = json.loads(data[20:20 + j_len].decode("utf-8"))

    b_hdr = 20 + j_len
    b_len, b_type = struct.unpack("<I4s", data[b_hdr:b_hdr + 8])
    if b_type != b"BIN\x00":
        raise ValueError("Chunk BIN nao encontrado no GLB.")
    old_bin = data[b_hdr + 8:b_hdr + 8 + b_len]

    # Descobre quais imagens sao usadas como normalTexture
    normal_img_indices: Set[int] = set()
    textures = gltf.get("textures", [])
    for mat in gltf.get("materials", []):
        nt = mat.get("normalTexture")
        if nt is not None:
            tex_idx = int(nt["index"])
            if 0 <= tex_idx < len(textures) and "source" in textures[tex_idx]:
                normal_img_indices.add(int(textures[tex_idx]["source"]))
        pbr = mat.setdefault("pbrMetallicRoughness", {})
        pbr["metallicFactor"] = 0.0
        pbr["roughnessFactor"] = 0.88

    # Forca samplers NEAREST (estetica PS1 pixelada limpa!)
    for smp in gltf.get("samplers", []):
        smp["magFilter"] = 9728  # NEAREST
        smp["minFilter"] = 9728  # NEAREST

    # Mapeia bufferViews que pertencem a imagens
    img_bv_to_idx = {}
    for idx, img_meta in enumerate(gltf.get("images", [])):
        if "bufferView" in img_meta:
            img_bv_to_idx[int(img_meta["bufferView"])] = idx

    # Re-empacota todos os bufferViews no novo chunk BIN com alinhamento de 4 bytes
    new_chunks = []
    cur_offset = 0
    for bv_idx, bv in enumerate(gltf.get("bufferViews", [])):
        old_off = int(bv.get("byteOffset", 0))
        old_len = int(bv["byteLength"])
        raw = old_bin[old_off:old_off + old_len]

        if bv_idx in img_bv_to_idx:
            img_idx = img_bv_to_idx[bv_idx]
            im = Image.open(io.BytesIO(raw))
            is_norm = img_idx in normal_img_indices
            target = normal_size if is_norm else albedo_size
            if im.width > target or im.height > target:
                im = im.resize((target, target), Image.Resampling.LANCZOS)
            if is_norm:
                im = renormalize_normal_map(im)
            buf_io = io.BytesIO()
            im.save(buf_io, format="PNG", optimize=True, compress_level=9)
            raw = buf_io.getvalue()
            gltf["images"][img_idx]["mimeType"] = "image/png"
            print(f"  Img[{img_idx}] ({'Normal' if is_norm else 'Albedo'}): {old_len/1024:.1f} KB -> {len(raw)/1024:.1f} KB ({im.size})")

        bv["byteOffset"] = cur_offset
        bv["byteLength"] = len(raw)
        padded = pad4(raw, b"\x00")
        new_chunks.append(padded)
        cur_offset += len(padded)

    new_bin = b"".join(new_chunks)
    if gltf.get("buffers"):
        gltf["buffers"][0]["byteLength"] = len(new_bin)

    new_json = pad4(json.dumps(gltf, separators=(",", ":"), ensure_ascii=False).encode("utf-8"), b" ")
    total_out = 12 + 8 + len(new_json) + 8 + len(new_bin)

    dst_path.parent.mkdir(parents=True, exist_ok=True)
    with open(dst_path, "wb") as fh:
        fh.write(struct.pack("<4sII", b"glTF", version, total_out))
        fh.write(struct.pack("<I4s", len(new_json), b"JSON"))
        fh.write(new_json)
        fh.write(struct.pack("<I4s", len(new_bin), b"BIN\x00"))
        fh.write(new_bin)

    print(f"[optimize_glb_ps1] OK: {src_path.name} ({len(data)/1024:.1f} KB) -> {dst_path} ({total_out/1024:.1f} KB)")


def main() -> None:
    parser = argparse.ArgumentParser(description="Otimiza .glb para estetica PS1 e Web (< 1 MB)")
    parser.add_argument("src", nargs="?", default="raw_models/protagonist_ps1_raw.glb")
    parser.add_argument("dst", nargs="?", default="preview/ps1_3d_preview/assets/models/protagonist.glb")
    parser.add_argument("--albedo-size", type=int, default=512)
    parser.add_argument("--normal-size", type=int, default=256)
    args = parser.parse_args()

    repo_root = Path(__file__).resolve().parent.parent
    src = Path(args.src) if Path(args.src).is_absolute() else repo_root / args.src
    dst = Path(args.dst) if Path(args.dst).is_absolute() else repo_root / args.dst
    optimize_glb(src, dst, albedo_size=args.albedo_size, normal_size=args.normal_size)


if __name__ == "__main__":
    main()
