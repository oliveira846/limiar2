#!/usr/bin/env python3
"""
Blender 5.3 script: reconstroi as duas maos da protagonista com topologia quad suave
(aneis bissetores 8 lados, nos embutidos sem emenda, anatomia humana real eixo Z polegar->mindinho)
com Shape Keys (`Basis`, `GripRight`, `GripLeft`) e gera/grava as 7 animacoes limpas em NLA:
  - Idle_Female (contrapposto feminino + respiracao suave)
  - Walk_Female (base Mixamo refinada, zero pernas cruzadas, lanterna estavel)
  - Run_Female (base Mixamo refinada, postura atletica, zero pernas cruzadas)
  - Crouch_Idle (agachamento furtivo profundo, joelhos alinhados sobre as botas)
  - Crouch_Walk (passos furtivos agachados com pes no chao)
  - Aim_Idle (postura tatica estilo Resident Evil / Harries: pistola nivelada + lanterna a frente)
  - Shoot_Recoil (recuo rapido de 9mm + recuperacao elastica)

Uso:
  blender --background --python tools/rebuild_hands_blender.py -- <input_raw.glb> <output_rebuilt.glb>
"""

import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Matrix, Quaternion, Vector


KEY_BONES = [
    "mixamorig:Hips", "mixamorig:Spine", "mixamorig:Spine1", "mixamorig:Spine2",
    "mixamorig:Neck", "mixamorig:Head",
    "mixamorig:LeftShoulder", "mixamorig:LeftArm", "mixamorig:LeftForeArm", "mixamorig:LeftHand",
    "mixamorig:RightShoulder", "mixamorig:RightArm", "mixamorig:RightForeArm", "mixamorig:RightHand",
    "mixamorig:LeftUpLeg", "mixamorig:LeftLeg", "mixamorig:LeftFoot", "mixamorig:LeftToeBase",
    "mixamorig:RightUpLeg", "mixamorig:RightLeg", "mixamorig:RightFoot", "mixamorig:RightToeBase",
]


def parse_args():
    argv = sys.argv
    args = argv[argv.index("--") + 1:] if "--" in argv else []
    repo = Path(__file__).resolve().parent.parent
    src = Path(args[0]) if len(args) > 0 else repo / "raw_models/protagonist_ps1_raw.glb"
    dst = Path(args[1]) if len(args) > 1 else repo / "raw_models/protagonist_hands_rebuilt.glb"
    return src, dst


def gltf_to_bl(v: Vector) -> Vector:
    return Vector((v.x, -v.z, v.y))


def bl_to_gltf(v: Vector) -> Vector:
    return Vector((v.x, v.z, -v.y))


def build_smooth_finger(
    base_pt: Vector,
    side_sign: float,
    seg_lengths,
    seg_radii,
    angles_deg,
    z_splay_deg: float = 0.0,
    n_sides: int = 8,
    embed_depth: float = 0.009,
):
    """Tubo de dedo 8 lados com aneis bissetores e raiz embutida na palma (zero achatamento ao dobrar)."""
    sp = math.radians(z_splay_deg)
    cur_dir = Vector((side_sign * math.cos(sp), 0.0, math.sin(sp))).normalized()
    cur_up = Vector((0.0, 1.0, 0.0))
    bend_axis = Vector((0.0, 0.0, -side_sign))

    root_pt = base_pt - cur_dir * embed_depth
    pts = [root_pt, base_pt.copy()]
    dirs = [cur_dir.copy(), cur_dir.copy()]
    ups = [cur_up.copy(), cur_up.copy()]
    rads = [seg_radii[0] * 1.12, seg_radii[0]]

    cur = base_pt.copy()
    for i, (slen, ang_d) in enumerate(zip(seg_lengths, angles_deg)):
        rot = Matrix.Rotation(math.radians(ang_d), 3, bend_axis)
        cur_dir = (rot @ cur_dir).normalized()
        cur_up = (rot @ cur_up).normalized()
        mid = cur + cur_dir * (slen * 0.5)
        cur = cur + cur_dir * slen
        r_prev, r_next = seg_radii[i], seg_radii[i + 1]
        pts.append(mid); dirs.append(cur_dir.copy()); ups.append(cur_up.copy()); rads.append(0.5 * (r_prev + r_next))
        pts.append(cur.copy()); dirs.append(cur_dir.copy()); ups.append(cur_up.copy()); rads.append(r_next)

    rings = []
    for i in range(len(pts)):
        if i == 0:
            f, u = dirs[0], ups[0]
        elif i == len(pts) - 1:
            f, u = dirs[-1], ups[-1]
        else:
            f = (dirs[i] + dirs[i + 1]).normalized()
            u = (ups[i] + ups[i + 1]).normalized()
        u = (u - f * u.dot(f)).normalized()
        r = f.cross(u).normalized()
        rad = rads[i]
        ring = []
        for k in range(n_sides):
            ang = 2.0 * math.pi * k / n_sides
            ring.append(pts[i] + u * (math.sin(ang) * rad * 0.94) + r * (math.cos(ang) * rad))
        rings.append(ring)

    tip = pts[-1] + dirs[-1] * (seg_radii[-1] * 0.72)
    return rings, tip


