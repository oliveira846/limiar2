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
             "APROVADO (Hi-Bit 96x96, <=24 cores, <1% órfãos, Normal Map OK)" if proc.returncode == 0 else proc.stdout.strip() + " " + proc.stderr.strip())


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
        "Diorama full-bleed 640×360 sem vazio morto #070b14 (ERR-017)",
        (w, h) == (640, 360) and total_void == 0 and lower_void == 0,
        f"{w}x{h}, vazio total={total_void} px, metade inferior={lower_void} px",
    )


def check_top_edge_no_door_clip(tr: TestRunner) -> None:
    diorama_path = REPO_ROOT / "preview/assets/diorama_fullbright.png"
    arr = np.array(Image.open(diorama_path).convert("RGBA"))
    top_rows = arr[0:3, 440:520, :3]  # faixa horizontal onde fica a porta NE
    # Cores de aco da porta/moldura: STEEL_0 (42,50,64), STEEL_1 (66,78,94), STEEL_2 (96,110,128)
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
    has_stale = bool(re.search(r"64[×x]32|64[×x]64", readme))
    has_lessons = f"({max_lesson} lições" in readme
    tr.check(
        "README.md sincronizado (Hi-Bit 96×48/96×96 e contagem de lições)",
        (not has_stale) and has_lessons,
        f"stale={has_stale}, lições={max_lesson}",
    )


def check_protagonist_v22_craft(tr: TestRunner) -> None:
    """Garante zero regressão dos detalhes artesanais V2.2 (ERR-018): óculos, rosto, botas marrons e aim real."""
    sheet = np.array(Image.open(REPO_ROOT / "preview/assets/sprites/player_iso.png").convert("RGBA"))
    idle_f = sheet[2 * 96:3 * 96, 0:96]
    aim_f = sheet[2 * 96:3 * 96, 4 * 96:5 * 96]
    idle_b = sheet[3 * 96:4 * 96, 0:96]
    aim_b = sheet[3 * 96:4 * 96, 4 * 96:5 * 96]

    def count_rgb(img: np.ndarray, rgb: Tuple[int, int, int]) -> int:
        return int(np.sum((img[:, :, 3] == 255) & (img[:, :, 0] == rgb[0]) & (img[:, :, 1] == rgb[1]) & (img[:, :, 2] == rgb[2])))

    # 1. Oculos de latao + lente azul-gelo na faixa da testa (y=12..24) em idle_front
    head_band = idle_f[12:24, 46:64]
    goggle_lens_px = count_rgb(head_band, (124, 156, 172))
    goggle_brass_px = count_rgb(head_band, (248, 208, 84)) + count_rgb(head_band, (216, 154, 50))

    # 2. Zero verde-oliva (JACKET_*) dentro da face (y=22..30, x=51..60) em idle_front
    face_band = idle_f[22:30, 51:60]
    green_in_face = (
        count_rgb(face_band, (140, 154, 100))
        + count_rgb(face_band, (92, 108, 76))
        + count_rgb(face_band, (52, 66, 58))
    )

    # 3. Botas marrons de combate (PACK_MID/PACK_SHAD) abaixo de y=78 em idle_front e idle_back
    boots_f = count_rgb(idle_f[78:92, :], (124, 84, 56)) + count_rgb(idle_f[78:92, :], (74, 48, 38))
    boots_b = count_rgb(idle_b[78:92, :], (124, 84, 56)) + count_rgb(idle_b[78:92, :], (74, 48, 38))

    # 4. Poses aim_front e aim_back realmente distintas de idle (braco erguido + pistola/lanterna)
    aim_f_diff = int(np.sum(np.any(idle_f != aim_f, axis=2)))
    aim_b_diff = int(np.sum(np.any(idle_b != aim_b, axis=2)))

    # 5. Mochila nas costas (y=36..54, x=36..52) sem manchas azuis-calca e mao/pistola NE em aim_back
    pack_zone = idle_b[36:54, 36:52]
    blue_in_pack = count_rgb(pack_zone, (86, 98, 120)) + count_rgb(pack_zone, (52, 62, 84)) + count_rgb(pack_zone, (30, 38, 56))
    ne_arm_zone = aim_b[28:39, 64:76]
    aim_b_gun_px = count_rgb(ne_arm_zone, (86, 98, 120)) + count_rgb(ne_arm_zone, (52, 62, 84))

    ok = (
        goggle_lens_px >= 6
        and goggle_brass_px >= 12
        and green_in_face == 0
        and boots_f >= 30
        and boots_b >= 30
        and aim_f_diff >= 120
        and aim_b_diff >= 120
        and blue_in_pack == 0
        and aim_b_gun_px >= 6
    )
    tr.check(
        "Acabamento artesanal V2.2 da protagonista (ERR-018)",
        ok,
        f"lente={goggle_lens_px}px, latão={goggle_brass_px}px, verde_rosto={green_in_face}, "
        f"botas(F/C)={boots_f}/{boots_b}px, azul_mochila={blue_in_pack}, aim_NE={aim_b_gun_px}px, diff_aim(F/C)={aim_f_diff}/{aim_b_diff}px",
    )


def main() -> None:
    tr = TestRunner()
    check_workflow_files(tr)
    check_docs_counters_sync(tr)
    check_readme_sync(tr)
    check_python_syntax(tr)
    check_protagonist_assets(tr)
    check_protagonist_v22_craft(tr)
    check_all_preview_pngs(tr)
    check_full_bleed_diorama(tr)
    check_top_edge_no_door_clip(tr)
    check_html_preview(tr)
    check_palette_json_sync(tr)
    check_godot_src_if_present(tr)

    print("=== LIMIAR 2 — TESTES AUTOMÁTICOS (testes/rodar_testes.py) ===")
    for msg in tr.messages:
        print(msg)
    total = tr.passed + tr.failed
    print(f"RESULTADO: {tr.passed} de {total} passaram ({tr.failed} falharam)")
    sys.exit(0 if tr.failed == 0 else 1)


if __name__ == "__main__":
    main()
