"""
Aplica animacoes reais de mocap Mixamo (.fbx em raw_models/mocap/) sobre a Miriam
(raw_models/protagonist_hands_rebuilt.glb) usando World-Space Delta Retargeting no Blender 5.3,
com IK ortonormal sem singularidade (-pole), continuidade de hemisferio de quaternions em TODOS
os frames e clipes dedicados e autocontidos para cada estado (zero overlay local quebrado!).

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

ARM_BONES = [
    "mixamorig:LeftShoulder",
    "mixamorig:LeftArm",
    "mixamorig:LeftForeArm",
    "mixamorig:LeftHand",
    "mixamorig:RightShoulder",
    "mixamorig:RightArm",
    "mixamorig:RightForeArm",
    "mixamorig:RightHand",
]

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


def sanitize_action_hemisphere(act) -> None:
    """Garante continuidade de hemisferio (dot >= 0) em todas as curvas quaternion de uma Action existente."""
    fcurves = []
    if hasattr(act, "layers") and len(act.layers) > 0:
        for layer in act.layers:
            for strip in layer.strips:
                for cb in strip.channelbags:
                    fcurves.extend(cb.fcurves)
    elif hasattr(act, "fcurves"):
        fcurves = list(act.fcurves)

    by_path: dict[str, dict[int, object]] = {}
    for fc in fcurves:
        if fc.data_path.endswith("rotation_quaternion"):
            by_path.setdefault(fc.data_path, {})[fc.array_index] = fc

    for dp, comps in by_path.items():
        if len(comps) != 4:
            continue
        n_keys = min(len(comps[i].keyframe_points) for i in range(4))
        prev_q = None
        for k in range(n_keys):
            q = Quaternion((
                comps[0].keyframe_points[k].co[1],
                comps[1].keyframe_points[k].co[1],
                comps[2].keyframe_points[k].co[1],
                comps[3].keyframe_points[k].co[1],
            )).normalized()
            if prev_q is not None and prev_q.dot(q) < 0.0:
                q = -q
            for ci in range(4):
                comps[ci].keyframe_points[k].co[1] = q[ci]
            prev_q = q
        for ci in range(4):
            comps[ci].update()


def main() -> None:
    src_path, dst_path = parse_args()
    print(f"[apply_mixamo_mocap] Fonte Miriam: {src_path}")

    # 27 animacoes de mocap real autocontidas (zero overlay cruzado quebrado em runtime!)
    # (target_name, rel_fbx, n_samples, out_len, mode, loop)
    SPECS = [
        # Locomocao geral & furtividade (bracos relaxados + lanterna tatica limpa na mao esquerda)
        ("Idle_Female",              "female/idle.fbx",                      16, 60, "female_idle",        True),
        ("Walk_Female",              "female/walking.fbx",                   16, 28, "female_walk",        True),
        ("Run_Female",               "female/running.fbx",                   14, 18, "female_run",         True),
        ("Crouch_Idle",              "pro_rifle/idle crouching.fbx",         10, 48, "crouch_idle",        True),
        ("Crouch_Walk",              "pro_rifle/walk crouching forward.fbx", 14, 28, "crouch_walk",        True),

        # Pistola Glock 19 — mira Harries (lanterna colada sob a Glock, +Z=1.0) em TODOS os estados
        ("Aim_Idle",                 "pistol/pistol idle.fbx",               10, 42, "pistol_aim",         True),
        ("Pistol_Walk",              "pistol/pistol walk.fbx",               14, 24, "pistol_walk",        True),
        ("Aim_Turn_Left",            "pro_rifle/turn 90 left.fbx",           12, 24, "pistol_turn_l",      True),
        ("Aim_Turn_Right",           "pro_rifle/turn 90 right.fbx",          12, 24, "pistol_turn_r",      True),
        ("Crouch_Pistol_Aim",        "pistol/pistol kneeling idle.fbx",      10, 44, "crouch_pistol_aim",  True),
        ("Crouch_Pistol_Walk",       "pro_rifle/walk crouching forward.fbx", 14, 28, "crouch_pistol_walk", True),
        ("Crouch_Turn_Left",         "pro_rifle/crouching turn 90 left.fbx", 12, 28, "crouch_p_turn_l",    True),
        ("Crouch_Turn_Right",        "pro_rifle/crouching turn 90 right.fbx",12, 28, "crouch_p_turn_r",    True),

        # Rifle M4 & Escopeta — patrulha low-ready (2 maos diagonal) + mira (coronha no ombro + palma esq. supinada)
        ("LongGun_Idle",             "pro_rifle/idle.fbx",                   10, 48, "lg_idle",            True),
        ("LongGun_Walk",             "pro_rifle/walk forward.fbx",           14, 26, "lg_walk",            True),
        ("LongGun_Run",              "pro_rifle/sprint forward.fbx",         12, 18, "lg_run",             True),
        ("LongGun_Aim",              "pro_rifle/idle aiming.fbx",            10, 48, "lg_aim",             True),
        ("LongGun_Aim_Walk",         "pro_rifle/walk forward.fbx",           14, 26, "lg_aim_walk",        True),
        ("LongGun_Turn_Left",        "pro_rifle/turn 90 left.fbx",           12, 24, "lg_turn_l",          True),
        ("LongGun_Turn_Right",       "pro_rifle/turn 90 right.fbx",          12, 24, "lg_turn_r",          True),
        ("Crouch_LongGun_Idle",      "pro_rifle/idle crouching.fbx",         10, 48, "crouch_lg_idle",     True),
        ("Crouch_LongGun_Walk",      "pro_rifle/walk crouching forward.fbx", 14, 28, "crouch_lg_walk",     True),
        ("Crouch_LongGun_Aim",       "pro_rifle/idle crouching aiming.fbx",  10, 48, "crouch_lg_aim",      True),
        ("Crouch_LongGun_Aim_Walk",  "pro_rifle/walk crouching forward.fbx", 14, 28, "crouch_lg_aim_walk", True),
        ("Crouch_LongGun_Turn_Left", "pro_rifle/crouching turn 90 left.fbx", 12, 28, "crouch_lg_turn_l",   True),
        ("Crouch_LongGun_Turn_Right","pro_rifle/crouching turn 90 right.fbx",12, 28, "crouch_lg_turn_r",   True),

        # Morte real do pack Mixamo
        ("Death_Fall",               "pro_rifle/death from the front.fbx",   26, 48, "death_front",        False),
    ]

    # 1. Amostra cada FBX unico apenas 1 vez (cache por rel_fbx + n_samples + sample_loop)
    TURN_MODES = {
        "pistol_turn_l", "pistol_turn_r", "crouch_p_turn_l", "crouch_p_turn_r",
        "lg_turn_l", "lg_turn_r", "crouch_lg_turn_l", "crouch_lg_turn_r",
    }
    fbx_cache: dict[tuple[str, int, bool], dict] = {}
    mocap_cache: dict[str, dict] = {}
    for target_name, rel_fbx, n_samp, _out_len, mode, loop in SPECS:
        p = MOCAP_DIR / rel_fbx
        if not p.is_file():
            raise FileNotFoundError(f"FBX mocap ausente: {p}")
        sample_loop = loop and (mode not in TURN_MODES)
        key = (rel_fbx, n_samp, sample_loop)
        if key not in fbx_cache:
            fbx_cache[key] = sample_fbx_world_deltas(p, n_samp, loop=sample_loop)
        mocap_cache[target_name] = fbx_cache[key]
    print(f"[apply_mixamo_mocap] {len(fbx_cache)} FBXs unicos amostrados para {len(SPECS)} clipes.")

    # 2. Carrega Miriam (ja com maos reconstruidas, GripRight/GripLeft e animacoes de agarrao/dano)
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

    # Preserva Hit_Bite, Grab_Struggle, Shove_Push (e higieniza hemisferio!).
    # Shoot_Recoil, LongGun_Recoil e Reload_Pistol serao re-gravados SOBRE a base Mixamo (zero salto de 40 deg!).
    KEEP_EXISTING = {"Hit_Bite", "Grab_Struggle", "Shove_Push"}
    existing_actions = {}
    for act in list(bpy.data.actions):
        if act.name in KEEP_EXISTING:
            sanitize_action_hemisphere(act)
            existing_actions[act.name] = act

    if arm_obj.animation_data:
        for tr in list(arm_obj.animation_data.nla_tracks):
            arm_obj.animation_data.nla_tracks.remove(tr)
        arm_obj.animation_data.action = None
    else:
        arm_obj.animation_data_create()

    def reset_pose() -> None:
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

    # Vetores auxiliares em rest-pose (identicos a rebuild_hands_blender.py!)
    lf_m_rest = dst_rest_w_rot["mixamorig:LeftForeArm"]
    lh_m_rest = dst_rest_w_rot["mixamorig:LeftHand"]
    l_palm_in_lf = (lf_m_rest.inverted() @ (lh_m_rest @ L_PALM_IN_LH)).normalized()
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

    def set_q(bname: str, deg_x: float, deg_y: float, deg_z: float) -> None:
        b = pb[bname]
        b.rotation_mode = "QUATERNION"
        b.rotation_quaternion = Euler((math.radians(deg_x), math.radians(deg_y), math.radians(deg_z)), "XYZ").to_quaternion().normalized()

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

    def guide_torso_yaw(target_spine2_deg: float, strength: float = 0.85, head_lock: float = 0.92) -> None:
        """Alinha Spine/Spine1/Spine2 suavemente para o angulo de mira/patrulha ideal e trava a cabeca olhando a frente (0 deg)."""
        cur_sp2 = get_bone_world_yaw("mixamorig:Spine2")
        diff = math.radians(target_spine2_deg) - cur_sp2
        while diff > math.pi:
            diff -= 2.0 * math.pi
        while diff < -math.pi:
            diff += 2.0 * math.pi
        corr = diff * strength
        rotate_bone_world_z("mixamorig:Spine",  corr * 0.42)
        rotate_bone_world_z("mixamorig:Spine1", corr * 0.34)
        rotate_bone_world_z("mixamorig:Spine2", corr * 0.24)
        cur_hd = get_bone_world_yaw("mixamorig:Head")
        hd_corr = -cur_hd * head_lock
        rotate_bone_world_z("mixamorig:Neck", hd_corr * 0.45)
        rotate_bone_world_z("mixamorig:Head", hd_corr * 0.55)

    def aim_bone_y_and_roll(bname: str, target_y_w: Vector, target_ref_local: Vector, target_ref_w: Vector) -> None:
        """Solver ortonormal direto (identico a rebuild_hands_blender.py): ZERO singularidade 180 deg!"""
        b = pb[bname]
        parent = b.parent
        bpy.context.view_layer.update()
        p_pose_w = (arm_obj.matrix_world @ parent.matrix).to_3x3().normalized() if parent else Matrix.Identity(3)
        rel_rest = (parent.bone.matrix_local.inverted() @ b.bone.matrix_local).to_3x3().normalized() if parent else b.bone.matrix_local.to_3x3().normalized()
        base_w = p_pose_w @ rel_rest
        y_des = target_y_w.normalized()
        ref_w_perp = target_ref_w - y_des * target_ref_w.dot(y_des)
        if ref_w_perp.length < 1e-4:
            fallback = Vector((0.0, 0.0, 1.0)) if abs(y_des.z) < 0.9 else Vector((1.0, 0.0, 0.0))
            ref_w_perp = fallback - y_des * fallback.dot(y_des)
        ref_w_perp.normalize()
        ref_l_perp = Vector((target_ref_local.x, 0.0, target_ref_local.z))
        if ref_l_perp.length < 1e-4:
            ref_l_perp = Vector((0.0, 0.0, 1.0))
        ref_l_perp.normalize()
        l_x = ref_l_perp
        l_y = Vector((0.0, 1.0, 0.0))
        l_z = l_x.cross(l_y).normalized()
        w_x = ref_w_perp
        w_y = y_des
        w_z = w_x.cross(w_y).normalized()
        R_des = Matrix((w_x, w_y, w_z)).transposed() @ Matrix((l_x, l_y, l_z)).transposed().inverted()
        b.rotation_mode = "QUATERNION"
        b.rotation_quaternion = (base_w.inverted() @ R_des).to_quaternion().normalized()
        bpy.context.view_layer.update()

    def solve_two_bone_ik_arm(side: str, target_wrist_w: Vector, pole_dir_w: Vector, roll_ref_local: Vector, roll_ref_w: Vector) -> None:
        """2-Bone IK com -pole no umero (identico a rebuild_hands_blender.py — ZERO torcao de 180 deg no ombro!)."""
        arm_b = f"mixamorig:{side}Arm"
        fore_b = f"mixamorig:{side}ForeArm"
        hand_b = f"mixamorig:{side}Hand"
        bpy.context.view_layer.update()
        sh_pos = arm_obj.matrix_world @ pb[arm_b].head
        l1 = (arm_obj.matrix_world @ pb[fore_b].head - sh_pos).length
        l2 = (arm_obj.matrix_world @ pb[hand_b].head - (arm_obj.matrix_world @ pb[fore_b].head)).length
        to_t = target_wrist_w - sh_pos
        d = max(0.06, min(to_t.length, (l1 + l2) * 0.988))
        fwd = to_t.normalized()
        cos_a = max(-1.0, min(1.0, (l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d)))
        ang_a = math.acos(cos_a)
        pole = pole_dir_w - fwd * pole_dir_w.dot(fwd)
        pole = pole.normalized() if pole.length > 1e-4 else Vector((0.0, 0.0, -1.0))
        dir_upper = (fwd * math.cos(ang_a) + pole * math.sin(ang_a)).normalized()
        elbow_pos = sh_pos + dir_upper * l1
        dir_fore = (target_wrist_w - elbow_pos).normalized()
        # ATENCAO CRITICA (ERR-031): -pole mantem a face anterior do braco (colZ) para FRENTE/CIMA sem torcer o ombro!
        aim_bone_y_and_roll(arm_b, dir_upper, Vector((0.0, 0.0, 1.0)), -pole)
        aim_bone_y_and_roll(fore_b, dir_fore, roll_ref_local, roll_ref_w)
        bpy.context.view_layer.update()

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

    def pose_left_flashlight_relaxed(sway_l: float = 0.0, crouch: bool = False, tilt_z: float = -0.35) -> None:
        """Braco esquerdo limpo e natural segurando lanterna tatica a frente (identico ao 4d93c5d aprovado!)."""
        if not crouch:
            set_q("mixamorig:LeftShoulder", -2.0, 2.0, 6.0)
            aim_bone_y_and_roll("mixamorig:LeftArm", Vector((0.26, -0.14 + sway_l, -0.95)), Vector((0.0, 0.0, 1.0)), Vector((-0.60, -0.76, -0.20)))
            aim_bone_y_and_roll("mixamorig:LeftForeArm", Vector((-0.24, -0.84 + sway_l, -0.46)), fl_beam_in_lf, Vector((0.0, -0.94, tilt_z)))
        else:
            set_q("mixamorig:LeftShoulder", -2.0, 4.0, 4.0)
            aim_bone_y_and_roll("mixamorig:LeftArm", Vector((0.18, 0.06 + sway_l, -0.98)), Vector((0.0, 0.0, 1.0)), Vector((-0.60, -0.76, -0.20)))
            aim_bone_y_and_roll("mixamorig:LeftForeArm", Vector((-0.24, -0.88 + sway_l, -0.38)), fl_beam_in_lf, Vector((0.0, -0.95, -0.28)))
        align_left_hand_flashlight(Vector((0.0, -0.94, tilt_z)).normalized())

    def pose_right_arm_relaxed(sway_r: float = 0.0, crouch: bool = False) -> None:
        """Braco direito relaxado natural (elimina ghost-rifle em Crouch_Idle e Crouch_Walk!)."""
        if not crouch:
            set_q("mixamorig:RightShoulder", 0.0, 0.0, -8.0)
            aim_bone_y_and_roll("mixamorig:RightArm", Vector((-0.14, 0.06 + sway_r, -0.985)), Vector((0.0, 0.0, 1.0)), Vector((0.35, -0.92, 0.0)))
            aim_bone_y_and_roll("mixamorig:RightForeArm", Vector((-0.10, -0.22 + sway_r, -0.97)), Vector((0.0, 0.0, 1.0)), Vector((0.75, -0.65, 0.0)))
            set_q("mixamorig:RightHand", 0.0, 0.0, -6.0)
        else:
            set_q("mixamorig:RightShoulder", 4.0, 2.0, -10.0)
            aim_bone_y_and_roll("mixamorig:RightArm", Vector((-0.12, 0.14 + sway_r, -0.98)), Vector((0.0, 0.0, 1.0)), Vector((0.35, -0.92, 0.0)))
            aim_bone_y_and_roll("mixamorig:RightForeArm", Vector((0.08, -0.82 + sway_r, -0.56)), Vector((0.0, 0.0, 1.0)), Vector((0.80, -0.55, 0.0)))
            set_q("mixamorig:RightHand", 0.0, 0.0, -6.0)
        bpy.context.view_layer.update()

    def pose_long_gun_low_ready(breath: float = 0.0, crouch: bool = False) -> None:
        """Patrulha low-ready (2 maos na diagonal na frente do peito, fiel a 'PRONTA/PATRULHA' — ZERO arma nas costas!)."""
        set_q("mixamorig:RightShoulder", 2.0, 6.0, -4.0)
        set_q("mixamorig:LeftShoulder", 2.0, 14.0, 4.0)
        bpy.context.view_layer.update()
        sh_r = arm_obj.matrix_world @ pb["mixamorig:RightArm"].head
        des_fwd = Vector((0.54, -0.71, (-0.42 if crouch else -0.45) + 0.012 * breath)).normalized()
        des_up = Vector((-0.24, -0.34, 0.91)).normalized()
        left_side = des_up.cross(des_fwd).normalized()
        target_rh = Vector((sh_r.x - 0.015, sh_r.y - 0.185, sh_r.z - (0.28 if crouch else 0.32) + 0.008 * breath))
        solve_two_bone_ik_arm("Right", target_rh, Vector((-0.78, 0.45, -0.42)), Vector((0.0, 0.0, 1.0)), Vector((0.35, -0.65, 0.65)))
        align_right_hand_for_gun(des_fwd, des_up)
        rh_w = arm_obj.matrix_world @ pb["mixamorig:RightHand"].head
        target_lh = rh_w + des_fwd * 0.242 - des_up * 0.012 + left_side * 0.036
        des_palm = (des_up * 0.84 - left_side * 0.54).normalized()
        des_finger = (-left_side * 0.72 + des_fwd * 0.38 + des_up * 0.56).normalized()
        solve_two_bone_ik_arm("Left", target_lh, Vector((0.48, 0.28, -0.83)), l_palm_in_lf, des_palm)
        align_left_hand_palm(des_palm, des_finger)

    def pose_long_gun_aim(recoil: float = 0.0, breath: float = 0.0) -> None:
        """Mira Rifle/Escopeta: coronha apoiada NA FRENTE do ombro direito + palma esquerda supinada (+Z >= 0.85)!"""
        set_q("mixamorig:RightShoulder", -2.0, 8.0 - 6.0 * recoil, 4.0)
        set_q("mixamorig:LeftShoulder", -2.0, 32.0, 8.0)
        bpy.context.view_layer.update()
        sh_r = arm_obj.matrix_world @ pb["mixamorig:RightArm"].head
        pitch_up = 0.14 * recoil + 0.006 * breath
        des_fwd = Vector((0.0, -math.cos(pitch_up), math.sin(pitch_up))).normalized()
        des_up = Vector((0.0, math.sin(pitch_up), math.cos(pitch_up))).normalized()
        left_side = Vector((1.0, 0.0, 0.0))
        target_rh = Vector((
            sh_r.x + 0.015,
            sh_r.y - 0.285 + 0.036 * recoil,
            sh_r.z - 0.048 + 0.014 * recoil + 0.004 * breath,
        ))
        solve_two_bone_ik_arm("Right", target_rh, Vector((-0.56, 0.26, -0.78)), Vector((0.0, 0.0, 1.0)), Vector((0.20, -0.30, 0.93)))
        align_right_hand_for_gun(des_fwd, des_up)
        rh_w = arm_obj.matrix_world @ pb["mixamorig:RightHand"].head
        target_lh = rh_w + des_fwd * 0.245 + des_up * 0.036 + left_side * 0.058
        des_palm = (des_up * 0.86 - left_side * 0.51).normalized()
        des_finger = (-left_side * 0.52 + des_up * 0.80 + des_fwd * 0.28).normalized()
        solve_two_bone_ik_arm("Left", target_lh, Vector((0.26, 0.14, -0.95)), l_palm_in_lf, des_palm)
        align_left_hand_palm(des_palm, des_finger)

    def pose_pistol_harries(recoil: float = 0.0, breath: float = 0.0) -> None:
        """Mira Pistola Glock 19 Harries: cano reto a frente (+Z=1.0) + lanterna colada sob o punho direito!"""
        set_q("mixamorig:RightShoulder", 0.0, 8.0 - 6.0 * recoil, 8.0)
        set_q("mixamorig:LeftShoulder", -2.0, 16.0, 6.0)
        bpy.context.view_layer.update()
        sh_r = arm_obj.matrix_world @ pb["mixamorig:RightArm"].head
        pitch_up = 0.22 * recoil + 0.006 * breath
        des_fwd = Vector((0.0, -math.cos(pitch_up), math.sin(pitch_up))).normalized()
        des_up = Vector((0.0, math.sin(pitch_up), math.cos(pitch_up))).normalized()
        target_rh = Vector((
            sh_r.x + 0.070,
            sh_r.y - 0.448 + 0.042 * recoil,
            sh_r.z - 0.052 + 0.058 * recoil + 0.004 * breath,
        ))
        solve_two_bone_ik_arm("Right", target_rh, Vector((-0.62, 0.15, -0.77)), Vector((0.0, 0.0, 1.0)), Vector((0.25, -0.35, 0.90)))
        align_right_hand_for_gun(des_fwd, des_up)
        rh_w = arm_obj.matrix_world @ pb["mixamorig:RightHand"].head
        target_lh = Vector((rh_w.x + 0.068, rh_w.y + 0.042, rh_w.z - 0.064 + 0.004 * breath))
        des_beam = Vector((0.0, -math.cos(pitch_up * 0.45), math.sin(pitch_up * 0.45) - 0.02)).normalized()
        solve_two_bone_ik_arm("Left", target_lh, Vector((0.55, -0.15, -0.82)), fl_beam_in_lf, des_beam)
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

    def bake_pose_list(target_name: str, baked: list[dict], out_len: int, dz_shift: float, loop: bool) -> object:
        """Escreve uma lista de poses garantindo continuidade de hemisferio (dot >= 0) em TODOS os ossos!"""
        if loop and len(baked) >= 2:
            baked[-1] = {
                "hips_loc": baked[0]["hips_loc"].copy(),
                **{bn: baked[0][bn].copy() for bn in KEY_BONES},
            }

        # Continuidade estrita de hemisferio (ERR-031): NENHUM quaternion pula de q para -q!
        for i in range(1, len(baked)):
            for bn in KEY_BONES:
                prev_q = baked[i - 1][bn]
                cur_q = baked[i][bn]
                if prev_q.dot(cur_q) < 0.0:
                    baked[i][bn] = -cur_q

        act = create_fresh_action(target_name)
        for i, bpose in enumerate(baked):
            frame_num = int(round((i / float(max(1, len(baked) - 1))) * out_len))
            pb["mixamorig:Hips"].location = bpose["hips_loc"].copy()
            pb["mixamorig:Hips"].location.y += dz_shift
            for bn in KEY_BONES:
                pb[bn].rotation_mode = "QUATERNION"
                pb[bn].rotation_quaternion = bpose[bn]
            key_all(frame_num)
        return act

    new_actions = {}
    base_frames_for_combat = {}  # guarda frame 0 de Aim_Idle e LongGun_Aim para Recoil & Reload!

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
        max_arm_step_deg = 0.0
        min_gun_neg_y = 9.0
        max_gun_abs_z = 0.0
        min_palm_z = 9.0

        for idx, fr in enumerate(f_list):
            reset_pose()
            phase = 2.0 * math.pi * (idx / float(max(1, len(f_list) - 1)))
            br = math.sin(phase)

            # 1. Altura vertical relativa do mocap no Hips (In Place: X/Z horizontais = 0!)
            pb["mixamorig:Hips"].location = Vector((0.0, fr["hips_dz"] / arm_obj.scale.x, 0.0))

            # 2. Para turn 90 left/right, desconta o root-yaw progressivo para virar ciclo In-Place limpo!
            yaw_cancel = -(fr["hips_yaw"] - y_start) if mode in TURN_MODES else 0.0
            R_cancel = Matrix.Rotation(yaw_cancel, 3, "Z")

            # 3. Aplica World-Space Delta Retargeting de cima para baixo na hierarquia!
            deltas = fr["deltas"]
            for bn in KEY_BONES:
                if bn in deltas and bn in dst_rest_w_rot:
                    R_target_w = (R_cancel @ deltas[bn]) @ dst_rest_w_rot[bn]
                    set_bone_world_rot(bn, R_target_w)

            # 4. Estabilizacao de tronco + postura de bracos limpa e especifica por modo
            if mode == "female_idle":
                guide_torso_yaw(0.0, 0.35, 0.45)
                pose_left_flashlight_relaxed(-0.012 * br, False, -0.35)
            elif mode == "female_walk":
                hips_y = get_bone_world_yaw("mixamorig:Hips")
                rotate_bone_world_z("mixamorig:Hips", -hips_y * 0.72)
                guide_torso_yaw(0.0, 0.96, 0.95)
                lfx = (arm_obj.matrix_world @ pb["mixamorig:LeftFoot"].head).x
                rfx = (arm_obj.matrix_world @ pb["mixamorig:RightFoot"].head).x
                if (lfx - rfx) < 0.12:
                    pb["mixamorig:LeftUpLeg"].rotation_quaternion = (pb["mixamorig:LeftUpLeg"].rotation_quaternion @ Euler((0.0, 0.0, math.radians(-3.2)), "XYZ").to_quaternion()).normalized()
                    pb["mixamorig:RightUpLeg"].rotation_quaternion = (pb["mixamorig:RightUpLeg"].rotation_quaternion @ Euler((0.0, 0.0, math.radians(3.2)), "XYZ").to_quaternion()).normalized()
                    bpy.context.view_layer.update()
                pose_left_flashlight_relaxed(0.06 * math.cos(phase), False, -0.32)
                spine2_yaws.append(math.degrees(get_bone_world_yaw("mixamorig:Spine2")))
            elif mode == "female_run":
                guide_torso_yaw(0.0, 0.75, 0.85)
                lfx = (arm_obj.matrix_world @ pb["mixamorig:LeftFoot"].head).x
                rfx = (arm_obj.matrix_world @ pb["mixamorig:RightFoot"].head).x
                if (lfx - rfx) < 0.10:
                    pb["mixamorig:LeftUpLeg"].rotation_quaternion = (pb["mixamorig:LeftUpLeg"].rotation_quaternion @ Euler((0.0, 0.0, math.radians(-4.0)), "XYZ").to_quaternion()).normalized()
                    pb["mixamorig:RightUpLeg"].rotation_quaternion = (pb["mixamorig:RightUpLeg"].rotation_quaternion @ Euler((0.0, 0.0, math.radians(4.0)), "XYZ").to_quaternion()).normalized()
                    bpy.context.view_layer.update()
                pose_left_flashlight_relaxed(0.10 * math.cos(phase), False, -0.28)
            elif mode in ("crouch_idle", "crouch_walk"):
                # Alinha tronco suavemente p/ frente e remove ghost-rifle do pack pro_rifle!
                hips_y = get_bone_world_yaw("mixamorig:Hips")
                rotate_bone_world_z("mixamorig:Hips", (-math.radians(12.0) - hips_y) * 0.55)
                guide_torso_yaw(-6.0, 0.85, 0.90)
                sw = 0.08 * math.cos(phase) if mode == "crouch_walk" else 0.01 * br
                pose_right_arm_relaxed(sw, True)
                pose_left_flashlight_relaxed(-sw * 0.7, True, -0.28)
            elif mode in ("pistol_aim", "pistol_walk", "pistol_turn_l", "pistol_turn_r", "crouch_pistol_aim", "crouch_pistol_walk", "crouch_p_turn_l", "crouch_p_turn_r"):
                # Tronco estavel em postura de pistola (-14 deg) enquanto pernas/quadril executam o mocap real!
                guide_torso_yaw(-14.0, 0.92, 0.95)
                pose_pistol_harries(0.0, br)
            elif mode in ("lg_idle", "lg_walk", "lg_run", "crouch_lg_idle", "crouch_lg_walk"):
                # Tronco estavel p/ patrulha low-ready (-12 deg) com Rifle/Escopeta sempre na frente do peito!
                guide_torso_yaw(-12.0, 0.88, 0.92)
                pose_long_gun_low_ready(br, crouch=(mode in ("crouch_lg_idle", "crouch_lg_walk")))
            elif mode in ("lg_aim", "lg_aim_walk", "lg_turn_l", "lg_turn_r", "crouch_lg_aim", "crouch_lg_aim_walk", "crouch_lg_turn_l", "crouch_lg_turn_r"):
                # Postura bladed ideal (-22 deg no peito, cabeca 0 deg) -> ombro direito a frente sem nunca clipar nas costas!
                guide_torso_yaw(-22.0, 0.92, 0.96)
                pose_long_gun_aim(0.0, br)
            elif mode == "death_front":
                pass

            bpy.context.view_layer.update()
            lfx2 = (arm_obj.matrix_world @ pb["mixamorig:LeftFoot"].head).x
            rfx2 = (arm_obj.matrix_world @ pb["mixamorig:RightFoot"].head).x
            min_fsep = min(min_fsep, lfx2 - rfx2)

            if mode == "death_front":
                mz = get_min_z(all_verts_step)
                pb["mixamorig:Hips"].location.y += (0.015 - mz) / arm_obj.scale.x
                bpy.context.view_layer.update()
            else:
                mz = get_min_z(sole_verts)
                min_all_z = min(min_all_z, mz)

            # Telemetria por frame
            rh_m = (arm_obj.matrix_world @ pb["mixamorig:RightHand"].matrix).to_3x3().normalized()
            gun_fwd = (rh_m @ R_GUN_IN_RH).col[2].normalized()
            min_gun_neg_y = min(min_gun_neg_y, -gun_fwd.y)
            max_gun_abs_z = max(max_gun_abs_z, abs(gun_fwd.z))
            lh_m = (arm_obj.matrix_world @ pb["mixamorig:LeftHand"].matrix).to_3x3().normalized()
            lpalm = (lh_m @ L_PALM_IN_LH).normalized()
            min_palm_z = min(min_palm_z, lpalm.z)

            pose_snap = {
                "hips_loc": pb["mixamorig:Hips"].location.copy(),
                **{bn: pb[bn].rotation_quaternion.copy() for bn in KEY_BONES},
            }
            if baked:
                for abn in ARM_BONES:
                    d = min(1.0, abs(baked[-1][abn].dot(pose_snap[abn])))
                    max_arm_step_deg = max(max_arm_step_deg, math.degrees(2.0 * math.acos(d)))
            baked.append(pose_snap)

        dz_shift = 0.0 if mode == "death_front" else (-min_all_z / arm_obj.scale.x)
        if target_name in ("Aim_Idle", "LongGun_Aim"):
            base_frames_for_combat[target_name] = (f_list[0], dz_shift)

        act = bake_pose_list(target_name, baked, out_len, dz_shift, loop)
        new_actions[target_name] = act

        # Validacao rigida em tempo de build (ERR-031): falha IMEDIATAMENTE se houver flip de braco ou cano torto!
        is_aim_mode = mode in (
            "pistol_aim", "pistol_walk", "pistol_turn_l", "pistol_turn_r",
            "crouch_pistol_aim", "crouch_pistol_walk", "crouch_p_turn_l", "crouch_p_turn_r",
            "lg_aim", "lg_aim_walk", "lg_turn_l", "lg_turn_r",
            "crouch_lg_aim", "crouch_lg_aim_walk", "crouch_lg_turn_l", "crouch_lg_turn_r",
        )
        is_lg_aim = mode in (
            "lg_aim", "lg_aim_walk", "lg_turn_l", "lg_turn_r",
            "crouch_lg_aim", "crouch_lg_aim_walk", "crouch_lg_turn_l", "crouch_lg_turn_r",
        )
        step_limit = 65.0 if mode == "death_front" else 35.0
        if max_arm_step_deg > step_limit:
            raise RuntimeError(f"FALHA SANIDADE BRACO em {target_name}: salto de {max_arm_step_deg:.1f}deg > {step_limit}deg!")
        if is_aim_mode and (min_gun_neg_y < 0.96 or max_gun_abs_z > 0.15):
            raise RuntimeError(f"FALHA CANO EM MIRA em {target_name}: min(-gunY)={min_gun_neg_y:.2f} max|gunZ|={max_gun_abs_z:.2f}!")
        if is_lg_aim and min_palm_z < 0.78:
            raise RuntimeError(f"FALHA PALMA SUPINADA em {target_name}: min_palm_z={min_palm_z:.2f} < 0.78!")

        extra = ""
        if spine2_yaws:
            extra = f" sp2_span={max(spine2_yaws)-min(spine2_yaws):.2f}deg"
        elif is_lg_aim:
            extra = f" gunFwd>={min_gun_neg_y:.2f} |gunZ|<={max_gun_abs_z:.2f} palmZ>={min_palm_z:+.2f}"
        elif is_aim_mode:
            extra = f" gunFwd>={min_gun_neg_y:.2f} |gunZ|<={max_gun_abs_z:.2f}"
        elif mode == "death_front":
            bpy.context.scene.frame_set(out_len)
            bpy.context.view_layer.update()
            hz = (arm_obj.matrix_world @ pb["mixamorig:Head"].head).z
            extra = f" final_head_z={hz:.3f}m"
        print(f"  [MOCAP] {target_name:24s} maxArmStep={max_arm_step_deg:4.1f}deg fsep={min_fsep:.2f}m{extra}")

    # 3. Re-grava Shoot_Recoil, LongGun_Recoil e Reload_Pistol SOBRE a exata postura Mixamo (zero salto de 40 deg!)
    def apply_base_frame(fr: dict) -> None:
        reset_pose()
        pb["mixamorig:Hips"].location = Vector((0.0, fr["hips_dz"] / arm_obj.scale.x, 0.0))
        deltas = fr["deltas"]
        for bn in KEY_BONES:
            if bn in deltas and bn in dst_rest_w_rot:
                set_bone_world_rot(bn, deltas[bn] @ dst_rest_w_rot[bn])

    # 3a. Shoot_Recoil (base = Aim_Idle frame 0)
    fr_p, dz_p = base_frames_for_combat["Aim_Idle"]
    baked_sr = []
    for rec in [0.0, 1.0, 0.38, -0.06, 0.0]:
        apply_base_frame(fr_p)
        guide_torso_yaw(-14.0, 0.92, 0.95)
        pose_pistol_harries(recoil=rec, breath=0.0)
        bpy.context.view_layer.update()
        baked_sr.append({
            "hips_loc": pb["mixamorig:Hips"].location.copy(),
            **{bn: pb[bn].rotation_quaternion.copy() for bn in KEY_BONES},
        })
    new_actions["Shoot_Recoil"] = bake_pose_list("Shoot_Recoil", baked_sr, 10, dz_p, False)
    print("  [COMBAT] Shoot_Recoil             re-gravado sobre base Mixamo Aim_Idle (0 deg snap)")

    # 3b. LongGun_Recoil (base = LongGun_Aim frame 0)
    fr_lg, dz_lg = base_frames_for_combat["LongGun_Aim"]
    baked_lgr = []
    for rec in [0.0, 1.0, 0.42, -0.05, 0.0]:
        apply_base_frame(fr_lg)
        guide_torso_yaw(-22.0, 0.92, 0.96)
        pose_long_gun_aim(recoil=rec, breath=0.0)
        bpy.context.view_layer.update()
        baked_lgr.append({
            "hips_loc": pb["mixamorig:Hips"].location.copy(),
            **{bn: pb[bn].rotation_quaternion.copy() for bn in KEY_BONES},
        })
    new_actions["LongGun_Recoil"] = bake_pose_list("LongGun_Recoil", baked_lgr, 10, dz_lg, False)
    print("  [COMBAT] LongGun_Recoil           re-gravado sobre base Mixamo LongGun_Aim (0 deg snap)")

    # 3c. Reload_Pistol (base = Aim_Idle frame 0 — pernas firmes, maos recarregam na frente do peito!)
    baked_rl = []
    for step_t, l_off in [
        (0.0, None),
        (1.0, Vector((0.14, 0.12, -0.24))),
        (1.0, Vector((0.02, 0.02, -0.07))),
        (0.8, Vector((0.01, -0.02, 0.02))),
        (0.0, None),
    ]:
        apply_base_frame(fr_p)
        guide_torso_yaw(-14.0, 0.92, 0.95)
        if step_t <= 0.01:
            pose_pistol_harries(0.0, 0.0)
        else:
            set_q("mixamorig:RightShoulder", 0.0, 10.0, 4.0)
            set_q("mixamorig:LeftShoulder", -2.0, 12.0, 4.0)
            bpy.context.view_layer.update()
            sh_r = arm_obj.matrix_world @ pb["mixamorig:RightArm"].head
            target_rh = Vector((sh_r.x + 0.14, sh_r.y - 0.30, sh_r.z - 0.12))
            solve_two_bone_ik_arm("Right", target_rh, Vector((-0.65, 0.25, -0.72)), Vector((0.0, 0.0, 1.0)), Vector((0.25, -0.35, 0.90)))
            align_right_hand_for_gun(Vector((0.25, -0.82, 0.50)).normalized(), Vector((0.0, 0.0, 1.0)))
            rh_w = arm_obj.matrix_world @ pb["mixamorig:RightHand"].head
            solve_two_bone_ik_arm("Left", rh_w + l_off, Vector((0.55, -0.10, -0.82)), fl_beam_in_lf, Vector((0.0, -0.95, -0.20)))
            align_left_hand_flashlight(Vector((0.0, -0.95, -0.20)).normalized())
        bpy.context.view_layer.update()
        baked_rl.append({
            "hips_loc": pb["mixamorig:Hips"].location.copy(),
            **{bn: pb[bn].rotation_quaternion.copy() for bn in KEY_BONES},
        })
    new_actions["Reload_Pistol"] = bake_pose_list("Reload_Pistol", baked_rl, 22, dz_p, False)
    print("  [COMBAT] Reload_Pistol            re-gravado sobre base Mixamo Aim_Idle (0 deg snap)")

    # 4. Reconstroi NLA com todas as 33 animacoes (27 mocap + 3 combate alinhados + 3 agarrao/mordida)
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