def find_skin_and_crease_uvs(skin_uvs, mesh_obj):
    """Escolhe UV de pele limpa e UV de sombra natural de pele (~26% mais escura) na propria textura da Miriam para os vincos dos dedos."""
    if not skin_uvs:
        return Vector((0.5, 0.5)), Vector((0.5, 0.5))
    us = sorted(uv.x for uv in skin_uvs)
    vs_u = sorted(uv.y for uv in skin_uvs)
    skin_uv = Vector((us[len(us) // 2], vs_u[len(vs_u) // 2]))
    crease_uv = skin_uv.copy()

    # Tenta ler pixels reais da textura Albedo da Miriam para achar pele sombreada quente (nunca cinza/preto!)
    img = None
    for mat in mesh_obj.data.materials:
        if mat and mat.use_nodes and mat.node_tree:
            for n in mat.node_tree.nodes:
                if n.type == "TEX_IMAGE" and n.image and n.image.size[0] >= 64:
                    # Prefere textura colorida (albedo, nao normal map azulado)
                    if "normal" not in n.image.name.lower() and "_n" not in n.image.name.lower():
                        img = n.image
                        break
        if img:
            break
    if img:
        w, h = img.size[0], img.size[1]
        px = list(img.pixels)
        def sample_rgb(u, v):
            ix = max(0, min(w - 1, int(u * w) % w))
            iy = max(0, min(h - 1, int(v * h) % h))
            idx = (iy * w + ix) * 4
            return px[idx], px[idx + 1], px[idx + 2]
        sr, sg, sb = sample_rgb(skin_uv.x, skin_uv.y)
        base_lum = 0.299 * sr + 0.587 * sg + 0.114 * sb
        # Busca tom de pele sutilmente sombreada (~14% mais escura — sombra rosada/pessego natural, NUNCA listra marrom grossa!)
        target_lum = base_lum * 0.86
        best_err = 999.0
        best_uv = skin_uv.copy()
        step = max(1, w // 96)
        for iy in range(0, h, step):
            for ix in range(0, w, step):
                idx = (iy * w + ix) * 4
                r, g, b = px[idx], px[idx + 1], px[idx + 2]
                if r > g * 1.05 and g > b * 1.06 and (r - b) < 0.36:
                    lum = 0.299 * r + 0.587 * g + 0.114 * b
                    if base_lum * 0.78 <= lum <= base_lum * 0.91:
                        err = abs(lum - target_lum) + abs((g / max(r, 1e-4)) - (sg / max(sr, 1e-4))) * 0.8
                        if err < best_err:
                            best_err = err
                            best_uv = Vector(((ix + 0.5) / w, (iy + 0.5) / h))
        crease_uv = best_uv
    return skin_uv, crease_uv


def build_ps1_finger_block(
    base_pt: Vector,
    side_sign: float,
    z_half_width: float,
    seg_lengths,
    seg_thicknesses,
    angles_deg,
    n_fingers: int = 4,
    z_taper_tip: float = 0.88,
    embed_depth: float = 0.010,
):
    """Bloco anatomico PS1/PS2 de dedos unidos COM MARCACAO REAL DOS DEDINHOS (zero Playmobil e zero efeito garfo!):
    - n_fingers lobulos cilindricos suaves fundidos lado a lado com sulcos reais entre dedos (profundidade 55%)
    - silhueta em escadinha humana na ponta (medio mais comprido, mindinho mais curto!)
    - retorna (rings, tip_ring_is_crease, crease_flags) para pintar os vincos com tom de pele sombreada!
    """
    cur_dir = Vector((side_sign, 0.0, 0.0))
    cur_up = Vector((0.0, 1.0, 0.0))
    bend_axis = Vector((0.0, 0.0, -side_sign))

    root_pt = base_pt - cur_dir * embed_depth
    pts = [root_pt, base_pt.copy()]
    dirs = [cur_dir.copy(), cur_dir.copy()]
    ups = [cur_up.copy(), cur_up.copy()]
    thicks = [seg_thicknesses[0] * 1.06, seg_thicknesses[0]]
    widths = [z_half_width * 0.96, z_half_width]
    t_fracs = [0.0, 0.0]

    cur = base_pt.copy()
    total_len = sum(seg_lengths)
    acc = 0.0
    for i, (slen, ang_d) in enumerate(zip(seg_lengths, angles_deg)):
        rot = Matrix.Rotation(math.radians(ang_d), 3, bend_axis)
        cur_dir = (rot @ cur_dir).normalized()
        cur_up = (rot @ cur_up).normalized()
        mid = cur + cur_dir * (slen * 0.5)
        cur = cur + cur_dir * slen
        t_prev, t_next = seg_thicknesses[i], seg_thicknesses[i + 1]
        acc_mid = (acc + slen * 0.5) / total_len
        acc += slen
        acc_end = acc / total_len
        w_mid = z_half_width * (1.0 - (1.0 - z_taper_tip) * acc_mid)
        w_end = z_half_width * (1.0 - (1.0 - z_taper_tip) * acc_end)
        pts.append(mid); dirs.append(cur_dir.copy()); ups.append(cur_up.copy()); thicks.append(0.5 * (t_prev + t_next)); widths.append(w_mid); t_fracs.append(acc_mid)
        pts.append(cur.copy()); dirs.append(cur_dir.copy()); ups.append(cur_up.copy()); thicks.append(t_next); widths.append(w_end); t_fracs.append(acc_end)

    # Perfil transversal fechado de dedos unidos: percorre de +Z (indicador/medio) -> -Z (mindinho) no dorso (+u) e volta na palma (-u)!
    # Cada dedo tem 4 amostras em u (vinco esq -> arco -> topo -> arco -> vinco dir).
    if n_fingers == 4:
        # [indicador, medio, anelar, mindinho] — comprimentos relativos humanos femininos!
        f_len_offs = [0.001, 0.0065, 0.0015, -0.0105]
        f_rel_w = [0.255, 0.265, 0.255, 0.225]
    else:
        # [medio, anelar, mindinho] para a mao direita (junto ao indicador separado)
        f_len_offs = [0.0050, 0.0005, -0.0095]
        f_rel_w = [0.355, 0.345, 0.300]

    # Constroi lista de (s_z em [-1..+1], u_sign (+1 dorso / -1 palma), lobe_h [0..1], len_off, is_crease)
    # Em r = f.cross(u):
    #   para side_sign=+1 (esq): f=(+1,0,0), u=(0,1,0) => r=(0,0,+1) (+1 = lado indicador/polegar, -1 = lado mindinho)
    #   para side_sign=-1 (dir): f=(-1,0,0), u=(0,1,0) => r=(0,0,-1) => precisamos inverter o sinal de s_z para +Z ser sempre indicador!
    z_sign = 1.0 if side_sign > 0.0 else -1.0

    # Calcula centros e bordas normalizadas [-1..+1] (de +1 indicador ate -1 mindinho)
    edges = [1.0]
    for rw in f_rel_w:
        edges.append(edges[-1] - 2.0 * rw)
    edges[-1] = -1.0

    top_samples = []  # de +1 (borda indicador) ate -1 (borda mindinho)
    # Borda externa do indicador (meio da altura, u=0)
    top_samples.append((1.0, 0.0, 0.0, f_len_offs[0], False))
    for fi in range(n_fingers):
        z0, z1 = edges[fi], edges[fi + 1]
        lo = f_len_offs[fi]
        if fi > 0:
            # Vinco fino e delicado entre dedo fi-1 e fi!
            lo_mid = min(f_len_offs[fi - 1], lo) - 0.0015
            top_samples.append((z0, +1.0, 0.48, lo_mid, True))
        # Arco dorsal do dedo fi (largo e cheio, com faixa do vinco bem fina nas bordas 10% / 90%!)
        top_samples.append((z0 + (z1 - z0) * 0.11, +1.0, 0.90, lo, False))
        top_samples.append((z0 + (z1 - z0) * 0.50, +1.0, 1.06, lo + 0.0012, False))
        top_samples.append((z0 + (z1 - z0) * 0.89, +1.0, 0.90, lo, False))
    # Borda externa do mindinho (meio da altura, u=0)
    top_samples.append((-1.0, 0.0, 0.0, f_len_offs[-1], False))

    # Espelho na palma (-u) voltando de -1 (mindinho) ate +1 (indicador)
    bot_samples = []
    for fi in range(n_fingers - 1, -1, -1):
        z0, z1 = edges[fi], edges[fi + 1]
        lo = f_len_offs[fi]
        bot_samples.append((z0 + (z1 - z0) * 0.89, -1.0, 0.88, lo, False))
        bot_samples.append((z0 + (z1 - z0) * 0.50, -1.0, 1.02, lo + 0.0010, False))
        bot_samples.append((z0 + (z1 - z0) * 0.11, -1.0, 0.88, lo, False))
        if fi > 0:
            lo_mid = min(f_len_offs[fi - 1], lo) - 0.0015
            bot_samples.append((z0, -1.0, 0.50, lo_mid, True))

    profile = top_samples + bot_samples
    crease_flags = [s[4] for s in profile]

    rings = []
    for i in range(len(pts)):
        if i == 0:
            f, u = dirs[0], ups[0]
        elif i == len(pts) - 1:
            f, u = dirs[-1], ups[-1]
        else:
            f = (dirs[i] + dirs[i + 1]).normalized()
            u = (ups[i] + ups[i + 1]).normalized()
        u = (u - f * u.dot(f)).normalized()
        r = f.cross(u).normalized()
        ry = thicks[i]
        rz = widths[i]
        tf = t_fracs[i]
        # Profundidade dos vincos cresce suavemente da raiz (tf=0) ate a ponta (tf=1)
        groove_blend = min(1.0, tf * 1.45)
        # Escadinha de comprimento individual dos dedos aplicada progressivamente ao longo da extensao
        len_blend = max(0.0, (tf - 0.12) / 0.88)
        ring = []
        for s_z, u_sgn, lobe_h, lo, _is_cr in profile:
            eff_h = (1.0 - groove_blend) * (0.92 if u_sgn != 0.0 else 0.0) + groove_blend * lobe_h
            # Na ultima secao, afina suavemente a ponta arredondada de cada dedo
            tip_round = 0.86 if i == len(pts) - 1 else 1.0
            fwd_shift = lo * len_blend
            p = pts[i] + u * (u_sgn * eff_h * ry * tip_round) + r * (z_sign * s_z * rz) + f * fwd_shift
            ring.append(p)
        rings.append(ring)

    # Anel final fechado em ponta arredondada (mantendo escadinha individual de cada dedinho!)
    f_end = dirs[-1]
    u_end = (ups[-1] - f_end * ups[-1].dot(f_end)).normalized()
    r_end = f_end.cross(u_end).normalized()
    tip_ring = []
    for s_z, u_sgn, lobe_h, lo, _is_cr in profile:
        p = pts[-1] + u_end * (u_sgn * lobe_h * thicks[-1] * 0.34) + r_end * (z_sign * s_z * widths[-1] * 0.94) + f_end * (lo + thicks[-1] * (0.62 if lobe_h > 0.6 else 0.22))
        tip_ring.append(p)
    rings.append(tip_ring)

    tip = pts[-1] + f_end * (thicks[-1] * 0.68)
    return rings, tip, crease_flags


def build_smooth_thumb(base_pt: Vector, side_sign: float, pose_name: str, n_sides: int = 8):
    """Polegar suave PS1 com base tenar embutida na palma (zero polegar levantado / joinha)."""
    if pose_name == "basis":
        pts = [
            base_pt + Vector((side_sign * (-0.015),  0.004, -0.009)),
            base_pt.copy(),
            base_pt + Vector((side_sign * 0.017, -0.004, 0.012)),
            base_pt + Vector((side_sign * 0.034, -0.010, 0.021)),
            base_pt + Vector((side_sign * 0.048, -0.017, 0.026)),
            base_pt + Vector((side_sign * 0.060, -0.023, 0.028)),
        ]
    elif pose_name == "grip_pistol":
        pts = [
            base_pt + Vector((side_sign * (-0.015),  0.004, -0.009)),
            base_pt.copy(),
            base_pt + Vector((side_sign * 0.016, -0.007, 0.010)),
            base_pt + Vector((side_sign * 0.035, -0.016, 0.013)),
            base_pt + Vector((side_sign * 0.052, -0.022, 0.010)),
            base_pt + Vector((side_sign * 0.064, -0.025, 0.004)),
        ]
    elif pose_name == "grip_forend":
        # Polegar recolhido apoiando pela lateral esquerda da telha/guarda-mao (sem ganchinho solto embaixo!)
        pts = [
            base_pt + Vector((side_sign * (-0.015),  0.004, -0.009)),
            base_pt.copy(),
            base_pt + Vector((side_sign * 0.014, -0.005, 0.012)),
            base_pt + Vector((side_sign * 0.028, -0.010, 0.016)),
            base_pt + Vector((side_sign * 0.039, -0.014, 0.014)),
            base_pt + Vector((side_sign * 0.047, -0.016, 0.008)),
        ]
    else:  # grip_flashlight
        pts = [
            base_pt + Vector((side_sign * (-0.015),  0.004, -0.009)),
            base_pt.copy(),
            base_pt + Vector((side_sign * 0.015, -0.009, 0.007)),
            base_pt + Vector((side_sign * 0.031, -0.019, 0.003)),
            base_pt + Vector((side_sign * 0.043, -0.028, -0.006)),
            base_pt + Vector((side_sign * 0.050, -0.034, -0.016)),
        ]
    rads = [0.0135, 0.0115, 0.0102, 0.0092, 0.0078, 0.0058]

    dirs = []
    for i in range(len(pts)):
        if i == 0:
            d = (pts[1] - pts[0]).normalized()
        elif i == len(pts) - 1:
            d = (pts[-1] - pts[-2]).normalized()
        else:
            d = ((pts[i] - pts[i - 1]).normalized() + (pts[i + 1] - pts[i]).normalized()).normalized()
        dirs.append(d)

    rings = []
    up_ref = Vector((0.0, 1.0, 0.0))
    for i in range(len(pts)):
        f = dirs[i]
        u = up_ref - f * up_ref.dot(f)
        if u.length < 1e-4:
            u = Vector((0.0, 0.0, 1.0))
        u.normalize()
        r = f.cross(u).normalized()
        rad = rads[i]
        ring = []
        for k in range(n_sides):
            ang = 2.0 * math.pi * k / n_sides
            ring.append(pts[i] + u * (math.sin(ang) * rad * 0.92) + r * (math.cos(ang) * rad))
        rings.append(ring)

    tip = pts[-1] + dirs[-1] * (rads[-1] * 0.72)
    return rings, tip


def add_hand_mesh_to_bmesh(bm, uv_layer, skin_uv, side_sign: float, pose_name: str, crease_uv=None):
    verts_created = []
    n_sides = 8
    if crease_uv is None:
        crease_uv = skin_uv

    def add_quad_tube(rings, tip_pt, crease_flags=None):
        ns = len(rings[0])
        ring_vs = []
        for ring in rings:
            rvs = []
            for p in ring:
                v = bm.verts.new(p)
                verts_created.append(v)
                rvs.append(v)
            ring_vs.append(rvs)
        base_c = sum((v.co for v in ring_vs[0]), Vector()) / len(ring_vs[0])
        v_bc = bm.verts.new(base_c)
        verts_created.append(v_bc)
        for k in range(ns):
            kn = (k + 1) % ns
            f = bm.faces.new((v_bc, ring_vs[0][kn], ring_vs[0][k]))
            f.smooth = True
            for lp in f.loops:
                lp[uv_layer].uv = skin_uv
        for r_i in range(len(ring_vs) - 1):
            r0, r1 = ring_vs[r_i], ring_vs[r_i + 1]
            for k in range(ns):
                kn = (k + 1) % ns
                f = bm.faces.new((r0[k], r0[kn], r1[kn], r1[k]))
                # Vinco fino e suave com sombreamento continuo (tom pessego sombreado apenas no fundo estreito do sulco!)
                is_groove_face = bool(crease_flags and r_i >= 1 and (crease_flags[k] or crease_flags[kn]))
                f.smooth = True
                uv_use = crease_uv if is_groove_face else skin_uv
                for lp in f.loops:
                    lp[uv_layer].uv = uv_use
        v_tip = bm.verts.new(tip_pt)
        verts_created.append(v_tip)
        last_r = ring_vs[-1]
        for k in range(ns):
            kn = (k + 1) % ns
            f = bm.faces.new((last_r[k], last_r[kn], v_tip))
            is_groove_tip = bool(crease_flags and (crease_flags[k] or crease_flags[kn]))
            f.smooth = not is_groove_tip
            uv_use = crease_uv if is_groove_tip else skin_uv
            for lp in f.loops:
                lp[uv_layer].uv = uv_use

    palm_n = 12
    palm_sections = [
        (0.604, 1.326, -0.044, 0.0155, 0.025),
        (0.628, 1.328, -0.046, 0.0148, 0.032),
        (0.660, 1.329, -0.050, 0.0138, 0.038),
        (0.684, 1.329, -0.052, 0.0120, 0.0375),
        (0.695, 1.328, -0.052, 0.0085, 0.0335),
    ]
    palm_rings = []
    for ax, yc, zc, ry, rz in palm_sections:
        ring_v = []
        for k in range(palm_n):
            ang = 2.0 * math.pi * k / palm_n
            knuckle_arc = 0.0
            if ax > 0.680:
                knuckle_arc = 0.004 * math.sin(max(-1.0, min(1.0, math.cos(ang))) * math.pi * 0.5 + 0.35)
                if math.cos(ang) < -0.5:
                    knuckle_arc -= 0.005 * (-math.cos(ang) - 0.5)
            py = yc + math.sin(ang) * ry
            pz = zc + math.cos(ang) * rz
            v = bm.verts.new(Vector((side_sign * (ax + knuckle_arc), py, pz)))
            verts_created.append(v)
            ring_v.append(v)
        palm_rings.append(ring_v)

    for r_i in range(len(palm_rings) - 1):
        r0, r1 = palm_rings[r_i], palm_rings[r_i + 1]
        for k in range(palm_n):
            kn = (k + 1) % palm_n
            f = bm.faces.new((r0[k], r0[kn], r1[kn], r1[k]))
            f.smooth = True
            for lp in f.loops:
                lp[uv_layer].uv = skin_uv
    for r_cap, rev in [(palm_rings[0], True), (palm_rings[-1], False)]:
        c_pt = sum((v.co for v in r_cap), Vector()) / len(r_cap)
        vc = bm.verts.new(c_pt)
        verts_created.append(vc)
        for k in range(palm_n):
            kn = (k + 1) % palm_n
            tri = (vc, r_cap[kn], r_cap[k]) if rev else (vc, r_cap[k], r_cap[kn])
            f = bm.faces.new(tri)
            f.smooth = True
            for lp in f.loops:
                lp[uv_layer].uv = skin_uv

    # MAO ESTILIZADA PS1 / SIGNALIS (ZERO EFEITO GARFO / PALITOS SEPARADOS!):
    # - Mao DIREITA (-1): indicador articulado (para o gatilho!) + bloco unido solido dos 3 dedos (medio..mindinho) + polegar!
    # - Mao ESQUERDA (+1): bloco unico unido solido dos 4 dedos (perfeito para lanterna e apoio em berco na telha!) + polegar!
    if side_sign < 0.0:
        if pose_name == "basis":
            idx_ang = (14.0, 18.0, 12.0)
            blk_ang = (20.0, 24.0, 14.0)
        else:  # grip_pistol
            idx_ang = (16.0, 26.0, 14.0)
            blk_ang = (72.0, 82.0, 42.0)
        idx_rings, idx_tip = build_smooth_finger(
            Vector((side_sign * 0.687, 1.329, -0.024)),
            side_sign, (0.032, 0.022, 0.016), (0.0088, 0.0078, 0.0068, 0.0050),
            idx_ang, 1.5, n_sides=n_sides
        )
        add_quad_tube(idx_rings, idx_tip)
        blk_rings, blk_tip, blk_cr = build_ps1_finger_block(
            Vector((side_sign * 0.688, 1.329, -0.060)),
            side_sign, 0.0265, (0.034, 0.023, 0.016), (0.0095, 0.0085, 0.0074, 0.0054),
            blk_ang, n_fingers=3, z_taper_tip=0.88
        )
        add_quad_tube(blk_rings, blk_tip, crease_flags=blk_cr)
    else:
        if pose_name == "basis":
            blk_ang = (18.0, 22.0, 14.0)
        elif pose_name == "grip_forend":
            # Berco aberto em U anatomico PS1 (22+38+24=84 deg): passa plano sob a madeira e sobe POR FORA da lateral (0 penetracao!)
            blk_ang = (22.0, 38.0, 24.0)
        else:  # grip_flashlight
            # Punho fechado compacto PS1 ao redor da lanterna!
            blk_ang = (70.0, 80.0, 38.0)
        blk_rings, blk_tip, blk_cr = build_ps1_finger_block(
            Vector((side_sign * 0.688, 1.329, -0.052)),
            side_sign, 0.0345, (0.034, 0.023, 0.016), (0.0096, 0.0086, 0.0074, 0.0055),
            blk_ang, n_fingers=4, z_taper_tip=0.86
        )
        add_quad_tube(blk_rings, blk_tip, crease_flags=blk_cr)

    t_rings, t_tip = build_smooth_thumb(Vector((side_sign * 0.638, 1.322, -0.020)), side_sign, pose_name, n_sides=n_sides)
    add_quad_tube(t_rings, t_tip)
    return verts_created


def build_pose_coords_only(side_sign: float, pose_name: str):
    tmp_bm = bmesh.new()
    tmp_uv = tmp_bm.loops.layers.uv.new("UVMap")
    vs = add_hand_mesh_to_bmesh(tmp_bm, tmp_uv, Vector((0.5, 0.5)), side_sign, pose_name)
    coords = [v.co.copy() for v in vs]
    tmp_bm.free()
    return coords


def bake_protagonist_animations(arm_obj, mesh_obj):
    """Autora e grava todas as 7 animacoes limpas em Blender 5.3 NLA tracks com aterramento exato em z=0."""
    pb = arm_obj.pose.bones
    bpy.context.scene.render.fps = 30
    bpy.context.scene.render.fps_base = 1.0

    if arm_obj.animation_data:
        for tr in arm_obj.animation_data.nla_tracks:
            tr.mute = True
        arm_obj.animation_data.action = None
    else:
        arm_obj.animation_data_create()

    def reset_pose():
        for b in pb:
            b.rotation_mode = 'QUATERNION'
            b.rotation_quaternion = Quaternion((1, 0, 0, 0))
            b.location = Vector((0, 0, 0))
            b.scale = Vector((1, 1, 1))
        bpy.context.view_layer.update()

    reset_pose()
    mw = mesh_obj.matrix_world
    sole_verts_idx = [v.index for v in mesh_obj.data.vertices if (mw @ v.co).z < 0.018]

    # Eixo real do facho da lanterna (+Z glTF = -Y Blender) no espaco local de LeftForeArm e LeftHand
    fl_beam_world_rest = Vector((0.0, -1.0, 0.0))
    lf_world_rest = (arm_obj.matrix_world @ arm_obj.data.bones["mixamorig:LeftForeArm"].matrix_local).to_3x3()
    lh_world_rest = (arm_obj.matrix_world @ arm_obj.data.bones["mixamorig:LeftHand"].matrix_local).to_3x3()
    fl_beam_in_lf = (lf_world_rest.inverted() @ fl_beam_world_rest).normalized()
    fl_beam_in_lh = (lh_world_rest.inverted() @ fl_beam_world_rest).normalized()

    def get_min_sole_z():
        dg = bpy.context.evaluated_depsgraph_get()
        eo = mesh_obj.evaluated_get(dg)
        em = eo.to_mesh()
        emw = eo.matrix_world
        mz = min((emw @ em.vertices[i].co).z for i in sole_verts_idx)
        eo.to_mesh_clear()
        return mz

    def ground_hips(target_z=0.0):
        bpy.context.view_layer.update()
        mz = get_min_sole_z()
        pb["mixamorig:Hips"].location.y += (target_z - mz) / arm_obj.scale.x
        bpy.context.view_layer.update()

    def set_q(bname, deg_x, deg_y, deg_z):
        b = pb[bname]
        b.rotation_mode = 'QUATERNION'
        b.rotation_quaternion = Euler((math.radians(deg_x), math.radians(deg_y), math.radians(deg_z)), 'XYZ').to_quaternion()

    def mul_q(bname, deg_x, deg_y, deg_z):
        b = pb[bname]
        b.rotation_mode = 'QUATERNION'
        b.rotation_quaternion = b.rotation_quaternion @ Euler((math.radians(deg_x), math.radians(deg_y), math.radians(deg_z)), 'XYZ').to_quaternion()

    def aim_bone_y_and_roll(bname, target_y_w, target_ref_local, target_ref_w):
        b = pb[bname]
        parent = b.parent
        bpy.context.view_layer.update()
        p_pose_w = (arm_obj.matrix_world @ parent.matrix).to_3x3()
        rel_rest = (parent.bone.matrix_local.inverted() @ b.bone.matrix_local).to_3x3()
        base_w = p_pose_w @ rel_rest
        y_des = target_y_w.normalized()
        ref_w_perp = (target_ref_w - y_des * target_ref_w.dot(y_des)).normalized()
        ref_l_perp = Vector((target_ref_local.x, 0.0, target_ref_local.z)).normalized()
        l_x = ref_l_perp; l_y = Vector((0, 1, 0)); l_z = l_x.cross(l_y).normalized()
        w_x = ref_w_perp; w_y = y_des; w_z = w_x.cross(w_y).normalized()
        R_des = Matrix((w_x, w_y, w_z)).transposed() @ Matrix((l_x, l_y, l_z)).transposed().inverted()
        b.rotation_mode = 'QUATERNION'
        b.rotation_quaternion = (base_w.inverted() @ R_des).to_quaternion()
        bpy.context.view_layer.update()

    def align_left_flashlight(shoulder_eul, dir_upper, dir_fore, des_beam):
        set_q("mixamorig:LeftShoulder", *shoulder_eul)
        aim_bone_y_and_roll("mixamorig:LeftArm", Vector(dir_upper), Vector((0, 0, 1)), Vector((-0.60, -0.76, -0.20)))
        aim_bone_y_and_roll("mixamorig:LeftForeArm", Vector(dir_fore), fl_beam_in_lf, Vector(des_beam))
        bpy.context.view_layer.update()
        lh = pb["mixamorig:LeftHand"]
        lh_w = (arm_obj.matrix_world @ lh.matrix).to_3x3()
        z_w = (lh_w @ fl_beam_in_lh).normalized()
        rot_q = z_w.rotation_difference(Vector(des_beam).normalized())
        lh_new_w = rot_q.to_matrix() @ lh_w
        p = lh.parent
        base_w = (arm_obj.matrix_world @ p.matrix).to_3x3() @ (p.bone.matrix_local.inverted() @ lh.bone.matrix_local).to_3x3()
        lh.rotation_mode = 'QUATERNION'
        lh.rotation_quaternion = (base_w.inverted() @ lh_new_w).to_quaternion()
        bpy.context.view_layer.update()

    def solve_two_bone_ik_arm(side, target_wrist_w, pole_dir_w, roll_ref_local, roll_ref_w):
        arm_b = f"mixamorig:{side}Arm"
        fore_b = f"mixamorig:{side}ForeArm"
        hand_b = f"mixamorig:{side}Hand"
        bpy.context.view_layer.update()
        sh_pos = arm_obj.matrix_world @ pb[arm_b].head
        l1 = (arm_obj.matrix_world @ pb[fore_b].head - sh_pos).length
        l2 = (arm_obj.matrix_world @ pb[hand_b].head - (arm_obj.matrix_world @ pb[fore_b].head)).length
        to_t = target_wrist_w - sh_pos
        d = max(0.05, min(to_t.length, (l1 + l2) * 0.992))
        fwd = to_t.normalized()
        cos_a = max(-1.0, min(1.0, (l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d)))
        ang_a = math.acos(cos_a)
        pole = (pole_dir_w - fwd * pole_dir_w.dot(fwd)).normalized()
        dir_upper = (fwd * math.cos(ang_a) + pole * math.sin(ang_a)).normalized()
        elbow_pos = sh_pos + dir_upper * l1
        dir_fore = (target_wrist_w - elbow_pos).normalized()
        aim_bone_y_and_roll(arm_b, dir_upper, Vector((0, 0, 1)), -pole)
        aim_bone_y_and_roll(fore_b, dir_fore, roll_ref_local, roll_ref_w)
        bpy.context.view_layer.update()

    def pose_harries_close_aim(pitch_kick=0.0, elbow_kick=0.0, shoulder_kick=0.0, breath=0.0):
        set_q("mixamorig:RightShoulder", 0.0, -shoulder_kick + 10.0, 12.0)
        set_q("mixamorig:RightArm", 86.0 - pitch_kick, 19.0, 26.0 - pitch_kick * 0.35)
        set_q("mixamorig:RightForeArm", 6.0 + elbow_kick, 44.5, 4.0)
        set_q("mixamorig:RightHand", 0.0, 0.0, -6.0)
        bpy.context.view_layer.update()
        rh_w = arm_obj.matrix_world @ pb["mixamorig:RightHand"].head
        set_q("mixamorig:LeftShoulder", -2.0, 16.0, 6.0)
        bpy.context.view_layer.update()
        target_lh = Vector((rh_w.x + 0.068, rh_w.y + 0.042, rh_w.z - 0.064 + 0.005 * breath))
        solve_two_bone_ik_arm("Left", target_lh, Vector((0.55, -0.15, -0.82)), fl_beam_in_lf, Vector((0.0, -1.0, -0.02)))
        des_beam = Vector((0.0, -1.0, -0.02)).normalized()
        lh = pb["mixamorig:LeftHand"]
        lh_w = (arm_obj.matrix_world @ lh.matrix).to_3x3()
        z_w = (lh_w @ fl_beam_in_lh).normalized()
        rot_q = z_w.rotation_difference(des_beam)
        lh_new_w = rot_q.to_matrix() @ lh_w
        p = lh.parent
        base_w = (arm_obj.matrix_world @ p.matrix).to_3x3() @ (p.bone.matrix_local.inverted() @ lh.bone.matrix_local).to_3x3()
        lh.rotation_mode = 'QUATERNION'
        lh.rotation_quaternion = (base_w.inverted() @ lh_new_w).to_quaternion()
        bpy.context.view_layer.update()

    # Matriz da arma no espaco local de mixamorig:RightHand (identica a p_basis em player_ps1.gd!)
    R_gun_in_rh = Matrix((
        Vector((-0.78426, -0.02988,  0.61971)),
        Vector(( 0.62014, -0.07003,  0.78136)),
        Vector(( 0.01895,  0.99705,  0.07432)),
    )).transposed()
    R_gun_in_rh_inv = R_gun_in_rh.inverted()

    # Eixos anatomicos medidos da mao esquerda (para supinacao real: palma PARA CIMA sob guarda-mao!)
    reset_pose()
    _lf_m_rest = (arm_obj.matrix_world @ pb["mixamorig:LeftForeArm"].matrix).to_3x3().normalized()
    _lh_m_rest = (arm_obj.matrix_world @ pb["mixamorig:LeftHand"].matrix).to_3x3().normalized()
    l_finger_in_lh = Vector((0.0417, 0.9928, 0.1123)).normalized()
    _l_palm_raw = Vector((0.9705, -0.0670, 0.2315)).normalized()
    l_palm_in_lh = (_l_palm_raw - l_finger_in_lh * _l_palm_raw.dot(l_finger_in_lh)).normalized()
    l_thumb_in_lh = l_palm_in_lh.cross(l_finger_in_lh).normalized()
    R_palm_in_lh = Matrix((l_palm_in_lh, l_finger_in_lh, l_thumb_in_lh)).transposed()
    R_palm_in_lh_inv = R_palm_in_lh.inverted()
    l_palm_in_lf = (_lf_m_rest.inverted() @ (_lh_m_rest @ l_palm_in_lh)).normalized()

    def align_right_hand_for_gun(des_fwd_w, des_up_w):
        w_z = des_fwd_w.normalized()
        w_x = des_up_w.cross(w_z).normalized()
        w_y = w_z.cross(w_x).normalized()
        R_des_gun_w = Matrix((w_x, w_y, w_z)).transposed()
        R_rh_w = R_des_gun_w @ R_gun_in_rh_inv
        rh = pb["mixamorig:RightHand"]
        p = rh.parent
        base_w = (arm_obj.matrix_world @ p.matrix).to_3x3().normalized() @ (p.bone.matrix_local.inverted() @ rh.bone.matrix_local).to_3x3().normalized()
        rh.rotation_mode = 'QUATERNION'
        rh.rotation_quaternion = (base_w.inverted() @ R_rh_w).to_quaternion().normalized()
        bpy.context.view_layer.update()

    def align_left_hand_palm(des_palm_w, des_finger_hint_w):
        """Gira LeftHand exatamente para supinacao: palma (l_palm_in_lh) virada para des_palm_w (CIMA sob o guarda-mao)!"""
        p_w = des_palm_w.normalized()
        f_w = (des_finger_hint_w - p_w * des_finger_hint_w.dot(p_w)).normalized()
        t_w = p_w.cross(f_w).normalized()
        R_des_palm_w = Matrix((p_w, f_w, t_w)).transposed()
        R_lh_w = R_des_palm_w @ R_palm_in_lh_inv
        lh = pb["mixamorig:LeftHand"]
        p = lh.parent
        base_w = (arm_obj.matrix_world @ p.matrix).to_3x3().normalized() @ (p.bone.matrix_local.inverted() @ lh.bone.matrix_local).to_3x3().normalized()
        lh.rotation_mode = 'QUATERNION'
        lh.rotation_quaternion = (base_w.inverted() @ R_lh_w).to_quaternion().normalized()
        bpy.context.view_layer.update()

    def pose_long_gun_two_handed(mode="aim", recoil=0.0, breath=0.0):
        """Poses de Rifle M4 / Escopeta Cano Duplo fieis as referencias:
        - 'idle': PRONTA (low-ready) duas maos na diagonal baixa (~35 deg), palma esquerda virada p/ cima sob guarda-mao
        - 'aim':  MIRANDO — coronha firmemente apoiada NA FRENTE do ombro direito (sem atravessar as costas!)
                  e mao esquerda SUPINADA (palma p/ cima!) segurando por baixo do guarda-mao / telha!
        """
        bpy.context.view_layer.update()
        if mode == "idle":
            set_q("mixamorig:RightShoulder", 2.0, 6.0, -4.0)
            set_q("mixamorig:LeftShoulder", 2.0, 14.0, 4.0)
            bpy.context.view_layer.update()
            sh_r = arm_obj.matrix_world @ pb["mixamorig:RightArm"].head
            des_fwd = Vector((0.40, -0.70, -0.59 + 0.015 * breath)).normalized()
            des_up = Vector((-0.18, -0.45, 0.87)).normalized()
            left_side = des_up.cross(des_fwd).normalized()  # aponta para o lado +X (esquerdo) da arma
            target_rh = Vector((sh_r.x + 0.02, sh_r.y - 0.21, sh_r.z - 0.34 + 0.008 * breath))
            solve_two_bone_ik_arm("Right", target_rh, Vector((-0.78, 0.45, -0.42)), Vector((0, 0, 1)), Vector((0.35, -0.65, 0.65)))
            align_right_hand_for_gun(des_fwd, des_up)
            rh_w = arm_obj.matrix_world @ pb["mixamorig:RightHand"].head
            # Mao esquerda por baixo do guarda-mao com palma SUPINADA para cima!
            target_lh = rh_w + des_fwd * 0.24 - des_up * 0.025 + left_side * 0.025
            des_palm = (des_up * 0.84 - left_side * 0.54).normalized()
            des_finger = (-left_side * 0.78 + des_fwd * 0.38 + des_up * 0.48).normalized()
            solve_two_bone_ik_arm("Left", target_lh, Vector((0.48, 0.28, -0.83)), l_palm_in_lf, des_palm)
            align_left_hand_palm(des_palm, des_finger)
        else:
            # MIRANDO: postura tatica com tronco levemente de lado (ombro esq. avancado alcanca o guarda-mao naturalmente!)
            # e mao direita posicionada para a soleira da coronha encostar NA FRENTE do ombro direito!
            set_q("mixamorig:RightShoulder", -2.0, 8.0 - 6.0 * recoil, 4.0)
            set_q("mixamorig:LeftShoulder", -2.0, 34.0, 8.0)
            bpy.context.view_layer.update()
            sh_r = arm_obj.matrix_world @ pb["mixamorig:RightArm"].head
            pitch_up = 0.14 * recoil + 0.007 * breath
            des_fwd = Vector((0.0, -math.cos(pitch_up), math.sin(pitch_up))).normalized()
            des_up = Vector((0.0, math.sin(pitch_up), math.cos(pitch_up))).normalized()
            left_side = Vector((1.0, 0.0, 0.0))  # +X em Blender e a esquerda da Miriam
            target_rh = Vector((
                sh_r.x + 0.015,
                sh_r.y - 0.285 + 0.036 * recoil,
                sh_r.z - 0.048 + 0.014 * recoil + 0.004 * breath,
            ))
            solve_two_bone_ik_arm("Right", target_rh, Vector((-0.56, 0.26, -0.78)), Vector((0, 0, 1)), Vector((0.20, -0.30, 0.93)))
            align_right_hand_for_gun(des_fwd, des_up)
            rh_w = arm_obj.matrix_world @ pb["mixamorig:RightHand"].head
            # Mao esquerda SUPINADA (palma virada para CIMA +Z!) com o punho deslocado +0.058m para +X (esquerda),
            # de modo que a PALMA (+0.045m) fique exatamente no centro X=0 embaixo do guarda-mao/telha e os dedos abracem PARA CIMA!
            target_lh = rh_w + des_fwd * 0.245 + des_up * 0.036 + left_side * 0.058
            des_palm = (des_up * 0.86 - left_side * 0.51).normalized()
            des_finger = (-left_side * 0.52 + des_up * 0.80 + des_fwd * 0.28).normalized()
            solve_two_bone_ik_arm("Left", target_lh, Vector((0.26, 0.14, -0.95)), l_palm_in_lf, des_palm)
            align_left_hand_palm(des_palm, des_finger)

    def pose_arms_relaxed(sway_r=0.0, sway_l=0.0, crouch=False):
        if not crouch:
            set_q("mixamorig:RightShoulder", 0.0, 0.0, -8.0)
            aim_bone_y_and_roll("mixamorig:RightArm", Vector((-0.14, 0.06 + sway_r, -0.985)), Vector((0, 0, 1)), Vector((0.35, -0.92, 0.0)))
            aim_bone_y_and_roll("mixamorig:RightForeArm", Vector((-0.10, -0.22 + sway_r, -0.97)), Vector((0, 0, 1)), Vector((0.75, -0.65, 0.0)))
            set_q("mixamorig:RightHand", 0.0, 0.0, -6.0)
            align_left_flashlight((-2.0, 2.0, 6.0), (0.28, -0.14 + sway_l, -0.95), (-0.28, -0.84 + sway_l, -0.46), (0.0, -0.92, -0.38))
        else:
            set_q("mixamorig:RightShoulder", 4.0, 2.0, -10.0)
            aim_bone_y_and_roll("mixamorig:RightArm", Vector((-0.12, 0.14 + sway_r, -0.98)), Vector((0, 0, 1)), Vector((0.35, -0.92, 0.0)))
            aim_bone_y_and_roll("mixamorig:RightForeArm", Vector((0.10, -0.84 + sway_r, -0.53)), Vector((0, 0, 1)), Vector((0.80, -0.55, 0.0)))
            set_q("mixamorig:RightHand", 0.0, 0.0, -6.0)
            align_left_flashlight((-2.0, 4.0, 4.0), (0.16, 0.08 + sway_l, -0.98), (-0.28, -0.88 + sway_l, -0.38), (0.0, -0.95, -0.30))

    all_verts_step = list(range(0, len(mesh_obj.data.vertices), 8))

    def ground_hips_all(target_z=0.01):
        bpy.context.view_layer.update()
        dg = bpy.context.evaluated_depsgraph_get()
        eo = mesh_obj.evaluated_get(dg)
        em = eo.to_mesh()
        emw = eo.matrix_world
        mz = min((emw @ em.vertices[i].co).z for i in all_verts_step)
        eo.to_mesh_clear()
        pb["mixamorig:Hips"].location.y += (target_z - mz) / arm_obj.scale.x
        bpy.context.view_layer.update()

    def create_fresh_action(name):
        old = bpy.data.actions.get(name)
        if old:
            bpy.data.actions.remove(old)
        act = bpy.data.actions.new(name=name)
        arm_obj.animation_data.action = act
        if hasattr(act, "slots"):
            slot = act.slots.new(id_type='OBJECT', name="Armature")
            arm_obj.animation_data.action_slot = slot
        return act

    def key_all(frame):
        pb["mixamorig:Hips"].keyframe_insert(data_path="location", frame=frame)
        for bname in KEY_BONES:
            b = pb[bname]
            b.rotation_mode = 'QUATERNION'
            b.keyframe_insert(data_path="rotation_quaternion", frame=frame)

    # 1. Idle_Female
    act_idle = create_fresh_action("Idle_Female")
    for f in range(0, 61, 5):
        t = 2.0 * math.pi * (f / 60.0)
        br = math.sin(t)
        reset_pose()
        set_q("mixamorig:Hips", 2.0, -4.5 + 0.6 * br, -2.0)
        set_q("mixamorig:Spine", -1.5 + 0.4 * br, 2.2, 1.6)
        set_q("mixamorig:Spine1", -1.0 + 0.8 * br, 2.2, 0.8)
        set_q("mixamorig:Spine2", 0.5 + 1.0 * br, 1.0, 0.0)
        set_q("mixamorig:Neck", 1.0 - 0.8 * br, -1.0, 0.0)
        set_q("mixamorig:Head", 1.5 - 0.6 * br, 1.5 * math.sin(t), 1.0 * math.cos(t))
        set_q("mixamorig:RightUpLeg", 2.0, 4.0, 0.5)
        set_q("mixamorig:RightLeg", 4.0, 0.0, 0.0)
        set_q("mixamorig:RightFoot", -6.0, 0.0, -1.0)
        set_q("mixamorig:LeftUpLeg", -7.0, -5.0, -1.5)
        set_q("mixamorig:LeftLeg", 13.0, 0.0, 0.0)
        set_q("mixamorig:LeftFoot", -6.0, 0.0, 1.5)
        pose_arms_relaxed(0.015 * br, -0.012 * br, False)
        ground_hips(0.0)
        key_all(f)

    # 2. Crouch_Idle (agachamento compacto natural igual referencia 'AGACHAR')
    act_crouch = create_fresh_action("Crouch_Idle")
    for f in range(0, 49, 6):
        t = 2.0 * math.pi * (f / 48.0)
        br = math.sin(t)
        reset_pose()
        set_q("mixamorig:Hips", 22.0 + 0.8 * br, -6.0, 0.0)
        set_q("mixamorig:Spine", 12.0 + 0.5 * br, 2.0, 0.0)
        set_q("mixamorig:Spine1", 10.0 + 0.8 * br, 2.0, 0.0)
        set_q("mixamorig:Spine2", 6.0 + 1.0 * br, 2.0, 0.0)
        set_q("mixamorig:Neck", -22.0 - 0.8 * br, 0.0, 0.0)
        set_q("mixamorig:Head", -22.0 - 0.8 * br, 1.5 * math.sin(t), 0.0)
        set_q("mixamorig:LeftUpLeg", -98.0 - 1.0 * br, -6.0, -3.5)
        set_q("mixamorig:LeftLeg", 112.0 + 1.5 * br, 0.0, 0.0)
        set_q("mixamorig:LeftFoot", -34.0 - 0.5 * br, 0.0, 2.5)
        set_q("mixamorig:RightUpLeg", -62.0 - 1.0 * br, 6.0, 3.5)
        set_q("mixamorig:RightLeg", 124.0 + 1.5 * br, 0.0, 0.0)
        set_q("mixamorig:RightFoot", -58.0 - 0.5 * br, 0.0, -2.5)
        pose_arms_relaxed(0.01 * br, -0.01 * br, True)
        ground_hips(0.0)
        key_all(f)

    # 3. Crouch_Walk (caminhada cautelosa agachada natural)
    act_cwalk = create_fresh_action("Crouch_Walk")
    for f in range(0, 37, 3):
        t = 2.0 * math.pi * (f / 36.0)
        s, c = math.sin(t), math.cos(t)
        bob = abs(s)
        reset_pose()
        set_q("mixamorig:Hips", 20.0 + 1.8 * bob, 1.5 * s, 1.2 * s)
        set_q("mixamorig:Spine", 11.0, -0.8 * s, -0.6 * s)
        set_q("mixamorig:Spine1", 8.0, -0.5 * s, -0.4 * s)
        set_q("mixamorig:Spine2", 5.0, -0.2 * s, 0.0)
        set_q("mixamorig:Neck", -20.0, 0.0, 0.0)
        set_q("mixamorig:Head", -18.0, 0.0, 0.0)
        l_lift, r_lift = max(0.0, s), max(0.0, -s)
        set_q("mixamorig:LeftUpLeg", -70.0 - 24.0 * c - 14.0 * l_lift, -6.0, -3.5)
        set_q("mixamorig:LeftLeg", 92.0 + 18.0 * c + 20.0 * l_lift, 0.0, 0.0)
        set_q("mixamorig:LeftFoot", -36.0 + 10.0 * c - 8.0 * l_lift, 0.0, 2.5)
        set_q("mixamorig:RightUpLeg", -70.0 + 24.0 * c - 14.0 * r_lift, 6.0, 3.5)
        set_q("mixamorig:RightLeg", 92.0 - 18.0 * c + 20.0 * r_lift, 0.0, 0.0)
        set_q("mixamorig:RightFoot", -36.0 - 10.0 * c - 8.0 * r_lift, 0.0, -2.5)
        pose_arms_relaxed(0.14 * c, -0.10 * c, True)
        ground_hips(0.0)
        key_all(f)

    # 4. Aim_Idle (Harries duas maos: lanterna colada sob o punho da pistola!)
    act_aim = create_fresh_action("Aim_Idle")
    for f in range(0, 49, 6):
        t = 2.0 * math.pi * (f / 48.0)
        br = math.sin(t)
        reset_pose()
        set_q("mixamorig:Hips", 4.0, -14.0, 0.0)
        set_q("mixamorig:Spine", 1.5 + 0.3 * br, 5.0, 0.0)
        set_q("mixamorig:Spine1", 2.0 + 0.5 * br, 5.0, 0.0)
        set_q("mixamorig:Spine2", 1.5 + 0.6 * br, 4.0, 0.0)
        set_q("mixamorig:Neck", -2.0 - 0.5 * br, -1.0, 0.0)
        set_q("mixamorig:Head", -1.5 - 0.5 * br, 1.0, 0.0)
        set_q("mixamorig:LeftUpLeg", -16.0, -5.0, -2.0)
        set_q("mixamorig:LeftLeg", 22.0, 0.0, 0.0)
        set_q("mixamorig:LeftFoot", -8.0, 0.0, 2.0)
        set_q("mixamorig:RightUpLeg", 12.0, 8.0, 2.5)
        set_q("mixamorig:RightLeg", 12.0, 0.0, 0.0)
        set_q("mixamorig:RightFoot", -20.0, 0.0, -2.0)
        pose_harries_close_aim(0.6 * br, 0.0, 0.0, br)
        ground_hips(0.0)
        key_all(f)

    # 5. Shoot_Recoil
    act_recoil = create_fresh_action("Shoot_Recoil")
    for f, pk, ek, sk, spk in [(0,0,0,0,0), (2,17.0,11.0,7.5,-4.0), (5,5.5,4.0,2.2,-1.4), (8,-1.0,0,0,0.4), (12,0,0,0,0)]:
        reset_pose()
        set_q("mixamorig:Hips", 4.0, -14.0, 0.0)
        set_q("mixamorig:Spine", 1.5 + spk * 0.3, 5.0, 0.0)
        set_q("mixamorig:Spine1", 2.0 + spk * 0.4, 5.0, 0.0)
        set_q("mixamorig:Spine2", 1.5 + spk * 0.6, 4.0 - sk * 0.35, 0.0)
        set_q("mixamorig:Neck", -2.0 - spk * 0.5, -1.0, 0.0)
        set_q("mixamorig:Head", -1.5 - spk * 0.5, 1.0, 0.0)
        set_q("mixamorig:LeftUpLeg", -16.0, -5.0, -2.0)
        set_q("mixamorig:LeftLeg", 22.0, 0.0, 0.0)
        set_q("mixamorig:LeftFoot", -8.0, 0.0, 2.0)
        set_q("mixamorig:RightUpLeg", 12.0, 8.0, 2.5)
        set_q("mixamorig:RightLeg", 12.0, 0.0, 0.0)
        set_q("mixamorig:RightFoot", -20.0, 0.0, -2.0)
        pose_harries_close_aim(pk, ek, sk, 0.0)
        ground_hips(0.0)
        key_all(f)

    # 6. Reload_Pistol
    act_reload = create_fresh_action("Reload_Pistol")
    for f, r_tilt, l_off in [
        (0, 0.0, None),
        (6, 1.0, Vector((0.14, 0.12, -0.26))),
        (13, 1.0, Vector((0.02, 0.02, -0.08))),
        (18, 0.8, Vector((0.01, -0.02, 0.03))),
        (24, 0.0, None),
    ]:
        reset_pose()
        set_q("mixamorig:Hips", 4.0, -14.0, 0.0)
        set_q("mixamorig:Spine", 2.0 + 3.0 * r_tilt, 5.0, 0.0)
        set_q("mixamorig:Spine1", 2.0 + 3.0 * r_tilt, 5.0, 0.0)
        set_q("mixamorig:Spine2", 1.5 + 2.0 * r_tilt, 4.0, 0.0)
        set_q("mixamorig:Neck", -2.0 + 8.0 * r_tilt, -1.0, 0.0)
        set_q("mixamorig:Head", -1.5 + 10.0 * r_tilt, 2.0 * r_tilt, 0.0)
        set_q("mixamorig:LeftUpLeg", -16.0, -5.0, -2.0)
        set_q("mixamorig:LeftLeg", 22.0, 0.0, 0.0)
        set_q("mixamorig:LeftFoot", -8.0, 0.0, 2.0)
        set_q("mixamorig:RightUpLeg", 12.0, 8.0, 2.5)
        set_q("mixamorig:RightLeg", 12.0, 0.0, 0.0)
        set_q("mixamorig:RightFoot", -20.0, 0.0, -2.0)
        if r_tilt <= 0.01:
            pose_harries_close_aim()
        else:
            set_q("mixamorig:RightShoulder", 0.0, 12.0, 6.0)
            set_q("mixamorig:RightArm", 58.0, 24.0, 24.0)
            set_q("mixamorig:RightForeArm", 48.0, 32.0, 32.0)
            set_q("mixamorig:RightHand", -12.0, 10.0, -10.0)
            bpy.context.view_layer.update()
            rh_w = arm_obj.matrix_world @ pb["mixamorig:RightHand"].head
            set_q("mixamorig:LeftShoulder", -2.0, 12.0, 4.0)
            bpy.context.view_layer.update()
            solve_two_bone_ik_arm("Left", rh_w + l_off, Vector((0.55, -0.10, -0.82)), fl_beam_in_lf, Vector((0.0, -1.0, -0.15)))
            set_q("mixamorig:LeftHand", 0.0, 0.0, 0.0)
        ground_hips(0.0)
        key_all(f)

    # 7. Hit_Bite (reacao a mordida do zumbi)
    act_bite = create_fresh_action("Hit_Bite")
    for f, rb, hp, hsb, ht, rcl, lsh in [
        (0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0),
        (4, 1.0, 0.2, -24.0, 18.0, 0.4, 0.9),
        (11, 0.8, 0.9, 12.0, -8.0, 1.0, 0.5),
        (18, 0.4, 0.5, 6.0, -4.0, 0.6, 0.2),
        (24, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0),
    ]:
        reset_pose()
        set_q("mixamorig:Hips", 6.0 * hp - 6.0 * rb, -12.0 * rb, 6.0 * rb)
        set_q("mixamorig:Spine", -12.0 * rb + 18.0 * hp, 6.0 * rb, -4.0 * rb)
        set_q("mixamorig:Spine1", -10.0 * rb + 14.0 * hp, 8.0 * rb, -3.0 * rb)
        set_q("mixamorig:Spine2", -6.0 * rb + 10.0 * hp, 8.0 * rb, 0.0)
        set_q("mixamorig:Neck", hsb * 0.4, ht * 0.4, -8.0 * rb)
        set_q("mixamorig:Head", hsb * 0.6, ht * 0.6, -6.0 * rb)
        set_q("mixamorig:LeftUpLeg", -18.0 - 16.0 * hp, -6.0, -3.0)
        set_q("mixamorig:LeftLeg", 28.0 + 22.0 * hp, 0.0, 0.0)
        set_q("mixamorig:LeftFoot", -10.0 - 6.0 * hp, 0.0, 2.0)
        set_q("mixamorig:RightUpLeg", 12.0 - 10.0 * hp, 6.0, 3.0)
        set_q("mixamorig:RightLeg", 16.0 + 24.0 * hp, 0.0, 0.0)
        set_q("mixamorig:RightFoot", -24.0 - 12.0 * hp, 0.0, -2.0)
        set_q("mixamorig:RightShoulder", 4.0 * rcl, 14.0 * rcl, -4.0)
        aim_bone_y_and_roll("mixamorig:RightArm", Vector((-0.20 + 0.15 * rcl, -0.35 - 0.30 * rcl, -0.90 + 0.35 * rcl)), Vector((0, 0, 1)), Vector((0.4, -0.9, 0.0)))
        aim_bone_y_and_roll("mixamorig:RightForeArm", Vector((0.78 * rcl - 0.1 * (1 - rcl), -0.45, 0.45 * rcl - 0.85 * (1 - rcl))), Vector((0, 0, 1)), Vector((0.5, -0.7, 0.4)))
        set_q("mixamorig:LeftShoulder", -6.0 * lsh, 18.0 * lsh, 8.0 * lsh)
        aim_bone_y_and_roll("mixamorig:LeftArm", Vector((0.25, -0.20 - 0.72 * lsh, -0.92 + 0.72 * lsh)), Vector((0, 0, 1)), Vector((-0.5, -0.8, 0.0)))
        aim_bone_y_and_roll("mixamorig:LeftForeArm", Vector((-0.15, -0.85 - 0.12 * lsh, -0.45 + 0.55 * lsh)), fl_beam_in_lf, Vector((0.0, -1.0, 0.0)))
        ground_hips(0.0)
        key_all(f)

    # 8. Death_Fall (cai de joelhos e deita 100% plana de lado/brucos no piso — sem flutuar!)
    # Usa composicao Quaternion(X, +pitch) @ Quaternion(Y, roll_spine) igual ao Zombie_Death!
    act_death = create_fresh_action("Death_Fall")
    for f, hp, hroll, sf, lt, lk, rt, rk, full_ground in [
        (0, 4.0, 0.0, 2.0, -12.0, 18.0, 6.0, 14.0, False),
        (10, 16.0, -4.0, 26.0, -48.0, 74.0, -34.0, 68.0, False),
        (22, 32.0, -10.0, 32.0, -86.0, 124.0, -76.0, 126.0, True),
        (34, 72.0, -18.0, 14.0, -34.0, 52.0, -18.0, 34.0, True),
        (42, 89.0, -24.0, 4.0, -12.0, 22.0, -4.0, 10.0, True),
    ]:
        reset_pose()
        q_pitch = Quaternion((1.0, 0.0, 0.0), math.radians(hp))
        q_roll = Quaternion((0.0, 1.0, 0.0), math.radians(hroll))
        pb["mixamorig:Hips"].rotation_mode = 'QUATERNION'
        pb["mixamorig:Hips"].rotation_quaternion = (q_pitch @ q_roll).normalized()
        set_q("mixamorig:Spine", sf * 0.45, 0.0, 0.0)
        set_q("mixamorig:Spine1", sf * 0.35, 0.0, 0.0)
        set_q("mixamorig:Spine2", sf * 0.25, 0.0, 0.0)
        set_q("mixamorig:Neck", -sf * 0.25 if f < 30 else 4.0, 12.0 * (f / 42.0), 0.0)
        set_q("mixamorig:Head", -sf * 0.20 if f < 30 else 6.0, 24.0 * (f / 42.0), 0.0)
        set_q("mixamorig:LeftUpLeg", lt, -6.0, -4.0)
        set_q("mixamorig:LeftLeg", lk, 0.0, 0.0)
        set_q("mixamorig:LeftFoot", -min(36.0, lk * 0.35), 0.0, 0.0)
        set_q("mixamorig:RightUpLeg", rt, 6.0, 4.0)
        set_q("mixamorig:RightLeg", rk, 0.0, 0.0)
        set_q("mixamorig:RightFoot", -min(36.0, rk * 0.35), 0.0, 0.0)
        if f <= 22:
            set_q("mixamorig:RightShoulder", 4.0, 10.0, -6.0)
            set_q("mixamorig:RightArm", 35.0, 20.0, 52.0)
            set_q("mixamorig:RightForeArm", 65.0, 20.0, 35.0)
            set_q("mixamorig:LeftShoulder", 4.0, -10.0, 6.0)
            set_q("mixamorig:LeftArm", 45.0, -15.0, -52.0)
            set_q("mixamorig:LeftForeArm", 55.0, -15.0, -25.0)
        else:
            # Bracos abertos e caidos horizontalmente ao lado do tronco (nao levantam o corpo do chao!)
            set_q("mixamorig:RightShoulder", 0.0, 4.0, -6.0)
            set_q("mixamorig:RightArm", -10.0, 18.0, 36.0)
            set_q("mixamorig:RightForeArm", 6.0, 12.0, 18.0)
            set_q("mixamorig:LeftShoulder", 0.0, -4.0, 6.0)
            set_q("mixamorig:LeftArm", -8.0, -22.0, -44.0)
            set_q("mixamorig:LeftForeArm", 8.0, -14.0, -24.0)
        if full_ground:
            ground_hips_all(0.01)
        else:
            ground_hips(0.0)
        if f == 42:
            bpy.context.view_layer.update()
            head_z = (arm_obj.matrix_world @ pb["mixamorig:Head"].head).z
            print(f"  Death_Fall final frame 42: head_z={head_z:.3f}m")
        key_all(f)

    # 9. LongGun_Idle (PRONTA / Low-Ready com Rifle M4 ou Escopeta Cano Duplo — Previews 3 e 4!)
    act_lg_idle = create_fresh_action("LongGun_Idle")
    for f in range(0, 49, 6):
        t = 2.0 * math.pi * (f / 48.0)
        br = math.sin(t)
        reset_pose()
        set_q("mixamorig:Hips", 3.0, -8.0, -1.5)
        set_q("mixamorig:Spine", -1.0 + 0.4 * br, 3.0, 1.0)
        set_q("mixamorig:Spine1", 0.0 + 0.6 * br, 3.0, 0.5)
        set_q("mixamorig:Spine2", 1.0 + 0.8 * br, 2.0, 0.0)
        set_q("mixamorig:Neck", 0.5 - 0.6 * br, -1.0, 0.0)
        set_q("mixamorig:Head", 1.5 - 0.5 * br, 1.0 * math.sin(t), 0.0)
        set_q("mixamorig:LeftUpLeg", -12.0, -5.0, -2.0)
        set_q("mixamorig:LeftLeg", 16.0, 0.0, 0.0)
        set_q("mixamorig:LeftFoot", -4.0, 0.0, 1.5)
        set_q("mixamorig:RightUpLeg", 8.0, 6.0, 2.0)
        set_q("mixamorig:RightLeg", 10.0, 0.0, 0.0)
        set_q("mixamorig:RightFoot", -16.0, 0.0, -1.5)
        pose_long_gun_two_handed("idle", 0.0, br)
        ground_hips(0.0)
        key_all(f)

    # 10. LongGun_Aim (MIRANDO com coronha no ombro direito + mao esquerda no guarda-mao — Previews 3 e 4!)
    act_lg_aim = create_fresh_action("LongGun_Aim")
    for f in range(0, 49, 6):
        t = 2.0 * math.pi * (f / 48.0)
        br = math.sin(t)
        reset_pose()
        set_q("mixamorig:Hips", 5.0, -32.0, 0.0)
        set_q("mixamorig:Spine", 2.0 + 0.3 * br, 6.0, 0.0)
        set_q("mixamorig:Spine1", 2.5 + 0.4 * br, 5.0, 0.0)
        set_q("mixamorig:Spine2", 2.0 + 0.5 * br, 4.0, 0.0)
        set_q("mixamorig:Neck", -3.0 - 0.4 * br, 8.0, -4.0)
        set_q("mixamorig:Head", 2.0 - 0.3 * br, 9.0, -6.0)
        set_q("mixamorig:LeftUpLeg", -18.0, -6.0, -2.5)
        set_q("mixamorig:LeftLeg", 26.0, 0.0, 0.0)
        set_q("mixamorig:LeftFoot", -8.0, 0.0, 2.0)
        set_q("mixamorig:RightUpLeg", 14.0, 10.0, 3.0)
        set_q("mixamorig:RightLeg", 14.0, 0.0, 0.0)
        set_q("mixamorig:RightFoot", -22.0, 0.0, -2.0)
        pose_long_gun_two_handed("aim", 0.0, br)
        ground_hips(0.0)
        if f == 0:
            sh_r = arm_obj.matrix_world @ pb["mixamorig:RightArm"].head
            rh_w = arm_obj.matrix_world @ pb["mixamorig:RightHand"].head
            lh_w = arm_obj.matrix_world @ pb["mixamorig:LeftHand"].head
            rh_mat = (arm_obj.matrix_world @ pb["mixamorig:RightHand"].matrix).to_3x3().normalized()
            lh_mat = (arm_obj.matrix_world @ pb["mixamorig:LeftHand"].matrix).to_3x3().normalized()
            gfwd = (rh_mat @ Vector((0.01895, 0.99705, 0.07432))).normalized()
            lpalm_w = (lh_mat @ l_palm_in_lh).normalized()
            stock_back = rh_w - gfwd * 0.275
            print(f"  LongGun_Aim sanity: rh->lh={(lh_w - rh_w).length:.3f}m, gun_fwd=({gfwd.x:.2f},{gfwd.y:.2f},{gfwd.z:.2f}), lh_palm_w=({lpalm_w.x:.2f},{lpalm_w.y:.2f},{lpalm_w.z:.2f}), stock_ahead_of_shoulder={(sh_r.y - stock_back.y):.3f}m")
        key_all(f)

    # 11. LongGun_Recoil (Coice pesado de Rifle / Escopeta contra o ombro!)
    act_lg_recoil = create_fresh_action("LongGun_Recoil")
    for f, rec, spk in [(0, 0.0, 0.0), (2, 1.0, -5.0), (6, 0.35, -1.8), (12, 0.0, 0.0)]:
        reset_pose()
        set_q("mixamorig:Hips", 5.0, -32.0, 0.0)
        set_q("mixamorig:Spine", 2.0 + spk * 0.3, 6.0, 0.0)
        set_q("mixamorig:Spine1", 2.5 + spk * 0.4, 5.0, 0.0)
        set_q("mixamorig:Spine2", 2.0 + spk * 0.6, 4.0 - 4.0 * rec, 0.0)
        set_q("mixamorig:Neck", -3.0 - spk * 0.4, 8.0, -4.0)
        set_q("mixamorig:Head", 2.0 - spk * 0.3, 9.0, -6.0)
        set_q("mixamorig:LeftUpLeg", -18.0, -6.0, -2.5)
        set_q("mixamorig:LeftLeg", 26.0, 0.0, 0.0)
        set_q("mixamorig:LeftFoot", -8.0, 0.0, 2.0)
        set_q("mixamorig:RightUpLeg", 14.0, 10.0, 3.0)
        set_q("mixamorig:RightLeg", 14.0, 0.0, 0.0)
        set_q("mixamorig:RightFoot", -22.0, 0.0, -2.0)
        pose_long_gun_two_handed("aim", rec, 0.0)
        ground_hips(0.0)
        key_all(f)

    # 12. Grab_Struggle (Miriam resistindo ao agarrao do zumbi com os dois bracos contra o peito dele — Preview 5!)
    act_struggle = create_fresh_action("Grab_Struggle")
    for f in range(0, 25, 3):
        t = 2.0 * math.pi * (f / 24.0)
        st = math.sin(t)
        ct = math.cos(t)
        reset_pose()
        set_q("mixamorig:Hips", -6.0 + 2.0 * ct, 6.0 * st, 3.0 * st)
        set_q("mixamorig:Spine", -7.0 + 2.5 * ct, -3.0 * st, -2.0 * st)
        set_q("mixamorig:Spine1", -5.0 + 2.0 * ct, -3.0 * st, 0.0)
        set_q("mixamorig:Spine2", -3.0 + 2.0 * ct, -2.0 * st, 0.0)
        set_q("mixamorig:Neck", 6.0, -8.0 * st, -4.0 * ct)
        set_q("mixamorig:Head", 8.0, -10.0 * st, -5.0 * ct)
        set_q("mixamorig:LeftUpLeg", -22.0, -6.0, -3.0)
        set_q("mixamorig:LeftLeg", 32.0, 0.0, 0.0)
        set_q("mixamorig:LeftFoot", -10.0, 0.0, 2.0)
        set_q("mixamorig:RightUpLeg", 16.0, 8.0, 3.0)
        set_q("mixamorig:RightLeg", 18.0, 0.0, 0.0)
        set_q("mixamorig:RightFoot", -26.0, 0.0, -2.0)
        set_q("mixamorig:RightShoulder", -4.0, 14.0, 4.0)
        set_q("mixamorig:LeftShoulder", -4.0, 14.0, -4.0)
        bpy.context.view_layer.update()
        sh_r = arm_obj.matrix_world @ pb["mixamorig:RightArm"].head
        sh_l = arm_obj.matrix_world @ pb["mixamorig:LeftArm"].head
        # Ambas as maos empurrando contra o peito do zumbi a ~32 cm a frente!
        solve_two_bone_ik_arm("Right", Vector((sh_r.x + 0.04, sh_r.y - 0.34 - 0.04 * st, sh_r.z - 0.06 + 0.02 * ct)), Vector((-0.72, 0.25, -0.65)), Vector((0, 0, 1)), Vector((0.3, -0.4, 0.85)))
        solve_two_bone_ik_arm("Left",  Vector((sh_l.x - 0.04, sh_l.y - 0.34 + 0.04 * st, sh_l.z - 0.06 - 0.02 * ct)), Vector(( 0.72, 0.25, -0.65)), Vector((0, 0, 1)), Vector((-0.3, -0.4, 0.85)))
        set_q("mixamorig:RightHand", -22.0, 0.0, 0.0)
        set_q("mixamorig:LeftHand",  -22.0, 0.0, 0.0)
        ground_hips(0.0)
        key_all(f)

    # 13. Shove_Push (Empurrao explosivo com as duas maos para afastar o zumbi — Preview 5!)
    act_shove = create_fresh_action("Shove_Push")
    for f, reach, lean in [(0, 0.28, -8.0), (4, 0.24, -10.0), (8, 0.56, 14.0), (13, 0.44, 6.0), (18, 0.30, 0.0)]:
        reset_pose()
        set_q("mixamorig:Hips", lean * 0.4, -6.0, 0.0)
        set_q("mixamorig:Spine", lean * 0.5, 3.0, 0.0)
        set_q("mixamorig:Spine1", lean * 0.4, 3.0, 0.0)
        set_q("mixamorig:Spine2", lean * 0.3, 2.0, 0.0)
        set_q("mixamorig:Neck", -lean * 0.4, 0.0, 0.0)
        set_q("mixamorig:Head", -lean * 0.3, 0.0, 0.0)
        set_q("mixamorig:LeftUpLeg", -26.0, -5.0, -2.5)
        set_q("mixamorig:LeftLeg", 36.0, 0.0, 0.0)
        set_q("mixamorig:LeftFoot", -10.0, 0.0, 2.0)
        set_q("mixamorig:RightUpLeg", 18.0, 8.0, 2.5)
        set_q("mixamorig:RightLeg", 16.0, 0.0, 0.0)
        set_q("mixamorig:RightFoot", -26.0, 0.0, -2.0)
        set_q("mixamorig:RightShoulder", -2.0, 20.0, 4.0)
        set_q("mixamorig:LeftShoulder", -2.0, 20.0, -4.0)
        bpy.context.view_layer.update()
        sh_r = arm_obj.matrix_world @ pb["mixamorig:RightArm"].head
        sh_l = arm_obj.matrix_world @ pb["mixamorig:LeftArm"].head
        solve_two_bone_ik_arm("Right", Vector((sh_r.x + 0.05, sh_r.y - reach, sh_r.z - 0.05)), Vector((-0.70, 0.25, -0.66)), Vector((0, 0, 1)), Vector((0.3, -0.4, 0.85)))
        solve_two_bone_ik_arm("Left",  Vector((sh_l.x - 0.05, sh_l.y - reach, sh_l.z - 0.05)), Vector(( 0.70, 0.25, -0.66)), Vector((0, 0, 1)), Vector((-0.3, -0.4, 0.85)))
        set_q("mixamorig:RightHand", -32.0, 0.0, 0.0)
        set_q("mixamorig:LeftHand",  -32.0, 0.0, 0.0)
        ground_hips(0.0)
        key_all(f)

    # 14 & 15. Aim_Turn_Left & Aim_Turn_Right (passos curtos de pivo mirando — zero deslize no chao, igual referencias!)
    def build_aim_turn_action(name, turn_sign):
        # turn_sign = +1.0 (girando esquerda / CCW) | -1.0 (girando direita / CW)
        act = create_fresh_action(name)
        for f in range(0, 25, 2):
            t = 2.0 * math.pi * (f / 24.0)
            s = math.sin(t)
            # Fase 1 (0..PI): pe lider levanta e abre passo curto; Fase 2 (PI..2PI): pe de apoio acompanha!
            l_lift = max(0.0, s) if turn_sign > 0.0 else max(0.0, -s)
            r_lift = max(0.0, -s) if turn_sign > 0.0 else max(0.0, s)
            step_phase = math.cos(t) * turn_sign
            bob = abs(s)
            reset_pose()
            # Tronco estavel em postura de tiro, com leve transferencia de peso a cada passo
            set_q("mixamorig:Hips", 5.5 + 1.4 * bob, -15.0 + 3.5 * step_phase, 1.8 * step_phase)
            set_q("mixamorig:Spine", 2.0, 5.0 - 1.5 * step_phase, -0.8 * step_phase)
            set_q("mixamorig:Spine1", 2.0, 5.0 - 1.2 * step_phase, -0.5 * step_phase)
            set_q("mixamorig:Spine2", 1.5, 5.0 - 0.8 * step_phase, 0.0)
            set_q("mixamorig:Neck", -2.5, 0.0, 0.0)
            set_q("mixamorig:Head", 0.5, 1.0, 0.0)
            # Perna esquerda: levanta joelho ao dar passo + abre ligeiramente para fora (nunca cruza!)
            set_q(
                "mixamorig:LeftUpLeg",
                -18.0 - 20.0 * l_lift - 7.0 * step_phase,
                -8.0 - 7.0 * l_lift,
                -4.5 - 6.5 * l_lift,
            )
            set_q("mixamorig:LeftLeg", 24.0 + 34.0 * l_lift, 0.0, 0.0)
            set_q("mixamorig:LeftFoot", -8.0 - 12.0 * l_lift, 0.0, 2.5)
            # Perna direita: passo alternado de acompanhamento mantendo base aberta e estavel
            set_q(
                "mixamorig:RightUpLeg",
                10.0 - 22.0 * r_lift + 7.0 * step_phase,
                8.0 + 7.0 * r_lift,
                4.5 + 6.5 * r_lift,
            )
            set_q("mixamorig:RightLeg", 14.0 + 34.0 * r_lift, 0.0, 0.0)
            set_q("mixamorig:RightFoot", -18.0 - 10.0 * r_lift, 0.0, -2.5)
            pose_harries_close_aim(0.0, 0.0, 0.0, 0.0)
            ground_hips(0.0)
            key_all(f)
        return act

    act_turn_l = build_aim_turn_action("Aim_Turn_Left", +1.0)
    act_turn_r = build_aim_turn_action("Aim_Turn_Right", -1.0)

    def get_bone_world_yaw(bname):
        m = (arm_obj.matrix_world @ pb[bname].matrix).to_3x3().normalized()
        fwd = m.col[2]  # +Z local Mixamo aponta para -Y Blender (frente)
        return math.atan2(fwd.x, -fwd.y)

    def rotate_bone_world_z(bname, ang_rad):
        b = pb[bname]
        p = b.parent
        R_delta = Matrix.Rotation(ang_rad, 3, 'Z')
        R_cur_w = (arm_obj.matrix_world @ b.matrix).to_3x3().normalized()
        R_new_w = R_delta @ R_cur_w
        if p:
            base_w = (arm_obj.matrix_world @ p.matrix).to_3x3().normalized() @ (p.bone.matrix_local.inverted() @ b.bone.matrix_local).to_3x3().normalized()
        else:
            base_w = arm_obj.matrix_world.to_3x3().normalized() @ b.bone.matrix_local.to_3x3().normalized()
        b.rotation_mode = 'QUATERNION'
        b.rotation_quaternion = (base_w.inverted() @ R_new_w).to_quaternion().normalized()
        bpy.context.view_layer.update()

    # 16 & 17. Walk_Female & Run_Female (refinados da base Mixamo — ZERO balanco yaw lateral do corpo!)
    def bake_mocap(src_name, dst_name, n_frames, outward_deg, is_run):
        src_act = bpy.data.actions[src_name]
        f0, f1 = src_act.frame_range
        arm_obj.animation_data.action = src_act
        if hasattr(src_act, "slots") and len(src_act.slots) > 0:
            arm_obj.animation_data.action_slot = src_act.slots[0]
        snaps = []
        for i in range(n_frames + 1):
            frac = 0.0 if i == n_frames else (i / float(n_frames))
            sf = f0 + frac * (f1 - f0)
            bpy.context.scene.frame_set(int(sf), subframe=sf - int(sf))
            bpy.context.view_layer.update()
            snap = {"hips_loc": pb["mixamorig:Hips"].location.copy()}
            for bn in KEY_BONES:
                snap[bn] = pb[bn].rotation_quaternion.copy()
            snaps.append(snap)

        baked = []
        min_all_z = 99.0
        spine2_yaws = []
        for snap in snaps:
            reset_pose()
            pb["mixamorig:Hips"].location = Vector((0.0, snap["hips_loc"].y, 0.0))
            for bn in KEY_BONES:
                pb[bn].rotation_quaternion = snap[bn].copy()
            bpy.context.view_layer.update()
            lf_y = (arm_obj.matrix_world @ pb["mixamorig:LeftFoot"].head).y
            rf_y = (arm_obj.matrix_world @ pb["mixamorig:RightFoot"].head).y
            ss = max(-1.0, min(1.0, (rf_y - lf_y) / 0.35))
            mul_q("mixamorig:LeftUpLeg", 0.0, 0.0, -outward_deg)
            mul_q("mixamorig:RightUpLeg", 0.0, 0.0, +outward_deg)
            if not is_run:
                # Estabiliza 100% o tronco e quadril na caminhada (elimina giro direita/esquerda do corpo!)
                hips_yaw = get_bone_world_yaw("mixamorig:Hips")
                rotate_bone_world_z("mixamorig:Hips", -hips_yaw * 0.78)
                sp2_yaw = get_bone_world_yaw("mixamorig:Spine2")
                rotate_bone_world_z("mixamorig:Spine",  -sp2_yaw * 0.45)
                rotate_bone_world_z("mixamorig:Spine1", -sp2_yaw * 0.35)
                rotate_bone_world_z("mixamorig:Spine2", -sp2_yaw * 0.16)
                head_yaw = get_bone_world_yaw("mixamorig:Head")
                rotate_bone_world_z("mixamorig:Neck", -head_yaw * 0.45)
                rotate_bone_world_z("mixamorig:Head", -head_yaw * 0.50)
                spine2_yaws.append(math.degrees(get_bone_world_yaw("mixamorig:Spine2")))
                align_left_flashlight((-2.0, 3.0, 5.0), (0.30, -0.18 - 0.06 * ss, -0.94), (-0.28, -0.84 - 0.05 * ss, -0.46), (0.0, -0.93, -0.36))
            else:
                # Na corrida tambem reduz torcao excessiva do peito mantendo dinamismo natural
                sp2_yaw = get_bone_world_yaw("mixamorig:Spine2")
                rotate_bone_world_z("mixamorig:Spine",  -sp2_yaw * 0.35)
                rotate_bone_world_z("mixamorig:Spine1", -sp2_yaw * 0.25)
                mul_q("mixamorig:Spine", 2.5, 0.0, 0.0)
                mul_q("mixamorig:Spine1", 1.5, 0.0, 0.0)
                mul_q("mixamorig:Neck", -2.5, 0.0, 0.0)
                mul_q("mixamorig:Head", -2.0, 0.0, 0.0)
                align_left_flashlight((-3.0, 5.0, 4.0), (0.34, -0.26 - 0.12 * ss, -0.90), (-0.34, -0.86 - 0.08 * ss, -0.36), (0.0, -0.95, -0.30))
            bpy.context.view_layer.update()
            min_all_z = min(min_all_z, get_min_sole_z())
            baked.append({
                "hips_loc": pb["mixamorig:Hips"].location.copy(),
                **{bn: pb[bn].rotation_quaternion.copy() for bn in KEY_BONES},
            })

        if spine2_yaws:
            print(f"  {dst_name} Spine2 yaw=[{min(spine2_yaws):.2f}, {max(spine2_yaws):.2f}] deg (span={max(spine2_yaws)-min(spine2_yaws):.2f})")

        dst_act = create_fresh_action(dst_name)
        dz_shift = -min_all_z / arm_obj.scale.x
        for i, bpose in enumerate(baked):
            pb["mixamorig:Hips"].location = bpose["hips_loc"].copy()
            pb["mixamorig:Hips"].location.y += dz_shift
            for bn in KEY_BONES:
                pb[bn].rotation_mode = 'QUATERNION'
                pb[bn].rotation_quaternion = bpose[bn]
            key_all(i)
        return dst_act

    act_walk = bake_mocap("Walking", "Walk_Female", 24, 1.0, False)
    act_run = bake_mocap("Running", "Run_Female", 16, 2.8, True)

    for tr in list(arm_obj.animation_data.nla_tracks):
        arm_obj.animation_data.nla_tracks.remove(tr)
    for raw_name in ["Walking", "Running"]:
        ra = bpy.data.actions.get(raw_name)
        if ra:
            bpy.data.actions.remove(ra)

    for name, act in [
        ("Idle_Female", act_idle),
        ("Walk_Female", act_walk),
        ("Run_Female", act_run),
        ("Crouch_Idle", act_crouch),
        ("Crouch_Walk", act_cwalk),
        ("Aim_Idle", act_aim),
        ("Shoot_Recoil", act_recoil),
        ("Reload_Pistol", act_reload),
        ("Hit_Bite", act_bite),
        ("Death_Fall", act_death),
        ("LongGun_Idle", act_lg_idle),
        ("LongGun_Aim", act_lg_aim),
        ("LongGun_Recoil", act_lg_recoil),
        ("Grab_Struggle", act_struggle),
        ("Shove_Push", act_shove),
        ("Aim_Turn_Left", act_turn_l),
        ("Aim_Turn_Right", act_turn_r),
    ]:
        tr = arm_obj.animation_data.nla_tracks.new()
        tr.name = name
        tr.mute = False
        st = tr.strips.new(name, 0, act)
        if hasattr(st, "action_slot") and hasattr(act, "slots") and len(act.slots) > 0:
            st.action_slot = act.slots[0]

    reset_pose()
    arm_obj.animation_data.action = None


def main():
    src_path, dst_path = parse_args()
    print(f"[rebuild_hands_blender] Lendo {src_path}")

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(src_path))

    arm_obj = next((o for o in bpy.data.objects if o.type == "ARMATURE"), None)
    mesh_obj = next((o for o in bpy.data.objects if o.type == "MESH"), None)
    if not arm_obj or not mesh_obj:
        raise RuntimeError("Armature ou Mesh nao encontrados no GLB.")

    mesh = mesh_obj.data
    bpy.context.view_layer.objects.active = mesh_obj
    mesh_obj.select_set(True)

    vg_r = mesh_obj.vertex_groups.get("mixamorig:RightHand")
    vg_l = mesh_obj.vertex_groups.get("mixamorig:LeftHand")
    if not vg_r or not vg_l:
        raise RuntimeError("Vertex groups mixamorig:RightHand / LeftHand nao encontrados.")

    bm = bmesh.new()
    bm.from_mesh(mesh)
    uv_layer = bm.loops.layers.uv.active
    deform_layer = bm.verts.layers.deform.active

    mw = mesh_obj.matrix_world.copy()
    mw_inv = mw.inverted()

    skin_uvs = []
    to_delete = []
    for v in bm.verts:
        wco = bl_to_gltf(mw @ v.co)
        ax = abs(wco.x)
        dvert = v[deform_layer]
        is_hand = (vg_r.index in dvert and dvert[vg_r.index] > 0.05) or (vg_l.index in dvert and dvert[vg_l.index] > 0.05)
        if is_hand and 0.635 <= ax <= 0.690 and 1.29 <= wco.y <= 1.37:
            for loop in v.link_loops:
                skin_uvs.append(loop[uv_layer].uv.copy())
        if is_hand and ax > 0.608 and 1.25 <= wco.y <= 1.40:
            to_delete.append(v)

    skin_uv, crease_uv = find_skin_and_crease_uvs(skin_uvs, mesh_obj)

    bmesh.ops.delete(bm, geom=to_delete, context="VERTS")
    bm.verts.ensure_lookup_table()

    r_verts = add_hand_mesh_to_bmesh(bm, uv_layer, skin_uv, side_sign=-1.0, pose_name="basis", crease_uv=crease_uv)
    l_verts = add_hand_mesh_to_bmesh(bm, uv_layer, skin_uv, side_sign=+1.0, pose_name="basis", crease_uv=crease_uv)

    for v in r_verts:
        v.co = mw_inv @ gltf_to_bl(v.co)
        v[deform_layer][vg_r.index] = 1.0
    for v in l_verts:
        v.co = mw_inv @ gltf_to_bl(v.co)
        v[deform_layer][vg_l.index] = 1.0

    new_faces = [f for f in bm.faces if any(v in r_verts or v in l_verts for v in f.verts)]
    bmesh.ops.recalc_face_normals(bm, faces=new_faces)

    bm.verts.index_update()
    r_indices = [v.index for v in r_verts]
    l_indices = [v.index for v in l_verts]

    bm.to_mesh(mesh)
    bm.free()
    mesh.update()

    sk_basis = mesh_obj.shape_key_add(name="Basis", from_mix=False)
    sk_r = mesh_obj.shape_key_add(name="GripRight", from_mix=False)
    sk_l = mesh_obj.shape_key_add(name="GripLeft", from_mix=False)
    sk_f = mesh_obj.shape_key_add(name="GripForend", from_mix=False)
    sk_r.value = 0.0
    sk_l.value = 0.0
    sk_f.value = 0.0

    r_grip_gltf = build_pose_coords_only(-1.0, "grip_pistol")
    l_grip_gltf = build_pose_coords_only(+1.0, "grip_flashlight")
    l_forend_gltf = build_pose_coords_only(+1.0, "grip_forend")
    assert len(r_grip_gltf) == len(r_indices) and len(l_grip_gltf) == len(l_indices) and len(l_forend_gltf) == len(l_indices)

    for v_idx, gco in zip(r_indices, r_grip_gltf):
        sk_r.data[v_idx].co = mw_inv @ gltf_to_bl(gco)
    for v_idx, gco in zip(l_indices, l_grip_gltf):
        sk_l.data[v_idx].co = mw_inv @ gltf_to_bl(gco)
    for v_idx, gco in zip(l_indices, l_forend_gltf):
        sk_f.data[v_idx].co = mw_inv @ gltf_to_bl(gco)

    max_dr = max(((mw @ sk_r.data[idx].co) - (mw @ sk_basis.data[idx].co)).length for idx in r_indices)
    max_dl = max(((mw @ sk_l.data[idx].co) - (mw @ sk_basis.data[idx].co)).length for idx in l_indices)
    max_df = max(((mw @ sk_f.data[idx].co) - (mw @ sk_basis.data[idx].co)).length for idx in l_indices)
    print(f"  ShapeKey sanity: max_delta_GripRight={max_dr:.4f}m, GripLeft={max_dl:.4f}m, GripForend={max_df:.4f}m")
    if max_dr > 0.14 or max_dl > 0.14 or max_df > 0.14:
        raise RuntimeError(f"Delta de ShapeKey invalido: R={max_dr:.3f}m, L={max_dl:.3f}m, F={max_df:.3f}m")

    bake_protagonist_animations(arm_obj, mesh_obj)

    dst_path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    arm_obj.select_set(True)
    mesh_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.export_scene.gltf(
        filepath=str(dst_path),
        export_format="GLB",
        use_selection=True,
        export_skins=True,
        export_morph=True,
        export_morph_normal=True,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_nla_strips=True,
        export_yup=True,
    )
    print(f"[rebuild_hands_blender] OK -> {dst_path} ({dst_path.stat().st_size/1024:.1f} KB, verts={len(mesh.vertices)}, 7 animations)")


if __name__ == "__main__":
    main()
