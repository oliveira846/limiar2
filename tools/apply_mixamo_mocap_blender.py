"""
Aplica animacoes reais de mocap Mixamo (.fbx em raw_models/mocap/) sobre a Miriam
(raw_models/protagonist_hands_rebuilt.glb) usando World-Space Delta Retargeting no Blender 5.3:
- Solver IK ortonormal direto sem singularidade com -pole (zero torcao 180 deg)
- Continuidade estrita de hemisferio de quaternions em TODOS os ossos/frames (ERR-031)
- Postura feminina elegante (base Female_Locomotion_Pack em patrulha/caminhada + feminize_posture nos clipes de combate/agachar)
- Pegada lateral natural na lanterna (palma na lateral da lanterna, polegar em cima — zero mao por baixo/torta!)
- Mao esquerda alcancando e segurando o CANO / GUARDA-MAO FRONTAL da Escopeta e do Rifle M4
- Zero clipping de mao na coxa ao agachar (validado por folga real contra vertices da coxa em tempo de build!)
- 33 animacoes NLA autocontidas + copia editavel em raw_models/miriam_editable.blend

Uso:
  blender --background --python-exit-code 1 --python tools/apply_mixamo_mocap_blender.py -- \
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

# Matriz e offset exatos da arma no espaco local de mixamorig:RightHand (identicos a pistol_node em player_ps1.gd!)
P_POS_IN_RH = Vector((-0.02369, 0.08425, 0.01494))
R_GUN_IN_RH = Matrix((
    Vector((-0.78426, -0.02988,  0.61971)),
    Vector(( 0.62014, -0.07003,  0.78136)),
    Vector(( 0.01895,  0.99705,  0.07432)),
)).transposed()
R_GUN_IN_RH_INV = R_GUN_IN_RH.inverted()

# Centro exato do berco fechado da palma+dedos da mao esquerda em GripLeft=1.0 (identico a hand_flashlight_node.position em player_ps1.gd!)
LH_GRIP_CENTER_IN_LH = Vector((0.01914, 0.07395, 0.00990))

# Offsets dos modelos de arma longa em pistol_node space (identicos a WEAPONS[*]["model_offset"] em player_ps1.gd!)
# Alinhados para telha da Escopeta (midX=-0.001, Y_bot=0.0510) e guarda-mao do Rifle (midX=-0.001, Y_bot=0.0506) coincidirem!
SHOTGUN_MODEL_OFFSET = Vector((0.0, -0.006, 0.044))
RIFLE_MODEL_OFFSET = Vector((-0.005, -0.014, 0.010))

# Matriz exata da lanterna no espaco local de mixamorig:LeftHand (identica a fl_basis em player_ps1.gd!)
# Colunas em rest-pose mundial: col[0]=dedos(+X), col[1]=costas da mao(+Z), col[2]=facho(-Y)
R_FL_IN_LH = Matrix((
    Vector((-0.03007,  0.99460,  0.09937)),
    Vector((-0.78030,  0.03877, -0.62421)),
    Vector((-0.62469, -0.09631,  0.77491)),
)).transposed()
R_FL_IN_LH_INV = R_FL_IN_LH.inverted()

# Eixos medidos da mao esquerda (palma supinada sob o cano / telha / guarda-mao!)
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

    # 27 animacoes de mocap real autocontidas:
    # - Usa Female_Locomotion_Pack (postura e passada 100% femininas!) para TODA patrulha, corrida e caminhada mirando em pe!
    # - Aplica feminize_posture() nos clipes de combate/agachar/giro do Pro_Rifle/Pistol para remover postura masculina curvada!
    SPECS = [
        # Locomocao geral & furtividade (bracos relaxados + lanterna tatica na PEGADA LATERAL!)
        ("Idle_Female",              "female/idle.fbx",                      16, 60, "female_idle",        True),
        ("Walk_Female",              "female/walking.fbx",                   16, 28, "female_walk",        True),
        ("Run_Female",               "female/running.fbx",                   18, 18, "female_run",         True),
        ("Crouch_Idle",              "pro_rifle/idle crouching.fbx",         10, 48, "crouch_idle",        True),
        ("Crouch_Walk",              "pro_rifle/walk crouching forward.fbx", 14, 28, "crouch_walk",        True),

        # Pistola Glock 19 — mira Harries (lanterna lateral colada sob a Glock, +Z=1.0) + postura feminina ereta
        ("Aim_Idle",                 "pistol/pistol idle.fbx",               10, 42, "pistol_aim",         True),
        ("Pistol_Walk",              "female/walking.fbx",                   16, 28, "pistol_walk",        True),
        ("Aim_Turn_Left",            "pro_rifle/turn 90 left.fbx",           12, 24, "pistol_turn_l",      True),
        ("Aim_Turn_Right",           "pro_rifle/turn 90 right.fbx",          12, 24, "pistol_turn_r",      True),
        ("Crouch_Pistol_Aim",        "pistol/pistol kneeling idle.fbx",      10, 44, "crouch_pistol_aim",  True),
        ("Crouch_Pistol_Walk",       "pro_rifle/walk crouching forward.fbx", 14, 28, "crouch_pistol_walk", True),
        ("Crouch_Turn_Left",         "pro_rifle/crouching turn 90 left.fbx", 12, 28, "crouch_p_turn_l",    True),
        ("Crouch_Turn_Right",        "pro_rifle/crouching turn 90 right.fbx",12, 28, "crouch_p_turn_r",    True),

        # Rifle M4 & Escopeta — patrulha sobre corpo/passada FEMININA + mira com mao esquerda SEGURANDO O CANO/GUARDA-MAO!
        ("LongGun_Idle",             "female/idle.fbx",                      14, 54, "lg_idle",            True),
        ("LongGun_Walk",             "female/walking.fbx",                   16, 28, "lg_walk",            True),
        ("LongGun_Run",              "female/running.fbx",                   14, 18, "lg_run",             True),
        ("LongGun_Aim",              "pro_rifle/idle aiming.fbx",            10, 48, "lg_aim",             True),
        ("LongGun_Aim_Walk",         "female/walking.fbx",                   16, 28, "lg_aim_walk",        True),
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

    # Vetores auxiliares em rest-pose para antebraco esquerdo (palma supinada e costas da mao p/ lanterna lateral)
    lf_m_rest = dst_rest_w_rot["mixamorig:LeftForeArm"]
    lh_m_rest = dst_rest_w_rot["mixamorig:LeftHand"]
    l_palm_in_lf = (lf_m_rest.inverted() @ (lh_m_rest @ L_PALM_IN_LH)).normalized()
    fl_back_in_lf = (lf_m_rest.inverted() @ (lh_m_rest @ R_FL_IN_LH.col[1])).normalized()

    # Vertices das solas dos pes, da coxa/joelho esquerdo (checagem anti-clipping agachada!) e corpo inteiro
    vg_lfoot = mesh_obj.vertex_groups.get("mixamorig:LeftFoot")
    vg_rfoot = mesh_obj.vertex_groups.get("mixamorig:RightFoot")
    vg_lupleg = mesh_obj.vertex_groups.get("mixamorig:LeftUpLeg")
    vg_lleg = mesh_obj.vertex_groups.get("mixamorig:LeftLeg")
    sole_verts = []
    lthigh_verts = []
    for v in mesh_obj.data.vertices:
        w = mesh_obj.matrix_world @ v.co
        for g in v.groups:
            if w.z < 0.085 and ((vg_lfoot and g.group == vg_lfoot.index and g.weight > 0.25) or (vg_rfoot and g.group == vg_rfoot.index and g.weight > 0.25)):
                sole_verts.append(v.index)
                break
            if (vg_lupleg and g.group == vg_lupleg.index and g.weight > 0.35) or (vg_lleg and g.group == vg_lleg.index and g.weight > 0.35):
                lthigh_verts.append(v.index)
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

    def get_lthigh_max_z() -> float:
        bpy.context.view_layer.update()
        dg = bpy.context.evaluated_depsgraph_get()
        eo = mesh_obj.evaluated_get(dg)
        em = eo.to_mesh()
        emw = eo.matrix_world
        mz = max((emw @ em.vertices[idx].co).z for idx in lthigh_verts)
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

    def get_bone_world_pitch_fwd(bn: str) -> float:
        """Retorna angulo em graus de inclinacao do tronco para frente (+ = curvado para frente, 0 = ereto)."""
        m = (arm_obj.matrix_world @ pb[bn].matrix).to_3x3().normalized()
        up_axis = m.col[1]
        return math.degrees(math.atan2(-up_axis.y, up_axis.z))

    def rotate_bone_world_z(bn: str, ang_rad: float) -> None:
        R_cur = (arm_obj.matrix_world @ pb[bn].matrix).to_3x3().normalized()
        set_bone_world_rot(bn, Matrix.Rotation(ang_rad, 3, "Z") @ R_cur)

    def rotate_bone_world_x(bn: str, ang_rad: float) -> None:
        """Rotacao mundial em X (+ = descurva/ergue tronco para tras, - = inclina para frente)."""
        R_cur = (arm_obj.matrix_world @ pb[bn].matrix).to_3x3().normalized()
        set_bone_world_rot(bn, Matrix.Rotation(ang_rad, 3, "X") @ R_cur)

    def guide_torso_yaw(target_spine2_deg: float, strength: float = 0.85, head_lock: float = 0.92) -> None:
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

    def feminize_posture(target_lean_deg: float = 4.0, narrow_legs_deg: float = 3.5, is_crouch: bool = False) -> None:
        """Corrige postura masculina curvada/aberta dos packs Pro_Rifle/Pistol para postura feminina ereta e atletica!"""
        # 1. Remove corcunda masculina: traz inclinacao do peito suavemente para target_lean_deg (ereta!)
        cur_lean = get_bone_world_pitch_fwd("mixamorig:Spine2")
        excess_hunch = cur_lean - target_lean_deg
        if excess_hunch > 1.0:
            # Em Blender, rotacao +X leva -Y (frente) para +Z (cima) = ergue o tronco!
            lift_rad = math.radians(min(excess_hunch * 0.78, 22.0))
            rotate_bone_world_x("mixamorig:Spine",  lift_rad * 0.34)
            rotate_bone_world_x("mixamorig:Spine1", lift_rad * 0.36)
            rotate_bone_world_x("mixamorig:Spine2", lift_rad * 0.30)
            # Mantem cabeca nivelada olhando para o horizonte (zero queixo erguido demais!)
            rotate_bone_world_x("mixamorig:Neck", -lift_rad * 0.42)
            rotate_bone_world_x("mixamorig:Head", -lift_rad * 0.48)
        # 2. Aproxima levemente as coxas para tirar a abertura masculina excessiva (preservando folga de pes >= 0.12m!)
        if (not is_crouch) and narrow_legs_deg > 0.1:
            lfx = (arm_obj.matrix_world @ pb["mixamorig:LeftFoot"].head).x
            rfx = (arm_obj.matrix_world @ pb["mixamorig:RightFoot"].head).x
            if (lfx - rfx) > 0.20:
                ad = math.radians(min(narrow_legs_deg, (lfx - rfx - 0.16) * 28.0))
                pb["mixamorig:LeftUpLeg"].rotation_quaternion = (pb["mixamorig:LeftUpLeg"].rotation_quaternion @ Euler((0.0, 0.0, ad), "XYZ").to_quaternion()).normalized()
                pb["mixamorig:RightUpLeg"].rotation_quaternion = (pb["mixamorig:RightUpLeg"].rotation_quaternion @ Euler((0.0, 0.0, -ad), "XYZ").to_quaternion()).normalized()
                bpy.context.view_layer.update()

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

    def solve_two_bone_ik_arm(side: str, target_wrist_w: Vector, pole_dir_w: Vector, roll_ref_local: Vector, roll_ref_w: Vector | None) -> None:
        """2-Bone IK com -pole no umero (ZERO torcao de 180 deg no ombro!). Se roll_ref_w=None, alinha antebraco ao plano anatomico da dobra do cotovelo (0 singularidade!)."""
        arm_b = f"mixamorig:{side}Arm"
        fore_b = f"mixamorig:{side}ForeArm"
        hand_b = f"mixamorig:{side}Hand"
        bpy.context.view_layer.update()
        sh_pos = arm_obj.matrix_world @ pb[arm_b].head
        l1 = (arm_obj.matrix_world @ pb[fore_b].head - sh_pos).length
        l2 = (arm_obj.matrix_world @ pb[hand_b].head - (arm_obj.matrix_world @ pb[fore_b].head)).length
        to_t = target_wrist_w - sh_pos
        d_min = abs(l1 - l2) + 0.032
        d_max = (l1 + l2) * 0.988
        fwd = to_t.normalized() if to_t.length > 1e-4 else Vector((0.0, -1.0, 0.0))
        d = max(d_min, min(to_t.length, d_max))
        clamped_target = sh_pos + fwd * d
        cos_a = max(-0.995, min(0.995, (l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d)))
        ang_a = math.acos(cos_a)
        pole = pole_dir_w - fwd * pole_dir_w.dot(fwd)
        pole = pole.normalized() if pole.length > 1e-4 else Vector((0.0, 0.0, -1.0))
        dir_upper = (fwd * math.cos(ang_a) + pole * math.sin(ang_a)).normalized()
        # Derivada analitica exata de dir_upper: SEMPRE 90.0 deg perpendicular a dir_upper mesmo em ang_a=90 deg (ZERO flip 180 deg!)
        upper_roll_in = (fwd * math.sin(ang_a) - pole * math.cos(ang_a)).normalized()
        elbow_pos = sh_pos + dir_upper * l1
        dir_fore = (clamped_target - elbow_pos).normalized()
        if roll_ref_w is None:
            fore_ref_w = -dir_upper - dir_fore * (-dir_upper).dot(dir_fore)
            fore_ref_w = fore_ref_w.normalized() if fore_ref_w.length > 1e-4 else upper_roll_in
        else:
            fore_ref_w = roll_ref_w
        aim_bone_y_and_roll(arm_b, dir_upper, Vector((0.0, 0.0, 1.0)), upper_roll_in)
        aim_bone_y_and_roll(fore_b, dir_fore, roll_ref_local, fore_ref_w)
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

    def align_left_hand_flashlight_side_grip(des_beam_w: Vector, knuckles_out_hint: Vector = Vector((0.92, 0.0, 0.38)), follow_forearm: bool = False) -> None:
        """Orientacao ortonormal 3-eixos para PEGADA LATERAL na lanterna:
        - facho (fl_basis.z) -> des_beam_w (para frente)
        - se follow_forearm=True: projeta dir_fore no plano perpendicular ao facho -> MENOR dobra de pulso possivel (pulso RETO ~12 deg, ZERO quebra de 90 deg!)
        """
        w_z = des_beam_w.normalized()
        if follow_forearm:
            bpy.context.view_layer.update()
            dir_fore = (arm_obj.matrix_world @ pb["mixamorig:LeftHand"].head - arm_obj.matrix_world @ pb["mixamorig:LeftForeArm"].head).normalized()
            w_x = dir_fore - w_z * dir_fore.dot(w_z)
            if w_x.length < 1e-4:
                w_x = Vector((0.0, 0.0, -1.0))
            w_x.normalize()
            w_y = w_z.cross(w_x).normalized()
            # Garante que as costas da mao (w_y) apontem para o lado de fora-esquerdo (+X), nunca invertidas!
            if w_y.dot(knuckles_out_hint) < 0.0:
                w_y = knuckles_out_hint - w_z * knuckles_out_hint.dot(w_z)
                w_y.normalize()
                w_x = w_y.cross(w_z).normalized()
                w_y = w_z.cross(w_x).normalized()
        else:
            w_y = knuckles_out_hint - w_z * knuckles_out_hint.dot(w_z)
            if w_y.length < 1e-4:
                w_y = Vector((1.0, 0.0, 0.0))
            w_y.normalize()
            w_x = w_y.cross(w_z).normalized()
            w_y = w_z.cross(w_x).normalized()
        R_des_fl_w = Matrix((w_x, w_y, w_z)).transposed()
        set_bone_world_rot("mixamorig:LeftHand", R_des_fl_w @ R_FL_IN_LH_INV)

    def get_stride_signal() -> float:
        """Mede a fase REAL da passada pelos pes do mocap (-Y = frente): +1 pe esquerdo a frente, -1 pe direito a frente."""
        lf_y = (arm_obj.matrix_world @ pb["mixamorig:LeftFoot"].head).y
        rf_y = (arm_obj.matrix_world @ pb["mixamorig:RightFoot"].head).y
        return max(-1.0, min(1.0, (rf_y - lf_y) / 0.34))

    def pose_left_flashlight_side(sway_l: float = 0.0, crouch: bool = False, tilt_z: float = -0.34, running: bool = False, bounce: float = 0.0) -> None:
        """Braco esquerdo fluido e organico (Foto 4 + balanco natural sincronizado a passada): pulso RETO (<=32 deg), lanterna acompanha o ritmo do corpo!"""
        if not crouch:
            if running:
                # Corrida atletica: ombro e cotovelo bombeiam suavemente em oposicao real a perna direita!
                set_q("mixamorig:LeftShoulder", -2.5 + 5.5 * sway_l, 5.0 + 5.0 * sway_l, 5.0 + 2.0 * bounce)
                bpy.context.view_layer.update()
                sh_l = arm_obj.matrix_world @ pb["mixamorig:LeftArm"].head
                target_lh = Vector((
                    sh_l.x + 0.140 - 0.020 * sway_l,
                    sh_l.y - 0.055 - sway_l * 0.110,
                    sh_l.z - 0.365 + sway_l * 0.036 + 0.015 * bounce,
                ))
                knuckles_side = Vector((0.92, -0.14, 0.35)).normalized()
                solve_two_bone_ik_arm("Left", target_lh, Vector((0.84, -0.10 + 0.08 * sway_l, -0.52)), fl_back_in_lf, knuckles_side)
                bpy.context.view_layer.update()
                dir_fore_run = (arm_obj.matrix_world @ pb["mixamorig:LeftHand"].head - arm_obj.matrix_world @ pb["mixamorig:LeftForeArm"].head).normalized()
                raw_beam = Vector((-0.05 + 0.06 * sway_l, -0.94, tilt_z + 0.04 * bounce)).normalized()
                perp_beam = raw_beam - dir_fore_run * raw_beam.dot(dir_fore_run)
                des_beam = (perp_beam.normalized() * 0.78 + raw_beam * 0.22).normalized() if perp_beam.length > 0.2 else raw_beam
                align_left_hand_flashlight_side_grip(des_beam, knuckles_side, follow_forearm=True)
            else:
                # Parada / Caminhada natural: balanco suave de braco e ombro fora da coxa, pulso RETO (~19-28 deg)!
                set_q("mixamorig:LeftShoulder", -1.5 + 3.0 * sway_l, 4.0 + 3.2 * sway_l, 4.0 + 1.4 * bounce)
                bpy.context.view_layer.update()
                sh_l = arm_obj.matrix_world @ pb["mixamorig:LeftArm"].head
                target_lh = Vector((
                    sh_l.x + 0.155 - 0.012 * sway_l,
                    sh_l.y - 0.018 - sway_l * 0.072,
                    sh_l.z - 0.422 + max(0.0, sway_l) * 0.022 + 0.008 * bounce,
                ))
                des_beam = Vector((-0.04 + 0.04 * sway_l, -0.94, tilt_z + 0.09 * sway_l + 0.02 * bounce)).normalized()
                knuckles_side = Vector((0.94, -0.10, 0.32)).normalized()
                solve_two_bone_ik_arm("Left", target_lh, Vector((0.88, -0.20 + 0.08 * sway_l, -0.44)), fl_back_in_lf, knuckles_side)
                align_left_hand_flashlight_side_grip(des_beam, knuckles_side, follow_forearm=True)
        else:
            # AGACHADA: cotovelo esquerdo BAIXO ao lado das costelas (zero "asa de frango"!), mao a frente da coxa esquerda em postura tatica natural com pulso RETO e folga real contra a coxa!
            set_q("mixamorig:LeftShoulder", -2.0 + 1.8 * sway_l, 8.0 + 2.2 * sway_l, 3.0 + 0.8 * bounce)
            bpy.context.view_layer.update()
            sh_l = arm_obj.matrix_world @ pb["mixamorig:LeftArm"].head
            thigh_top = get_lthigh_max_z()
            safe_z = max(sh_l.z - 0.175, thigh_top + 0.095)
            target_lh = Vector((
                sh_l.x - 0.025 + 0.015 * sway_l,
                sh_l.y - 0.215 - sway_l * 0.050,
                safe_z + 0.008 * bounce,
            ))
            des_beam = Vector((0.08, -0.95, tilt_z + 0.05 * sway_l)).normalized()
            knuckles_cr = Vector((-0.38, 0.0, -0.92)).normalized()
            solve_two_bone_ik_arm("Left", target_lh, Vector((0.68, 0.24, -0.69)), fl_back_in_lf, knuckles_cr)
            bpy.context.view_layer.update()
            dir_fore_cr = (arm_obj.matrix_world @ pb["mixamorig:LeftHand"].head - arm_obj.matrix_world @ pb["mixamorig:LeftForeArm"].head).normalized()
            perp_cr = des_beam - dir_fore_cr * des_beam.dot(dir_fore_cr)
            if perp_cr.length > 0.2:
                des_beam = (perp_cr.normalized() * 0.72 + des_beam * 0.28).normalized()
            align_left_hand_flashlight_side_grip(des_beam, knuckles_cr, follow_forearm=True)

    def pose_right_arm_pistol_ready(sway_r: float = 0.0, crouch: bool = False, running: bool = False, walking: bool = False, bounce: float = 0.0) -> None:
        """Postura pronta natural e fluida com a Glock 19 na mao direita (balanco real de ombro/cotovelo na caminhada e corrida!)."""
        if not crouch:
            if running:
                # Correndo: bombeamento atletico natural do ombro e cotovelo com a Glock na altura das costelas/cintura!
                set_q("mixamorig:RightShoulder", -1.5 + 6.5 * sway_r, 6.0 + 6.5 * sway_r, -3.5 - 2.5 * bounce)
                bpy.context.view_layer.update()
                sh_r = arm_obj.matrix_world @ pb["mixamorig:RightArm"].head
                target_rh = Vector((
                    sh_r.x - 0.035 + 0.025 * sway_r,
                    sh_r.y - 0.165 - sway_r * 0.130,
                    sh_r.z - 0.245 + sway_r * 0.048 + 0.022 * bounce,
                ))
                des_fwd = Vector((0.26 + 0.12 * sway_r, -0.88, 0.26 + 0.18 * sway_r)).normalized()
                des_up = Vector((0.10, 0.30 + 0.14 * sway_r, 0.94)).normalized()
                solve_two_bone_ik_arm("Right", target_rh, Vector((-0.66, 0.58 - 0.22 * sway_r, -0.45)), Vector((0.0, 0.0, 1.0)), None)
            elif walking:
                # Andando: mao mais relaxada e solta acompanhando a passada (sem parecer colada no peito!)
                set_q("mixamorig:RightShoulder", 0.5 + 3.5 * sway_r, 5.0 + 4.0 * sway_r, -3.5 - 1.5 * bounce)
                bpy.context.view_layer.update()
                sh_r = arm_obj.matrix_world @ pb["mixamorig:RightArm"].head
                target_rh = Vector((
                    sh_r.x - 0.018 + 0.016 * sway_r,
                    sh_r.y - 0.195 - sway_r * 0.075,
                    sh_r.z - 0.205 + sway_r * 0.024 + 0.012 * bounce,
                ))
                des_fwd = Vector((0.22 + 0.08 * sway_r, -0.90, 0.28 + 0.08 * sway_r)).normalized()
                des_up = Vector((0.10, 0.32, 0.94)).normalized()
                solve_two_bone_ik_arm("Right", target_rh, Vector((-0.70, 0.58 - 0.14 * sway_r, -0.42)), Vector((0.0, 0.0, 1.0)), None)
            else:
                # Parada (Foto 4): respiracao suave e postura alerta relaxada
                set_q("mixamorig:RightShoulder", 0.0 + 1.2 * sway_r, 5.5, -3.0 - 0.8 * sway_r)
                bpy.context.view_layer.update()
                sh_r = arm_obj.matrix_world @ pb["mixamorig:RightArm"].head
                target_rh = Vector((sh_r.x - 0.010, sh_r.y - 0.210 - sway_r * 0.012, sh_r.z - 0.172 + sway_r * 0.014))
                des_fwd = Vector((0.24, -0.89, 0.36 + 0.03 * sway_r)).normalized()
                des_up = Vector((0.10, 0.38, 0.92)).normalized()
                solve_two_bone_ik_arm("Right", target_rh, Vector((-0.68, 0.62, -0.39)), Vector((0.0, 0.0, 1.0)), None)
            align_right_hand_for_gun(des_fwd, des_up)
        else:
            # Agachada furtiva pronta com a Glock (balanco leve sincronizado a passada furtiva!)
            set_q("mixamorig:RightShoulder", 1.0 + 2.5 * sway_r, 6.0 + 3.0 * sway_r, -3.0 - 1.2 * bounce)
            bpy.context.view_layer.update()
            sh_r = arm_obj.matrix_world @ pb["mixamorig:RightArm"].head
            target_rh = Vector((sh_r.x - 0.015, sh_r.y - 0.205 - sway_r * 0.055, sh_r.z - 0.160 + 0.010 * bounce))
            solve_two_bone_ik_arm("Right", target_rh, Vector((-0.74, 0.52, -0.42)), Vector((0.0, 0.0, 1.0)), None)
            align_right_hand_for_gun(Vector((0.26, -0.88, 0.36 + 0.05 * sway_r)).normalized(), Vector((0.10, 0.39, 0.92)).normalized())
        bpy.context.view_layer.update()

    def get_pistol_world_matrix() -> Matrix:
        """Retorna a transformacao 4x4 mundial exata (escala 1:1m) do no pistol_node do Godot."""
        M_rh_w = arm_obj.matrix_world @ pb["mixamorig:RightHand"].matrix
        T_rh_m = Matrix.Translation(M_rh_w.translation) @ M_rh_w.to_3x3().normalized().to_4x4()
        return T_rh_m @ Matrix.Translation(P_POS_IN_RH) @ R_GUN_IN_RH.to_4x4()

    def compute_forend_lh_rot(des_fwd_w: Vector, des_up_w: Vector) -> tuple[Matrix, Vector]:
        """Calcula rotacao mundial da LeftHand para abracar a telha/guarda-mao por baixo:
        - palma 96% para cima (+des_up) e levemente para esquerda (+left_side), colada na madeira da telha;
        - 4 dedos cruzando da esquerda para a direita (-left_side) e subindo no lado direito do cano;
        - polegar apontando para frente (+des_fwd) ao longo do lado esquerdo da telha.
        """
        fwd = des_fwd_w.normalized()
        up = des_up_w.normalized()
        left_s = up.cross(fwd).normalized()
        up = fwd.cross(left_s).normalized()
        p_w = (up * 0.96 + left_s * 0.28).normalized()
        f_hint = (-left_s * 0.86 + fwd * 0.38 + up * 0.34).normalized()
        f_w = (f_hint - p_w * f_hint.dot(p_w)).normalized()
        t_w = p_w.cross(f_w).normalized()
        R_des_palm_w = Matrix((p_w, f_w, t_w)).transposed()
        return (R_des_palm_w @ R_PALM_IN_LH_INV), p_w

    def pose_long_gun_low_ready(breath: float = 0.0, crouch: bool = False, stride: float = 0.0, running: bool = False, bounce: float = 0.0) -> None:
        """Patrulha low-ready organica (com balanco real de caminhada/corrida e mao esquerda 100% colada na telha/guarda-mao!)."""
        amp = 1.0 if running else (0.55 if abs(stride) > 0.01 else 0.0)
        set_q("mixamorig:RightShoulder", -1.5 * amp + 3.0 * stride * amp, 6.0 + 3.5 * stride * amp, -2.0 - 1.5 * bounce * amp)
        set_q("mixamorig:LeftShoulder", -1.5 * amp - 3.0 * stride * amp, 18.0 - 3.5 * stride * amp, 4.0 + 1.5 * bounce * amp)
        bpy.context.view_layer.update()
        sh_r = arm_obj.matrix_world @ pb["mixamorig:RightArm"].head
        des_fwd = Vector((0.68 + 0.08 * stride * amp, -0.58 - 0.05 * stride * amp, (-0.36 if crouch else -0.44) + 0.015 * breath + 0.06 * bounce * amp)).normalized()
        des_up = Vector((-0.24, -0.34, 0.91)).normalized()
        target_rh = Vector((
            sh_r.x + 0.025 + 0.026 * stride * amp,
            sh_r.y - 0.135 - 0.055 * stride * amp,
            sh_r.z - (0.18 if crouch else 0.22) + 0.008 * breath + 0.028 * bounce * amp,
        ))
        solve_two_bone_ik_arm("Right", target_rh, Vector((-0.78, 0.45, -0.42)), Vector((0.0, 0.0, 1.0)), Vector((0.35, -0.65, 0.65)))
        align_right_hand_for_gun(des_fwd, des_up)
        T_gun_w = get_pistol_world_matrix()
        # Ancora o CENTRO DA PALMA rente por baixo da madeira da telha / guarda-mao (ZERO vao de ar e ZERO penetracao!)
        forend_center_w = T_gun_w @ Vector((-0.002, 0.053, 0.292))
        R_des_lh_w, des_palm_w = compute_forend_lh_rot(des_fwd, des_up)
        target_wrist_lh = forend_center_w - (R_des_lh_w @ LH_GRIP_CENTER_IN_LH)
        solve_two_bone_ik_arm("Left", target_wrist_lh, Vector((0.46, 0.24, -0.85)), l_palm_in_lf, des_palm_w)
        set_bone_world_rot("mixamorig:LeftHand", R_des_lh_w)

    def pose_long_gun_aim(recoil: float = 0.0, breath: float = 0.0) -> None:
        """Mira Rifle M4 / Escopeta Cano Duplo (encaixe geometrico exato medido contra shotgun.glb & rifle.glb):
        - Coronha encostada NA FRENTE do ombro direito (0 mm de atravessamento na camisa/manga!);
        - Centro da palma esquerda (LH_GRIP_CENTER_IN_LH) travado diretamente sobre a telha de madeira / guarda-mao!
        """
        set_q("mixamorig:RightShoulder", -1.5, 8.0 - 5.0 * recoil, 3.0)
        set_q("mixamorig:LeftShoulder", -2.0, 32.0, 6.0)
        bpy.context.view_layer.update()
        sh_r = arm_obj.matrix_world @ pb["mixamorig:RightArm"].head
        sh_l = arm_obj.matrix_world @ pb["mixamorig:LeftArm"].head
        pitch_up = 0.14 * recoil + 0.005 * breath
        des_fwd = Vector((0.0, -math.cos(pitch_up), math.sin(pitch_up))).normalized()
        des_up = Vector((0.0, math.sin(pitch_up), math.cos(pitch_up))).normalized()
        R_des_lh_w, des_palm_w = compute_forend_lh_rot(des_fwd, des_up)
        # Avanca punho direito no bolso frontal do ombro direito para a coronha encostar SEM atravessar a manga!
        target_rh = Vector((
            sh_r.x + 0.026,
            sh_r.y - 0.268 + 0.028 * recoil,
            sh_r.z - 0.022 + 0.012 * recoil + 0.004 * breath,
        ))
        # Calcula previamente o alvo do pulso esquerdo a partir de T_pistol_w previsto para verificar alcance do braco!
        w_z = des_fwd
        w_x = des_up.cross(w_z).normalized()
        w_y = w_z.cross(w_x).normalized()
        R_des_gun_w = Matrix((w_x, w_y, w_z)).transposed()
        R_des_rh_w = R_des_gun_w @ R_GUN_IN_RH_INV
        gun_forend_local = Vector((-0.002, 0.053, 0.342))
        lh_wrist_delta_from_rh = (R_des_rh_w @ P_POS_IN_RH) + (R_des_gun_w @ gun_forend_local) - (R_des_lh_w @ LH_GRIP_CENTER_IN_LH)
        cand_lh = target_rh + lh_wrist_delta_from_rh
        reach_l = (cand_lh - sh_l).length
        if reach_l > 0.440:
            pull = min(0.22, reach_l - 0.428)
            to_shl = (sh_l - cand_lh).normalized()
            target_rh = target_rh + to_shl * (pull * 1.06)
            target_rh.y = min(target_rh.y, sh_r.y - 0.080)
        # Pole outward-right (-0.82, 0.35, -0.45) + roll anatomico da dobra do cotovelo (None): ZERO flip 180 deg garantido!
        solve_two_bone_ik_arm("Right", target_rh, Vector((-0.82, 0.35, -0.45)), Vector((0.0, 0.0, 1.0)), None)
        align_right_hand_for_gun(des_fwd, des_up)
        # Resolve o pulso esquerdo usando a matriz EXATA da arma ja posicionada na mao direita!
        T_gun_w = get_pistol_world_matrix()
        forend_center_w = T_gun_w @ gun_forend_local
        target_wrist_lh = forend_center_w - (R_des_lh_w @ LH_GRIP_CENTER_IN_LH)
        solve_two_bone_ik_arm("Left", target_wrist_lh, Vector((0.32, 0.16, -0.93)), l_palm_in_lf, des_palm_w)
        set_bone_world_rot("mixamorig:LeftHand", R_des_lh_w)

    def pose_pistol_harries(recoil: float = 0.0, breath: float = 0.0) -> None:
        """Mira Pistola Glock 19 com apoio tatico de lanterna e PULSO ESQUERDO RETO (<=26 deg, ZERO dobra 90 deg para o chao!)."""
        set_q("mixamorig:RightShoulder", 0.0, 8.0 - 6.0 * recoil, 6.0)
        set_q("mixamorig:LeftShoulder", -2.0, 20.0, 5.0)
        bpy.context.view_layer.update()
        sh_r = arm_obj.matrix_world @ pb["mixamorig:RightArm"].head
        pitch_up = 0.22 * recoil + 0.005 * breath
        des_fwd = Vector((0.0, -math.cos(pitch_up), math.sin(pitch_up))).normalized()
        des_up = Vector((0.0, math.sin(pitch_up), math.cos(pitch_up))).normalized()
        target_rh = Vector((
            sh_r.x + 0.072,
            sh_r.y - 0.435 + 0.040 * recoil,
            sh_r.z - 0.048 + 0.054 * recoil + 0.004 * breath,
        ))
        solve_two_bone_ik_arm("Right", target_rh, Vector((-0.62, 0.15, -0.77)), Vector((0.0, 0.0, 1.0)), Vector((0.25, -0.35, 0.90)))
        align_right_hand_for_gun(des_fwd, des_up)
        rh_w = arm_obj.matrix_world @ pb["mixamorig:RightHand"].head
        sh_l = arm_obj.matrix_world @ pb["mixamorig:LeftArm"].head
        # Cotovelo esquerdo baixo-frente-fora -> antebraco cruza quase perpendicular ao facho -> pulso RETO (~18-28 deg) e Harries <= 0.19m!
        lh_y = max(rh_w.y + 0.112, sh_l.y - 0.282)
        lh_x = min(rh_w.x + 0.068, sh_l.x - 0.095)
        target_lh = Vector((lh_x, lh_y, rh_w.z - 0.054 + 0.004 * breath))
        des_beam = Vector((0.0, -math.cos(pitch_up * 0.45), math.sin(pitch_up * 0.45) - 0.025)).normalized()
        knuckles_under = Vector((-0.45, 0.0, -0.89)).normalized()
        solve_two_bone_ik_arm("Left", target_lh, Vector((0.64, -0.66, -0.39)), fl_back_in_lf, knuckles_under)
        align_left_hand_flashlight_side_grip(des_beam, knuckles_under, follow_forearm=True)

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
        if loop and len(baked) >= 2:
            baked[-1] = {
                "hips_loc": baked[0]["hips_loc"].copy(),
                **{bn: baked[0][bn].copy() for bn in KEY_BONES},
            }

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
    base_frames_for_combat = {}

    for target_name, _rel_fbx, n_samp, out_len, mode, loop in SPECS:
        data = mocap_cache[target_name]
        f_list = data["frames"]
        y_start = f_list[0]["hips_yaw"]

        baked = []
        min_all_z = 99.0
        spine2_yaws = []
        min_fsep = 99.0
        max_arm_step_deg = 0.0
        worst_arm_bone = ""
        min_gun_neg_y = 9.0
        max_gun_abs_z = 0.0
        min_palm_z = 9.0
        min_rh_lh_dist = 9.0
        min_crouch_hand_clear = 9.0
        max_crouch_elbow_above_sh = -9.0
        max_fl_wrist_bend = 0.0

        for idx, fr in enumerate(f_list):
            reset_pose()
            phase = 2.0 * math.pi * (idx / float(max(1, len(f_list) - 1)))
            br = math.sin(phase)

            pb["mixamorig:Hips"].location = Vector((0.0, fr["hips_dz"] / arm_obj.scale.x, 0.0))

            yaw_cancel = -(fr["hips_yaw"] - y_start) if mode in TURN_MODES else 0.0
            R_cancel = Matrix.Rotation(yaw_cancel, 3, "Z")

            deltas = fr["deltas"]
            for bn in KEY_BONES:
                if bn in deltas and bn in dst_rest_w_rot:
                    R_target_w = (R_cancel @ deltas[bn]) @ dst_rest_w_rot[bn]
                    set_bone_world_rot(bn, R_target_w)

            # Ajustes organicos de tronco/cintura + bracos sincronizados a passada REAL (zero rigidez de manequim!)
            stride = get_stride_signal()
            bounce = math.cos(2.0 * phase)
            if mode == "female_idle":
                # Respiracao viva no peito, leve giro natural e olhar vivo!
                guide_torso_yaw(-5.0 + 1.8 * br, 0.42, 0.50)
                rotate_bone_world_x("mixamorig:Spine1", math.radians(1.0 * br))
                rotate_bone_world_x("mixamorig:Spine2", math.radians(1.2 * br))
                rotate_bone_world_x("mixamorig:Head", math.radians(-1.2 * br))
                pose_right_arm_pistol_ready(br, False, False, False, 0.0)
                pose_left_flashlight_side(-0.18 * br, False, -0.24, False, 0.0)
            elif mode == "female_walk":
                # Mantem 55% do quadril feminino + contra-rotacao fluida (~4.6 deg <= 6.0 deg) + leve inclinacao natural para frente!
                hips_y = get_bone_world_yaw("mixamorig:Hips")
                rotate_bone_world_z("mixamorig:Hips", -hips_y * 0.48)
                guide_torso_yaw(1.9 * stride, 0.90, 0.86)
                rotate_bone_world_x("mixamorig:Spine1", math.radians(-1.6 - 0.8 * bounce))
                rotate_bone_world_x("mixamorig:Spine2", math.radians(-1.4 - 0.8 * bounce))
                rotate_bone_world_x("mixamorig:Head", math.radians(2.2 + 0.8 * bounce))
                lfx = (arm_obj.matrix_world @ pb["mixamorig:LeftFoot"].head).x
                rfx = (arm_obj.matrix_world @ pb["mixamorig:RightFoot"].head).x
                if (lfx - rfx) < 0.12:
                    pb["mixamorig:LeftUpLeg"].rotation_quaternion = (pb["mixamorig:LeftUpLeg"].rotation_quaternion @ Euler((0.0, 0.0, math.radians(-3.2)), "XYZ").to_quaternion()).normalized()
                    pb["mixamorig:RightUpLeg"].rotation_quaternion = (pb["mixamorig:RightUpLeg"].rotation_quaternion @ Euler((0.0, 0.0, math.radians(3.2)), "XYZ").to_quaternion()).normalized()
                    bpy.context.view_layer.update()
                pose_right_arm_pistol_ready(stride, False, False, True, bounce)
                pose_left_flashlight_side(-stride, False, -0.24, False, bounce)
                spine2_yaws.append(math.degrees(get_bone_world_yaw("mixamorig:Spine2")))
            elif mode == "female_run":
                # Corrida atletica solta: inclinacao para frente (~10 deg), contra-rotacao natural (~9 deg) e bombeamento real dos dois bracos!
                guide_torso_yaw(4.8 * stride, 0.65, 0.80)
                rotate_bone_world_x("mixamorig:Spine",  math.radians(-3.2 - 1.2 * bounce))
                rotate_bone_world_x("mixamorig:Spine1", math.radians(-3.6 - 1.2 * bounce))
                rotate_bone_world_x("mixamorig:Spine2", math.radians(-3.0 - 1.0 * bounce))
                rotate_bone_world_x("mixamorig:Neck",   math.radians(3.8))
                rotate_bone_world_x("mixamorig:Head",   math.radians(4.6 + 1.2 * bounce))
                lfx = (arm_obj.matrix_world @ pb["mixamorig:LeftFoot"].head).x
                rfx = (arm_obj.matrix_world @ pb["mixamorig:RightFoot"].head).x
                if (lfx - rfx) < 0.10:
                    pb["mixamorig:LeftUpLeg"].rotation_quaternion = (pb["mixamorig:LeftUpLeg"].rotation_quaternion @ Euler((0.0, 0.0, math.radians(-4.0)), "XYZ").to_quaternion()).normalized()
                    pb["mixamorig:RightUpLeg"].rotation_quaternion = (pb["mixamorig:RightUpLeg"].rotation_quaternion @ Euler((0.0, 0.0, math.radians(4.0)), "XYZ").to_quaternion()).normalized()
                    bpy.context.view_layer.update()
                pose_right_arm_pistol_ready(stride, False, True, False, bounce)
                pose_left_flashlight_side(-stride, False, -0.24, True, bounce)
            elif mode in ("crouch_idle", "crouch_walk"):
                is_cw = (mode == "crouch_walk")
                hips_y = get_bone_world_yaw("mixamorig:Hips")
                rotate_bone_world_z("mixamorig:Hips", (-math.radians(10.0) - hips_y) * 0.48)
                feminize_posture(target_lean_deg=(10.5 if is_cw else 8.0), narrow_legs_deg=0.0, is_crouch=True)
                guide_torso_yaw(-5.0 + (2.5 * stride if is_cw else 1.2 * br), 0.78, 0.85)
                sw = stride if is_cw else 0.18 * br
                pose_right_arm_pistol_ready(sw, True, False, is_cw, bounce if is_cw else 0.0)
                pose_left_flashlight_side(-sw * 0.7, True, -0.26, False, bounce if is_cw else 0.0)
                # Verifica folga real contra o topo da coxa esquerda E garante cotovelo esquerdo abaixo do ombro!
                lh_z = (arm_obj.matrix_world @ pb["mixamorig:LeftHand"].head).z
                min_crouch_hand_clear = min(min_crouch_hand_clear, lh_z - get_lthigh_max_z())
                l_sh_z_chk = (arm_obj.matrix_world @ pb["mixamorig:LeftArm"].head).z
                l_el_z_chk = (arm_obj.matrix_world @ pb["mixamorig:LeftForeArm"].head).z
                max_crouch_elbow_above_sh = max(max_crouch_elbow_above_sh, l_el_z_chk - l_sh_z_chk)
            elif mode in ("pistol_aim", "pistol_walk", "pistol_turn_l", "pistol_turn_r", "crouch_pistol_aim", "crouch_pistol_walk", "crouch_p_turn_l", "crouch_p_turn_r"):
                is_cr = mode.startswith("crouch")
                if mode == "pistol_walk":
                    # Base feminina walking.fbx: estabiliza quadril mantendo leve fluidez!
                    hips_y = get_bone_world_yaw("mixamorig:Hips")
                    rotate_bone_world_z("mixamorig:Hips", -hips_y * 0.55)
                else:
                    feminize_posture(target_lean_deg=(7.0 if is_cr else 4.0), narrow_legs_deg=3.5, is_crouch=is_cr)
                guide_torso_yaw(-14.0, 0.92, 0.96)
                pose_pistol_harries(0.0, br)
            elif mode in ("lg_idle", "lg_walk", "lg_run", "crouch_lg_idle", "crouch_lg_walk"):
                is_cr = mode.startswith("crouch")
                is_lgr = (mode == "lg_run")
                is_lgw = (mode in ("lg_walk", "crouch_lg_walk"))
                if not is_cr:
                    if mode == "lg_walk":
                        hips_y = get_bone_world_yaw("mixamorig:Hips")
                        rotate_bone_world_z("mixamorig:Hips", -hips_y * 0.48)
                        rotate_bone_world_x("mixamorig:Spine1", math.radians(-1.5 - 0.7 * bounce))
                        rotate_bone_world_x("mixamorig:Spine2", math.radians(-1.3 - 0.7 * bounce))
                        rotate_bone_world_x("mixamorig:Head", math.radians(2.0 + 0.7 * bounce))
                    elif is_lgr:
                        rotate_bone_world_x("mixamorig:Spine",  math.radians(-3.0 - 1.0 * bounce))
                        rotate_bone_world_x("mixamorig:Spine1", math.radians(-3.4 - 1.0 * bounce))
                        rotate_bone_world_x("mixamorig:Spine2", math.radians(-2.8 - 1.0 * bounce))
                        rotate_bone_world_x("mixamorig:Neck",   math.radians(3.5))
                        rotate_bone_world_x("mixamorig:Head",   math.radians(4.2 + 1.0 * bounce))
                else:
                    feminize_posture(target_lean_deg=9.0, narrow_legs_deg=0.0, is_crouch=True)
                lg_yaw_sway = (4.0 * stride) if is_lgr else ((2.2 * stride) if is_lgw else (1.2 * br))
                guide_torso_yaw(-12.0 + lg_yaw_sway, 0.76, 0.88)
                pose_long_gun_low_ready(br, crouch=is_cr, stride=(stride if (is_lgr or is_lgw) else 0.0), running=is_lgr, bounce=(bounce if (is_lgr or is_lgw) else 0.0))
            elif mode in ("lg_aim", "lg_aim_walk", "lg_turn_l", "lg_turn_r", "crouch_lg_aim", "crouch_lg_aim_walk", "crouch_lg_turn_l", "crouch_lg_turn_r"):
                is_cr = mode.startswith("crouch")
                if mode == "lg_aim_walk":
                    hips_y = get_bone_world_yaw("mixamorig:Hips")
                    rotate_bone_world_z("mixamorig:Hips", -hips_y * 0.65)
                else:
                    if mode == "crouch_lg_aim_walk":
                        hips_y = get_bone_world_yaw("mixamorig:Hips")
                        rotate_bone_world_z("mixamorig:Hips", (-math.radians(26.0) - hips_y) * 0.80)
                    feminize_posture(target_lean_deg=(7.0 if is_cr else 4.5), narrow_legs_deg=3.8, is_crouch=is_cr)
                guide_torso_yaw(-28.0, 0.92, 0.96)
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
            rh_w_p = arm_obj.matrix_world @ pb["mixamorig:RightHand"].head
            lh_w_p = arm_obj.matrix_world @ pb["mixamorig:LeftHand"].head
            min_rh_lh_dist = min(min_rh_lh_dist, (lh_w_p - rh_w_p).length)
            rh_m = (arm_obj.matrix_world @ pb["mixamorig:RightHand"].matrix).to_3x3().normalized()
            gun_fwd = (rh_m @ R_GUN_IN_RH).col[2].normalized()
            min_gun_neg_y = min(min_gun_neg_y, -gun_fwd.y)
            max_gun_abs_z = max(max_gun_abs_z, abs(gun_fwd.z))
            lh_m = (arm_obj.matrix_world @ pb["mixamorig:LeftHand"].matrix).to_3x3().normalized()
            lf_m = (arm_obj.matrix_world @ pb["mixamorig:LeftForeArm"].matrix).to_3x3().normalized()
            lpalm = (lh_m @ L_PALM_IN_LH).normalized()
            min_palm_z = min(min_palm_z, lpalm.z)
            if mode in ("female_idle", "female_walk", "female_run", "crouch_idle", "crouch_walk", "pistol_aim", "pistol_walk", "pistol_turn_l", "pistol_turn_r", "crouch_pistol_aim", "crouch_pistol_walk", "crouch_p_turn_l", "crouch_p_turn_r"):
                wb = math.degrees(math.acos(max(-1.0, min(1.0, lf_m.col[1].normalized().dot(lh_m.col[1].normalized())))))
                max_fl_wrist_bend = max(max_fl_wrist_bend, wb)

            pose_snap = {
                "hips_loc": pb["mixamorig:Hips"].location.copy(),
                **{bn: pb[bn].rotation_quaternion.copy() for bn in KEY_BONES},
            }
            if baked:
                for abn in ARM_BONES:
                    d = min(1.0, abs(baked[-1][abn].dot(pose_snap[abn])))
                    ang_d = math.degrees(2.0 * math.acos(d))
                    if ang_d > max_arm_step_deg:
                        max_arm_step_deg = ang_d
                        worst_arm_bone = f"{abn}@f{idx}"
            baked.append(pose_snap)

        dz_shift = 0.0 if mode == "death_front" else (-min_all_z / arm_obj.scale.x)
        if target_name in ("Aim_Idle", "LongGun_Aim", "Crouch_Idle"):
            base_frames_for_combat[target_name] = (f_list[0], dz_shift)

        act = bake_pose_list(target_name, baked, out_len, dz_shift, loop)
        new_actions[target_name] = act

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
            raise RuntimeError(f"FALHA SANIDADE BRACO em {target_name} ({worst_arm_bone}): salto de {max_arm_step_deg:.1f}deg > {step_limit}deg!")
        if is_aim_mode and (min_gun_neg_y < 0.96 or max_gun_abs_z > 0.15):
            raise RuntimeError(f"FALHA CANO EM MIRA em {target_name}: min(-gunY)={min_gun_neg_y:.2f} max|gunZ|={max_gun_abs_z:.2f}!")
        if is_lg_aim and (min_palm_z < 0.78 or min_rh_lh_dist < 0.295):
            raise RuntimeError(f"FALHA PEGADA CANO/PALMA em {target_name}: palm_z={min_palm_z:.2f}, rh->lh={min_rh_lh_dist:.3f}m!")
        if mode in ("crouch_idle", "crouch_walk") and min_crouch_hand_clear < 0.06:
            raise RuntimeError(f"FALHA CLIPPING COXA em {target_name}: folga={min_crouch_hand_clear:+.3f}m < 0.06m!")
        if mode in ("crouch_idle", "crouch_walk") and max_crouch_elbow_above_sh > -0.07:
            raise RuntimeError(f"FALHA COTOVELO LEVANTADO AGACHADA em {target_name}: el-sh={max_crouch_elbow_above_sh:+.3f}m > -0.07m!")
        if mode in ("female_idle", "female_walk", "female_run", "crouch_idle", "crouch_walk", "pistol_aim", "pistol_walk", "pistol_turn_l", "pistol_turn_r", "crouch_pistol_aim", "crouch_pistol_walk", "crouch_p_turn_l", "crouch_p_turn_r") and max_fl_wrist_bend > 34.0:
            raise RuntimeError(f"FALHA PULSO QUEBRADO LANTERNA em {target_name}: wristBend={max_fl_wrist_bend:.1f}deg > 34deg!")

        extra = ""
        if spine2_yaws:
            extra = f" sp2_span={max(spine2_yaws)-min(spine2_yaws):.2f}deg wristBend={max_fl_wrist_bend:.1f}deg"
        elif mode in ("female_idle", "female_run"):
            extra = f" wristBend={max_fl_wrist_bend:.1f}deg"
        elif mode in ("crouch_idle", "crouch_walk"):
            extra = f" thigh_clear={min_crouch_hand_clear:+.3f}m el_dz={max_crouch_elbow_above_sh:+.3f}m wristBend={max_fl_wrist_bend:.1f}deg"
        elif is_lg_aim:
            extra = f" rh->lh={min_rh_lh_dist:.3f}m gunFwd>={min_gun_neg_y:.2f} palmZ>={min_palm_z:+.2f}"
        elif is_aim_mode:
            extra = f" gunFwd>={min_gun_neg_y:.2f} |gunZ|<={max_gun_abs_z:.2f} wristBend={max_fl_wrist_bend:.1f}deg"
        elif mode == "death_front":
            bpy.context.scene.frame_set(out_len)
            bpy.context.view_layer.update()
            hz = (arm_obj.matrix_world @ pb["mixamorig:Head"].head).z
            extra = f" final_head_z={hz:.3f}m"
        print(f"  [MOCAP] {target_name:24s} maxArmStep={max_arm_step_deg:4.1f}deg fsep={min_fsep:.2f}m{extra}")

    # 3. Re-grava Shoot_Recoil, LongGun_Recoil e Reload_Pistol sobre base Mixamo feminilizada (0 deg snap!)
    def apply_base_frame(fr: dict) -> None:
        reset_pose()
        pb["mixamorig:Hips"].location = Vector((0.0, fr["hips_dz"] / arm_obj.scale.x, 0.0))
        deltas = fr["deltas"]
        for bn in KEY_BONES:
            if bn in deltas and bn in dst_rest_w_rot:
                set_bone_world_rot(bn, deltas[bn] @ dst_rest_w_rot[bn])

    fr_p, dz_p = base_frames_for_combat["Aim_Idle"]
    baked_sr = []
    for rec in [0.0, 1.0, 0.38, -0.06, 0.0]:
        apply_base_frame(fr_p)
        feminize_posture(target_lean_deg=4.0, narrow_legs_deg=3.5, is_crouch=False)
        guide_torso_yaw(-14.0, 0.92, 0.96)
        pose_pistol_harries(recoil=rec, breath=0.0)
        bpy.context.view_layer.update()
        baked_sr.append({
            "hips_loc": pb["mixamorig:Hips"].location.copy(),
            **{bn: pb[bn].rotation_quaternion.copy() for bn in KEY_BONES},
        })
    new_actions["Shoot_Recoil"] = bake_pose_list("Shoot_Recoil", baked_sr, 10, dz_p, False)

    fr_lg, dz_lg = base_frames_for_combat["LongGun_Aim"]
    baked_lgr = []
    for rec in [0.0, 1.0, 0.42, -0.05, 0.0]:
        apply_base_frame(fr_lg)
        feminize_posture(target_lean_deg=4.5, narrow_legs_deg=3.8, is_crouch=False)
        guide_torso_yaw(-28.0, 0.92, 0.96)
        pose_long_gun_aim(recoil=rec, breath=0.0)
        bpy.context.view_layer.update()
        baked_lgr.append({
            "hips_loc": pb["mixamorig:Hips"].location.copy(),
            **{bn: pb[bn].rotation_quaternion.copy() for bn in KEY_BONES},
        })
    new_actions["LongGun_Recoil"] = bake_pose_list("LongGun_Recoil", baked_lgr, 10, dz_lg, False)

    baked_rl = []
    for step_t, l_off in [
        (0.0, None),
        (1.0, Vector((0.14, 0.12, -0.24))),
        (1.0, Vector((0.02, 0.02, -0.07))),
        (0.8, Vector((0.01, -0.02, 0.02))),
        (0.0, None),
    ]:
        apply_base_frame(fr_p)
        feminize_posture(target_lean_deg=4.0, narrow_legs_deg=3.5, is_crouch=False)
        guide_torso_yaw(-14.0, 0.92, 0.96)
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
            knuckles_rl = Vector((-0.34, 0.0, -0.94)).normalized()
            solve_two_bone_ik_arm("Left", rh_w + l_off, Vector((0.68, -0.54, -0.50)), fl_back_in_lf, knuckles_rl)
            align_left_hand_flashlight_side_grip(Vector((0.0, -0.95, -0.20)).normalized(), knuckles_rl, follow_forearm=True)
        bpy.context.view_layer.update()
        baked_rl.append({
            "hips_loc": pb["mixamorig:Hips"].location.copy(),
            **{bn: pb[bn].rotation_quaternion.copy() for bn in KEY_BONES},
        })
    new_actions["Reload_Pistol"] = bake_pose_list("Reload_Pistol", baked_rl, 22, dz_p, False)
    print("  [COMBAT] Shoot_Recoil, LongGun_Recoil e Reload_Pistol alinhados (0 deg snap)")

    # 3b. Animacoes dedicadas de FACA DE COMBATE (Em pe: Knife_Idle, Knife_Slash_1, Knife_Slash_2 + Agachada: Crouch_Knife_Idle, Crouch_Knife_Slash!)
    fr_ki, dz_ki = base_frames_for_combat["Aim_Idle"]
    fr_cki, dz_cki = base_frames_for_combat["Crouch_Idle"]

    def pose_knife_stance(rh_off: Vector, blade_fwd: Vector, blade_up: Vector, torso_yaw_deg: float, lean_deg: float, lh_sway: float = 0.0, crouch: bool = False, relaxed_idle: bool = False) -> None:
        if crouch:
            apply_base_frame(fr_cki)
            hips_y = get_bone_world_yaw("mixamorig:Hips")
            rotate_bone_world_z("mixamorig:Hips", (-math.radians(10.0) - hips_y) * 0.48)
            feminize_posture(target_lean_deg=lean_deg, narrow_legs_deg=0.0, is_crouch=True)
        else:
            apply_base_frame(fr_ki)
            feminize_posture(target_lean_deg=lean_deg, narrow_legs_deg=3.5, is_crouch=False)
        guide_torso_yaw(torso_yaw_deg, 0.88, 0.90)
        set_q("mixamorig:RightShoulder", 0.0, 6.5, -2.0 if relaxed_idle else 3.0)
        bpy.context.view_layer.update()
        sh_r = arm_obj.matrix_world @ pb["mixamorig:RightArm"].head
        target_rh = sh_r + rh_off
        r_pole = Vector((-0.52, 0.54, -0.66)) if relaxed_idle else Vector((-0.62, 0.34, -0.71))
        solve_two_bone_ik_arm("Right", target_rh, r_pole, Vector((0.0, 0.0, 1.0)), None)
        align_right_hand_for_gun(blade_fwd.normalized(), blade_up.normalized())
        # Mao esquerda natural da Foto 4 (em pe ou agachada) -> zero cotovelo quadrado ou levantado!
        pose_left_flashlight_side(lh_sway, crouch=crouch, tilt_z=(-0.26 if crouch else -0.24), running=False, bounce=0.0)
        bpy.context.view_layer.update()

    # Knife_Idle (postura alerta natural com cotovelos relaxados para baixo + faca pronta na mao direita + lanterna Foto 4 na esquerda!)
    baked_ki = []
    for k_i in range(13):
        ph = (k_i / 12.0) * math.tau
        br = math.sin(ph)
        pose_knife_stance(
            Vector((0.02, -0.26, -0.19 + 0.008 * br)),
            Vector((0.20, -0.92, 0.33 + 0.03 * br)),
            Vector((0.06, 0.33, 0.94)),
            torso_yaw_deg=-8.0 + 1.4 * br,
            lean_deg=4.5 + 0.5 * br,
            lh_sway=-0.16 * br,
            crouch=False,
            relaxed_idle=True,
        )
        baked_ki.append({
            "hips_loc": pb["mixamorig:Hips"].location.copy(),
            **{bn: pb[bn].rotation_quaternion.copy() for bn in KEY_BONES},
        })
    new_actions["Knife_Idle"] = bake_pose_list("Knife_Idle", baked_ki, 24, dz_ki, True)

    # Knife_Slash_1: corte diagonal rapido direita -> esquerda com giro real de tronco!
    slash1_keys = [
        # (rh_off, blade_fwd, blade_up, torso_yaw, lean, lh_sway)
        (Vector((0.02, -0.26, -0.19)),  Vector((0.20, -0.92, 0.33)),  Vector((0.06, 0.33, 0.94)),  -8.0, 4.5,  0.00),
        (Vector((-0.09, -0.22, -0.07)), Vector((-0.24, -0.86, 0.44)), Vector((0.0, 0.40, 0.91)),  -16.0, 4.0, -0.22),
        (Vector((-0.16, -0.18,  0.00)), Vector((-0.48, -0.78, 0.38)), Vector((0.0, 0.36, 0.93)),  -20.0, 3.5, -0.35),
        (Vector((-0.05, -0.33, -0.02)), Vector((-0.18, -0.96, 0.18)), Vector((0.18, 0.18, 0.96)),  -6.0, 8.0, -0.10),
        (Vector((0.09, -0.42, -0.05)),  Vector((0.26, -0.95, -0.08)), Vector((0.35, 0.05, 0.93)),   8.0, 10.5, 0.25),
        (Vector((0.23, -0.37, -0.11)),  Vector((0.64, -0.74, -0.18)), Vector((0.40, -0.05, 0.91)), 18.0, 10.0, 0.45),
        (Vector((0.30, -0.29, -0.16)),  Vector((0.78, -0.58, -0.22)), Vector((0.35, -0.08, 0.93)), 22.0, 8.5,  0.40),
        (Vector((0.21, -0.30, -0.17)),  Vector((0.54, -0.80, -0.04)), Vector((0.20, 0.08, 0.97)),  14.0, 7.0,  0.25),
        (Vector((0.12, -0.30, -0.18)),  Vector((0.36, -0.90, 0.16)),  Vector((0.08, 0.22, 0.97)),   2.0, 6.0,  0.10),
        (Vector((0.06, -0.28, -0.18)),  Vector((0.26, -0.92, 0.28)),  Vector((0.06, 0.30, 0.95)),  -5.0, 5.0,  0.03),
        (Vector((0.02, -0.26, -0.19)),  Vector((0.20, -0.92, 0.33)),  Vector((0.06, 0.33, 0.94)),  -8.0, 4.5,  0.00),
    ]
    baked_ks1 = []
    for rh_o, bf, bu, ty, ln, lsw in slash1_keys:
        pose_knife_stance(rh_o, bf, bu, ty, ln, lh_sway=lsw, crouch=False, relaxed_idle=False)
        baked_ks1.append({
            "hips_loc": pb["mixamorig:Hips"].location.copy(),
            **{bn: pb[bn].rotation_quaternion.copy() for bn in KEY_BONES},
        })
    new_actions["Knife_Slash_1"] = bake_pose_list("Knife_Slash_1", baked_ks1, 13, dz_ki, False)

    # Knife_Slash_2: corte reverso rapido esquerda -> direita (combo 2!)
    slash2_keys = [
        (Vector((0.02, -0.26, -0.19)),  Vector((0.20, -0.92, 0.33)),  Vector((0.06, 0.33, 0.94)),  -8.0, 4.5,  0.00),
        (Vector((0.14, -0.27, -0.09)),  Vector((0.48, -0.84, 0.20)),  Vector((0.15, 0.20, 0.96)),   6.0, 6.5,  0.22),
        (Vector((0.26, -0.24, -0.05)),  Vector((0.72, -0.66, 0.14)),  Vector((0.24, 0.16, 0.95)),  16.0, 7.0,  0.35),
        (Vector((0.14, -0.37, -0.06)),  Vector((0.28, -0.95, 0.05)),  Vector((0.10, 0.08, 0.99)),   4.0, 9.5,  0.10),
        (Vector((-0.03, -0.42, -0.07)), Vector((-0.26, -0.95, 0.00)), Vector((-0.18, 0.04, 0.98)),-10.0, 10.5,-0.20),
        (Vector((-0.17, -0.36, -0.08)), Vector((-0.62, -0.78, 0.04)), Vector((-0.28, 0.06, 0.96)),-19.0, 9.0, -0.35),
        (Vector((-0.20, -0.29, -0.10)), Vector((-0.66, -0.74, 0.12)), Vector((-0.22, 0.12, 0.97)),-21.0, 7.5, -0.30),
        (Vector((-0.10, -0.29, -0.13)), Vector((-0.30, -0.92, 0.22)), Vector((-0.10, 0.22, 0.97)),-15.0, 6.2, -0.18),
        (Vector((-0.03, -0.27, -0.16)), Vector((-0.02, -0.94, 0.28)), Vector((0.00, 0.28, 0.95)), -11.0, 5.2, -0.08),
        (Vector((0.02, -0.26, -0.19)),  Vector((0.20, -0.92, 0.33)),  Vector((0.06, 0.33, 0.94)),  -8.0, 4.5,  0.00),
    ]
    baked_ks2 = []
    for rh_o, bf, bu, ty, ln, lsw in slash2_keys:
        pose_knife_stance(rh_o, bf, bu, ty, ln, lh_sway=lsw, crouch=False, relaxed_idle=False)
        baked_ks2.append({
            "hips_loc": pb["mixamorig:Hips"].location.copy(),
            **{bn: pb[bn].rotation_quaternion.copy() for bn in KEY_BONES},
        })
    new_actions["Knife_Slash_2"] = bake_pose_list("Knife_Slash_2", baked_ks2, 13, dz_ki, False)

    # Crouch_Knife_Idle: postura furtiva agachada com faca pronta (zero pop-up para em pe!)
    baked_cki = []
    for k_i in range(13):
        ph = (k_i / 12.0) * math.tau
        br = math.sin(ph)
        pose_knife_stance(
            Vector((0.01, -0.25, -0.17 + 0.007 * br)),
            Vector((0.22, -0.91, 0.34 + 0.03 * br)),
            Vector((0.08, 0.34, 0.94)),
            torso_yaw_deg=-6.0 + 1.2 * br,
            lean_deg=8.0 + 0.5 * br,
            lh_sway=-0.14 * br,
            crouch=True,
            relaxed_idle=True,
        )
        baked_cki.append({
            "hips_loc": pb["mixamorig:Hips"].location.copy(),
            **{bn: pb[bn].rotation_quaternion.copy() for bn in KEY_BONES},
        })
    new_actions["Crouch_Knife_Idle"] = bake_pose_list("Crouch_Knife_Idle", baked_cki, 24, dz_cki, True)

    # Crouch_Knife_Slash: corte furtivo agachado mantendo os joelhos e quadril 100% agachados!
    baked_cks = []
    for rh_o, bf, bu, ty, ln, lsw in slash1_keys:
        pose_knife_stance(rh_o + Vector((0.0, 0.02, 0.01)), bf, bu, ty, ln + 3.5, lh_sway=lsw * 0.65, crouch=True, relaxed_idle=False)
        baked_cks.append({
            "hips_loc": pb["mixamorig:Hips"].location.copy(),
            **{bn: pb[bn].rotation_quaternion.copy() for bn in KEY_BONES},
        })
    new_actions["Crouch_Knife_Slash"] = bake_pose_list("Crouch_Knife_Slash", baked_cks, 13, dz_cki, False)
    print("  [KNIFE] Knife_Idle, Knife_Slash_1, Knife_Slash_2, Crouch_Knife_Idle e Crouch_Knife_Slash geradas (38 anims NLA)")

    # 4. Reconstroi NLA com todas as 33 animacoes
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

    # 1) Exporta o GLB LIMPO primeiro (apenas Miriam + 33 anims NLA + Shape Keys — sem armas duplicadas!)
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

    # 2) Anexa Shotgun_Ref e Rifle_Ref na mao direita SOMENTE no arquivo .blend editavel para referencia visual do criador!
    weapon_col = bpy.data.collections.new("Weapon_Refs")
    bpy.context.scene.collection.children.link(weapon_col)
    weapons_dir = Path("preview/ps1_3d_preview/assets/models/weapons")
    arm_obj.animation_data.use_nla = False
    arm_obj.animation_data.action = new_actions["LongGun_Aim"]
    bpy.context.scene.frame_set(0)
    if mesh_obj.data.shape_keys:
        for kb in mesh_obj.data.shape_keys.key_blocks:
            if kb.name in ("GripRight", "GripForend"):
                kb.value = 1.0
            elif kb.name != "Basis":
                kb.value = 0.0
    bpy.context.view_layer.update()
    T_gun_ref = get_pistol_world_matrix()
    # Conversao glTF/Godot (gx, gy, gz) -> Blender root da arma (bx=gx, by=-gz, bz=gy): rot_x(-90 deg)
    R_BL_TO_GD = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))
    R_GD_TO_BL = R_BL_TO_GD.transposed()
    for ref_name, fname, moff, show_vp in [
        ("Shotgun_Ref", "shotgun.glb", SHOTGUN_MODEL_OFFSET, True),
        ("Rifle_Ref", "rifle.glb", RIFLE_MODEL_OFFSET, False),
    ]:
        wpath = weapons_dir / fname
        if wpath.is_file():
            before = set(bpy.data.objects)
            bpy.ops.import_scene.gltf(filepath=str(wpath))
            imported = [o for o in bpy.data.objects if o not in before]
            holder = bpy.data.objects.new(ref_name, None)
            holder.empty_display_size = 0.05
            weapon_col.objects.link(holder)
            # Posiciona holder no mundo exatamente igual a pistol_node + model_offset no Godot
            M_holder_w = T_gun_ref @ Matrix.Translation(moff) @ R_BL_TO_GD.to_4x4()
            holder.parent = arm_obj
            holder.parent_type = "BONE"
            holder.parent_bone = "mixamorig:RightHand"
            bpy.context.view_layer.update()
            # Parenteia usando matrix_world exato (evita deformacao de parent_inverse!)
            holder.matrix_world = M_holder_w
            for io in imported:
                for c in list(io.users_collection):
                    c.objects.unlink(io)
                weapon_col.objects.link(io)
                if io.parent is None:
                    io.parent = holder
                io.hide_viewport = not show_vp
                io.hide_render = not show_vp
            holder.hide_viewport = not show_vp
            holder.hide_render = not show_vp

    # 2b) Valida 0 vertices da mao esquerda (GripForend) penetrando o miolo da telha da Escopeta ou do guarda-mao do Rifle!
    dg_chk = bpy.context.evaluated_depsgraph_get()
    eo_chk = mesh_obj.evaluated_get(dg_chk)
    em_chk = eo_chk.to_mesh()
    vg_lh_chk = mesh_obj.vertex_groups.get("mixamorig:LeftHand")
    T_gun_ref_inv = T_gun_ref.inverted()
    pen_sg = 0
    pen_rf = 0
    for v_c in em_chk.vertices:
        if vg_lh_chk and any(g.group == vg_lh_chk.index and g.weight >= 0.5 for g in v_c.groups):
            pg = T_gun_ref_inv @ (eo_chk.matrix_world @ v_c.co)
            if 0.26 <= pg.z <= 0.44:
                if -0.022 < pg.x < 0.020 and 0.054 < pg.y < 0.115:
                    pen_sg += 1
                if -0.028 < pg.x < 0.027 and 0.054 < pg.y < 0.121:
                    pen_rf += 1
    eo_chk.to_mesh_clear()
    print(f"  [FOREND FIT] GripForend vertices dentro da madeira/trilho: shotgun={pen_sg}, rifle={pen_rf}")
    if pen_sg > 0 or pen_rf > 0:
        raise RuntimeError(f"FALHA PENETRACAO MAO NA ARMA: shotgun={pen_sg}, rifle={pen_rf} vertices dentro da telha/guarda-mao!")

    blend_out = dst_path.parent / "miriam_editable.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_out.resolve()))
    print(f"[apply_mixamo_mocap] OK -> {dst_path} ({dst_path.stat().st_size / 1024.0:.1f} KB, {len(all_final)} anims NLA) + {blend_out.name} (c/ Shotgun_Ref & Rifle_Ref)")


if __name__ == "__main__":
    main()
