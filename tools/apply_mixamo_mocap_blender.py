"""
Aplica animacoes reais de mocap Mixamo (.fbx em raw_models/mocap/) sobre a Miriam
(raw_models/protagonist_hands_rebuilt.glb) usando World-Space Delta Retargeting no Blender 5.3.

Uso:
  blender --background --python tools/apply_mixamo_mocap_blender.py -- \
    raw_models/protagonist_hands_rebuilt.glb raw_models/protagonist_mocap.glb

Depois otimize para o Godot mantendo as maos intactas:
  python tools/optimize_glb_ps1.py raw_models/protagonist_mocap.glb \
    preview/ps1_3d_preview/assets/models/protagonist.glb --no-sculpt-hands
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

import bpy
from mathutils import Euler, Matrix, Quaternion, Vector

# Ordem topologica estrita (pai sempre antes de filho) para World-Space Retargeting!
KEY_BONES = [
    "mixamorig:Hips",
    "mixamorig:Spine",
    "mixamorig:Spine1",
    "mixamorig:Spine2",
    "mixamorig:Neck",
    "mixamorig:Head",
    "mixamorig:LeftShoulder",
    "mixamorig:LeftArm",
    "mixamorig:LeftForeArm",
    "mixamorig:LeftHand",
    "mixamorig:RightShoulder",
    "mixamorig:RightArm",
    "mixamorig:RightForeArm",
    "mixamorig:RightHand",
    "mixamorig:LeftUpLeg",
    "mixamorig:LeftLeg",
    "mixamorig:LeftFoot",
    "mixamorig:LeftToeBase",
    "mixamorig:RightUpLeg",
    "mixamorig:RightLeg",
    "mixamorig:RightFoot",
    "mixamorig:RightToeBase",
]

# Mapeamento dos 3 packs Mixamo baixados pelo criador em raw_models/mocap/
MOCAP_DIR = Path("raw_models/mocap")

# Matriz exata da arma no espaco local de mixamorig:RightHand (identica a p_basis em player_ps1.gd!)
R_GUN_IN_RH = Matrix((
    Vector((-0.78426, -0.02988,  0.61971)),
    Vector(( 0.62014, -0.07003,  0.78136)),
    Vector(( 0.01895,  0.99705,  0.07432)),
)).transposed()
R_GUN_IN_RH_INV = R_GUN_IN_RH.inverted()

# Eixos medidos da mao esquerda (palma supinada sob guarda-mao / telha!)
L_FINGER_IN_LH = Vector((0.0417, 0.9928, 0.1123)).normalized()
_L_PALM_RAW = Vector((0.9705, -0.0670, 0.2315)).normalized()
L_PALM_IN_LH = (_L_PALM_RAW - L_FINGER_IN_LH * _L_PALM_RAW.dot(L_FINGER_IN_LH)).normalized()
L_THUMB_IN_LH = L_PALM_IN_LH.cross(L_FINGER_IN_LH).normalized()
R_PALM_IN_LH = Matrix((L_PALM_IN_LH, L_FINGER_IN_LH, L_THUMB_IN_LH)).transposed()
R_PALM_IN_LH_INV = R_PALM_IN_LH.inverted()

# Eixo da lanterna na mao esquerda (identico ao player_ps1.gd)
FL_BEAM_IN_LH = Vector((-0.02935, 0.99535, 0.09168)).normalized()


def parse_args() -> tuple[Path, Path]:
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    src = Path(argv[0]) if len(argv) >= 1 else Path("raw_models/protagonist_hands_rebuilt.glb")
    dst = Path(argv[1]) if len(argv) >= 2 else Path("raw_models/protagonist_mocap.glb")
    return src, dst


def sample_fbx_world_deltas(fbx_path: Path, n_samples: int, loop: bool = True) -> dict:
    """Importa um FBX Mixamo isolado, captura o rest-pose mundial e grava os deltas mundiais por frame."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(fbx_path))
    arm = next((o for o in bpy.data.objects if o.type == "ARMATURE"), None)
    if not arm or not arm.animation_data or not arm.animation_data.action:
        raise RuntimeError(f"FBX sem Armature/Action: {fbx_path}")

    act = arm.animation_data.action
    f0, f1 = act.frame_range
    pb = arm.pose.bones

    # 1. Rest pose mundial de cada osso no FBX (T-pose do Mixamo)
    saved_act = arm.animation_data.action
    arm.animation_data.action = None
    for b in pb:
        b.rotation_mode = "QUATERNION"
        b.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
        b.location = Vector((0.0, 0.0, 0.0))
        b.scale = Vector((1.0, 1.0, 1.0))
    bpy.context.view_layer.update()

    rest_w_rot = {}
    for bn in KEY_BONES:
        if bn in pb:
            rest_w_rot[bn] = (arm.matrix_world @ pb[bn].matrix).to_3x3().normalized()
    rest_hips_z = (arm.matrix_world @ pb["mixamorig:Hips"].head).z

    # 2. Amostra frames da acao no espaco do mundo
    arm.animation_data.action = saved_act
    if hasattr(saved_act, "slots") and len(saved_act.slots) > 0:
        arm.animation_data.action_slot = saved_act.slots[0]

    frames_out = []
    span = max(1.0, f1 - f0)
    count = n_samples + 1
    for i in range(count):
        frac = 0.0 if (loop and i == n_samples) else (i / float(n_samples))
        sf = f0 + frac * span
        bpy.context.scene.frame_set(int(sf), subframe=sf - int(sf))
        bpy.context.view_layer.update()
        hips_pos_w = (arm.matrix_world @ pb["mixamorig:Hips"].head).copy()
        hips_m = (arm.matrix_world @ pb["mixamorig:Hips"].matrix).to_3x3().normalized()
        hips_yaw = math.atan2(hips_m.col[2].x, -hips_m.col[2].y)
        deltas = {}
        for bn in KEY_BONES:
            if bn in pb and bn in rest_w_rot:
                pose_w = (arm.matrix_world @ pb[bn].matrix).to_3x3().normalized()
                deltas[bn] = pose_w @ rest_w_rot[bn].inverted()
        frames_out.append({
            "frac": frac,
            "hips_pos_w": hips_pos_w,
            "hips_dz": hips_pos_w.z - rest_hips_z,
            "hips_yaw": hips_yaw,
            "deltas": deltas,
        })

    # Desembrulha hips_yaw continuo (para turn 90 left/right!)
    for i in range(1, len(frames_out)):
        dy = frames_out[i]["hips_yaw"] - frames_out[i - 1]["hips_yaw"]
        while dy > math.pi:
            dy -= 2.0 * math.pi
        while dy < -math.pi:
            dy += 2.0 * math.pi
        frames_out[i]["hips_yaw"] = frames_out[i - 1]["hips_yaw"] + dy

    return {
        "name": fbx_path.name,
        "src_frames": int(round(span)),
        "fps": bpy.context.scene.render.fps,
        "frames": frames_out,
    }


