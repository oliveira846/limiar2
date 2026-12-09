# Passagem — estado atual do projeto

> Atualize no fim de cada entrega. É a primeira coisa que qualquer agente (Claude, Antigravity/Gemini, Codex/ChatGPT, Cursor) lê ao abrir o repositório.

Regras vão até a **12**. Lições vão até a **41**.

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
- **Fase 0 — Preview 3D Low-Poly PS1 / Project Zomboid / Inventário RPG 3D, Faca & Editor Visual 3D (`preview/ps1_3d_preview/`, `PG-PS1-21: 9.8/10`):**
  - **Editor Visual 3D da Personagem ([`EDITAR_PERSONAGEM.bat`](../EDITAR_PERSONAGEM.bat) + `scenes/character_editor.tscn` / `scripts/character_editor.gd` + `assets/data/character_overrides.json`):** ferramenta local 2 cliques no Godot `4.4.1` em pt-BR para o criador ajustar ao vivo sem gastar créditos: **3 abas** (`1. Poses & Braços` com 38 animações, 10 ossos em espaço do corpo e cópia em 1 clique; `2. Armas & Coldres` em cm/graus; `3. Movimento` anti-gelo), **6 câmeras** (incl. `3/4 do Jogo`), órbita 360°/zoom/pan, timeline, modo **`Testar WASD / Correr Aqui`** no piso quadriculado `14×14 m`, botão `SALVAR NO JOGO` e **`F5`** para recarregar ao vivo dentro do jogo!
  - **Física de Locomoção Anti-Gelo (`player_ps1.gd`):** rotação do corpo antes da velocidade + tração direcional anti-gelo (`turn_traction = 34.0`, `decel = 24.0`, `turn_speed = 16.5`, `accel = 15.0`) eliminando patinação ao inverter direção (`WASD`) + velocidade da animação casada à passada (`0.42..1.25`) + cotovelos naturalmente recolhidos em `Idle_Female`, `Walk_Female` e `Run_Female` via `character_overrides.json`.
  - **Protagonista Miriam 3D — Auditoria Completa, Braço Agachado Natural, Faca Agachada & 4 Coldres/Bainha Rentes (`1.78 MB` / `1822.7 KB` em `preview/ps1_3d_preview/assets/models/protagonist.glb`):** 24 ossos Mixamo, samplers `NEAREST`, bloco oval liso PS1 com listras finas (`3` esquerda / `2` direita) + 3 *Shape Keys* corretamente condicionados, **38 animações NLA autocontidas** (`0` flips, `max=29.2°`, incluindo `Crouch_Idle`/`Crouch_Walk` com cotovelo esquerdo naturalmente baixo `el_dz = -18.3/-17.4 cm` e `wristBend = 17.5°/17.1°`, `Knife_Idle`/`Slash_1`/`Slash_2` relaxadas e **`Crouch_Knife_Idle`/`Crouch_Knife_Slash`** mantendo Miriam agachada), locomoção fluida sincronizada à passada real (`get_stride_signal()`), cadáver limpo na morte (`Death_Fall` sem pistola, lanterna nem `SpotLight3D` acesos) e **4 suportes 3D físicos rentes ao corpo** (Arma Grande nas costas, Glock no cinto direito, Lanterna no cinto esquerdo e **Bainha curva rente ao cinto lombar traseiro**).
  - **Câmera Zoom 3 Níveis (`Scroll`/`Z`/`F4`) com Spring-Arm 3D + Abertura do Baú Sem Glitch (`main.gd`, `attache_hud.gd`):** alternância suave entre `3/4 Zomboid`, `Média` e `Close-up` com Spring-Arm 3D de 4 raios (`_resolve_camera_collision`, `mask = 1`, `hit_from_inside = true`) impedindo a câmera de atravessar caixotes perto do Baú; ao abrir o Baú/Inventário 3D, pausa o `World3DViewport` (`UPDATE_DISABLED`, eliminando conflito de FBO no OpenGL3 `gl_compatibility`), cancela ações transitórias (`cancel_transient_actions()`), oculta ajuda/toasts (`clear_notice()`), usa fade limpo responsivo sem `scale` overshoot e debounce no `preview_vp.size`.
  - **Colisão Anti-Caixa nos Tiros + Cone de Mira Recortado (`player_ps1.gd`, `warehouse_builder.gd`):** raycast de 2 estágios partindo sempre de dentro da cápsula (`chest_origin`, `y = 0.78 m` agachada / `1.02 m` em pé) com `hit_from_inside = true` + caixotes de cobertura sólida (`1.06–1.14 m`) e recorte em tempo real do cone de mira contra obstáculos (`mask = 1`) — **zero tiros ou facadas atravessando caixas** (retículo oculto ao usar faca).
  - **Mecânica Completa de Faca de Combate (`player_ps1.gd`, `attache_hud.gd`, `main.gd`):** **4 armas 3D reais geradas no Meshy** (`glock.glb` `516 KB`, `rifle.glb` `745 KB`, `shotgun.glb` `689 KB` e **`knife.glb` `230 KB`**); tecla **`3`** saca a faca (`∞ LÂMINA`, cortes silenciosos em pé ou agachada `1.6 m` com arco metálico prateado), tecla **`V`/`X`/botão lateral do mouse** executa **golpe rápido de faca** mesmo segurando arma de fogo ou **contra-ataque forte** durante o agarrão do zumbi!
  - **Inventário RPG 3D Interativo com Miriam Giratória 360° (arrastar ou Scroll) + Baú de Suprimentos 3D (`6×4 = 24`) + Upgrades (`6→8→10`):** `SupplyChest3D` com `[E] BAÚ DE SUPRIMENTOS` (com fallback visível mesmo em Close-up), `SubViewport` isolado (`own_world_3d = true`) com os **4 slots corporais 3D clicáveis/arrastáveis** (**`COSTAS`**, **`CINTO DIR.`**, **`CINTO ESQ.`** e **`BAINHA`**), anéis pulsantes, aviso para girar e `Pochete +2` funcional.
  - **Zumbi com IA de Barulho/Furtividade, Agarrão `[E]`/`[V]`, `Zombie_Eat` & Ragdoll Físico (`11 RigidBody3D`) + `8` WAVs foley**, atalho [`JOGAR_PREVIEW_3D.bat`](../JOGAR_PREVIEW_3D.bat) + **`8` screenshots reais OpenGL3** **aprovados no `PG-PS1-20` (`9.6/10`)**.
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
