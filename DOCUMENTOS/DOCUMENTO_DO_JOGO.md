# Documento do jogo — Limiar 2

> **Regra de ouro:** só entra como **Aprovado** o que o usuário confirmou explicitamente. Tudo o que ainda não foi fechado fica claramente marcado como **Em discussão**.

---

## Visão geral
- **Aprovado:** *Survival horror* isométrico 2D em **Hi-Bit HD Pixel Art** (`960×540` *full-bleed* próximo, tiles `144×72`, paredes `144×216`, protagonista `160×160` com `142 px` úteis e paleta fixa `64` cores), construído com abordagem **Arte Primeiro → Mecânicas Depois** (fechar 100% o visual e depois construir gameplay passo a passo em Godot `4.4.1-stable` para Web, PC e Mobile).
- **Aprovado — 5 Pilares de Referência:**
  - **Eastward:** qualidade artesanal da pixel art, expressividade da protagonista, peso de movimentação e contraste quente × frio.
  - **Enigma do Medo:** escuridão densa, exploração tática guiada pelo cone da lanterna e investigação.
  - **Resident Evil:** escassez real de munição, portas trancadas, gerenciamento espacial em inventário de grade e tensão constante.
  - **The Last of Us:** peso corporal, mira cadenciada que recompensa calma sob pressão e impacto físico.
  - **Signalis:** estética industrial opressiva, pontos de luz raros cirúrgicos e puzzles densos em close-up.

## História
- **Em discussão:** intencionalmente em aberto. O criador decidiu validar primeiro direção de arte, atmosfera e mecânicas centrais antes de escrever lore, nomes de cidade ou enredo.

## Personagens jogáveis
- **Aprovado — Protagonista (sem nome definitivo ainda):**
  - Jovem sobrevivente ruiva com cabelo preso em rabo de cavalo alto, óculos/goggles vintage amarelos de latão na testa, cachecol mostarda de tricô, jaqueta militar verde-oliva, mochila grande de lona marrom com saco de dormir verde enrolado, calça cargo grafite escura e botas marrons de combate.
  - **Pipeline aprovado:** vídeos 1080p gerados no Google Flow com fundo **Chroma Blue (`#0044FF`)** e câmera travada 30° isométrico (guardados em `raw_videos/`), convertidos por `tools/extract_flow_walk.py` em spritesheet Hi-Bit HD **`160×160`** (`142 px` úteis, paleta híbrida global fixa de `64` cores + Normal Map 2.5D, pivô fixo `(80, 155)`, `0` halo azul — preservando 100% do rosto, óculos, mechas, mochila e botas do original).
- **Em discussão:** vídeos dedicados futuros no Google Flow para `idle`, `aim`, `run`, `crouch` e `melee` (faca).

## Inimigos e chefes
- **Em discussão (planejado para Fase 2):**
  - **Zumbi Stalker** em pixel art Hi-Bit `96×96` (paleta harmonizada ao depósito + Normal Map 2.5D), patrulhando e reagindo a ruído de passos/tiros, usando `NavigationAgent2D` + fallback de *wall-sliding* para nunca travar em quinas.
  - Demais variantes de inimigos e chefes: ainda não definidos.

## Fases e mundo
- **Aprovado — 1º Cenário (Diorama de Referência — Fase 0):**
  - **Depósito / Galpão Industrial Abandonado (enquadramento próximo *full-bleed*, tiles `96×48`, paredes `96×144`):** piso em lajes de concreto rachadas com poças úmidas, ralo e mancha de óleo; paredes verde-sálvia descascando com tijolos expostos e canos enferrujados; estantes metálicas com latas rotuladas e caixas; caixotes de madeira com trava em X; pilar de concreto com vergalhões expostos em 1º plano; armário metálico; tambores de óleo; porta metálica pesada trancada com cadeado.
- **Aprovado — Clima de Iluminação:**
  - **Escuridão densa nítida** azul-índigo/ardósia (`#070b14`) + **cone marcado de lanterna quente** direcional + **pontos de luz raros** (luar frio pálido na janela gradeada NW, LED vermelho pulsante no disjuntor, luminária de bancada âmbar de baixo alcance e LED discreto na trava da porta).
- **Em discussão:** aprovação final da versão Hi-Bit V2.1 em `preview/art_bible_preview.html` antes de criar `src/`; salas seguintes além do depósito.

## Sistemas (combate, progressão, economia)
- **Aprovados como mecânicas-alvo (serão implementados 1 fase por vez após aprovação da arte):**
  1. **Movimentação *Eastward* (Fase 1):** aceleração/frenagem suaves, compensação isométrica (`0.72` no Y), *corner nudging* (`±6 px`), passos sincronizados aos frames `[1, 5]` gerando poeira, som e raio de ruído, oclusão suave ao passar atrás de props altos e sombra projetada no chão.
  2. **Câmera Elástica (Fase 1):** seguimento exponencial suave, *look-ahead* direcional (andando vs. mirando) e *screen shake* amortecido.
  3. **Combate com Escassez & Mira Cadenciada (Fase 2):** munição escassa com recarga temporizada, retícula convergente até foco crítico (`2×` dano), **faca de emergência** sempre disponível (zero *soft-lock*) e agachar/furtividade.
  4. **Inventário em Grade `6×4` & Scavenging (Fase 3):** estilo Resident Evil 4 (itens multi-célula `W×H`, rotação `R`, arrastar/soltar, usar, combinar, examinar) + vasculhar prateleiras/caixas/armários.
  5. **1º Puzzle em Close-up (Fase 3):** inspeção de detalhe para destrancar a porta metálica do depósito (inspeção sempre em pé).
- **Em discussão:** balanceamento exato de dano/munição, design detalhado do 1º puzzle de close-up e sistema de salvamento.

## Decisões registradas
| Data | Decisão aprovada pelo criador |
|---|---|
| `2026-12-08` | Recomeçar 100% do zero absoluto na `main` (arquivando a versão anterior em `archive/legacy-v1`). |
| `2026-12-08` | Fechar **100% a arte primeiro** (protagonista + tileset + iluminação em preview visual) antes de escrever código em `src/`. |
| `2026-12-08` | Manter a mesma protagonista ruiva com os 2 vídeos `.mp4` do Google Flow guardados em `raw_videos/`. |
| `2026-12-08` | 1º cenário = **Depósito / Galpão Industrial Abandonado**. |
| `2026-12-08` | Clima de iluminação = **Escuridão densa + cone de lanterna quente + pontos de luz raros** (*Enigma do Medo × Resident Evil*). |
| `2026-12-08` | Adotar integralmente o **`kit-workflow-jogo`** (`AGENTS.md`, `CLAUDE.md`, `.agents/`, `.claude/`, `DOCUMENTOS/`, `testes/`) como fluxo oficial multi-IA do repositório. |
| `2026-12-08` | **Padrão Hi-Bit Nítido (V2.1):** câmera próxima *full-bleed* sem vazio preto, tiles `96×48` e protagonista `96×96` (`86 px` útil). |
| `2026-12-08` | **Padrão Hi-Bit HD (V3 — Caminho 2):** subir para `960×540` nativo (`144×72` piso, `144×216` paredes, protagonista `160×160` / `142 px` úteis com paleta global fixa de `64` cores) preservando o rosto, o traço fino e os detalhes reais dos vídeos 1080p sem pixelão de 24 cores. |
