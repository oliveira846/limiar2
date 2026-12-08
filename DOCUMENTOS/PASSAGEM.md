# Passagem — estado atual do projeto

> Atualize no fim de cada entrega. É a primeira coisa que qualquer agente (Claude, Antigravity/Gemini, Codex/ChatGPT, Cursor) lê ao abrir o repositório.

Regras vão até a **12**. Lições vão até a **18**.

## O que é o jogo
- **Nome:** Limiar 2 (título de trabalho — abordagem *art-first & mechanics-first*, sem história fechada ainda)
- **Gênero:** Survival Horror Isométrico 2D (Hi-Bit Pixel Art)
- **Referências:** Eastward (acabamento pixel art e peso) × Enigma do Medo (escuridão densa, lanterna e investigação) × Resident Evil (escassez, portas trancadas e inventário em grade `6×4`) × The Last of Us (mira cadenciada e peso) × Signalis (pontos de luz cirúrgicos e estética industrial fria)
- **Plataformas-alvo:** Web Single-Threaded (GitHub Pages), PC (Windows/Linux) e Mobile (Touch UI opcional)
- **Tecnologia:** Godot `4.4.1-stable` (GDScript puro, renderer `gl_compatibility`, viewport `640×360` *full-bleed* próximo, tiles isométricos Hi-Bit `96×48`, protagonista `96×96`, filtro `Nearest`, Normal Maps 2.5D)

## Pronto
- **Recomeço limpo do zero (V2):** código/protótipo antigo arquivado com segurança na tag Git `archive/legacy-v1`; pasta `src/` removida na `main` até fecharmos 100% a direção de arte.
- **Vídeos brutos da protagonista organizados em `raw_videos/`:**
  - `raw_videos/Woman_walking_in_place_56a602ec_1080p.mp4` (caminhada frente 3/4 SE, Chroma Blue `#0044FF`)
  - `raw_videos/Redheaded_survivor_walking_in_place_6c207c36_1080p.mp4` (caminhada costas 3/4 NE, Chroma Blue `#0044FF`)
- **Fase 0 — Bíblia de Arte V2.2 Artesanal Hi-Bit Nítido (`preview/`):**
  - Protagonista ruiva Hi-Bit **`96×96`** (`86 px` útil, **`24/24` cores** Aseprite, **`0.40%` órfãos**, pivô `(48, 91)`, passos `[1, 5]`, Normal Map 2.5D unitário): óculos vintage de latão dourados com lentes azul-gelo, rosto/olhos 3/4 expressivos (zero verde no rosto), botas marrons de combate, jaqueta/mochila/sacos de dormir limpos sem manchas azuis, `idle_front` segurando lanterna tática acesa e `aim_front`/`aim_back` em postura real de mira com pistola+lanterna (`preview/assets/sprites/player_iso.*`).
  - Cenário Depósito Industrial Abandonado em **enquadramento próximo *full-bleed*** (`50` PNGs: `23` pares Difuso+Normal Map `*_n.png` em tiles **`96×48`** e paredes **`96×144`** + `4` camadas emissivas: luar frio na janela NW, LED vermelho no disjuntor, trava âmbar da porta NE e luminária de bancada) com origem do feixe da lanterna 2.5D alinhada diretamente à lente na mão da protagonista em `preview/assets/tiles/` e `preview/assets/props/`.
  - Estúdio interativo autocontido `640×360` (`preview/art_bible_preview.html`, `649 KB`) com lanterna 2.5D nítida ao vivo + especificação em `preview/art_bible_spec.md` (**aprovado no `PG-V2-03`: `9.8/10`**).
- **Kit de Workflow multi-IA instalado e preenchido:** `AGENTS.md`, `CLAUDE.md`, `.agents/skills/workflow-jogo/SKILL.md`, `.claude/agents/{arte,programacao,balanceamento,revisao}.md`, `.claude/skills/designer/SKILL.md`, `DOCUMENTOS/*` e `testes/rodar_testes.py` (**`17/17` passando**, incluindo teste anti-regressão `ERR-018`).
- **CI Web (`deploy-web.yml`):** ajustado para disparar apenas quando `src/` mudar (evita falha enquanto `src/` não existe na Fase 0).

## Em andamento
- **Aguardando avaliação visual do criador sobre a Protagonista V2.2 Artesanal** no comparativo Antes × Depois e no estúdio `preview/art_bible_preview.html` para fechar 100% a Fase 0 e liberar a criação de `src/` (Fase 1).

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
- Abrir o estúdio interativo de direção de arte (Windows PowerShell, sem precisar do Godot):
  ```powershell
  Start-Process "$PWD\preview\art_bible_preview.html"
  ```
- Quando `src/` existir na Fase 1 (Windows PowerShell):
  ```powershell
  & "C:\Users\deoli\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.4.1-stable_win64.exe" --path "$PWD\src"
  ```
