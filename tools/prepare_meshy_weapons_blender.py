#!/usr/bin/env python3
"""
Alinha, escala em metros reais, centraliza a empunhadura na origem (0,0,0) e otimiza as 3 armas
geradas no Meshy (`glock`, `rifle`, `shotgun`) para o Preview 3D PS1 do Limiar 2.

Convencao Godot (glTF export_yup=True):
  +Z (Blender -Y) = direcao do cano (frente)
  +Y (Blender +Z) = topo da arma (cima)
  (0, 0, 0)       = centro da empunhadura (mao direita da Miriam)

Uso:
  blender --background --python tools/prepare_meshy_weapons_blender.py
"""

from __future__ import annotations

import json
import math
import subprocess
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

REPO = Path(__file__).resolve().parent.parent
RAW_DIR = REPO / "raw_models" / "weapons"
OUT_DIR = REPO / "preview" / "ps1_3d_preview" / "assets" / "models" / "weapons"
OPT_SCRIPT = REPO / "tools" / "optimize_glb_ps1.py"
VERIFY_IMG = RAW_DIR / "meshy_weapons_aligned_check.png"

# (nome, arquivo_raw, comprimento_metros, grip_x_raw, grip_z_raw, muzzle_z_offset_frac)
WEAPON_SPECS = [
    ("glock",   "glock_raw.glb",   0.22, +0.20, -0.05, 0.22),
    ("rifle",   "rifle_raw.glb",   0.78, +0.16, -0.04, 0.04),
    ("shotgun", "shotgun_raw.glb", 0.86, +0.17, -0.01, 0.06),
    ("knife",   "knife_raw.glb",   0.30, +0.29, +0.015, 0.0),
]


def process_single_weapon(name: str, raw_name: str, length_m: float, grip_x_raw: float, grip_z_raw: float) -> dict:
    src = RAW_DIR / raw_name
    if not src.is_file():
        raise FileNotFoundError(f"Arma bruta ausente: {src}")

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(src))

    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    if not meshes:
        raise RuntimeError(f"Nenhuma malha encontrada em {src}")

    # Faz join se houver multiplos meshes e limpa hierarquia
    bpy.ops.object.select_all(action="DESELECT")
    for m in meshes:
        m.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = f"Weapon_{name}"

    # Aplica transformacao pai/world na malha
    world_mat = obj.matrix_world.copy()
    obj.parent = None
    obj.matrix_world = Matrix.Identity(4)
    obj.data.transform(world_mat)

    # Calcula bbox bruto (Meshy: cano em -X, coronha em +X, topo em +Z, largura em Y)
    verts = [v.co.copy() for v in obj.data.vertices]
    mn = Vector((min(v.x for v in verts), min(v.y for v in verts), min(v.z for v in verts)))
    mx = Vector((max(v.x for v in verts), max(v.y for v in verts), max(v.z for v in verts)))
    sz = mx - mn
    ctr = (mn + mx) * 0.5
    raw_len = max(sz.x, 1e-4)

    # Ponto de empunhadura em espaco bruto (relativo ao centro, escalado pelo raw_len)
    grip_raw = Vector((ctr.x + grip_x_raw * raw_len, ctr.y, ctr.z + grip_z_raw * raw_len))

    # Transforma: (1) translada grip para (0,0,0), (2) gira +90 deg em Z (-X -> -Y = Godot +Z!), (3) escala para length_m
    scale_f = length_m / raw_len
    mat_t = Matrix.Translation(-grip_raw)
    mat_r = Matrix.Rotation(math.radians(90.0), 4, "Z")
    mat_s = Matrix.Scale(scale_f, 4)
    obj.data.transform(mat_s @ mat_r @ mat_t)
    obj.data.update()

    # Calcula bbox final em Blender e converte para coordenadas Godot (+X=X, +Y=Bl.Z, +Z=-Bl.Y)
    fverts = [v.co for v in obj.data.vertices]
    fmn = Vector((min(v.x for v in fverts), min(v.y for v in fverts), min(v.z for v in fverts)))
    fmx = Vector((max(v.x for v in fverts), max(v.y for v in fverts), max(v.z for v in fverts)))

    # Boca do cano = extremo mais negativo de Y no Blender (= +Z mais positivo no Godot)
    tip_verts = [v for v in fverts if v.y <= fmn.y + length_m * 0.04]
    muzzle_bl_y = fmn.y
    muzzle_bl_z = sum(v.z for v in tip_verts) / max(len(tip_verts), 1)
    muzzle_godot = [0.0, round(muzzle_bl_z, 4), round(-muzzle_bl_y, 4)]

    # Exporta GLB alinhado intermediario
    aligned_path = RAW_DIR / f"{name}_aligned.glb"
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(
        filepath=str(aligned_path),
        export_format="GLB",
        use_selection=True,
        export_yup=True,
    )

    info = {
        "name": name,
        "verts": len(fverts),
        "length_m": round(fmx.y - fmn.y, 4),
        "height_m": round(fmx.z - fmn.z, 4),
        "width_m": round(fmx.x - fmn.x, 4),
        "godot_z_range": [round(-fmx.y, 4), round(-fmn.y, 4)],
        "godot_y_range": [round(fmn.z, 4), round(fmx.z, 4)],
        "muzzle_godot": muzzle_godot,
    }
    print(f"[prepare_weapons] {name}: {json.dumps(info)}")
    return info


