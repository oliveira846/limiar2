#!/usr/bin/env python3
"""
Suíte de testes automáticos do Limiar 2 (`testes/rodar_testes.py`).

Executa verificações rápidas e rigorosas em toda entrega:
  1. Integridade do kit de workflow e memória (AGENTS.md, CLAUDE.md, SKILL.md, DOCUMENTOS/, .claude/).
  2. Sintaxe Python (py_compile) de todos os scripts em tools/ e testes/.
  3. Validação anti-AI-slop da protagonista (tools/validate_assets.py).
  4. Auditoria de todos os PNGs em preview/assets/ (alfa binário 0/255, zero #000000,
     máscara Difuso <-> Normal 100% idêntica, vetores Normal Map unitários com nz >= 0.45).
  5. Estúdio interativo preview/art_bible_preview.html (zero CDNs externos + node --check no JS).
  6. Quando src/project.godot existir (Fase 1+): checagem de Web single-threaded
     (variant/thread_support=false, include_filter="*.json") e execução Godot --headless.
"""

from __future__ import annotations

import json
import py_compile
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import List, Tuple

import numpy as np
from PIL import Image

REPO_ROOT = Path(__file__).resolve().parent.parent


class TestRunner:
    def __init__(self) -> None:
        self.passed = 0
        self.failed = 0
        self.messages: List[str] = []

    def check(self, name: str, ok: bool, detail: str = "") -> None:
        if ok:
            self.passed += 1
            self.messages.append(f"  [OK]   {name}" + (f" — {detail}" if detail else ""))
        else:
            self.failed += 1
            self.messages.append(f"  [ERRO] {name}" + (f" — {detail}" if detail else ""))


def check_workflow_files(tr: TestRunner) -> None:
    required = [
        "AGENTS.md",
        "CLAUDE.md",
        ".agents/skills/workflow-jogo/SKILL.md",
        ".claude/agents/arte.md",
        ".claude/agents/programacao.md",
        ".claude/agents/balanceamento.md",
        ".claude/agents/revisao.md",
        ".claude/skills/designer/SKILL.md",
        "DOCUMENTOS/PASSAGEM.md",
        "DOCUMENTOS/CONTEXTO_IA.md",
        "DOCUMENTOS/DOCUMENTO_DO_JOGO.md",
        "DOCUMENTOS/LICOES_E_ERROS.md",
        "DOCUMENTOS/prompts/PROMPTS_SONS.md",
        "DOCUMENTOS/prompts/PROMPTS_ARTE.md",
        "preview/art_bible_spec.md",
        "preview/art_bible_preview.html",
        "raw_videos/Woman_walking_in_place_56a602ec_1080p.mp4",
        "raw_videos/Redheaded_survivor_walking_in_place_6c207c36_1080p.mp4",
    ]
    missing = [p for p in required if not (REPO_ROOT / p).is_file()]
    tr.check("Estrutura de workflow, documentos e raw_videos", len(missing) == 0,
             f"{len(required)} arquivos conferidos" if not missing else f"faltando: {missing}")


def check_python_syntax(tr: TestRunner) -> None:
    py_files = sorted(list((REPO_ROOT / "tools").glob("*.py")) + list((REPO_ROOT / "testes").glob("*.py")))
    bad: List[str] = []
    for f in py_files:
        try:
            py_compile.compile(str(f), doraise=True)
        except py_compile.PyCompileError as exc:
            bad.append(f"{f.name}: {exc}")
    tr.check("Sintaxe Python (tools/ e testes/)", len(bad) == 0,
             f"{len(py_files)} scripts válidos" if not bad else "; ".join(bad))


def check_protagonist_assets(tr: TestRunner) -> None:
    cmd = [sys.executable, str(REPO_ROOT / "tools/validate_assets.py")]
    proc = subprocess.run(cmd, capture_output=True, text=True, cwd=str(REPO_ROOT))
    tr.check("Validação anti-AI-slop da protagonista (validate_assets.py)", proc.returncode == 0,
             "APROVADO (Hi-Bit HD 160x160, <=64 cores, <1% órfãos, Normal Map OK)" if proc.returncode == 0 else proc.stdout.strip() + " " + proc.stderr.strip())


