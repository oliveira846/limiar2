# Passagem — estado atual do projeto

> Atualize no fim de cada entrega. É a primeira coisa que qualquer agente (Claude, Antigravity/Gemini, Codex/ChatGPT, Cursor) lê ao abrir o repositório.

Regras vão até a **12**. Lições vão até a **39**.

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
- **Fase 0 — Preview 3D Low-Poly PS1 / Project Zomboid / Inventário RPG 3D & Faca Jogável (`preview/ps1_3d_preview/`, `PG-PS1-19: 9.8/10` + polimentos pós-revisão):**
  - **Protagonista Miriam 3D — Locomoção Fluida, Mãos em Bloco Liso PS1 com Listras Finas, Animações de Faca & 4 Coldres/Bainha 3D Reais (`1.75 MB` / `1790 KB` em `preview/ps1_3d_preview/assets/models/protagonist.glb`):** 24 ossos Mixamo, samplers `NEAREST`, bloco oval liso PS1 com listras finas (`3` esquerda / `2` direita) + 3 *Shape Keys*, **36 animações NLA autocontidas** (`0` flips, `max=29.2°`, incluindo **`Knife_Idle`**, **`Knife_Slash_1`** e **`Knife_Slash_2`**), locomoção fluida sincronizada à passada real (`get_stride_signal()`) e **4 suportes 3D físicos no corpo** (Arma Grande na diagonal das costas em `Spine2`, Glock no cinto direito, Lanterna no cinto esquerdo e **Bainha horizontal de couro + Faca de Combate 3D** no cinto traseiro em `Hips`).
  - **Colisão Anti-Caixa nos Tiros + Cone de Mira Recortado (`player_ps1.gd`, `warehouse_builder.gd`):** raycast de 2 estágios partindo sempre de dentro da cápsula (`chest_origin`, `y = 0.78 m` agachada / `1.02 m` em pé) com `hit_from_inside = true` + caixotes de cobertura sólida (`1.06–1.14 m`) e recorte em tempo real do cone de mira contra obstáculos (`mask = 1`) — **zero tiros ou facadas atravessando caixas**.
  - **Mecânica Completa de Faca de Combate (`player_ps1.gd`, `attache_hud.gd`, `main.gd`):** **4 armas 3D reais geradas no Meshy** (`glock.glb` `516 KB`, `rifle.glb` `745 KB`, `shotgun.glb` `689 KB` e **`knife.glb` `230 KB`**); tecla **`3`** saca a faca (`∞ LÂMINA`, cortes silenciosos em combo `1.6 m` com arco metálico prateado e sem munição), tecla **`V`/`X`/botão lateral do mouse** executa **golpe rápido de faca** mesmo segurando arma de fogo (puxa faca, corta e retorna automaticamente à arma) ou **contra-ataque forte** durante o agarrão do zumbi!
  - **Inventário RPG 3D Interativo com Miriam Giratória 360° + Baú de Suprimentos 3D (`6×4 = 24`) + Upgrades (`6→8→10`):** `SupplyChest3D` com `[E] BAÚ DE SUPRIMENTOS`, `SubViewport` isolado (`own_world_3d = true`) com os **4 slots corporais 3D** (**`COSTAS`**, **`CINTO DIR.`**, **`CINTO ESQ.`** e **`BAINHA`**), arrastar-e-soltar com anéis pulsantes, aviso para girar e `Pochete +2` funcional.
  - **Zumbi com IA de Barulho/Furtividade, Agarrão `[E]`/`[V]`, `Zombie_Eat` & Ragdoll Físico (`11 RigidBody3D`) + `8` WAVs foley** (incluindo `knife_slash.wav` e `knife_hit.wav`), atalho [`JOGAR_PREVIEW_3D.bat`](../JOGAR_PREVIEW_3D.bat) + **`8` screenshots reais OpenGL3** **aprovados no `PG-PS1-19` (`9.8/10`)**.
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
