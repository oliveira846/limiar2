#!/usr/bin/env python3
"""
Blender 5.3 headless script: reconstroi as duas maos da protagonista com topologia quad limpa
(estilo PS1 / Signalis / Resident Evil 2 — zero triangulos rasgados ou dedos tortos!)
e gera 2 Shape Keys (BlendShapes) perfeitas:
  - Basis: mao feminina relaxada com curvatura suave natural
  - GripRight: punho fechado limpo ao redor do cabo da pistola + indicador no gatilho
  - GripLeft: punho fechado limpo envolvendo o cilindro da lanterna tatica

Uso:
  blender --background --python tools/rebuild_hands_blender.py -- <input_raw.glb> <output_rebuilt.glb>
"""

import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector


def parse_args():
    argv = sys.argv
    if "--" in argv:
        args = argv[argv.index("--") + 1:]
    else:
        args = []
    repo = Path(__file__).resolve().parent.parent
    src = Path(args[0]) if len(args) > 0 else repo / "raw_models/protagonist_ps1_raw.glb"
    dst = Path(args[1]) if len(args) > 1 else repo / "raw_models/protagonist_hands_rebuilt.glb"
    return src, dst


def build_finger_tube_positions(
    base_pt: Vector,
    side_sign: float,
    seg_lengths,
    seg_radii,
    angles_deg,
    z_splay_deg: float = 0.0,
    n_sides: int = 6,
    is_thumb: bool = False,
):
    """
    Gera aneis limpos (4 ou 5 secoes + ponta fechada) de um dedo/polegar articulado em 3D.
    Cada anel e perpendicular ao eixo da falange -> ZERO distorcao ou achatamento ao dobrar!
    """
    rings = []
    # Direcao inicial: para dedos = (side_sign, 0, 0) com leve splay em Z
    # Para polegar = apontando para fora + frente (+Z) + levemente baixo (-Y)
    if is_thumb:
        dir_v = Vector((side_sign * 0.76, -0.26, 0.58)).normalized()
        up_v = Vector((0.0, 0.92, 0.39)).normalized()
    else:
        sp = math.radians(z_splay_deg)
        dir_v = Vector((side_sign * math.cos(sp), 0.0, math.sin(sp))).normalized()
        up_v = Vector((0.0, 1.0, 0.0))

    if is_thumb:
        # Eixo que dobra o polegar firmemente para dentro (-Z) e para baixo (-Y) abracando o cabo/lanterna!
        bend_axis = Vector((0.0, -side_sign * 0.75, -side_sign * 0.66)).normalized()
    else:
        bend_axis = Vector((0.0, 0.0, -side_sign))

    cur = base_pt.copy()
    cur_dir = dir_v.copy()
    cur_up = up_v.copy()

    def make_ring(center: Vector, forward: Vector, up_ref: Vector, rx: float, rz: float):
        f = forward.normalized()
        u = (up_ref - f * up_ref.dot(f)).normalized()
        r = f.cross(u).normalized()
        pts = []
        for k in range(n_sides):
            ang = (2.0 * math.pi * k) / n_sides
            pts.append(center + u * (math.sin(ang) * rx) + r * (math.cos(ang) * rz))
        return pts

    # Anel 0: base do dedo (encaixado na palma)
    rings.append(make_ring(cur, cur_dir, cur_up, seg_radii[0] * 0.92, seg_radii[0]))

    for s_idx, (slen, ang_d) in enumerate(zip(seg_lengths, angles_deg)):
        rot = Matrix.Rotation(math.radians(ang_d), 3, bend_axis)
        cur_dir = (rot @ cur_dir).normalized()
        cur_up = (rot @ cur_up).normalized()
        cur = cur + cur_dir * slen
        rad = seg_radii[s_idx + 1]
        rings.append(make_ring(cur, cur_dir, cur_up, rad * 0.90, rad))

    # Ponta arredondada (cap)
    tip = cur + cur_dir * (seg_radii[-1] * 0.65)
    return rings, tip