def render_verification_sheet(infos: list[dict]) -> None:
    """Renderiza as 3 armas ja alinhadas (vista lateral de +X olhando -X: cano apontando para a ESQUERDA = -Y = Godot +Z!)."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 1080
    scene.render.resolution_y = 640
    scene.world = bpy.data.worlds.new("W")
    bg = scene.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.07, 0.10, 0.15, 1.0)
        bg.inputs[1].default_value = 1.6

    for pos, energy in [((3.0, -1.5, 2.2), 380.0), ((2.5, 2.0, 1.8), 220.0), ((-2.0, 0.0, 1.5), 140.0)]:
        ld = bpy.data.lights.new("L", type="POINT")
        ld.energy = energy
        lo = bpy.data.objects.new("L", ld)
        lo.location = pos
        scene.collection.objects.link(lo)

    mat_green = bpy.data.materials.new("GripMarker")
    mat_green.diffuse_color = (0.1, 1.0, 0.2, 1.0)
    mat_red = bpy.data.materials.new("MuzzleMarker")
    mat_red.diffuse_color = (1.0, 0.15, 0.15, 1.0)

    z_slots = [0.30, 0.10, -0.10, -0.30]
    for info, z_off in zip(infos, z_slots):
        name = info["name"]
        p = RAW_DIR / f"{name}_aligned.glb"
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=str(p))
        for o in bpy.data.objects:
            if o not in before and o.parent is None:
                o.location.z += z_off
        # Esfera verde na empunhadura (0, 0, z_off)
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.014, location=(0.06, 0.0, z_off))
        bpy.context.active_object.data.materials.append(mat_green)
        # Esfera vermelha na boca do cano (muzzle_godot -> Blender (0, -z, y + z_off))
        mg = info["muzzle_godot"]
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.014, location=(0.06, -mg[2], mg[1] + z_off))
        bpy.context.active_object.data.materials.append(mat_red)

    cam_d = bpy.data.cameras.new("Cam")
    cam_d.type = "ORTHO"
    cam_d.ortho_scale = 1.15
    cam = bpy.data.objects.new("Cam", cam_d)
    # Camera em +X olhando -X: na imagem, direita = +Y (coronha), esquerda = -Y (cano = Godot +Z!)
    cam.location = (2.5, -0.15, 0.0)
    cam.rotation_euler = (math.radians(90.0), 0.0, math.radians(90.0))
    scene.collection.objects.link(cam)
    scene.camera = cam
    scene.render.filepath = str(VERIFY_IMG)
    bpy.ops.render.render(write_still=True)
    print(f"[prepare_weapons] Verificacao salva em: {VERIFY_IMG}")


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    infos = []
    for name, raw_name, length_m, gx, gz, _ in WEAPON_SPECS:
        infos.append(process_single_weapon(name, raw_name, length_m, gx, gz))

    render_verification_sheet(infos)

    # Salva metadados de muzzle/dimensoes para consulta limpa
    meta_path = OUT_DIR / "weapons_meta.json"
    meta_path.write_text(json.dumps(infos, indent=2), encoding="utf-8")
    print(f"[prepare_weapons] Metadados gravados em: {meta_path}")


if __name__ == "__main__":
    main()
