# Passagem — estado atual do projeto

> Atualize no fim de cada entrega. É a primeira coisa que qualquer agente (Claude, Antigravity/Gemini, Codex/ChatGPT, Cursor) lê ao abrir o repositório.

Regras vão até a **12**. Lições vão até a **31**.

## O que é o jogo
- **Nome:** Limiar 2 (título de trabalho — abordagem *art-first & mechanics-first*, sem história fechada ainda)
- **Gênero:** Survival Horror Isométrico 2D (Hi-Bit HD Pixel Art)
- **Referências:** Eastward (acabamento pixel art e peso) × Enigma do Medo (escuridão densa, lanterna e investigação) × Resident Evil (escassez, portas trancadas e inventário em grade `6×4`) × The Last of Us (mira cadenciada e peso) × Signalis (pontos de luz cirúrgicos e estética industrial fria)
- **Plataformas-alvo:** Web Single-Threaded (GitHub Pages), PC (Windows/Linux) e Mobile (Touch UI opcional)
- **Tecnologia:** Godot `4.4.1-stable` (GDScript puro, renderer `gl_compatibility`, viewport `960×540` *full-bleed* próximo, tiles isométricos Hi-Bit HD `144×72`, paredes `144×216`, protagonista `160×160` com `142 px` úteis e paleta fixa `64` cores, filtro `Nearest`, Normal Maps 2.5D)

## Pronto
- **Recomeço limpo do zero (V2/V3):** código/protótipo antigo arquivado com segurança na tag Git `archive/legacy-v1`; pasta `src/` removida na `main` até fecharmos 100% a direção de arte.
- **Vídeos brutos da protagonista organizados em `raw_videos/`:**
  - `raw_videos/Woman_walking_in_place_56a602ec_1080p.mp4` (caminhada frente 3/4 SE, Chroma Blue `#0044FF`)
  - `raw_videos/Redheaded_survivor_walking_in_place_6c207c36_1080p.mp4` (caminhada costas 3/4 NE, Chroma Blue `#0044FF`)
- **Fase 0 — Bíblia de Arte V3 Hi-Bit HD (`960×540`, `preview/`):**
  - Protagonista ruiva Hi-Bit HD **`160×160`** (`142 px` úteis, **`62/64` cores globais fixas** com `16` âncoras pele/cachecol/olhos/contorno + `48` `MEDIANCUT`, **`0.03%` órfãos**, `0` halo azul, `0` `#000000`, pivô `(80, 155)`, passos `[1, 5]`, Normal Map 2.5D unitário) preservando 100% do rosto, óculos, mechas, mochila e botas reais dos vídeos 1080p (`preview/assets/sprites/player_iso.*`); *slots* prontos em `raw_videos/` para vídeos dedicados futuros (`idle_*`, `aim_*`, `run_*`, `crouch_*`, `melee_*`).
  - Cenário Depósito Industrial Abandonado nativo **`960×540` *full-bleed*** (`50` PNGs: `23` pares Difuso+Normal Map `*_n.png` em tiles **`144×72`**, paredes **`144×216`** e props `1.5×` sem mixels + `4` camadas emissivas: luar frio na janela NW, LED vermelho no disjuntor, trava âmbar da porta NE e luminária de bancada) em `preview/assets/tiles/` e `preview/assets/props/`.
  - Estúdio interativo autocontido `960×540` (`preview/art_bible_preview.html`) com lanterna 2.5D nítida ao vivo + especificação em `preview/art_bible_spec.md` (**aprovado no `PG-V3-01`: `9.8/10`**).
