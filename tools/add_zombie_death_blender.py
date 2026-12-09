#!/usr/bin/env python3
"""
Blender 5.3 headless script: adiciona a animacao esqueletica real `Zombie_Death`
(impacto de tiro -> queda de joelhos -> colapso estendido de brucos/lado no piso
com bracos soltos no chao, zero manequim rigido!) ao GLB do Zumbi.

Uso:
  blender --background --python tools/add_zombie_death_blender.py -- <input_zombie_raw.glb> <output_with_death.glb>
"""

import math
import sys
from pathlib import Path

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
    src = Path(args[0]) if len(args) > 0 else repo / "raw_models/zombie_ps1_raw.glb"
    dst = Path(args[1]) if len(args) > 1 else repo / "raw_models/zombie_with_death.glb"
    return src, dst


def main():
    src_path, dst_path = parse_args()
    print(f"[add_zombie_death_blender] Lendo {src_path}")

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(src_path))

    arm = next((o for o in bpy.data.objects if o.type == "ARMATURE"), None)
    mesh_obj = next((o for o in bpy.data.objects if o.type == "MESH"), None)
    if not arm or not mesh_obj:
        raise RuntimeError("Armature ou Mesh do Zumbi nao encontrados.")

    pb = arm.pose.bones
    bpy.context.scene.render.fps = 30
    bpy.context.scene.render.fps_base = 1.0

    if arm.animation_data:
        for tr in arm.animation_data.nla_tracks:
            tr.mute = True
        arm.animation_data.action = None
    else:
        arm.animation_data_create()

    def reset_pose():
        for b in pb:
            b.rotation_mode = 'QUATERNION'
            b.rotation_quaternion = Quaternion((1, 0, 0, 0))
            b.location = Vector((0, 0, 0))
            b.scale = Vector((1, 1, 1))
        bpy.context.view_layer.update()

    reset_pose()
    mw = mesh_obj.matrix_world
    sole_idx = [v.index for v in mesh_obj.data.vertices if (mw @ v.co).z < 0.02]
    all_idx = list(range(0, len(mesh_obj.data.vertices), 16))

    def get_min_z(idxs):
        dg = bpy.context.evaluated_depsgraph_get()
        eo = mesh_obj.evaluated_get(dg)
        em = eo.to_mesh()
        emw = eo.matrix_world
        mz = min((emw @ em.vertices[i].co).z for i in idxs)
        eo.to_mesh_clear()
        return mz

    def ground_hips(target_z=0.0, use_all=False):
        bpy.context.view_layer.update()
        mz = get_min_z(all_idx if use_all else sole_idx)
        pb["mixamorig:Hips"].location.y += (target_z - mz) / arm.scale.x
        bpy.context.view_layer.update()

    def set_q(bname, deg_x, deg_y, deg_z):
        b = pb[bname]
        b.rotation_mode = 'QUATERNION'
        b.rotation_quaternion = Euler((math.radians(deg_x), math.radians(deg_y), math.radians(deg_z)), 'XYZ').to_quaternion()

    def set_hips_world_fall(pitch_fwd_deg, roll_side_deg, yaw_deg=0.0):
        q_pitch = Quaternion(Vector((1, 0, 0)), math.radians(pitch_fwd_deg))
        q_roll_spine = Quaternion(Vector((0, 1, 0)), math.radians(roll_side_deg))
        q_yaw = Quaternion(Vector((0, 0, 1)), math.radians(yaw_deg))
        pb["mixamorig:Hips"].rotation_mode = 'QUATERNION'
        pb["mixamorig:Hips"].rotation_quaternion = (q_pitch @ q_roll_spine @ q_yaw).normalized()

    def aim_bone_y_and_roll(bname, target_y_w, target_ref_local, target_ref_w):
        b = pb[bname]
        parent = b.parent
        bpy.context.view_layer.update()
        p_pose_w = (arm.matrix_world @ parent.matrix).to_3x3()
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

    old = bpy.data.actions.get("Zombie_Death")
    if old:
        bpy.data.actions.remove(old)
    act_zd = bpy.data.actions.new(name="Zombie_Death")
    arm.animation_data.action = act_zd
    if hasattr(act_zd, "slots"):
        slot = act_zd.slots.new(id_type='OBJECT', name="Armature")
        arm.animation_data.action_slot = slot

    def key_all(frame):
        pb["mixamorig:Hips"].keyframe_insert(data_path="location", frame=frame)
        for bn in KEY_BONES:
            pb[bn].rotation_mode = 'QUATERNION'
            pb[bn].keyframe_insert(data_path="rotation_quaternion", frame=frame)

    stages = [
        (0,   8,   0,  18, -10, -10, -12,  22,  -6,  18,
         (0.12, -0.92, -0.36), (0.05, -0.96, -0.25), (-0.12, -0.90, -0.42), (-0.06, -0.95, -0.30), False),
        (6,  -8, -10, -16, -26, -18, -26,  52, -14,  48,
         (0.62, -0.42, -0.66), (0.50, -0.55, -0.67), (-0.60, -0.36, -0.71), (-0.48, -0.52, -0.70), False),
        (16, 40, -18,  26,  12,  16, -82, 118, -64, 124,
         (0.45, -0.45, -0.77), (0.28, -0.62, -0.73), (-0.42, -0.35, -0.84), (-0.30, -0.65, -0.70), True),
        (27, 89, -28,   4,  10,  46,  -8,  20,  -2,  10,
         (0.86, -0.50, -0.08), (0.45, -0.89, -0.06), (-0.92,  0.36, -0.08), (-0.70, -0.71, -0.06), True),
        (33, 91, -32,   2,  12,  52,  -6,  16,   0,   6,
         (0.88, -0.47, -0.04), (0.48, -0.88, -0.04), (-0.94,  0.34, -0.04), (-0.72, -0.69, -0.04), True),
        (38, 91, -32,   2,  12,  54,  -6,  16,   0,   6,
         (0.88, -0.47, -0.03), (0.48, -0.88, -0.03), (-0.94,  0.34, -0.03), (-0.72, -0.69, -0.03), True),
    ]

    for (f, pit, r_sp, spx, hdx, hdy, lul, llg, rul, rlg, la_d, lf_d, ra_d, rf_d, full_g) in stages:
        reset_pose()
        set_hips_world_fall(pit, r_sp, 0.0)
        set_q("mixamorig:Spine", spx * 0.4, 0.0, 0.0)
        set_q("mixamorig:Spine1", spx * 0.35, 0.0, 0.0)
        set_q("mixamorig:Spine2", spx * 0.25, 0.0, 0.0)
        set_q("mixamorig:Neck", hdx * 0.4, hdy * 0.4, 0.0)
        set_q("mixamorig:Head", hdx * 0.6, hdy * 0.6, 0.0)
        set_q("mixamorig:LeftUpLeg", lul, -8.0, -6.0)
        set_q("mixamorig:LeftLeg", llg, 0.0, 0.0)
        set_q("mixamorig:LeftFoot", -min(25.0, llg * 0.25), 0.0, 0.0)
        set_q("mixamorig:RightUpLeg", rul, 10.0, 6.0)
        set_q("mixamorig:RightLeg", rlg, 0.0, 0.0)
        set_q("mixamorig:RightFoot", -min(25.0, rlg * 0.25), 0.0, 0.0)
        aim_bone_y_and_roll("mixamorig:LeftArm", Vector(la_d), Vector((0, 0, 1)), Vector((0, 0, -1)))
        aim_bone_y_and_roll("mixamorig:LeftForeArm", Vector(lf_d), Vector((0, 0, 1)), Vector((0, 0, -1)))
        set_q("mixamorig:LeftHand", 8.0, 0.0, 0.0)
        aim_bone_y_and_roll("mixamorig:RightArm", Vector(ra_d), Vector((0, 0, 1)), Vector((0, 0, -1)))
        aim_bone_y_and_roll("mixamorig:RightForeArm", Vector(rf_d), Vector((0, 0, 1)), Vector((0, 0, -1)))
        set_q("mixamorig:RightHand", 8.0, 0.0, 0.0)
        ground_hips(0.01 if full_g else 0.0, use_all=full_g)
        key_all(f)

    for tr in list(arm.animation_data.nla_tracks):
        arm.animation_data.nla_tracks.remove(tr)
    if "Running" in bpy.data.actions:
        bpy.data.actions.remove(bpy.data.actions["Running"])

    for name in ["Walking", "Zombie_Death"]:
        act = bpy.data.actions[name]
        tr = arm.animation_data.nla_tracks.new()
        tr.name = name
        tr.mute = False
        st = tr.strips.new(name, 0, act)
        if hasattr(st, "action_slot") and hasattr(act, "slots") and len(act.slots) > 0:
            st.action_slot = act.slots[0]

    reset_pose()
    arm.animation_data.action = None
    bpy.ops.object.select_all(action='DESELECT')
    arm.select_set(True)
    mesh_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm

    dst_path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(dst_path),
        export_format="GLB",
        use_selection=True,
        export_skins=True,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_nla_strips=True,
        export_yup=True,
    )
    print(f"[add_zombie_death_blender] OK -> {dst_path} ({dst_path.stat().st_size/1024:.1f} KB)")


if __name__ == "__main__":
    main()
