# Passagem — estado atual do projeto

> Atualize no fim de cada entrega. É a primeira coisa que qualquer agente (Claude, Antigravity/Gemini, Codex/ChatGPT, Cursor) lê ao abrir o repositório.

Regras vão até a **12**. Lições vão até a **26**.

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
- **Fase 0 — Preview 3D Low-Poly PS1 / Project Zomboid / RE4 Jogável (`preview/ps1_3d_preview/`, `PG-PS1-06: 9.8/10`):**
  - **Protagonista Miriam 3D refinada ao vivo no Blender 5.3 via MCP** (`tools/rebuild_hands_blender.py` + `tools/optimize_glb_ps1.py --no-sculpt-hands`, **`1.40 MB` / `1430 KB`** em `preview/ps1_3d_preview/assets/models/protagonist.glb`): 24 ossos Mixamo, samplers `NEAREST`, **mãos limpas sem emenda** (anéis bissetores 8 lados, nós embutidos, 2 Shape Keys `GripRight`/`GripLeft` no eixo Z da palma) e **10 animações NLA nativas** (`Idle_Female`, `Walk_Female`, `Run_Female`, `Crouch_Idle` `-38 cm`, `Crouch_Walk`, `Aim_Idle` Harries `0.18 m`, `Shoot_Recoil`, `Reload_Pistol`, `Hit_Bite` e `Death_Fall` deitada 100% rente ao chão `head_y = 0.26 m` sem reiniciar em pé).
  - **Zumbi com morte esqueletal real (`Zombie_Death`) gravada no Blender 5.3 MCP** (`tools/add_zombie_death_blender.py`, **`1871 KB`** em `preview/ps1_3d_preview/assets/models/zombie.glb`): persegue mancando com braços à frente, dá bote e morde 3× (`Normal 3/3` → `Ferida 2/3` → `Crítica 1/3` → `Morta 0/3`, atalho `B`) e ao ser abatido colapsa articulado de joelhos até deitar de bruços no concreto (`head_y = 0.22 m`, zero braços rígidos no ar).
  - **Cone de Mira 3D Focável com Tiro Aleatório (`player_ps1.gd`):** segurando `Botão Dir.`/`Q`, abre um cone 3D (`ImmediateMesh`, `±24° → ±2°`) que fecha progressivamente parada/agachada (muda de âmbar → dourado → vermelho `CRÍT!` `2×`) e abre ao andar, girar rápido ou disparar; cada tiro (`Botão Esq.`/`Espaço`) sorteia ângulo aleatório dentro da abertura atual do cone com traçante 3D visível.
  - **HUD estilo Resident Evil 4 + Maleta Tática `6×4` Interativa (`attache_hud.gd`):** dock inferior direito com monitor ECG vivo colorido por saúde, munição `12 / 24`, barra `FOCO`/`CRÍT!` e botão `[TAB] MALETA`; pressionar `Tab`/`I` pausa o mundo e abre a maleta `6×4` com 7 itens desenhados (`9mm 3×2`, `Lanterna 2×1`, `Munição 9mm 2×1`, `Spray 1×2`, `Erva 1×1`, `Faca 1×3`, `Chave 1×1`), clique para mover/encaixar, `R`/RMB gira `90°` (`ERR-007`), `Esc` cancela restaurando posição (`ERR-009`), cura real de Miriam e consumo real da reserva 9mm ao recarregar.
  - **6 WAVs foley** (`tools/build_ps1_sfx.py`), atalho 2 cliques [`JOGAR_PREVIEW_3D.bat`](../JOGAR_PREVIEW_3D.bat) na raiz + **`8` screenshots reais OpenGL3** em `preview/ps1_3d_preview/screenshots/` **aprovados no `PG-PS1-06` (`9.8/10`)**.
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
