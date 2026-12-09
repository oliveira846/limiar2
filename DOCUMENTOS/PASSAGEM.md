# Passagem — estado atual do projeto

> Atualize no fim de cada entrega. É a primeira coisa que qualquer agente (Claude, Antigravity/Gemini, Codex/ChatGPT, Cursor) lê ao abrir o repositório.

Regras vão até a **12**. Lições vão até a **38**.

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
- **Fase 0 — Preview 3D Low-Poly PS1 / Project Zomboid / Inventário RPG 3D Jogável (`preview/ps1_3d_preview/`, `PG-PS1-18: 9.3/10` + polimentos pós-revisão):**
  - **Protagonista Miriam 3D — Locomoção Fluida da Cintura para Cima, Mãos em Bloco Liso PS1 com Listras Finas & Coldres 3D Reais (`tools/rebuild_hands_blender.py` + `tools/apply_mixamo_mocap_blender.py` + `tools/optimize_glb_ps1.py --no-sculpt-hands`, `1.71 MB` / `1752 KB` em `preview/ps1_3d_preview/assets/models/protagonist.glb`):** 24 ossos Mixamo, samplers `NEAREST`, **bloco oval liso PS1 com listras finas (`3` esquerda / `2` direita)** + 3 *Shape Keys* (`GripRight`, `GripLeft`, `GripForend`), **33 animações NLA autocontidas** (`0` flips, `max=29.2°`) com **locomoção fluida sincronizada à passada real (`get_stride_signal()`):** `Walk_Female` com balanço natural de quadris/tronco (`4.7°` `Spine2`) e braços opostos (`wristBend = 27.8°`), `Run_Female` com inclinação atlética `+10°` e bombeio dinâmico dos braços (`wristBend = 15.9°`), `Idle_Female` respirando viva, `[FOREND FIT] = 0/0` no M4/Escopeta e `+12 cm` folga na coxa agachada; **coldres 3D físicos presos no esqueleto da Miriam** (Escopeta/Rifle na diagonal nas costas em `mixamorig_Spine2`, coldre da Glock no cinto direito e clipe da Lanterna no cinto esquerdo em `mixamorig_Hips`).
  - **Inventário RPG 3D Interativo com Miriam Giratória 360° + Baú de Suprimentos 3D + Upgrades de Espaço (`attache_hud.gd` + `warehouse_builder.gd` + `main.gd`):**
    - **`SupplyChest3D` no depósito** com brilho âmbar e prompt diegético `[E] BAÚ DE SUPRIMENTOS`.
    - **Miriam 3D ao vivo dentro do inventário (`SubViewport` isolado `own_world_3d = true`, custo zero em combate):** o jogador gira Miriam 360° (arrastando na boneca, botões `◀ GIRAR / FRENTE / COSTAS / GIRAR ▶`, teclas `A/D` ou pairando o item arrastado sobre `[COSTAS]`/`[FRENTE]`) e **arrasta e solta itens diretamente no corpo 3D**: **Costas (`1` Arma Grande)**, **Cinto Dir. (`1` Arma Curta)**, **Cinto Esq. (`1` Lanterna)** e **Bolsos (`6` iniciais → `8` com `Pochete Tática +2` → até `10` com upgrades futuros)**, ao lado do **Baú de Suprimentos `6×4` (`24` espaços)**.
    - **Indicação visual imediata ao puxar qualquer item:** `DragGhostCard`, anel alvo pulsante direto no ponto 3D da Miriam, aviso **`↻ VIRE MIRIAM PARA AS COSTAS`** se o encaixe estiver virado e recusa automática de encaixes errados; estado **Desarmada** seguro quando todas as armas ficam no Baú.
  - **3 Armas 3D Reais Geradas no Meshy (`meshy-t2` + `meshy-7` 2K) e Alinhadas no Blender 5.3** (`preview/ps1_3d_preview/assets/models/weapons/`): **Pistola Glock 19** (`516 KB`, cinto), **Rifle M4** (`745 KB`, começa no Baú → costas) e **Escopeta de Cano Duplo** (`689 KB`, começa nas costas), alternáveis pelas teclas **`1`** (arma do cinto) e **`2`** (arma das costas)!
  - **Zumbi com IA de Barulho/Furtividade, Agarrão `[E] AFASTAR`, Devorar Corpo Caído (`Zombie_Eat`) & Ragdoll Físico Real (`zombie_ps1.gd`):** `zombie.glb` (`1894 KB`, 3 animações) + ragdoll físico de `11 RigidBody3D` + `10 ConeTwistJoint3D`.
  - **Cone de Mira 3D Lento, Fixo e Estilizado + Ondas Sonoras 3D + HUD Minimalista Só Rosto + `NoiseWaveMeter` 5 Barras (`player_ps1.gd`, `attache_hud.gd`):** 6 WAVs foley, atalho 2 cliques [`JOGAR_PREVIEW_3D.bat`](../JOGAR_PREVIEW_3D.bat) + **`8` screenshots reais OpenGL3** em `preview/ps1_3d_preview/screenshots/` **aprovados no `PG-PS1-18` (`9.3/10` + 4 polimentos pós-revisão)**.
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