- **Fase 0 — Preview 3D Low-Poly PS1 / Project Zomboid / RE4 Jogável (`preview/ps1_3d_preview/`, `PG-PS1-11: 9.7/10`):**
  - **Protagonista Miriam 3D com Mocap Real dos 3 Packs Mixamo — Braços & Transições 100% Estabilizados (`tools/apply_mixamo_mocap_blender.py` + `tools/optimize_glb_ps1.py --no-sculpt-hands`, `1.68 MB` / `1725.7 KB` em `preview/ps1_3d_preview/assets/models/protagonist.glb`):** 24 ossos Mixamo, samplers `NEAREST`, mãos limpas sem emenda (`GripRight`/`GripLeft`) e **33 animações NLA autocontidas** (27 de mocap real de `Pro_Rifle_Pack`, `Pistol_Handgun_Locomotion_Pack` e `Female_Locomotion_Pack` com solver IK ortonormal `-pole` sem singularidade e continuidade estrita de hemisfério de quaternions + 3 ações de combate alinhadas sobre base Mixamo + 3 agarrão/mordida) — cobrindo TODOS os estados sem overlay cruzado quebrado nem *double-blending* (`Idle/Walk/Run_Female` com `walkYaw=0.6°`, `Crouch_Idle/Walk` sem rifle fantasma, `Aim_Idle/Pistol_Walk/Aim_Turn_L/R/Crouch_Pistol_Aim/Walk/Crouch_Turn_L/R`, `LongGun_Idle/Walk/Run/Aim/Aim_Walk/Turn_L/R` e `Crouch_LongGun_Idle/Walk/Aim/Aim_Walk/Turn_L/R` com coronha na frente do ombro + palma esquerda supinada `+0.86`, `Shoot_Recoil`/`LongGun_Recoil`/`Reload_Pistol` com `0°` snap, `Death_Fall` `0.266 m`, `Grab_Struggle` e `Shove_Push`; auditado em runtime com **`0` flips de hemisfério**, `max=28.7°` e stress 420f em 60 FPS).
  - **3 Armas 3D Reais Geradas no Meshy (`meshy-t2` + `meshy-7` 2K) e Alinhadas no Blender 5.3** (`tools/prepare_meshy_weapons_blender.py`, em `preview/ps1_3d_preview/assets/models/weapons/`): **Pistola Glock 19** (`glock.glb` `516 KB`, 9mm pente `12`), **Rifle M4** (`rifle.glb` `745 KB`, 5.56 pente `20`, cadência rápida e dano `2×/3×`) e **Escopeta de Cano Duplo** (`shotgun.glb` `689 KB`, 12ga `2` cartuchos, **5 balins simultâneos** + blast ragdoll `2.65×`), trocáveis pelas teclas **`1`/`2`/`3`** ou pela Maleta RE4!
  - **Agarrão do Zumbi com Empurrão `[E] AFASTAR` + Ragdoll Físico Real (`zombie_ps1.gd`):** ao alcançar Miriam (ou via atalho `B`), o zumbi (`zombie.glb` `1871 KB`) **segura Miriam envolvendo seus ombros e drena vida periodicamente** enquanto Miriam resiste (`Grab_Struggle`); o jogador aperta **`E` (ou `Espaço`)** para encher o anel diegético **`[E] AFASTAR`** e empurrar o zumbi (`Shove_Push` + knockback `4.4` e stun). Ao ser abatido, o zumbi ativa **ragdoll físico real de `11 RigidBody3D` em escala `1:1 m` + `10 ConeTwistJoint3D`** (`head_y = 0.08–0.12 m`).
  - **Cone de Mira 3D Lento, Fixo e Estilizado (`player_ps1.gd`):** ancora fixamente à frente do corpo (`_cone_smooth_dir` sem tremor de mão/recuo) como leque truncado discreto fumaça-areia (`near_r = 0.55 m`) com arco interno pontilhado a `58%` e linha central carmesim acima de `65%`; fecha **lentamente** (`~3 s` em pé, `focus_stand = 0.25–0.30/s`) refletindo que Miriam é investigadora civil, com disparo aleatório na abertura + traçante(s) 3D.
  - **HUD Ultra-Clean Minimalista + Rosto Puro de Vida + Maleta RE4 `8×5` (`attache_hud.gd`):** tela limpa sem painel debug nem barra de rodapé (ajuda opcional na tecla **`H`**); canto inferior esquerdo exibe **APENAS o rosto quadrado da Miriam** (sem texto nem barras — o sangue progressivo nas 4 texturas comunica a vida sozinho + shake de mordida); canto inferior direito exibe cápsula translúcida compacta (mini ícone da arma + `12 / 24` + `TAB` + linha ultrafina de foco `3 px` visível só ao mirar); Maleta `8×5` (`Tab`/`I`) com **11 ícones transparentes (`0` halo magenta)**, girar `90°` (`R`/RMB), `Esc` restaura, equipar armas e curar.
  - **6 WAVs foley** (`tools/build_ps1_sfx.py`), atalho 2 cliques [`JOGAR_PREVIEW_3D.bat`](../JOGAR_PREVIEW_3D.bat) na raiz + **`8` screenshots reais OpenGL3** em `preview/ps1_3d_preview/screenshots/` **aprovados no `PG-PS1-11` (`9.7/10`)**.