def main() -> None:
    src_path, dst_path = parse_args()
    print(f"[apply_mixamo_mocap] Fonte Miriam: {src_path}")

    # Especificacoes das 16 animacoes de mocap real a importar dos 3 packs
    # (target_name, rel_fbx, n_samples, out_fps_frames, mode, loop)
    # mode:
    #   "female_idle" | "female_walk" | "female_run"
    #   "lg_idle" | "lg_aim" | "lg_walk"
    #   "crouch_idle" | "crouch_walk" | "crouch_lg_aim"
    #   "turn_left" | "turn_right" | "crouch_turn_left" | "crouch_turn_right"
    #   "pistol_aim" | "pistol_walk" | "death_front"
    SPECS = [
        ("Idle_Female",       "female/idle.fbx",                      20, 60, "female_idle",       True),
        ("Walk_Female",       "female/walking.fbx",                   16, 28, "female_walk",       True),
        ("Run_Female",        "female/running.fbx",                   14, 18, "female_run",        True),
        ("LongGun_Idle",      "pro_rifle/idle.fbx",                   12, 48, "lg_idle",           True),
        ("LongGun_Aim",       "pro_rifle/idle aiming.fbx",            12, 48, "lg_aim",            True),
        ("LongGun_Walk",      "pro_rifle/walk forward.fbx",           16, 26, "lg_walk",           True),
        ("Crouch_Idle",       "pro_rifle/idle crouching.fbx",         12, 48, "crouch_idle",       True),
        ("Crouch_LongGun_Aim","pro_rifle/idle crouching aiming.fbx",  12, 48, "crouch_lg_aim",     True),
        ("Crouch_Walk",       "pro_rifle/walk crouching forward.fbx", 16, 28, "crouch_walk",       True),
        ("Aim_Turn_Left",     "pro_rifle/turn 90 left.fbx",           14, 24, "turn_left",         True),
        ("Aim_Turn_Right",    "pro_rifle/turn 90 right.fbx",          14, 24, "turn_right",        True),
        ("Crouch_Turn_Left",  "pro_rifle/crouching turn 90 left.fbx", 14, 28, "crouch_turn_left",  True),
        ("Crouch_Turn_Right", "pro_rifle/crouching turn 90 right.fbx",14, 28, "crouch_turn_right", True),
        ("Aim_Idle",          "pistol/pistol idle.fbx",               12, 42, "pistol_aim",        True),
        ("Pistol_Walk",       "pistol/pistol walk.fbx",               14, 24, "pistol_walk",       True),
        ("Death_Fall",        "pro_rifle/death from the front.fbx",   20, 48, "death_front",       False),
    ]

    # 1. Extrai todos os deltas mundiais de cada FBX Mixamo
    mocap_cache = {}
    for target_name, rel_fbx, n_samp, _out_len, mode, loop in SPECS:
        p = MOCAP_DIR / rel_fbx
        if not p.is_file():
            raise FileNotFoundError(f"FBX mocap ausente: {p}")
        # Nos clipes turn_90 o Mixamo gira 0->+-90 deg: amostramos sem fechar no frame 0 antes de descontar o yaw!
        sample_loop = loop and (mode not in ("turn_left", "turn_right", "crouch_turn_left", "crouch_turn_right"))
        mocap_cache[target_name] = sample_fbx_world_deltas(p, n_samp, loop=sample_loop)
    print(f"[apply_mixamo_mocap] {len(mocap_cache)} FBXs Mixamo amostrados com sucesso.")

    # 2. Carrega Miriam (ja com maos reconstruidas, GripRight/GripLeft e animacoes de combate/agarrao)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(src_path))
    arm_obj = next((o for o in bpy.data.objects if o.type == "ARMATURE"), None)
    mesh_obj = next((o for o in bpy.data.objects if o.type == "MESH"), None)
    if not arm_obj or not mesh_obj:
        raise RuntimeError("Armature/Mesh da Miriam nao encontrados.")

    bpy.context.scene.render.fps = 24
    pb = arm_obj.pose.bones

    # Garante Shape Keys zerados no repouso (ERR-024)
    if mesh_obj.data.shape_keys:
        for kb in mesh_obj.data.shape_keys.key_blocks:
            if kb.name != "Basis":
                kb.value = 0.0

    # Preserva animacoes de combate/agarrao existentes em memoria antes de reconstruir NLA
    KEEP_EXISTING = {"Shoot_Recoil", "Reload_Pistol", "Hit_Bite", "LongGun_Recoil", "Grab_Struggle", "Shove_Push"}
    existing_actions = {}
    for act in list(bpy.data.actions):
        if act.name in KEEP_EXISTING:
            existing_actions[act.name] = act

    # Limpa NLA temporariamente e mede rest-pose mundial da Miriam
    if arm_obj.animation_data:
        for tr in list(arm_obj.animation_data.nla_tracks):
            arm_obj.animation_data.nla_tracks.remove(tr)
        arm_obj.animation_data.action = None
    else:
        arm_obj.animation_data_create()

    def reset_pose():
        for b in pb:
            b.rotation_mode = "QUATERNION"
            b.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
            b.location = Vector((0.0, 0.0, 0.0))
            b.scale = Vector((1.0, 1.0, 1.0))
        bpy.context.view_layer.update()

    reset_pose()

    dst_rest_w_rot = {}
    for bn in KEY_BONES:
        if bn in pb:
            dst_rest_w_rot[bn] = (arm_obj.matrix_world @ pb[bn].matrix).to_3x3().normalized()

    # Vetores auxiliares em rest-pose para 2-bone IK e alinhamento cirurgico das maos
    lf_m_rest = dst_rest_w_rot["mixamorig:LeftForeArm"]
    lh_m_rest = dst_rest_w_rot["mixamorig:LeftHand"]
    l_palm_in_lf = (lf_m_rest.inverted() @ (lh_m_rest @ L_PALM_IN_LH)).normalized()
    # Eixo real do facho da lanterna (+Z glTF = -Y Blender) no espaco local de LeftForeArm e LeftHand
    fl_beam_world_rest = Vector((0.0, -1.0, 0.0))
    fl_beam_in_lf = (lf_m_rest.inverted() @ fl_beam_world_rest).normalized()
    fl_beam_in_lh = (lh_m_rest.inverted() @ fl_beam_world_rest).normalized()

    # Vertices das solas dos pes + amostra do corpo inteiro (para Death_Fall rente ao chao)
    vg_lfoot = mesh_obj.vertex_groups.get("mixamorig:LeftFoot")
    vg_rfoot = mesh_obj.vertex_groups.get("mixamorig:RightFoot")
    sole_verts = []
    for v in mesh_obj.data.vertices:
        w = mesh_obj.matrix_world @ v.co
        if w.z < 0.085:
            for g in v.groups:
                if (vg_lfoot and g.group == vg_lfoot.index and g.weight > 0.25) or (vg_rfoot and g.group == vg_rfoot.index and g.weight > 0.25):
                    sole_verts.append(v.index)
                    break
    all_verts_step = list(range(0, len(mesh_obj.data.vertices), 8))

    def get_min_z(vert_indices) -> float:
        bpy.context.view_layer.update()
        dg = bpy.context.evaluated_depsgraph_get()
        eo = mesh_obj.evaluated_get(dg)
        em = eo.to_mesh()
        emw = eo.matrix_world
        mz = min((emw @ em.vertices[idx].co).z for idx in vert_indices)
        eo.to_mesh_clear()
        return mz

    def set_bone_world_rot(bn: str, R_target_w: Matrix) -> None:
        b = pb[bn]
        p = b.parent
        if p:
            p_w = (arm_obj.matrix_world @ p.matrix).to_3x3().normalized()
            rel_rest = (p.bone.matrix_local.inverted() @ b.bone.matrix_local).to_3x3().normalized()
            base_w = p_w @ rel_rest
        else:
            base_w = arm_obj.matrix_world.to_3x3().normalized() @ b.bone.matrix_local.to_3x3().normalized()
        b.rotation_mode = "QUATERNION"
        b.rotation_quaternion = (base_w.inverted() @ R_target_w).to_quaternion().normalized()
        bpy.context.view_layer.update()

    def get_bone_world_yaw(bn: str) -> float:
        m = (arm_obj.matrix_world @ pb[bn].matrix).to_3x3().normalized()
        fwd = m.col[2]
        return math.atan2(fwd.x, -fwd.y)

    def rotate_bone_world_z(bn: str, ang_rad: float) -> None:
        R_cur = (arm_obj.matrix_world @ pb[bn].matrix).to_3x3().normalized()
        set_bone_world_rot(bn, Matrix.Rotation(ang_rad, 3, "Z") @ R_cur)

    def aim_bone_y_and_roll(bn: str, des_y_w: Vector, roll_axis_local: Vector, des_roll_w: Vector) -> None:
        b = pb[bn]
        p = b.parent
        p_w = (arm_obj.matrix_world @ p.matrix).to_3x3().normalized() if p else Matrix.Identity(3)
        rel_rest = (p.bone.matrix_local.inverted() @ b.bone.matrix_local).to_3x3().normalized() if p else b.bone.matrix_local.to_3x3().normalized()
        base_w = p_w @ rel_rest

        y0 = base_w.col[1].normalized()
        y1 = des_y_w.normalized()
        q1 = y0.rotation_difference(y1)
        m1 = q1.to_matrix() @ base_w

        r_cur = (m1 @ roll_axis_local.normalized()).normalized()
        r_cur_p = r_cur - y1 * r_cur.dot(y1)
        r_des_p = des_roll_w.normalized() - y1 * des_roll_w.normalized().dot(y1)
        if r_cur_p.length > 1e-4 and r_des_p.length > 1e-4:
            r_cur_p.normalize()
            r_des_p.normalize()
            ang = math.atan2(y1.dot(r_cur_p.cross(r_des_p)), max(-1.0, min(1.0, r_cur_p.dot(r_des_p))))
            m2 = Matrix.Rotation(ang, 3, y1) @ m1
        else:
            m2 = m1

        b.rotation_mode = "QUATERNION"
        b.rotation_quaternion = (base_w.inverted() @ m2).to_quaternion().normalized()
        bpy.context.view_layer.update()

    def solve_two_bone_ik_arm(side: str, target_hand_w: Vector, pole_dir_w: Vector, forearm_roll_axis: Vector, forearm_des_roll_w: Vector) -> None:
        u_name = f"mixamorig:{side}Arm"
        f_name = f"mixamorig:{side}ForeArm"
        h_name = f"mixamorig:{side}Hand"
        bpy.context.view_layer.update()
        S = arm_obj.matrix_world @ pb[u_name].head
        E0 = arm_obj.matrix_world @ pb[f_name].head
        W0 = arm_obj.matrix_world @ pb[h_name].head
        L1 = (E0 - S).length
        L2 = (W0 - E0).length
        to_t = target_hand_w - S
        d = max(0.06, min(to_t.length, (L1 + L2) * 0.985))
        u_dir = to_t.normalized()
        p_vec = pole_dir_w - u_dir * pole_dir_w.dot(u_dir)
        p_vec = p_vec.normalized() if p_vec.length > 1e-4 else Vector((0.0, 0.0, -1.0))
        cos_a = max(-1.0, min(1.0, (L1 * L1 + d * d - L2 * L2) / (2.0 * L1 * d)))
        sin_a = math.sqrt(max(0.0, 1.0 - cos_a * cos_a))
        E = S + u_dir * (L1 * cos_a) + p_vec * (L1 * sin_a)
        aim_bone_y_and_roll(u_name, (E - S).normalized(), Vector((0.0, 0.0, 1.0)), p_vec)
        bpy.context.view_layer.update()
        E_real = arm_obj.matrix_world @ pb[f_name].head
        aim_bone_y_and_roll(f_name, (target_hand_w - E_real).normalized(), forearm_roll_axis, forearm_des_roll_w)

    def align_right_hand_for_gun(des_fwd_w: Vector, des_up_w: Vector) -> None:
        w_z = des_fwd_w.normalized()
        w_x = des_up_w.cross(w_z).normalized()
        w_y = w_z.cross(w_x).normalized()
        R_des_gun_w = Matrix((w_x, w_y, w_z)).transposed()
        set_bone_world_rot("mixamorig:RightHand", R_des_gun_w @ R_GUN_IN_RH_INV)

    def align_left_hand_palm(des_palm_w: Vector, des_finger_hint_w: Vector) -> None:
        p_w = des_palm_w.normalized()
        f_w = (des_finger_hint_w - p_w * des_finger_hint_w.dot(p_w)).normalized()
        t_w = p_w.cross(f_w).normalized()
        R_des_palm_w = Matrix((p_w, f_w, t_w)).transposed()
        set_bone_world_rot("mixamorig:LeftHand", R_des_palm_w @ R_PALM_IN_LH_INV)

    def align_left_hand_flashlight(des_beam_w: Vector) -> None:
        lh = pb["mixamorig:LeftHand"]
        lh_w = (arm_obj.matrix_world @ lh.matrix).to_3x3().normalized()
        z_w = (lh_w @ fl_beam_in_lh).normalized()
        rot_q = z_w.rotation_difference(des_beam_w.normalized())
        set_bone_world_rot("mixamorig:LeftHand", rot_q.to_matrix() @ lh_w)

    def refine_long_gun_hands_aim() -> None:
        """Mantem postura real de mocap no corpo/pernas e trava coronha no ombro + palma esquerda supinada sob guarda-mao!"""
        bpy.context.view_layer.update()
        sh_r = arm_obj.matrix_world @ pb["mixamorig:RightArm"].head
        des_fwd = Vector((0.0, -1.0, 0.0))
        des_up = Vector((0.0, 0.0, 1.0))
        left_side = Vector((1.0, 0.0, 0.0))
        target_rh = Vector((sh_r.x + 0.015, sh_r.y - 0.288, sh_r.z - 0.048))
        solve_two_bone_ik_arm("Right", target_rh, Vector((-0.56, 0.26, -0.78)), Vector((0.0, 0.0, 1.0)), Vector((0.20, -0.30, 0.93)))
        align_right_hand_for_gun(des_fwd, des_up)
        rh_w = arm_obj.matrix_world @ pb["mixamorig:RightHand"].head
        target_lh = rh_w + des_fwd * 0.245 + des_up * 0.036 + left_side * 0.058
        des_palm = (des_up * 0.86 - left_side * 0.51).normalized()
        des_finger = (-left_side * 0.52 + des_up * 0.80 + des_fwd * 0.28).normalized()
        solve_two_bone_ik_arm("Left", target_lh, Vector((0.26, 0.14, -0.95)), l_palm_in_lf, des_palm)
        align_left_hand_palm(des_palm, des_finger)

    def refine_long_gun_hands_idle() -> None:
        """Preserva angulo diagonal low-ready real do mocap e encaixa rifle + palma esquerda supinada nele!"""
        bpy.context.view_layer.update()
        rh_mocap = (arm_obj.matrix_world @ pb["mixamorig:RightHand"].head).copy()
        lh_mocap = (arm_obj.matrix_world @ pb["mixamorig:LeftHand"].head).copy()
        seg = lh_mocap - rh_mocap
        des_fwd = seg.normalized() if seg.length > 0.08 else Vector((0.40, -0.70, -0.59)).normalized()
        up_ref = Vector((0.0, 0.0, 1.0))
        left_side = up_ref.cross(des_fwd)
        left_side = left_side.normalized() if left_side.length > 0.05 else Vector((1.0, 0.0, 0.0))
        des_up = des_fwd.cross(left_side).normalized()
        align_right_hand_for_gun(des_fwd, des_up)
        rh_w = arm_obj.matrix_world @ pb["mixamorig:RightHand"].head
        target_lh = rh_w + des_fwd * 0.235 + des_up * 0.025 + left_side * 0.048
        des_palm = (des_up * 0.84 - left_side * 0.54).normalized()
        des_finger = (-left_side * 0.55 + des_up * 0.78 + des_fwd * 0.28).normalized()
        solve_two_bone_ik_arm("Left", target_lh, Vector((0.46, 0.24, -0.85)), l_palm_in_lf, des_palm)
        align_left_hand_palm(des_palm, des_finger)

    def refine_pistol_harries_hands() -> None:
        """Mantem postura real de mocap com pistola e trava empunhadura Harries (lanterna sob a Glock, +Z=1.0)!"""
        bpy.context.view_layer.update()
        sh_r = arm_obj.matrix_world @ pb["mixamorig:RightArm"].head
        target_rh = Vector((sh_r.x + 0.075, sh_r.y - 0.455, sh_r.z - 0.055))
        solve_two_bone_ik_arm("Right", target_rh, Vector((-0.62, 0.15, -0.77)), Vector((0.0, 0.0, 1.0)), Vector((0.25, -0.35, 0.90)))
        align_right_hand_for_gun(Vector((0.0, -1.0, 0.0)), Vector((0.0, 0.0, 1.0)))
        rh_w = arm_obj.matrix_world @ pb["mixamorig:RightHand"].head
        target_lh = Vector((rh_w.x + 0.068, rh_w.y + 0.042, rh_w.z - 0.064))
        des_beam = Vector((0.0, -1.0, -0.02)).normalized()
        solve_two_bone_ik_arm("Left", target_lh, Vector((0.55, -0.15, -0.82)), fl_beam_in_lf, des_beam)
        align_left_hand_flashlight(des_beam)

    def refine_left_flashlight_relaxed(forward_tilt: float = -0.35) -> None:
        """Mantem braco esquerdo segurando lanterna tatica apontada a frente durante walk/run/idle/crouch!"""
        bpy.context.view_layer.update()
        sh_l = arm_obj.matrix_world @ pb["mixamorig:LeftArm"].head
        target_lh = Vector((sh_l.x + 0.02, sh_l.y - 0.26, sh_l.z - 0.34))
        des_beam = Vector((0.0, -0.94, forward_tilt)).normalized()
        solve_two_bone_ik_arm("Left", target_lh, Vector((0.45, 0.32, -0.83)), fl_beam_in_lf, des_beam)
        align_left_hand_flashlight(des_beam)

    def create_fresh_action(name: str):
        old = bpy.data.actions.get(name)
        if old:
            bpy.data.actions.remove(old)
        act = bpy.data.actions.new(name=name)
        arm_obj.animation_data.action = act
        if hasattr(act, "slots"):
            slot = act.slots.new(id_type="OBJECT", name="Armature")
            arm_obj.animation_data.action_slot = slot
        return act

    def key_all(frame: int) -> None:
        pb["mixamorig:Hips"].keyframe_insert(data_path="location", frame=frame)
        for bn in KEY_BONES:
            b = pb[bn]
            b.rotation_mode = "QUATERNION"
            b.keyframe_insert(data_path="rotation_quaternion", frame=frame)

    new_actions = {}

    for target_name, _rel_fbx, n_samp, out_len, mode, loop in SPECS:
        data = mocap_cache[target_name]
        f_list = data["frames"]
        y_start = f_list[0]["hips_yaw"]
        y_end = f_list[-1]["hips_yaw"]
        total_turn = y_end - y_start

        baked = []
        min_all_z = 99.0
        spine2_yaws = []
        min_fsep = 99.0

        for idx, fr in enumerate(f_list):
            reset_pose()
            # 1. Aplica altura vertical relativa do mocap no Hips (In Place: X/Z horizontais = 0!)
            # Em death_front preservamos o deslocamento vertical e inclinacao completa no chao.
            pb["mixamorig:Hips"].location = Vector((0.0, fr["hips_dz"] / arm_obj.scale.x, 0.0))

            # 2. Para turn 90 left/right, desconta o root-yaw progressivo para virar ciclo In-Place limpo!
            yaw_cancel = 0.0
            if mode in ("turn_left", "turn_right", "crouch_turn_left", "crouch_turn_right"):
                yaw_cancel = -(fr["hips_yaw"] - y_start)
            R_cancel = Matrix.Rotation(yaw_cancel, 3, "Z")

            # 3. Aplica World-Space Delta Retargeting de cima para baixo na hierarquia!
            deltas = fr["deltas"]
            for bn in KEY_BONES:
                if bn in deltas and bn in dst_rest_w_rot:
                    R_target_w = (R_cancel @ deltas[bn]) @ dst_rest_w_rot[bn]
                    set_bone_world_rot(bn, R_target_w)

            # 4. Ajustes cirurgicos especificos por modo
            if mode == "female_walk":
                # Mantem passada 100% real do mocap feminino, mas estabiliza yaw lateral do tronco (< 2 deg!)
                hips_y = get_bone_world_yaw("mixamorig:Hips")
                rotate_bone_world_z("mixamorig:Hips", -hips_y * 0.72)
                sp2_y = get_bone_world_yaw("mixamorig:Spine2")
                rotate_bone_world_z("mixamorig:Spine",  -sp2_y * 0.45)
                rotate_bone_world_z("mixamorig:Spine1", -sp2_y * 0.35)
                rotate_bone_world_z("mixamorig:Spine2", -sp2_y * 0.16)
                hd_y = get_bone_world_yaw("mixamorig:Head")
                rotate_bone_world_z("mixamorig:Neck", -hd_y * 0.45)
                rotate_bone_world_z("mixamorig:Head", -hd_y * 0.50)
                # Garante folga limpa entre os pes (zero cruzamento)
                lfx = (arm_obj.matrix_world @ pb["mixamorig:LeftFoot"].head).x
                rfx = (arm_obj.matrix_world @ pb["mixamorig:RightFoot"].head).x
                if (lfx - rfx) < 0.12:
                    pb["mixamorig:LeftUpLeg"].rotation_quaternion = (pb["mixamorig:LeftUpLeg"].rotation_quaternion @ Euler((0.0, 0.0, math.radians(-3.2)), "XYZ").to_quaternion()).normalized()
                    pb["mixamorig:RightUpLeg"].rotation_quaternion = (pb["mixamorig:RightUpLeg"].rotation_quaternion @ Euler((0.0, 0.0, math.radians(3.2)), "XYZ").to_quaternion()).normalized()
                    bpy.context.view_layer.update()
                refine_left_flashlight_relaxed(-0.32)
                spine2_yaws.append(math.degrees(get_bone_world_yaw("mixamorig:Spine2")))
            elif mode == "female_run":
                sp2_y = get_bone_world_yaw("mixamorig:Spine2")
                rotate_bone_world_z("mixamorig:Spine",  -sp2_y * 0.40)
                rotate_bone_world_z("mixamorig:Spine1", -sp2_y * 0.30)
                lfx = (arm_obj.matrix_world @ pb["mixamorig:LeftFoot"].head).x
                rfx = (arm_obj.matrix_world @ pb["mixamorig:RightFoot"].head).x
                if (lfx - rfx) < 0.10:
                    pb["mixamorig:LeftUpLeg"].rotation_quaternion = (pb["mixamorig:LeftUpLeg"].rotation_quaternion @ Euler((0.0, 0.0, math.radians(-4.0)), "XYZ").to_quaternion()).normalized()
                    pb["mixamorig:RightUpLeg"].rotation_quaternion = (pb["mixamorig:RightUpLeg"].rotation_quaternion @ Euler((0.0, 0.0, math.radians(4.0)), "XYZ").to_quaternion()).normalized()
                    bpy.context.view_layer.update()
                refine_left_flashlight_relaxed(-0.28)
            elif mode in ("female_idle", "crouch_idle", "crouch_walk"):
                if mode == "crouch_walk":
                    sp2_y = get_bone_world_yaw("mixamorig:Spine2")
                    rotate_bone_world_z("mixamorig:Spine", -sp2_y * 0.45)
                refine_left_flashlight_relaxed(-0.35 if mode == "female_idle" else -0.25)
            elif mode == "lg_idle":
                refine_long_gun_hands_idle()
            elif mode in ("lg_aim", "crouch_lg_aim", "lg_walk"):
                refine_long_gun_hands_aim()
            elif mode in ("pistol_aim", "pistol_walk"):
                refine_pistol_harries_hands()
            elif mode in ("turn_left", "turn_right", "crouch_turn_left", "crouch_turn_right"):
                refine_pistol_harries_hands()

            bpy.context.view_layer.update()
            lfx2 = (arm_obj.matrix_world @ pb["mixamorig:LeftFoot"].head).x
            rfx2 = (arm_obj.matrix_world @ pb["mixamorig:RightFoot"].head).x
            min_fsep = min(min_fsep, lfx2 - rfx2)

            if mode == "death_front":
                # Ancora corpo inteiro acima do concreto a cada frame (nenhuma parte entra no piso)
                mz = get_min_z(all_verts_step)
                pb["mixamorig:Hips"].location.y += (0.015 - mz) / arm_obj.scale.x
                bpy.context.view_layer.update()
            else:
                mz = get_min_z(sole_verts)
                min_all_z = min(min_all_z, mz)

            baked.append({
                "hips_loc": pb["mixamorig:Hips"].location.copy(),
                **{bn: pb[bn].rotation_quaternion.copy() for bn in KEY_BONES},
            })

        # Se loop: garante ultimo frame igual ao primeiro (zero estalo no loop!)
        if loop and len(baked) >= 2:
            baked[-1] = {
                "hips_loc": baked[0]["hips_loc"].copy(),
                **{bn: baked[0][bn].copy() for bn in KEY_BONES},
            }

        act = create_fresh_action(target_name)
        dz_shift = 0.0 if mode == "death_front" else (-min_all_z / arm_obj.scale.x)
        for i, bpose in enumerate(baked):
            frame_num = int(round((i / float(len(baked) - 1)) * out_len))
            pb["mixamorig:Hips"].location = bpose["hips_loc"].copy()
            pb["mixamorig:Hips"].location.y += dz_shift
            for bn in KEY_BONES:
                pb[bn].rotation_mode = "QUATERNION"
                pb[bn].rotation_quaternion = bpose[bn]
            key_all(frame_num)

        # Diagnostico por clipe
        extra = ""
        if spine2_yaws:
            extra = f" spine2_yaw_span={max(spine2_yaws)-min(spine2_yaws):.2f}deg"
        if mode in ("lg_aim", "crouch_lg_aim"):
            bpy.context.scene.frame_set(0)
            bpy.context.view_layer.update()
            sh_r = arm_obj.matrix_world @ pb["mixamorig:RightArm"].head
            rh_w = arm_obj.matrix_world @ pb["mixamorig:RightHand"].head
            lh_w = arm_obj.matrix_world @ pb["mixamorig:LeftHand"].head
            lh_m = (arm_obj.matrix_world @ pb["mixamorig:LeftHand"].matrix).to_3x3().normalized()
            lpalm = (lh_m @ L_PALM_IN_LH).normalized()
            extra = f" rh->lh={(lh_w-rh_w).length:.3f}m palm_z={lpalm.z:+.2f} stock_ahead={(sh_r.y - (rh_w.y + 0.275)):+.3f}m"
        elif mode == "death_front":
            bpy.context.scene.frame_set(out_len)
            bpy.context.view_layer.update()
            hz = (arm_obj.matrix_world @ pb["mixamorig:Head"].head).z
            extra = f" final_head_z={hz:.3f}m"
        elif mode in ("turn_left", "turn_right", "crouch_turn_left", "crouch_turn_right"):
            extra = f" src_turn={math.degrees(total_turn):+.1f}deg->InPlace"
        print(f"  [MOCAP] {target_name:18s} ({len(baked):2d} keys, len={out_len:2d}f) min_fsep={min_fsep:.2f}m{extra}")
        new_actions[target_name] = act

    # Reconstroi NLA com todas as 22 animacoes (16 mocap real + 6 combate/agarrao)
    for tr in list(arm_obj.animation_data.nla_tracks):
        arm_obj.animation_data.nla_tracks.remove(tr)

    all_final = {}
    all_final.update(existing_actions)
    all_final.update(new_actions)

    for act_name in sorted(all_final.keys()):
        act = all_final[act_name]
        tr = arm_obj.animation_data.nla_tracks.new()
        tr.name = act_name
        tr.mute = False
        st = tr.strips.new(act_name, 0, act)
        if hasattr(st, "action_slot") and hasattr(act, "slots") and len(act.slots) > 0:
            st.action_slot = act.slots[0]

    reset_pose()
    arm_obj.animation_data.action = None

    dst_path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(dst_path),
        export_format="GLB",
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_morph=True,
        export_morph_normal=False,
        export_skins=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
    )
    print(f"[apply_mixamo_mocap] OK -> {dst_path} ({dst_path.stat().st_size / 1024.0:.1f} KB, {len(all_final)} animacoes NLA)")


if __name__ == "__main__":
    main()