def add_hand_mesh_to_bmesh(bm, uv_layer, skin_uv, side_sign: float, pose_name: str):
    """
    Constroi uma mao low-poly PS1 limpa e solida (palma + 4 dedos + polegar) em bmesh
    na posicao de uma pose especifica (`basis`, `grip_pistol`, `grip_flashlight`).
    Retorna a lista ordenada de posicoes dos vertices criados (topologia 100% identica entre poses!).
    """
    verts_created = []
    n_sides = 6

    def add_quad_tube(rings, tip_pt):
        ring_vs = []
        for ring in rings:
            rvs = []
            for p in ring:
                v = bm.verts.new(p)
                verts_created.append(v)
                rvs.append(v)
            ring_vs.append(rvs)
        # Fecha a base (tampada dentro do pulso/palma)
        base_center = sum((v.co for v in ring_vs[0]), Vector()) / len(ring_vs[0])
        v_bc = bm.verts.new(base_center)
        verts_created.append(v_bc)
        for k in range(n_sides):
            kn = (k + 1) % n_sides
            f = bm.faces.new((v_bc, ring_vs[0][kn], ring_vs[0][k]))
            for loop in f.loops:
                loop[uv_layer].uv = skin_uv

        # Paredes laterais em quads limpos
        for r_i in range(len(ring_vs) - 1):
            r0 = ring_vs[r_i]
            r1 = ring_vs[r_i + 1]
            for k in range(n_sides):
                kn = (k + 1) % n_sides
                f = bm.faces.new((r0[k], r0[kn], r1[kn], r1[k]))
                for loop in f.loops:
                    loop[uv_layer].uv = skin_uv

        # Ponta arredondada
        v_tip = bm.verts.new(tip_pt)
        verts_created.append(v_tip)
        last_r = ring_vs[-1]
        for k in range(n_sides):
            kn = (k + 1) % n_sides
            f = bm.faces.new((last_r[k], last_r[kn], v_tip))
            for loop in f.loops:
                loop[uv_layer].uv = skin_uv

    # 1. PALMA (4 secoes retangulares arredondadas de 8 lados do pulso 0.606 ate os nos 0.692)
    palm_n = 8
    palm_sections = [
        # (ax, y_c, z_c, ry_half, rz_half)
        (0.606, 1.326, -0.044, 0.0155, 0.025),
        (0.630, 1.328, -0.046, 0.0145, 0.032),
        (0.662, 1.329, -0.050, 0.0135, 0.037),
        (0.692, 1.329, -0.052, 0.0115, 0.036),
    ]
    palm_rings = []
    for ax, yc, zc, ry, rz in palm_sections:
        ring_v = []
        for k in range(palm_n):
            ang = (2.0 * math.pi * k) / palm_n
            # Leve achatamento anatomico na palma
            py = yc + math.sin(ang) * ry
            pz = zc + math.cos(ang) * rz
            v = bm.verts.new(Vector((side_sign * ax, py, pz)))
            verts_created.append(v)
            ring_v.append(v)
        palm_rings.append(ring_v)

    for r_i in range(len(palm_rings) - 1):
        r0 = palm_rings[r_i]
        r1 = palm_rings[r_i + 1]
        for k in range(palm_n):
            kn = (k + 1) % palm_n
            f = bm.faces.new((r0[k], r0[kn], r1[kn], r1[k]))
            for loop in f.loops:
                loop[uv_layer].uv = skin_uv
    # Fecha frente e tras da palma
    for r_cap, rev in [(palm_rings[0], True), (palm_rings[-1], False)]:
        c_pt = sum((v.co for v in r_cap), Vector()) / len(r_cap)
        vc = bm.verts.new(c_pt)
        verts_created.append(vc)
        for k in range(palm_n):
            kn = (k + 1) % palm_n
            tri = (vc, r_cap[kn], r_cap[k]) if rev else (vc, r_cap[k], r_cap[kn])
            f = bm.faces.new(tri)
            for loop in f.loops:
                loop[uv_layer].uv = skin_uv

    # 2. 4 DEDOS INDEPENDENTES (Indicador, Medio, Anelar, Mindinho)
    finger_specs = [
        # (name, ax_base, y_base, z_base, lengths, radii, splay_z)
        ("index",  0.686, 1.329, -0.024, (0.032, 0.022, 0.017), (0.0086, 0.0078, 0.0068, 0.0046),  3.0),
        ("middle", 0.689, 1.330, -0.043, (0.036, 0.024, 0.018), (0.0088, 0.0080, 0.0070, 0.0047),  0.0),
        ("ring",   0.687, 1.329, -0.062, (0.033, 0.022, 0.017), (0.0084, 0.0076, 0.0066, 0.0044), -2.5),
        ("pinky",  0.681, 1.327, -0.079, (0.026, 0.018, 0.014), (0.0074, 0.0066, 0.0056, 0.0038), -5.0),
    ]

    if pose_name == "basis":
        # Mao feminina naturalmente relaxada e elegante (zero mao tabua reta, zero garra torta!)
        f_angles = {
            "index":  (14.0, 18.0, 12.0),
            "middle": (18.0, 22.0, 14.0),
            "ring":   (22.0, 26.0, 16.0),
            "pinky":  (26.0, 30.0, 18.0),
        }
        thumb_angles = (10.0, 16.0)
    elif pose_name == "grip_pistol":
        # Punho tatico fechado no cabo da pistola + indicador curvado no gatilho!
        f_angles = {
            "index":  (32.0, 54.0, 24.0),
            "middle": (82.0, 86.0, 38.0),
            "ring":   (84.0, 88.0, 40.0),
            "pinky":  (86.0, 88.0, 42.0),
        }
        thumb_angles = (34.0, 32.0)
    else:  # grip_flashlight
        # Empunhadura cilindrica firme envolvendo o tubo da lanterna!
        f_angles = {
            "index":  (74.0, 80.0, 34.0),
            "middle": (78.0, 84.0, 36.0),
            "ring":   (80.0, 86.0, 38.0),
            "pinky":  (82.0, 86.0, 40.0),
        }
        thumb_angles = (32.0, 28.0)

    for fname, ax_b, y_b, z_b, lens, rads, sp in finger_specs:
        base_pt = Vector((side_sign * ax_b, y_b, z_b))
        rings, tip = build_finger_tube_positions(
            base_pt, side_sign, lens, rads, f_angles[fname], z_splay_deg=sp, n_sides=n_sides, is_thumb=False
        )
        add_quad_tube(rings, tip)

    # 3. POLEGAR INDEPENDENTE LIMPO (proporcao feminina delicada)
    thumb_base = Vector((side_sign * 0.640, 1.321, -0.017))
    t_rings, t_tip = build_finger_tube_positions(
        thumb_base,
        side_sign,
        (0.027, 0.021),
        (0.0098, 0.0084, 0.0062),
        thumb_angles,
        n_sides=n_sides,
        is_thumb=True,
    )
    add_quad_tube(t_rings, t_tip)

    return verts_created