- **Kit de Workflow multi-IA instalado e preenchido:** `AGENTS.md`, `CLAUDE.md`, `.agents/skills/workflow-jogo/SKILL.md`, `.claude/agents/{arte,programacao,balanceamento,revisao}.md`, `.claude/skills/designer/SKILL.md`, `DOCUMENTOS/*` e `testes/rodar_testes.py` (**`20/20` passando**, incluindo `--headless --self-check` do preview 3D PS1 com checagem de ossos Mixamo, separação de braços e encaixe de pistola/lanterna).
- **CI Web (`deploy-web.yml`):** ajustado para disparar apenas quando `src/` mudar (evita falha enquanto `src/` não existe na Fase 0).

## Em andamento
- **Aguardando decisão visual do criador após testar o Preview 3D PS1 / Signalis (`preview/ps1_3d_preview/`)** (comparando com a alternativa 2D Hi-Bit HD em `preview/art_bible_preview.html`) para fechar oficialmente o estilo de arte da Fase 0 e liberar a criação de `src/` (Fase 1).

## Próximos passos (ordem combinada com o usuário)
1. **Fechar 100% a arte (Fase 0):** aplicar quaisquer ajustes visuais que o criador pedir em `preview/` até aprovação total.
2. **Fase 1 — Fundação jogável enxuta (`src/`):** criar `src/` limpo em Godot `4.4.1-stable` só com 1 sala do depósito + iluminação 2.5D + câmera elástica *Eastward* + protagonista andando suave com peso, *corner nudging* e passos `[1, 5]` (validando eixo Y dos Normal Maps em `gl_compatibility`).
3. **Fase 2 — Tensão, Combate & Inimigo:** mira cadenciada (*aim focus* + crítico), faca de emergência, furtividade/agachar e Zumbi Stalker em pixel art com `NavigationAgent2D` + *wall-sliding*.
4. **Fase 3 — Inventário `6×4`, Scavenging, Áudio Foley & 1º Puzzle:** grade tática `6×4` estilo RE4, vasculhar prateleiras/caixas, substituir sons por foley real (`DOCUMENTOS/prompts/PROMPTS_SONS.md`) e puzzle de inspeção da porta metálica.

## Como testar
- Testes automáticos do projeto:
  ```bash
  python3 testes/rodar_testes.py
  ```
- Abrir o **Preview 3D PS1 / Signalis jogável** no Godot `4.4.1` (Windows PowerShell):
  ```powershell
  & "C:\Users\deoli\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.4.1-stable_win64.exe" --path "$PWD\preview\ps1_3d_preview"
  ```
- Abrir o estúdio interativo 2D Hi-Bit HD (Windows PowerShell, sem precisar do Godot):
  ```powershell
  Start-Process "$PWD\preview\art_bible_preview.html"
  ```
- Quando `src/` existir na Fase 1 (Windows PowerShell):
  ```powershell
  & "C:\Users\deoli\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.4.1-stable_win64.exe" --path "$PWD\src"
  ```
