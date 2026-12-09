# Passagem — estado atual do projeto

> Atualize no fim de cada entrega. É a primeira coisa que qualquer agente (Claude, Antigravity/Gemini, Codex/ChatGPT, Cursor) lê ao abrir o repositório.

Regras vão até a **12**. Lições vão até a **37**.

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
- **Fase 0 — Preview 3D Low-Poly PS1 / Project Zomboid / RE4 Jogável (`preview/ps1_3d_preview/`, `PG-PS1-17: 9.9/10`):**
  - **Protagonista Miriam 3D — Mãos em Bloco Liso PS1/Signalis com Listras Finas, Coladas no M4/Escopeta, Pulso Reto na Lanterna & Pistola Pronta Sempre na Mão (`tools/rebuild_hands_blender.py` + `tools/apply_mixamo_mocap_blender.py` + `tools/optimize_glb_ps1.py --no-sculpt-hands`, `1.69 MB` / `1731 KB` em `preview/ps1_3d_preview/assets/models/protagonist.glb` + `raw_models/miriam_editable.blend` com `Weapon_Refs`):** 24 ossos Mixamo, samplers `NEAREST`, **bloco oval liso estilizado PS1/Signalis (`8935` verts, sem tubos 3D saltados) com 3 listras finas limpas na esquerda e 2 na direita abaixo do indicador (`~1.8 mm`, `0.72×` da pele via `and`)** + 3 *Shape Keys* (`GripRight`, `GripLeft`, **`GripForend`** U `84°`) e **33 animações NLA autocontidas** (`0` flips, `max=22.5°`): **palma colada rente sob o guarda-mão do M4 e a telha da Escopeta (`[FOREND FIT] shotgun=0, rifle=0`, `longgun_forend_palm_err_m = 0.0`, `rh→lh = 0.40 m`, `palmZ = +0.96`)**, **pulso esquerdo reto em todos os 13 clipes de lanterna — mirando pistola, parada, andando e agachada (`wristBend = 19.2°–32.9°`, lanterna fora da coxa estilo Foto 4)**, **Glock 19 sempre visível em prontidão tática na mão direita quando equipada** e **zero clipping na coxa ao agachar** (`+9.5 cm`).
  - **3 Armas 3D Reais Geradas no Meshy (`meshy-t2` + `meshy-7` 2K) e Alinhadas no Blender 5.3** (`tools/prepare_meshy_weapons_blender.py`, em `preview/ps1_3d_preview/assets/models/weapons/`): **Pistola Glock 19** (`glock.glb` `516 KB`, 9mm pente `12`), **Rifle M4** (`rifle.glb` `745 KB`, 5.56 pente `20`, cadência rápida e dano `2×/3×`) e **Escopeta de Cano Duplo** (`shotgun.glb` `689 KB`, 12ga `2` cartuchos, **5 balins simultâneos** + blast ragdoll `2.65×`), trocáveis pelas teclas **`1`/`2`/`3`** ou pela Maleta RE4!
  - **Zumbi com IA de Barulho/Furtividade, Agarrão `[E] AFASTAR`, Devorar Corpo Caído (`Zombie_Eat`) & Ragdoll Físico Real (`zombie_ps1.gd`):** `zombie.glb` (`1894 KB`) com 3 animações (`Walking`, `Zombie_Death` e **`Zombie_Eat`** em loop); patrulha o depósito (`PATRULHA → INVESTIGAR → CAÇANDO`) reagindo a ondas sonoras 3D dos passos da Miriam (`agachada 1.35 m` < `andando 4.2 m` < `correndo 8.6 m` < `disparos 14–21 m`) e visão reduzida no escuro/agachada; ao alcançar Miriam, agarra e drena vida até o empurrão `[E] AFASTAR`; **quando Miriam cai morta, o zumbi caminha até o torso caído dela, ajoelha e devora o corpo em loop (`Zombie_Eat`) com sangue e som de mordida** (com banner de morte no topo para manter o centro livre); ao ser abatido, ativa **ragdoll físico real de `11 RigidBody3D` + `10 ConeTwistJoint3D`**.
  - **Cone de Mira 3D Lento, Fixo e Estilizado + Ondas Sonoras 3D (`player_ps1.gd`):** cone ancora fixamente à frente do corpo (`_cone_smooth_dir`), fecha lentamente (`~3 s` em pé) e dispara aleatório na abertura; ações ruidosas emitem anéis acústicos 3D expansivos no piso que alertam o zumbi.
  - **HUD Ultra-Clean Minimalista + Rosto Puro + Medidor de Ruído 5 Barras + Maleta RE4 `8×5` (`attache_hud.gd`):** canto inferior esquerdo exibe **rosto quadrado de vida** + **`NoiseWaveMeter` discreto de 5 barras** (sem texto, muda de cor com ruído/alerta do zumbi); canto inferior direito exibe cápsula compacta (`arma + 12/24 + TAB + foco 3 px`); Maleta `8×5` (`Tab`/`I`) com **11 ícones transparentes (`0` halo)**.
  - **6 WAVs foley** (`tools/build_ps1_sfx.py`), atalho 2 cliques [`JOGAR_PREVIEW_3D.bat`](../JOGAR_PREVIEW_3D.bat) na raiz + **`8` screenshots reais OpenGL3** em `preview/ps1_3d_preview/screenshots/` **aprovados no `PG-PS1-17` (`9.9/10` em recortes 1:1 rigorosos)**.
  - **Preview Artístico do Novo Inventário RPG + Baú pronto para aprovação do criador:** tela dividida `EQUIPAMENTO — MIRIAM` (**`1` Arma Grande nas Costas**, **`1` Arma Curta + `1` Lanterna no Cinto** com exibição 3D no corpo estilo TLOU, e **`6` Bolsos de Itens**) ao lado do **`BAÚ DE SUPRIMENTOS` (`24` slots)** antes de programarmos o novo inventário e o baú 3D no depósito.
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