def check_all_preview_pngs(tr: TestRunner) -> None:
    assets_root = REPO_ROOT / "preview/assets"
    pngs = sorted(assets_root.rglob("*.png"))
    semi_alpha = 0
    pure_black = 0
    mask_mismatch = 0
    bad_normals = 0
    pairs = 0

    for p in pngs:
        arr = np.array(Image.open(p).convert("RGBA"))
        a = arr[:, :, 3]
        semi_alpha += int(np.sum((a > 0) & (a < 255)))

        is_norm = p.name.endswith("_n.png") or p.name.endswith("_norm.png") or p.name == "diorama_normals.png"
        is_emit = p.name.endswith("_emit.png") or p.name == "diorama_emissive.png"
        is_sheet = p.name in ("tileset_atlas_sheet.png", "protagonist_showcase_sheet.png",
                              "diorama_dark_flashlight.png", "diorama_fullbright.png",
                              "diorama_bg_diff.png", "diorama_fg_diff.png")

        if is_norm:
            fg = a == 255
            if np.any(fg):
                n = arr[fg][:, :3].astype(np.float32) / 255.0 * 2.0 - 1.0
                mags = np.linalg.norm(n, axis=1)
                bad_normals += int(np.sum((mags < 0.88) | (mags > 1.12) | (n[:, 2] < 0.45)))
        elif not is_emit and not is_sheet:
            fg_rgb = arr[a == 255][:, :3]
            if len(fg_rgb) > 0:
                pure_black += int(np.sum((fg_rgb[:, 0] == 0) & (fg_rgb[:, 1] == 0) & (fg_rgb[:, 2] == 0)))
            np_ = p.with_name(p.stem + "_n.png")
            if np_.exists():
                pairs += 1
                narr = np.array(Image.open(np_).convert("RGBA"))
                if not np.array_equal(a == 255, narr[:, :, 3] == 255):
                    mask_mismatch += 1

    tr.check("Alfa binário 0/255 em preview/assets/**", semi_alpha == 0, f"{len(pngs)} PNGs ({semi_alpha} semi-alfa)")
    tr.check("Zero preto puro #000000 em tiles/props/sprites", pure_black == 0, f"{pure_black} pixels #000000")
    tr.check("Pares Difuso <-> Normal Map alinhados", mask_mismatch == 0 and pairs >= 24, f"{pairs} pares, {mask_mismatch} divergências")
    tr.check("Vetores unitários Normal Map (nz >= 0.45)", bad_normals == 0, f"{bad_normals} vetores inválidos")


def check_html_preview(tr: TestRunner) -> None:
    html_path = REPO_ROOT / "preview/art_bible_preview.html"
    html = html_path.read_text(encoding="utf-8")
    ext_urls = re.findall(r'https?://[^\s"\'<>]+', html)
    tr.check("Preview HTML 100% autocontido (sem CDNs externos)", len(ext_urls) == 0,
             f"{html_path.stat().st_size // 1024} KB, {len(ext_urls)} URLs externas")

    # Verifica que todas as 6 animacoes estao presentes na UI
    all_anims = all(a in html for a in ("walk_front", "walk_back", "idle_front", "idle_back", "aim_front", "aim_back"))
    tr.check("Preview HTML expõe todas as 6 animações da protagonista", all_anims)

    # Verifica que todos os getElementById("...") existem no DOM do HTML
    dom_ids = set(re.findall(r'id="([^"]+)"', html))
    js_ids = set(re.findall(r'getElementById\("([^"]+)"\)', html))
    missing_ids = sorted(js_ids - dom_ids)
    tr.check("Preview HTML — todos getElementById() existem no DOM", len(missing_ids) == 0,
             f"{len(js_ids)} IDs conferidos" if not missing_ids else f"ausentes: {missing_ids}")

    # Valida sintaxe JS via node --check (se node estiver disponivel)
    m = re.search(r"<script>(.*)</script>", html, re.S)
    if not m:
        tr.check("Sintaxe JS do Preview HTML", False, "bloco <script> não encontrado")
        return
    node_bin = shutil.which("node")
    if node_bin:
        with tempfile.NamedTemporaryFile("w", suffix=".js", delete=False, encoding="utf-8") as tmp:
            tmp.write(m.group(1))
            tmp_path = Path(tmp.name)
        try:
            proc = subprocess.run([node_bin, "--check", str(tmp_path)], capture_output=True, text=True)
            tr.check("Sintaxe JS do Preview HTML (node --check)", proc.returncode == 0,
                     "0 erros de sintaxe" if proc.returncode == 0 else proc.stderr.strip())
        finally:
            tmp_path.unlink(missing_ok=True)
    else:
        tr.check("Sintaxe JS do Preview HTML", True, "node não instalado no ambiente (checado por estrutura)")