def build_pose_coords_only(side_sign: float, pose_name: str):
    """Cria um bmesh temporario so para extrair as coordenadas exatas na mesma ordem de vertices."""
    tmp_bm = bmesh.new()
    tmp_uv = tmp_bm.loops.layers.uv.new("UVMap")
    vs = add_hand_mesh_to_bmesh(tmp_bm, tmp_uv, Vector((0.5, 0.5)), side_sign, pose_name)
    coords = [v.co.copy() for v in vs]
    tmp_bm.free()
    return coords


def gltf_to_bl(v: Vector) -> Vector:
    """Converte coordenadas glTF Y-up (x, y_up, z_fwd) para Blender Z-up (x, -z_fwd, y_up)."""
    return Vector((v.x, -v.z, v.y))


def bl_to_gltf(v: Vector) -> Vector:
    """Converte coordenadas Blender Z-up (x, y_back, z_up) para glTF Y-up (x, z_up, -y_back)."""
    return Vector((v.x, v.z, -v.y))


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

    # Inspeciona bounds reais em glTF Y-up para confirmar orientacao
    rh_pts_g = []
    skin_uvs = []
    to_delete = []
    for v in bm.verts:
        wco_bl = mw @ v.co
        wco = bl_to_gltf(wco_bl)  # agora em glTF Y-up: x=left/right, y=altura(~1.33), z=frente(-0.09..+0.03)!
        ax = abs(wco.x)
        dvert = v[deform_layer]
        is_hand = (vg_r.index in dvert and dvert[vg_r.index] > 0.05) or (vg_l.index in dvert and dvert[vg_l.index] > 0.05)
        if is_hand and wco.x < 0:
            rh_pts_g.append(wco)
        if is_hand and 0.635 <= ax <= 0.690 and 1.29 <= wco.y <= 1.37:
            for loop in v.link_loops:
                skin_uvs.append(loop[uv_layer].uv.copy())
        if is_hand and ax > 0.610 and 1.25 <= wco.y <= 1.40:
            to_delete.append(v)

    if rh_pts_g:
        xs = [p.x for p in rh_pts_g]
        ys = [p.y for p in rh_pts_g]
        zs = [p.z for p in rh_pts_g]
        print(f"  RightHand glTF bounds: x={min(xs):.3f}..{max(xs):.3f}, y={min(ys):.3f}..{max(ys):.3f}, z={min(zs):.3f}..{max(zs):.3f}")

    if skin_uvs:
        us = sorted(uv.x for uv in skin_uvs)
        vs_u = sorted(uv.y for uv in skin_uvs)
        skin_uv = Vector((us[len(us) // 2], vs_u[len(vs_u) // 2]))
    else:
        skin_uv = Vector((0.5, 0.5))
    print(f"  Removendo {len(to_delete)} vertices antigos da mao aberta; UV de pele mediana = ({skin_uv.x:.4f}, {skin_uv.y:.4f})")

    bmesh.ops.delete(bm, geom=to_delete, context="VERTS")
    bm.verts.ensure_lookup_table()
    n_body_verts = len(bm.verts)

    # Constroi as duas maos limpas em coordenadas glTF Y-up, converte para Blender Z-up e espaco local da mesh!
    r_verts = add_hand_mesh_to_bmesh(bm, uv_layer, skin_uv, side_sign=-1.0, pose_name="basis")
    l_verts = add_hand_mesh_to_bmesh(bm, uv_layer, skin_uv, side_sign=+1.0, pose_name="basis")

    for v in r_verts:
        v.co = mw_inv @ gltf_to_bl(v.co)
        v[deform_layer][vg_r.index] = 1.0
    for v in l_verts:
        v.co = mw_inv @ gltf_to_bl(v.co)
        v[deform_layer][vg_l.index] = 1.0

    new_faces = [f for f in bm.faces if any(v in r_verts or v in l_verts for v in f.verts)]
    bmesh.ops.recalc_face_normals(bm, faces=new_faces)

    # Atualiza e captura os indices EXATOS de cada vertice antes de converter para Mesh!
    bm.verts.index_update()
    r_indices = [v.index for v in r_verts]
    l_indices = [v.index for v in l_verts]

    bm.to_mesh(mesh)
    bm.free()

    for poly in mesh.polygons:
        poly.use_smooth = True
    mesh.update()

    # Cria as Shape Keys (Basis, GripRight, GripLeft) usando os indices EXATOS capturados do bmesh!
    sk_basis = mesh_obj.shape_key_add(name="Basis", from_mix=False)
    sk_r = mesh_obj.shape_key_add(name="GripRight", from_mix=False)
    sk_l = mesh_obj.shape_key_add(name="GripLeft", from_mix=False)

    r_grip_gltf = build_pose_coords_only(side_sign=-1.0, pose_name="grip_pistol")
    l_grip_gltf = build_pose_coords_only(side_sign=+1.0, pose_name="grip_flashlight")

    n_r = len(r_indices)
    n_l = len(l_indices)
    assert len(r_grip_gltf) == n_r and len(l_grip_gltf) == n_l

    for v_idx, gco in zip(r_indices, r_grip_gltf):
        sk_r.data[v_idx].co = mw_inv @ gltf_to_bl(gco)
    for v_idx, gco in zip(l_indices, l_grip_gltf):
        sk_l.data[v_idx].co = mw_inv @ gltf_to_bl(gco)

    # Sanidade obrigatoria: nenhum vertice de Shape Key pode deslocar mais de 12 cm no mundo!
    max_dr = max(((mw @ sk_r.data[idx].co) - (mw @ sk_basis.data[idx].co)).length for idx in r_indices)
    max_dl = max(((mw @ sk_l.data[idx].co) - (mw @ sk_basis.data[idx].co)).length for idx in l_indices)
    print(f"  ShapeKey sanity: max_delta_GripRight={max_dr:.4f}m, max_delta_GripLeft={max_dl:.4f}m")
    if max_dr > 0.14 or max_dl > 0.14:
        raise RuntimeError(f"Delta de ShapeKey invalido: R={max_dr:.3f}m, L={max_dl:.3f}m")

    # Calcula o centro exato da cavidade fechada do punho em espaco local dos ossos RightHand / LeftHand!
    for bname, grip_center_gltf in [
        ("mixamorig:RightHand", Vector((-0.668, 1.300, -0.052))),
        ("mixamorig:LeftHand",  Vector((+0.668, 1.300, -0.052))),
    ]:
        bone = arm_obj.data.bones.get(bname)
        if bone:
            bm_w = arm_obj.matrix_world @ bone.matrix_local
            local_m = bm_w.inverted() @ gltf_to_bl(grip_center_gltf)
            sc = arm_obj.scale.x
            print(f"  GRIP_CENTER {bname}: bone_local=({local_m.x:.3f}, {local_m.y:.3f}, {local_m.z:.3f}) | meters=({local_m.x*sc:.4f}, {local_m.y*sc:.4f}, {local_m.z*sc:.4f})")

    dst_path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(dst_path),
        export_format="GLB",
        export_skins=True,
        export_morph=True,
        export_morph_normal=True,
        export_animations=True,
        export_yup=True,
    )
    print(f"[rebuild_hands_blender] OK -> {dst_path} ({dst_path.stat().st_size/1024:.1f} KB, verts={len(mesh.vertices)}, r_hand={n_r}, l_hand={n_l})")


if __name__ == "__main__":
    main()
