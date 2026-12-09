# `preview/` — Fase 0: Direção de Arte Primeiro (Antes de `src/`)

> **Regra Inegociável (`AGENTS.md` §2):** Nenhuma cena ou script é criado em `src/` antes de a arte e o design serem validados em `preview/`, aprovados pelo **Avaliador Independente (`>= 9.0`)** e autorizados pelo criador.  
> *(O histórico completo da tentativa anterior foi preservado na tag Git `archive/legacy-v1`.)*

---

## Artefatos Atuais da Fase 0 (V2 — Recomeço Limpo)

| Arquivo | Função | Status |
| :--- | :--- | :--- |
| [`art_bible_spec.md`](art_bible_spec.md) | Bíblia de Arte V3 Hi-Bit HD (`960×540`): paleta mestre (`47` cores cenário + `64` cores fixas protagonista), tiles `144×72`, paredes `144×216`, props 3D nativos `1.5×`, protagonista `160×160` (`142 px` úteis, fidelidade total ao vídeo 1080p), Normal Maps 2.5D e iluminação limpa. | Aprovado (`PG-V3-01`: `9.8/10`) |
| [`art_bible_preview.html`](art_bible_preview.html) | Estúdio interativo autocontido (`960×540` *full-bleed*) com **lanterna 2.5D nítida ao vivo**, protagonista `160×160` (`64` cores fixas) animada em `Y-sort` (6 animações), alternador de luzes raras, inspetor `1.5×`, atlas e paleta clicável. | Aprovado (`PG-V3-01`: `9.8/10`) |
| [`assets/`](assets/warehouse_palette.json) | `50` PNGs Hi-Bit HD do depósito (`23` pares Difuso+Normal + `4` emissivos) + `player_iso*` `160×160` V3 extraída de `raw_videos/` (`0.03%` órfãos, `0` halo azul) + folhas de inspeção + renders `960×540`. | Auditado (`20/20` em `testes/rodar_testes.py`) |
| [`ps1_3d_preview/`](ps1_3d_preview/project.godot) | **Preview 3D PS1 / Project Zomboid / RE4 jogável** em Godot `4.4.1` (`gl_compatibility`): protagonista `.glb` (`1430 KB`, 10 anims NLA + `Death_Fall` `0.26 m`), **3 armas 3D reais do Meshy** (`glock.glb` `516 KB`, `rifle.glb` `745 KB`, `shotgun.glb` `689 KB` com troca `1`/`2`/`3` e 5 balins na escopeta), **Ragdoll físico real no Zumbi** (`11 RigidBody3D` + `10 ConeTwistJoint3D`, `0.10–0.12 m`), **Retrato de vida com sangue progressivo (4 estados)** + **Maleta Tática RE4 `8×5` com 11 ícones ilustrados (`0` halo)**, cone de mira 3D focável, `17` texturas PS1, `6` WAVs e `8` capturas OpenGL3. | Aprovado (`PG-PS1-07`: `9.8/10`) |

---

## Histórico de Avaliações V2 / V3 (`Preview Gate` & `Release Gate`)