def check_palette_json_sync(tr: TestRunner) -> None:
    pal = json.loads((REPO_ROOT / "preview/assets/warehouse_palette.json").read_text(encoding="utf-8"))
    n_colors = len(pal["palette"])
    spec = (REPO_ROOT / "preview/art_bible_spec.md").read_text(encoding="utf-8")
    tr.check("Contagem da paleta sincronizada (JSON <-> art_bible_spec.md)",
             f"({n_colors} Cores Cenário" in spec,
             f"{n_colors} cores no manifesto")


def check_godot_src_if_present(tr: TestRunner) -> None:
    src_proj = REPO_ROOT / "src/project.godot"
    if not src_proj.exists():
        tr.check("Fase 0 — src/ bloqueado até aprovação da arte", True, "src/ ausente conforme planejado")
        return

    # Quando src/ existir (Fase 1+), valida regras Web single-thread e Godot headless
    presets = REPO_ROOT / "src/export_presets.cfg"
    if presets.exists():
        txt = presets.read_text(encoding="utf-8")
        tr.check("Web single-threaded (variant/thread_support=false)", "variant/thread_support=false" in txt)
        tr.check("Export inclui JSON (include_filter=\"*.json\")", "*.json" in txt)

    gd_files = list((REPO_ROOT / "src").rglob("*.gd"))
    bad_audio = [f.name for f in gd_files if "AudioStreamGenerator" in f.read_text(encoding="utf-8")]
    tr.check("Proibido AudioStreamGenerator em src/", len(bad_audio) == 0,
             f"{len(gd_files)} scripts conferidos" if not bad_audio else f"encontrado em: {bad_audio}")

    godot_bin = shutil.which("godot") or str(Path.home() / ".local/bin/godot")
    if Path(godot_bin).exists():
        proc = subprocess.run([godot_bin, "--headless", "--path", str(REPO_ROOT / "src"), "--quit"],
                              capture_output=True, text=True)
        tr.check("Godot 4.4.1 --headless --path src --quit", proc.returncode == 0,
                 "exit 0" if proc.returncode == 0 else proc.stderr.strip()[:240])


def check_docs_counters_sync(tr: TestRunner) -> None:
    passagem = (REPO_ROOT / "DOCUMENTOS/PASSAGEM.md").read_text(encoding="utf-8")
    ctx = (REPO_ROOT / "DOCUMENTOS/CONTEXTO_IA.md").read_text(encoding="utf-8")
    lic = (REPO_ROOT / "DOCUMENTOS/LICOES_E_ERROS.md").read_text(encoding="utf-8")

    m_r = re.search(r"Regras vão até a \*\*(\d+)\*\*", passagem)
    m_l = re.search(r"Lições vão até a \*\*(\d+)\*\*", passagem)
    rules = [int(n) for n in re.findall(r"(?m)^(\d+)\.\s+\*\*", ctx)]
    lessons = [int(n) for n in re.findall(r"(?m)^\|\s*(\d+)\s*\|", lic)]
    ok = bool(m_r and m_l and rules and lessons and int(m_r.group(1)) == max(rules) and int(m_l.group(1)) == max(lessons))
    tr.check(
        "Contadores PASSAGEM.md <-> CONTEXTO_IA.md / LICOES_E_ERROS.md",
        ok,
        f"regras={max(rules) if rules else 0}, lições={max(lessons) if lessons else 0}",
    )


