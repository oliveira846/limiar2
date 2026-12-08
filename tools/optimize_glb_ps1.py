#!/usr/bin/env python3
"""
Otimizador e aprimorador de modelos .glb para estetica PS1 / Signalis e Web Single-Threaded (Limiar 2).

O que faz:
  1. Preserva 100% da topologia, skin (esqueleto Mixamo 24 ossos) e animacoes do .glb.
  2. Esculpe curvatura anatomica natural (feminina e relaxada) nos dedos das duas maos na malha base
     (eliminando o aspecto de "mao reta dura" do T-pose original).
  3. Gera e embute 2 Morph Targets (BlendShapes) nativos glTF 2.0 / Godot 4:
       - `GripRight`: empunhadura tatica fechada de pistola (3 dedos fechados no cabo + indicador no gatilho + polegar).
       - `GripLeft`: empunhadura firme cilindrica para segurar a lanterna tatica.
  4. Recalcula normais suaves nas regioes deformadas das maos mantendo rosto/roupa intactos.
  5. Redimensiona texturas gigantes (4096/2048 -> 512/256 PNG otimizado), re-normaliza o Normal Map,
     forca samplers NEAREST (9728) e re-empacota o chunk BIN alinhado a 4 bytes (< 2 MB total).
"""

from __future__ import annotations

import argparse
import io
import json
import struct
from pathlib import Path
from typing import Dict, List, Set, Tuple

import numpy as np
from PIL import Image


def pad4(buf: bytes, pad_byte: bytes = b"\x00") -> bytes:
    rem = len(buf) % 4
    return buf if rem == 0 else buf + pad_byte * (4 - rem)