| Ciclo | Data | Alvo Avaliado | Avaliador (Tier) | Nota (1–10) | Decisão | Observações |
| :---: | :--- | :--- | :--- | :---: | :--- | :--- |
| `PG-V2-01` | `2026-12-08` | `art_bible_spec.md` + `art_bible_preview.html` + `preview/assets/` (V2 `64×32`/`64×64`) | Avaliador Independente (`flash`) | `9.2` | APROVADO (`>= 9.0`) | Criador pediu upgrade de nitidez na protagonista e enquadramento mais próximo. |
| `PG-V2-02` | `2026-12-08` | **Upgrade V2.1 Hi-Bit Nítido** (`96×48`, `96×96`, *full-bleed* `0` vazio, lanterna limpa) | Revisor Independente (`flash`) | `9.8` | APROVADO (`>= 9.0`) | R1 `7.7` → R2 `8.9` → **R3 `9.8`**: `16/16` testes, `0` px vazio `#070b14`, zero corte na porta NE. |
| `PG-V2-03` | `2026-12-08` | **Protagonista V2.2 Artesanal** (`96×96`, `24/24` cores, óculos/botas/lanterna/mira) | Revisor Independente (`flash`) | `9.8` | APROVADO (`>= 9.0`) | Criador optou pelo Caminho 2 (subir resolução/paleta para fidelidade total ao objetivo `~150 px`). |
| `PG-V3-01` | `2026-12-08` | **Upgrade V3 Hi-Bit HD** (`960×540`, `144×72`, `160×160` / `64` cores fixas, `0` halo azul) | Revisor Independente (`flash`) | `9.8` | APROVADO (`>= 9.0`) | `18/18` testes (`62/64` cores, `0.03%` órfãos, `0` vazio `#070b14`), fidelidade total ao vídeo 1080p. |
| `PG-PS1-01` | `2026-12-08` | **Preview 3D PS1 / Signalis Jogável** (`preview/ps1_3d_preview/`, `.glb` Mixamo `1.36 MB`, 17 texturas PS1, depósito 3D + mira pistola/laser) | Revisor Independente (`flash`) | `9.5` | APROVADO (`>= 9.0`) | R1 `8.1` → **R2 `9.5`**: `20/20` testes, zero warnings Godot `4.4.1`, zero *candy-wrapper* na mira, pistola + lanterna 100% validadas em close-up e `--self-check`. |
| `PG-PS1-02` | `2026-12-08` | **Mãos Esculpidas (`GripRight`/`GripLeft`) + Caminhada Feminina + Agachar, Mirar, Atirar & Recarregar + WAVs** | Revisor Independente (`flash`) | `9.6` | APROVADO (`>= 9.0`) | `20/20` testes (`BS=2`, `crouch=-0.32m`, `shot=True`, `reload_ok=True`, 4 WAVs, 4 renders OpenGL3), atalho `JOGAR_PREVIEW_3D.bat`. |
| `PG-PS1-03` | `2026-12-08` | **Mãos Quad no Blender 5.3 + Caminhada Sem Cruzamento + Zumbi Mancando com Braços à Frente** | Revisor Independente (`flash`) | `9.7` | APROVADO (`>= 9.0`) | `20/20` testes (`walk/run_min_foot_sep=0.10/0.07m`, `protag=1207KB`, `zumbi=2369KB`, braços `+0.50m`, combate + 5 renders OpenGL3, 0 warnings). |
| `PG-PS1-04` | `2026-12-08` | **Protagonista Refinada no Blender 5.3 MCP (Mãos Bissetores Sem Emenda + 7 Animações NLA + Postura Harries + Compensação Agachada)** | Revisor Independente (`flash`) | `9.6` | APROVADO (`>= 9.0`) | `20/20` testes (`anims=7`, `BS=2`, `aim(P/L)=1.00/1.00`, `walk/run_min_foot_sep=0.13/0.09m`, `protag=1362KB`, mira agachada nivelada + 5 renders OpenGL3, 0 warnings). |
| `PG-PS1-05` | `2026-12-08` | **Controles Project Zomboid + Correção Disparo + Crouch Natural + Harries `0.18m` + Transições Suaves + 3 Mordidas Zumbi ↔ Miriam (`10` Anims NLA, `6` WAVs)** | Revisor Independente (`flash`) | `9.8` | APROVADO (`>= 9.0`) | `20/20` testes (`anims=10`, `BS=2`, `Harries=0.18m`, `crouch=-0.38m`, `mouse_shoot_ok`, `zomboid_facing_ok`, `bite_3x_ok` + 6 renders OpenGL3, 0 warnings/leaks). |
| `PG-PS1-06` | `2026-12-09` | **Mortes Esqueletais Reais (Zumbi `Zombie_Death` + Miriam `Death_Fall` no chão) + Cone de Mira 3D Focável com Tiro Aleatório + HUD & Maleta Tática `6×4` RE4** | Revisor Independente (`flash`) | `9.8` | APROVADO (`>= 9.0`) | `20/20` testes (`miriam_dead_head_y=0.26m`, `zombie_dead_head_y=0.22m`, `aim_cone_ok`, `re4_case.all_ok`, `heal_via_case_ok`, `reload_ok` + 8 renders OpenGL3, 0 warnings/leaks). |
| `PG-PS1-07` | `2026-12-09` | **Retrato de Vida com Sangue Progressivo + 11 Ícones Ilustrados na Maleta RE4 `8×5` + 3 Armas Meshy 3D (Glock, Rifle M4, Escopeta Cano Duplo) + Ragdoll Físico Real no Zumbi** | Revisor Independente (`flash`) | `9.8` | APROVADO (`>= 9.0`) | `20/20` testes (`armas=3/3`, `retratos=4/4`, `icones=11/11`, `halo=0`, `ragdoll=11b(0.10-0.12m)`, `RE4(8×5)=OK` + 8 renders OpenGL3, 0 warnings/leaks). |