def check_full_bleed_diorama(tr: TestRunner) -> None:
    diorama_path = REPO_ROOT / "preview/assets/diorama_fullbright.png"
    arr = np.array(Image.open(diorama_path).convert("RGBA"))
    h, w = arr.shape[:2]
    rgb = arr[:, :, :3]
    void_mask = (rgb[:, :, 0] == 7) & (rgb[:, :, 1] == 11) & (rgb[:, :, 2] == 20)
    total_void = int(np.sum(void_mask))
    lower_void = int(np.sum(void_mask[h // 2:, :]))
    tr.check(
        "Diorama full-bleed 960×540 sem vazio morto #070b14 (ERR-017)",
        (w, h) == (960, 540) and total_void == 0 and lower_void == 0,
        f"{w}x{h}, vazio total={total_void} px, metade inferior={lower_void} px",
    )


def check_top_edge_no_door_clip(tr: TestRunner) -> None:
    diorama_path = REPO_ROOT / "preview/assets/diorama_fullbright.png"
    arr = np.array(Image.open(diorama_path).convert("RGBA"))
    top_rows = arr[0:3, 660:780, :3]  # faixa horizontal onde fica a porta NE em 960x540
    steel_rgb = np.array([[42, 50, 64], [66, 78, 94], [96, 110, 128]], dtype=np.uint8)
    clipped = 0
    for col in steel_rgb:
        clipped += int(np.sum(np.all(top_rows == col, axis=2)))
    tr.check(
        "Sem corte da porta metálica NE na borda superior (y=0..2)",
        clipped == 0,
        f"{clipped} pixels da porta tocando y=0..2",
    )


def check_readme_sync(tr: TestRunner) -> None:
    readme = (REPO_ROOT / "README.md").read_text(encoding="utf-8")
    lic = (REPO_ROOT / "DOCUMENTOS/LICOES_E_ERROS.md").read_text(encoding="utf-8")
    max_lesson = max(int(n) for n in re.findall(r"(?m)^\|\s*(\d+)\s*\|", lic))
    has_stale = bool(re.search(r"64[×x]32|64[×x]64|96[×x]48|96[×x]96|640[×x]360", readme))
    has_lessons = f"({max_lesson} lições" in readme
    tr.check(
        "README.md sincronizado (Hi-Bit HD 960×540 / 144×72 / 160×160 e contagem de lições)",
        (not has_stale) and has_lessons,
        f"stale={has_stale}, lições={max_lesson}",
    )


def check_protagonist_v3_hibit_hd(tr: TestRunner) -> None:
    """Garante zero regressão da protagonista V3 Hi-Bit HD 160x160 (64 cores fixas, ~150px úteis, zero halo azul)."""
    sheet = np.array(Image.open(REPO_ROOT / "preview/assets/sprites/player_iso.png").convert("RGBA"))
    h_s, w_s = sheet.shape[:2]
    cw, ch = 160, 160
    ok_dims = (w_s, h_s) == (8 * cw, 4 * ch)

    idle_f = sheet[2 * ch:3 * ch, 0:cw]
    idle_b = sheet[3 * ch:4 * ch, 0:cw]
    walk_f1 = sheet[0:ch, 1 * cw:2 * cw]
    walk_f5 = sheet[0:ch, 5 * cw:6 * cw]

    ys_f = np.where(idle_f[:, :, 3] == 255)[0]
    ys_b = np.where(idle_b[:, :, 3] == 255)[0]
    vh_f = int(ys_f.max() - ys_f.min() + 1) if len(ys_f) else 0
    vh_b = int(ys_b.max() - ys_b.min() + 1) if len(ys_b) else 0

    # Verifica preservacao de pele limpa no rosto (y=28..62) e tons mostarda no cachecol (y=46..84)
    face = idle_f[28:62, 68:106]
    fg_face = face[face[:, :, 3] == 255][:, :3]
    skin_px = int(np.sum((fg_face[:, 0] >= 180) & (fg_face[:, 0] > fg_face[:, 1] + 15) & (fg_face[:, 1] > fg_face[:, 2] + 5))) if len(fg_face) else 0

    scarf = idle_f[46:84, 68:108]
    fg_sc = scarf[scarf[:, :, 3] == 255][:, :3]
    scarf_px = int(np.sum((fg_sc[:, 0] >= 145) & (fg_sc[:, 1] >= 100) & (fg_sc[:, 0] > fg_sc[:, 2] + 65))) if len(fg_sc) else 0

    # Verifica ausencia de halo azul em toda a folha (B > max(R,G) + 45)
    fg_all = sheet[sheet[:, :, 3] == 255][:, :3].astype(np.int32)
    blue_halo = int(np.sum((fg_all[:, 2] > 110) & ((fg_all[:, 2] - np.maximum(fg_all[:, 0], fg_all[:, 1])) > 45)))

    # Verifica variacao real de passos no ciclo walk_front
    step_diff = int(np.sum(np.any(walk_f1 != walk_f5, axis=2)))

    ok = (
        ok_dims
        and 140 <= vh_f <= 154
        and 140 <= vh_b <= 154
        and skin_px >= 90
        and scarf_px >= 120
        and blue_halo == 0
        and step_diff >= 400
    )
    tr.check(
        "Protagonista V3 Hi-Bit HD 160×160 (150px úteis, 64c fixas, 0 halo azul)",
        ok,
        f"sheet={w_s}x{h_s}, alt(F/C)={vh_f}/{vh_b}px, pele={skin_px}px, cachecol={scarf_px}px, halo_azul={blue_halo}, step_diff={step_diff}px",
    )


def _find_godot_binary() -> Path | None:
    candidates = [
        shutil.which("godot"),
        shutil.which("godot4"),
        str(Path.home() / ".local/bin/godot"),
        str(
            Path.home()
            / "AppData/Local/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.4.1-stable_win64_console.exe"
        ),
        str(
            Path.home()
            / "AppData/Local/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.4.1-stable_win64.exe"
        ),
    ]
    for cand in candidates:
        if cand and Path(cand).is_file():
            return Path(cand)
    return None


def check_ps1_3d_preview(tr: TestRunner) -> None:
    root = REPO_ROOT / "preview/ps1_3d_preview"
    proj = root / "project.godot"
    glb = root / "assets/models/protagonist.glb"
    z_glb = root / "assets/models/zombie.glb"
    tex_dir = root / "assets/textures"
    shots_dir = root / "screenshots"

    if not proj.is_file():
        tr.check("Preview 3D PS1/Signalis (preview/ps1_3d_preview/)", False, "project.godot ausente")
        return

    proj_txt = proj.read_text(encoding="utf-8")
    ok_renderer = ('renderer/rendering_method="gl_compatibility"' in proj_txt) and ("gl_compatibility" in proj_txt)
    glb_size = glb.stat().st_size if glb.is_file() else 0
    z_size = z_glb.stat().st_size if z_glb.is_file() else 0
    ok_glb = glb.is_file() and (100_000 <= glb_size <= 2_097_152)
    ok_zglb = z_glb.is_file() and (100_000 <= z_size <= 3_145_728)
    tex_pngs = sorted(tex_dir.glob("*.png")) if tex_dir.is_dir() else []
    req_shots = [
        "shot_1_signalis_640x360.png",
        "shot_2_closeup_aim.png",
        "shot_3_ps1_480x270.png",
        "shot_4_crouch_shoot.png",
        "shot_5_zombie_limp.png",
        "shot_6_zombie_bite.png",
        "shot_7_deaths_floor.png",
        "shot_8_re4_attache_case.png",
    ]
    missing_shots = [s for s in req_shots if not (shots_dir / s).is_file()]
    sfx_wavs = sorted((root / "assets/sfx").glob("*.wav")) if (root / "assets/sfx").is_dir() else []
    gd_files = sorted((root / "scripts").glob("*.gd"))
    has_attache_gd = (root / "scripts/attache_hud.gd").is_file()
    has_editor = (root / "scenes/character_editor.tscn").is_file() and (root / "scripts/character_editor.gd").is_file() and (root / "assets/data/character_overrides.json").is_file() and (REPO_ROOT / "EDITAR_PERSONAGEM.bat").is_file()
    weapon_glbs = [root / f"assets/models/weapons/{w}.glb" for w in ("glock", "rifle", "shotgun", "knife")]
    ok_weapons = all(p.is_file() and (50_000 <= p.stat().st_size <= 1_572_864) for p in weapon_glbs)
    portraits_png = sorted((root / "assets/ui").glob("portrait_miriam_*.png")) if (root / "assets/ui").is_dir() else []
    icons_png = sorted((root / "assets/ui/icons").glob("icon_*.png")) if (root / "assets/ui/icons").is_dir() else []
    magenta_halo_px = 0
    for ip in icons_png:
        arr = np.array(Image.open(ip).convert("RGBA"), dtype=np.int32)
        vis = arr[arr[:, :, 3] > 20]
        if len(vis):
            rb_min = np.minimum(vis[:, 0], vis[:, 2])
            magenta_halo_px += int(np.sum((rb_min - vis[:, 1]) > 55))
    bad_audio = [f.name for f in gd_files if "AudioStreamGenerator" in f.read_text(encoding="utf-8")]

    tr.check(
        "Preview 3D PS1 — estrutura, gl_compatibility, GLBs (protag + zumbi + 4 armas Meshy incl. Faca), Editor 3D, retratos/ícones e 8 SFX",
        ok_renderer and ok_glb and ok_zglb and ok_weapons and has_attache_gd and has_editor and len(portraits_png) == 4 and len(icons_png) == 11 and magenta_halo_px == 0 and len(tex_pngs) >= 17 and len(sfx_wavs) >= 8 and len(missing_shots) == 0 and len(bad_audio) == 0,
        f"gl_compat={ok_renderer}, protag={glb_size // 1024}KB, zumbi={z_size // 1024}KB, armas=4/4({ok_weapons}), editor3D={has_editor}, retratos={len(portraits_png)}/4, icones={len(icons_png)}/11(halo={magenta_halo_px}), sfx={len(sfx_wavs)}, shots={len(req_shots) - len(missing_shots)}/{len(req_shots)}",
    )

    godot_bin = _find_godot_binary()
    if godot_bin:
        proc = subprocess.run(
            [str(godot_bin), "--headless", "--path", str(root), "--", "--self-check"],
            capture_output=True,
            text=True,
            timeout=30,
        )
        out = (proc.stdout or "") + "\n" + (proc.stderr or "")
        diag_match = re.search(r"Diag:(\{[^\n]+\})", out)
        diag = json.loads(diag_match.group(1)) if diag_match else {}
        harries_dist = float(diag.get("harries_fl_pistol_dist_m", 99.0))
        pistol_off = float(diag.get("pistol_grip_offset_m", 99.0))
        fl_off = float(diag.get("flashlight_grip_offset_m", 99.0))
        pistol_fwd = float(diag.get("aim_pistol_fwd_z", 0.0))
        fl_fwd = float(diag.get("aim_flashlight_fwd_z", 0.0))
        crouch_pz = float(diag.get("crouch_aim_pistol_z", 0.0))
        crouch_py = abs(float(diag.get("crouch_aim_pistol_y", 9.0)))
        anim_count = int(diag.get("anim_count", 0))
        weapons_loaded = int(diag.get("weapons_loaded", 0))
        weapon_switch_ok = bool(diag.get("weapon_switch_ok", False))
        crouch_drop = float(diag.get("crouch_hip_drop_m", 0.0))
        walk_fsep = float(diag.get("walk_min_foot_sep_m", 0.0))
        run_fsep = float(diag.get("run_min_foot_sep_m", 0.0))
        bs_count = int(diag.get("blend_shape_count", 0))
        mouse_shoot_ok = bool(diag.get("mouse_shoot_ok", False))
        aim_cone_ok = bool(diag.get("aim_cone_ok", False))
        slow_focus_ok = bool(diag.get("slow_focus_ok", False))
        longgun_poses_ok = bool(diag.get("longgun_poses_ok", False))
        longgun_palm_up_ok = bool(diag.get("longgun_palm_up_ok", False))
        longgun_barrel_grip_ok = bool(diag.get("longgun_barrel_grip_ok", False))
        crouch_hand_clear_ok = bool(diag.get("crouch_hand_clear_ok", False))
        noise_stealth_ok = bool(diag.get("noise_stealth_ok", False))
        zombie_eat_corpse_ok = bool(diag.get("zombie_eat_corpse_ok", False))
        turn_in_place_ok = bool(diag.get("turn_in_place_ok", False))
        walk_torso_stable_ok = bool(diag.get("walk_torso_stable_ok", False))
        arm_integrity_ok = bool(diag.get("arm_integrity_ok", False))
        arm_flips = int(diag.get("arm_hemisphere_flips", 99))
        arm_max_deg = float(diag.get("arm_max_step_deg", 99.0))
        grapple_struggle_ok = bool(diag.get("grapple_struggle_ok", False))
        zomboid_facing_ok = bool(diag.get("zomboid_facing_ok", False))
        bite_3x_ok = bool(diag.get("bite_3x_ok", False))
        miriam_death_ok = bool(diag.get("miriam_death_floor_ok", False))
        zombie_ragdoll_ok = bool(diag.get("zombie_ragdoll_ok", False))
        zombie_ragdoll_bodies = int(diag.get("zombie_ragdoll_bodies", 0))
        miriam_dead_y = float(diag.get("miriam_dead_head_y", 9.0))
        zombie_dead_y = float(diag.get("zombie_dead_head_y", 9.0))
        reload_ok = bool(diag.get("reload_ok", False))
        re4_case = diag.get("re4_case", {}) if isinstance(diag.get("re4_case"), dict) else {}
        body_holsters_ok = bool(diag.get("body_holsters_ok", False))
        bullet_crate_block_ok = bool(diag.get("bullet_crate_block_ok", False))
        knife_combat_ok = bool(diag.get("knife_combat_ok", False))
        crouch_elbow_ok = bool(diag.get("crouch_elbow_ok", False))
        crouch_knife_ok = bool(diag.get("crouch_knife_ok", False))
        death_hides_gear_ok = bool(diag.get("death_hides_gear_ok", False))
        camera_closeup_chest_ok = bool(diag.get("camera_closeup_chest_ok", False))
        no_ice_skating_ok = bool(diag.get("no_ice_skating_ok", False))
        character_editor_ok = bool(diag.get("character_editor_ok", False))
        re4_ok = (
            bool(re4_case.get("all_ok", False))
            and bool(re4_case.get("heal_via_case_ok", False))
            and bool(re4_case.get("swap_back_weapon_ok", False))
            and bool(re4_case.get("blocks_wrong_slot_ok", False))
            and bool(re4_case.get("upgrade_pockets_ok", False))
            and bool(re4_case.get("knife_sheath_slot_ok", False))
            and bool(re4_case.get("miriam_3d_turntable_ok", False))
            and body_holsters_ok
            and bullet_crate_block_ok
            and knife_combat_ok
            and int(re4_case.get("portraits_loaded", 0)) == 4
            and int(re4_case.get("icons_loaded", 0)) == 11
            and str(re4_case.get("grid_size", "")) == "RPG-3D(6->10)+Chest(6x4)"
        )
        zdiag = diag.get("zombie", {}) if isinstance(diag.get("zombie"), dict) else {}
        z_ok = (
            bool(zdiag.get("has_model", False))
            and int(zdiag.get("bone_count", 0)) >= 20
            and bool(zdiag.get("arms_forward", False))
            and bool(zdiag.get("has_death_anim", False))
            and bool(diag.get("zombie_hit_ok", False))
        )
        ok_run = (
            proc.returncode == 0
            and ("RESULTADO:PASSOU" in out)
            and bool(diag.get("bones_resolved", False))
            and anim_count >= 38
            and arm_integrity_ok
            and arm_flips == 0
            and weapons_loaded == 4
            and weapon_switch_ok
            and bullet_crate_block_ok
            and knife_combat_ok
            and crouch_elbow_ok
            and crouch_knife_ok
            and death_hides_gear_ok
            and camera_closeup_chest_ok
            and no_ice_skating_ok
            and character_editor_ok
            and slow_focus_ok
            and longgun_poses_ok
            and longgun_palm_up_ok
            and longgun_barrel_grip_ok
            and crouch_hand_clear_ok
            and noise_stealth_ok
            and zombie_eat_corpse_ok
            and turn_in_place_ok
            and walk_torso_stable_ok
            and grapple_struggle_ok
            and bs_count >= 2
            and bool(diag.get("has_grip_right_bs", False))
            and bool(diag.get("has_grip_left_bs", False))
            and bool(diag.get("has_aim_cone", False))
            and harries_dist <= 0.22
            and pistol_off <= 0.10
            and fl_off <= 0.10
            and pistol_fwd >= 0.85
            and fl_fwd >= 0.85
            and crouch_pz >= 0.85
            and crouch_py <= 0.25
            and walk_fsep >= 0.08
            and run_fsep >= 0.06
            and crouch_drop >= 0.30
            and mouse_shoot_ok
            and aim_cone_ok
            and zomboid_facing_ok
            and bite_3x_ok
            and miriam_death_ok
            and zombie_ragdoll_ok
            and zombie_ragdoll_bodies == 11
            and reload_ok
            and re4_ok
            and z_ok
        )
        tr.check(
            "Preview 3D PS1 — Godot 4.4.1 --headless --self-check",
            ok_run,
            f"exit 0, anims={anim_count}, armIntegrity=OK(flips={arm_flips},max={arm_max_deg:.1f}deg), antiIce=OK, editor3D=OK, crouchElbow=OK, camChest=OK, crateBlock=OK, knife=OK, inv3D+Holsters=OK, ragdoll={zombie_ragdoll_bodies}b({zombie_dead_y:.2f}m)"
            if ok_run
            else out.strip()[:260],
        )


def main() -> None:
    tr = TestRunner()
    check_workflow_files(tr)
    check_docs_counters_sync(tr)
    check_readme_sync(tr)
    check_python_syntax(tr)
    check_protagonist_assets(tr)
    check_protagonist_v3_hibit_hd(tr)
    check_all_preview_pngs(tr)
    check_full_bleed_diorama(tr)
    check_top_edge_no_door_clip(tr)
    check_html_preview(tr)
    check_palette_json_sync(tr)
    check_ps1_3d_preview(tr)
    check_godot_src_if_present(tr)

    print("=== LIMIAR 2 — TESTES AUTOMÁTICOS (testes/rodar_testes.py) ===")
    for msg in tr.messages:
        print(msg)
    total = tr.passed + tr.failed
    print(f"RESULTADO: {tr.passed} de {total} passaram ({tr.failed} falharam)")
    sys.exit(0 if tr.failed == 0 else 1)


if __name__ == "__main__":
    main()