def smoothstep(edge0: float, edge1: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - edge0) / max(edge1 - edge0, 1e-6), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def renormalize_normal_map(im: Image.Image) -> Image.Image:
    arr = np.array(im.convert("RGB"), dtype=np.float32)
    n = arr / 255.0 * 2.0 - 1.0
    mag = np.maximum(np.linalg.norm(n, axis=2, keepdims=True), 1e-5)
    n /= mag
    n[:, :, 2] = np.maximum(n[:, :, 2], 0.35)
    n /= np.maximum(np.linalg.norm(n, axis=2, keepdims=True), 1e-5)
    out = np.clip(np.round((n * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8)
    return Image.fromarray(out, "RGB")


def read_accessor(gltf: dict, bin_data: bytes, acc_idx: int) -> np.ndarray:
    acc = gltf["accessors"][acc_idx]
    bv = gltf["bufferViews"][acc["bufferView"]]
    off = int(bv.get("byteOffset", 0)) + int(acc.get("byteOffset", 0))
    ctype = {
        5120: np.int8,
        5121: np.uint8,
        5122: np.int16,
        5123: np.uint16,
        5125: np.uint32,
        5126: np.float32,
    }[acc["componentType"]]
    ncomp = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[acc["type"]]
    elem_bytes = np.dtype(ctype).itemsize * ncomp
    stride = int(bv.get("byteStride", elem_bytes))
    count = int(acc["count"])
    raw = np.frombuffer(bin_data, dtype=np.uint8, offset=off, count=stride * count)
    arr = raw.reshape(count, stride)[:, :elem_bytes].copy().view(ctype)
    return arr.reshape(count) if ncomp == 1 else arr.reshape(count, ncomp)


def compute_smooth_normals(pos: np.ndarray, indices: np.ndarray) -> np.ndarray:
    tris = indices.reshape(-1, 3)
    v0 = pos[tris[:, 0]]
    v1 = pos[tris[:, 1]]
    v2 = pos[tris[:, 2]]
    fn = np.cross(v1 - v0, v2 - v0).astype(np.float64)
    vn = np.zeros((len(pos), 3), dtype=np.float64)
    np.add.at(vn, tris[:, 0], fn)
    np.add.at(vn, tris[:, 1], fn)
    np.add.at(vn, tris[:, 2], fn)
    mag = np.linalg.norm(vn, axis=1, keepdims=True)
    mag = np.where(mag > 1e-8, mag, 1.0)
    return (vn / mag).astype(np.float32)


def _curl_single_hand(
    pos: np.ndarray,
    hand_w: np.ndarray,
    side_sign: float,
    mcp_deg: float,
    pip_deg: float,
    dip_deg: float,
    index_scale: float,
    cascade_scale: float,
    thumb_down_deg: float,
    thumb_in_deg: float,
) -> Tuple[np.ndarray, np.ndarray]:
    """Aplica dobramento articulado suave de 3 falanges (DIP -> PIP -> MCP) + polegar em uma mao."""
    out = pos.copy()
    x = pos[:, 0]
    y = pos[:, 1]
    z = pos[:, 2]
    ax = side_sign * x  # distancia positiva do ombro para a ponta dos dedos (pulso=0.58, ponta=0.81)

    # Mascara suave da mao (preserva 100% do pulso e relogio em ax <= 0.62)
    w_hand = np.clip(hand_w, 0.0, 1.0) * smoothstep(0.618, 0.635, ax)
    active = w_hand > 1e-4

    # Polegar: z > -0.015 e ax entre 0.635 e 0.722 (isolado dos 4 dedos)
    w_thumb = w_hand * smoothstep(-0.018, -0.002, z) * smoothstep(0.632, 0.654, ax) * (1.0 - smoothstep(0.710, 0.728, ax))
    w_fingers = w_hand * (1.0 - w_thumb)

    # Cascata natural do indicador (z ~ -0.020) ate o mindinho (z ~ -0.092)
    t_pinky = np.clip((-0.020 - z) / 0.072, 0.0, 1.0)
    w_index = smoothstep(-0.042, -0.030, z)  # 1.0 no indicador, 0.0 em medio/anelar/mindinho
    finger_mult = (1.0 - w_index) * (1.0 + cascade_scale * (t_pinky - 0.35)) + w_index * index_scale

    # Coordenadas locais de articulacao (medidas diretamente na topologia real da malha)
    ax_cur = ax.copy()
    y_cur = y.copy()
    z_cur = z.copy()

    # Cadeia cinematica direta (DIP -> PIP -> MCP) preserva comprimento e espessura dos dedos!
    joints_chain = [
        (0.780, 1.322, 0.766, 0.786, dip_deg),
        (0.750, 1.326, 0.734, 0.756, pip_deg),
        (0.708, 1.334, 0.692, 0.716, mcp_deg),
    ]
    for piv_ax, piv_y, s0, s1, deg in joints_chain:
        w_j = w_fingers * smoothstep(s0, s1, ax)
        theta = np.deg2rad(deg) * finger_mult * w_j
        c = np.cos(theta)
        s = np.sin(theta)
        dax = ax_cur - piv_ax
        dy = y_cur - piv_y
        ax_cur = piv_ax + dax * c + dy * s
        y_cur = piv_y - dax * s + dy * c

    # Polegar: gira para baixo (-Y) e para dentro (-Z) opondo-se aos dedos sobre o cabo/lanterna
    piv_tx, piv_ty, piv_tz = 0.644, 1.322, -0.004
    t_down = np.deg2rad(thumb_down_deg) * w_thumb
    t_in = np.deg2rad(thumb_in_deg) * w_thumb

    # 1) Flexao para dentro (plano ax-z em direcao a -z)
    dax_t = ax_cur - piv_tx
    dz_t = z_cur - piv_tz
    ci, si = np.cos(t_in), np.sin(t_in)
    ax_cur = piv_tx + dax_t * ci + dz_t * si
    z_cur = piv_tz - dax_t * si + dz_t * ci

    # 2) Flexao para baixo em direcao a palma (-y)
    dax_t2 = ax_cur - piv_tx
    dy_t2 = y_cur - piv_ty
    cd, sd = np.cos(t_down), np.sin(t_down)
    ax_cur = piv_tx + dax_t2 * cd + dy_t2 * sd
    y_cur = piv_ty - dax_t2 * sd + dy_t2 * cd

    out[:, 0] = side_sign * ax_cur
    out[:, 1] = y_cur
    out[:, 2] = z_cur
    moved_mask = active & (np.linalg.norm(out - pos, axis=1) > 1e-5)
    return out.astype(np.float32), moved_mask


def sculpt_hands_and_blendshapes(gltf: dict, old_bin: bytes) -> Tuple[Dict[int, bytes], List[dict]]:
    """
    Esculpe as maos relaxadas na malha base e cria 2 Morph Targets (`GripRight` e `GripLeft`).
    Retorna:
      - overrides de bufferView existentes (POSITION e NORMAL da malha base atualizados)
      - lista de novos acessores/bufferViews para anexar como morph targets
    """
    prim = gltf["meshes"][0]["primitives"][0]
    pos_acc_idx = int(prim["attributes"]["POSITION"])
    norm_acc_idx = int(prim["attributes"]["NORMAL"])
    idx_acc_idx = int(prim["indices"])
    j_acc_idx = int(prim["attributes"]["JOINTS_0"])
    w_acc_idx = int(prim["attributes"]["WEIGHTS_0"])

    raw_pos = read_accessor(gltf, old_bin, pos_acc_idx).astype(np.float32)
    raw_norm = read_accessor(gltf, old_bin, norm_acc_idx).astype(np.float32)
    indices = read_accessor(gltf, old_bin, idx_acc_idx).astype(np.int32)
    joints = read_accessor(gltf, old_bin, j_acc_idx)
    weights = read_accessor(gltf, old_bin, w_acc_idx).astype(np.float32)

    skin = gltf["skins"][0]
    jnames = [gltf["nodes"][j].get("name", "") for j in skin["joints"]]
    rh_idx = next((i for i, n in enumerate(jnames) if n.endswith("RightHand")), -1)
    lh_idx = next((i for i, n in enumerate(jnames) if n.endswith("LeftHand")), -1)
    if rh_idx < 0 or lh_idx < 0:
        print("  [aviso] Ossos RightHand/LeftHand nao encontrados; mantendo maos originais.")
        return {}, []

    rh_w = np.where(joints == rh_idx, weights, 0.0).sum(axis=1)
    lh_w = np.where(joints == lh_idx, weights, 0.0).sum(axis=1)

    # 1. Pose BASE (maos femininas relaxadas com leve cascata natural nos dedos — zero mao reta dura!)
    base_pos, m_br = _curl_single_hand(
        raw_pos, rh_w, -1.0,
        mcp_deg=18.0, pip_deg=26.0, dip_deg=16.0,
        index_scale=0.82, cascade_scale=0.35,
        thumb_down_deg=12.0, thumb_in_deg=10.0,
    )
    base_pos, m_bl = _curl_single_hand(
        base_pos, lh_w, +1.0,
        mcp_deg=18.0, pip_deg=26.0, dip_deg=16.0,
        index_scale=0.82, cascade_scale=0.35,
        thumb_down_deg=12.0, thumb_in_deg=10.0,
    )
    base_moved = m_br | m_bl
    base_calc_norm = compute_smooth_normals(base_pos, indices)
    base_norm = raw_norm.copy()
    base_norm[base_moved] = base_calc_norm[base_moved]

    # 2. Morph Target 0: `GripRight` — punho tatico fechado no cabo da pistola + indicador curvado no gatilho!
    grip_r_pos, m_gr = _curl_single_hand(
        raw_pos, rh_w, -1.0,
        mcp_deg=74.0, pip_deg=82.0, dip_deg=44.0,
        index_scale=0.52, cascade_scale=0.14,
        thumb_down_deg=32.0, thumb_in_deg=26.0,
    )
    # Mantem mao esquerda igual a base nesse morph target
    grip_r_pos, _ = _curl_single_hand(
        grip_r_pos, lh_w, +1.0,
        mcp_deg=18.0, pip_deg=26.0, dip_deg=16.0,
        index_scale=0.82, cascade_scale=0.35,
        thumb_down_deg=12.0, thumb_in_deg=10.0,
    )
    grip_r_norm = base_norm.copy()
    grip_r_calc = compute_smooth_normals(grip_r_pos, indices)
    grip_r_norm[m_gr] = grip_r_calc[m_gr]

    # 3. Morph Target 1: `GripLeft` — empunhadura cilindrica firme ao redor da lanterna tatica!
    grip_l_pos, _ = _curl_single_hand(
        raw_pos, rh_w, -1.0,
        mcp_deg=18.0, pip_deg=26.0, dip_deg=16.0,
        index_scale=0.82, cascade_scale=0.35,
        thumb_down_deg=12.0, thumb_in_deg=10.0,
    )
    grip_l_pos, m_gl = _curl_single_hand(
        grip_l_pos, lh_w, +1.0,
        mcp_deg=66.0, pip_deg=76.0, dip_deg=38.0,
        index_scale=0.92, cascade_scale=0.12,
        thumb_down_deg=28.0, thumb_in_deg=22.0,
    )
    grip_l_norm = base_norm.copy()
    grip_l_calc = compute_smooth_normals(grip_l_pos, indices)
    grip_l_norm[m_gl] = grip_l_calc[m_gl]

    # Atualiza min/max do acessor POSITION base (exigencia glTF 2.0)
    pos_acc = gltf["accessors"][pos_acc_idx]
    pos_acc["min"] = [float(v) for v in base_pos.min(axis=0)]
    pos_acc["max"] = [float(v) for v in base_pos.max(axis=0)]

    pos_bv_idx = int(pos_acc["bufferView"])
    norm_bv_idx = int(gltf["accessors"][norm_acc_idx]["bufferView"])

    # Verifica se POSITION e NORMAL sao bufferViews dedicados (nao intercalados)
    pos_bv = gltf["bufferViews"][pos_bv_idx]
    norm_bv = gltf["bufferViews"][norm_bv_idx]
    if pos_bv.get("byteStride") or norm_bv.get("byteStride") or pos_bv_idx == norm_bv_idx:
        raise RuntimeError("Layout interleaved inesperado em POSITION/NORMAL do GLB.")

    overrides = {
        pos_bv_idx: base_pos.astype("<f4").tobytes(),
        norm_bv_idx: base_norm.astype("<f4").tobytes(),
    }

    morph_specs = [
        ("GripRight", (grip_r_pos - base_pos).astype("<f4"), (grip_r_norm - base_norm).astype("<f4")),
        ("GripLeft", (grip_l_pos - base_pos).astype("<f4"), (grip_l_norm - base_norm).astype("<f4")),
    ]
    print(
        f"  Hands sculpted: base_moved={int(base_moved.sum())} verts, "
        f"GripRight max_delta={float(np.linalg.norm(grip_r_pos - base_pos, axis=1).max()):.3f}m, "
        f"GripLeft max_delta={float(np.linalg.norm(grip_l_pos - base_pos, axis=1).max()):.3f}m"
    )
    return overrides, morph_specs


def optimize_glb(
    src_path: Path,
    dst_path: Path,
    albedo_size: int = 512,
    normal_size: int = 256,
    sculpt_hands: bool = True,
) -> None:
    data = src_path.read_bytes()
    magic, version, _total_len = struct.unpack("<4sII", data[:12])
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

    # Esculpe maos apenas se solicitado (quando o modelo ainda nao tem maos esculpidas pelo Blender!)
    bv_overrides: Dict[int, bytes] = {}
    morph_specs: List[Tuple[str, np.ndarray, np.ndarray]] = []
    if sculpt_hands:
        bv_overrides, morph_specs = sculpt_hands_and_blendshapes(gltf, old_bin)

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

    # Re-empacota todos os bufferViews existentes no novo chunk BIN com alinhamento de 4 bytes
    new_chunks: List[bytes] = []
    cur_offset = 0
    for bv_idx, bv in enumerate(gltf.get("bufferViews", [])):
        if bv_idx in bv_overrides:
            raw = bv_overrides[bv_idx]
        else:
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
            print(f"  Img[{img_idx}] ({'Normal' if is_norm else 'Albedo'}): {len(old_bin[int(bv.get('byteOffset',0)):int(bv.get('byteOffset',0))+int(bv['byteLength'])])/1024:.1f} KB -> {len(raw)/1024:.1f} KB ({im.size})")

        bv["byteOffset"] = cur_offset
        bv["byteLength"] = len(raw)
        padded = pad4(raw, b"\x00")
        new_chunks.append(padded)
        cur_offset += len(padded)

    # Anexa novos bufferViews e acessores dos Morph Targets (GripRight, GripLeft)
    if morph_specs:
        mesh = gltf["meshes"][0]
        prim = mesh["primitives"][0]
        targets_list = []
        target_names = []
        for tname, dpos, dnorm in morph_specs:
            # POSITION delta
            p_bytes = dpos.tobytes()
            p_bv_idx = len(gltf["bufferViews"])
            gltf["bufferViews"].append({
                "buffer": 0,
                "byteOffset": cur_offset,
                "byteLength": len(p_bytes),
                "target": 34962,
            })
            p_pad = pad4(p_bytes, b"\x00")
            new_chunks.append(p_pad)
            cur_offset += len(p_pad)

            p_acc_idx = len(gltf["accessors"])
            gltf["accessors"].append({
                "bufferView": p_bv_idx,
                "componentType": 5126,
                "count": int(len(dpos)),
                "type": "VEC3",
                "min": [float(v) for v in dpos.min(axis=0)],
                "max": [float(v) for v in dpos.max(axis=0)],
            })

            # NORMAL delta
            n_bytes = dnorm.tobytes()
            n_bv_idx = len(gltf["bufferViews"])
            gltf["bufferViews"].append({
                "buffer": 0,
                "byteOffset": cur_offset,
                "byteLength": len(n_bytes),
                "target": 34962,
            })
            n_pad = pad4(n_bytes, b"\x00")
            new_chunks.append(n_pad)
            cur_offset += len(n_pad)

            n_acc_idx = len(gltf["accessors"])
            gltf["accessors"].append({
                "bufferView": n_bv_idx,
                "componentType": 5126,
                "count": int(len(dnorm)),
                "type": "VEC3",
            })

            targets_list.append({"POSITION": p_acc_idx, "NORMAL": n_acc_idx})
            target_names.append(tname)

        prim["targets"] = targets_list
        mesh["weights"] = [0.0] * len(targets_list)
        mesh.setdefault("extras", {})["targetNames"] = target_names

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
    parser = argparse.ArgumentParser(description="Otimiza e esculpe maos/BlendShapes no .glb PS1 (< 2 MB)")
    parser.add_argument("src", nargs="?", default="raw_models/protagonist_ps1_raw.glb")
    parser.add_argument("dst", nargs="?", default="preview/ps1_3d_preview/assets/models/protagonist.glb")
    parser.add_argument("--albedo-size", type=int, default=512)
    parser.add_argument("--normal-size", type=int, default=256)
    parser.add_argument("--no-sculpt-hands", action="store_true", help="Nao altera geometria das maos (usa malha/morphs ja prontos)")
    args = parser.parse_args()

    repo_root = Path(__file__).resolve().parent.parent
    src = Path(args.src) if Path(args.src).is_absolute() else repo_root / args.src
    dst = Path(args.dst) if Path(args.dst).is_absolute() else repo_root / args.dst
    optimize_glb(src, dst, albedo_size=args.albedo_size, normal_size=args.normal_size, sculpt_hands=not args.no_sculpt_hands)


if __name__ == "__main__":
    main()
