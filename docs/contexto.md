# Limiar 2 (V2) — Documento Mestre de Contexto e Arquitetura (`docs/contexto.md`)

> **Status do Projeto:** **Fase 0 — Recomeço Limpo do Zero (`Arte Primeiro` em `preview/`)**.  
> **Código em `src/`:** Intencionalmente ausente até a aprovação visual da Bíblia de Arte pelo criador + **Preview Gate `>= 9.0`**.  
> **Backup Histórico:** Versão anterior preservada integralmente na tag Git `archive/legacy-v1`.  
> **Engine Alvo:** Godot `4.4.1-stable` (`GL Compatibility`, Web Single-Threaded).  
> **Resolução Nativa:** `960×540` (16:9 pixel-perfect *full-bleed* próximo, divisor `2×` de 1080p, filtro `Nearest`, tiles isométricos Hi-Bit HD `144×72`, paredes `144×216`, protagonista `160×160` / `64` cores fixas).  
> **Repositório:** `https://github.com/oliveira846/limiar2`

---

## 1. Visão Geral (Recomeço Limpo — Arte & Mecânica Primeiro)

**Limiar 2** é um *survival horror* isométrico 2D em **Hi-Bit Pixel Art** construído do zero com disciplina rigorosa: **fechar 100% a direção de arte (protagonista + tileset + iluminação) antes de escrever uma única linha de código de jogo em `src/`**.

- **Abordagem:** *Art-First & Mechanics-First* — sem lore prematuro antes de travar atmosfera, leitura visual no escuro e sensação tática.
- **1º Cenário (Diorama de Referência):** **Depósito / Galpão Industrial Abandonado (Hi-Bit `96×48`, enquadramento próximo *full-bleed*)** — lajes de concreto rachadas, poças úmidas, reboco verde-sálvia descascando sobre tijolos, canos enferrujados, janela alta gradeada, caixa de disjuntores, porta metálica pesada trancada, prateleiras industriais, caixotes de madeira, pilar com vergalhões expostos e tambores de óleo.
- **Protagonista:** Jovem sobrevivente ruiva (rabo de cavalo alto, óculos vintage de latão na testa, cachecol mostarda de tricô, jaqueta militar verde-oliva, mochila grande de lona marrom com saco de dormir verde enrolado, calça cargo grafite e botas marrons), extraída dos vídeos 1080p Chroma Blue (`raw_videos/`) para spritesheet Hi-Bit **`96×96`** (`86 px` útil, 24 cores Aseprite) com Normal Map 2.5D.
- **Padrão Anti-"IA Slop" (Inegociável):** Zero *mixels*, zero *pixel soup*, zero contorno `#000000` chapado estilo adesivo, zero alfa semitransparente (`0` ou `255` apenas), iluminação 2.5D fisicamente integrada entre cenário e personagem.

---

## 2. Os Cinco Pilares Estéticos e Mecânicos

| Referência | Contribuição Direta para *Limiar 2* |
| :--- | :--- |
| **Eastward** | Acabamento artesanal Hi-Bit Pixel Art em `640×360`, blocos de cor limpos com *sel-out* colorido, peso e expressividade corporal, poeira atmosférica e profundidade por camadas. |
| **Enigma do Medo** | **Escuridão densa** em azul-índigo/ardósia (`#060910`), exploração guiada pelo cone da lanterna, pontos de luz raros e tensão investigativa em cada canto do galpão. |
| **Resident Evil** | Escassez real de munição, portas trancadas com cadeado/chave, gerenciamento espacial de recursos em grade `6×4` e vulnerabilidade constante. |
| **The Last of Us** | Inércia física ao caminhar/mirar, mira cadenciada que recompensa calma sob pressão, impacto seco e faca de emergência para zero *soft-lock*. |
| **Signalis** | Estética industrial/técnica fria, pontos de luz cirúrgicos (LED vermelho de emergência, trava eletrônica âmbar), UI diegética limpa e melancólica. |

---

## 3. Especificações Técnicas Travadas (Godot 4.4.1 & Multiplataforma)

### 3.1. Display e Pixel Art (`project.godot` futuro em `src/`)
- **Viewport Base:** `960 × 540`, `stretch/mode = "viewport"`, `stretch/aspect = "keep"`.
- **Projeção Isométrica `2:1`:** Tiles Hi-Bit HD `144 × 72 px` (`iso_x = (gx - gy) * 72.0`, `iso_y = (gx + gy) * 36.0`), `Y-sort` estrito com pivôs alinhados à base de contato com o piso.
- **Filtro Global:** `Nearest` (`default_texture_filter = 0`), `snap_2d_transforms_to_pixel = true`, `snap_2d_vertices_to_pixel = true`.
- **Fundo de Viewport:** `#070b14` (`Color(0.0275, 0.0431, 0.0784, 1)`).
- **Alfa dos Sprites/Tiles:** Estritamente binário (`0` ou `255`). Normal Maps (`*_n.png`) com `CanvasTexture` e `PointLight2D.height > 0`.

### 3.2. Plataformas-Alvo e Web Single-Threaded
- **Renderer:** `gl_compatibility` (obrigatório para WebGL2).
- **Web (GitHub Pages):** Export **single-threaded** (`variant/thread_support = false`), `include_filter = "*.json"`, `.nojekyll` no artefato final, sem dependência de COOP/COEP.
- **PC (Windows/Linux)** + **Mobile (Touch UI opcional com isolamento de eventos e reset em perda de foco)**.
- **Áudio:** Proibido `AudioStreamGenerator` em runtime no Web single-thread; usar apenas foley real em `.ogg`/`.wav` curtos.
- **Idioma:** 100% **português brasileiro (pt-BR)** em UI, prompts e documentação.

---

## 4. Clima de Iluminação Travado (Fase 0 — Arte)

- **Escuridão Base:** Ambiente frio profundo (`#070b14`, modulação ambiente azul-índigo ~`15%` de luminância nítida) preservando silhuetas limpas sem revelar ameaças fora da luz.
- **Fonte Primária:** **Cone direcional marcado de lanterna quente (tungstênio/âmbar `#ffbe5c`)** varrendo o Normal Map 2.5D em tempo real + *spill* suave próximo para manter a protagonista ruiva legível.
- **Pontos de Luz Raros (Emissivos Unshaded + `PointLight2D` contidos):**
  1. **Luar frio pálido (`#c6e4fa`)** entrando pela janela alta gradeada NW com feixe sutil de poeira.
  2. **LED vermelho de emergência (`#ff4c56`)** pulsante na caixa de disjuntores enferrujada.
  3. **Luminária de bancada âmbar (`#ffdc80`)** de baixo alcance com leve oscilação elétrica.
  4. **Indicador âmbar discreto** na trava eletrônica ao lado da porta metálica NE.

---

## 5. Roadmap em Etapas Limpas (Sem Saltar Fases)

1. **Fase 0 — Bíblia de Arte & Preview Interativo (`preview/`) [ATUAL]:**
   - Fechar 100% protagonista `96×96` + tileset Hi-Bit `96×48` + props + Normal Maps 2.5D + iluminação de escuridão densa em [`preview/art_bible_spec.md`](../preview/art_bible_spec.md) e [`preview/art_bible_preview.html`](../preview/art_bible_preview.html).
   - Aprovação dupla obrigatória: **Preview Gate (`>= 9.0`)** + **OK explícito do criador**.
2. **Fase 1 — Fundação Jogável Enxuta (`src/`):**
   - Criar `src/` limpo com 1 única sala do depósito + câmera elástica *Eastward* + iluminação 2.5D + movimentação com peso, *corner nudging* e passos `[1, 5]`.
3. **Fase 2 — Tensão, Combate & Zumbi:**
   - Mira cadenciada (*aim focus* convergente + crítico no foco máximo), faca de emergência, furtividade e Zumbi Stalker em pixel art Hi-Bit `96×96` com `NavigationAgent2D`.
4. **Fase 3 — Inventário `6×4`, Scavenging & 1º Puzzle:**
   - Grade tática `6×4` (rotação `R`, arrastar/soltar, usar/combinar/examinar) + vasculhar + destrancar a porta metálica.

---

## 6. Arquitetura de Pastas e Regra `preview/` → `src/`

```text
limiar2/
├── AGENTS.md                        # Contrato vinculante do projeto
├── README.md                        # Visão geral e status da fase atual
├── raw_videos/                      # Vídeos 1080p Chroma Blue originais (Google Flow)
├── docs/
│   ├── contexto.md                  # Este documento mestre (V2)
│   └── erros.md                     # Diário contínuo de erros (ERR-001..ERR-040+)
├── tools/
│   ├── extract_flow_walk.py         # Extrator Google Flow -> player_iso* (96x96 Hi-Bit)
│   ├── validate_assets.py           # Auditoria anti-IA-slop
│   ├── build_warehouse_art_v2.py    # Gerador artesanal do tileset 96x48 / props / diorama 2.5D
│   └── build_art_preview_html.py    # Compilador do estúdio HTML autocontido
├── preview/                         # FASE 0 ATUAL (tudo nasce e é aprovado aqui)
│   ├── README.md                    # Índice de previews e histórico de Gates
│   ├── art_bible_spec.md            # Especificação numérica e paleta mestre
│   ├── art_bible_preview.html       # Estúdio interativo 640x360 full-bleed com lanterna 2.5D
│   └── assets/                      # Sprites, tiles, props, Normal Maps e renders 1:1
└── src/                             # CRIADO SOMENTE APÓS APROVAÇÃO DA ARTE + PG >= 9.0
```

---

## 7. Protocolo Multi-Agentes (`tier flash`) e Rubrica do Avaliador (`>= 9.0`)

Todo **Preview Gate** e todo **Release Gate** exige avaliação objetiva de `1` a `10` por **Avaliador Independente (`tier flash`)**:

| Critério | Peso | Exigência para Nota >= 9.0 |
| :--- | :---: | :--- |
| **1. Fidelidade Estética & `640×360`** | `2.5` | Pixel art artesanal nítida (*full-bleed* sem vazio nas bordas), escuridão densa + lanterna quente + pontos de luz raros coerentes, zero *mixels* ou ruído aleatório. |
| **2. Coesão Protagonista × Cenário** | `2.5` | Protagonista Hi-Bit `96×96` (`86 px`) perfeitamente integrada em escala, paleta e Normal Map 2.5D ao depósito `96×48` (zero cara de recorte colado). |
| **3. Rigor Técnico (Godot 4.4.1 / Web)** | `2.0` | Alfa binário `0/255`, zero `#000000`, Normal Maps unitários (`nz >= 0.45`), compatível com `gl_compatibility` e Web single-thread. |
| **4. Clareza do Preview & Usabilidade** | `1.5` | Preview interativo autocontido em pt-BR permitindo inspecionar iluminação, poses, tileset e paleta sem fricção. |
| **5. Governança & Documentação** | `1.5` | `src/` intacto/ausente antes da aprovação, `docs/contexto.md`, `docs/erros.md` e `preview/README.md` sincronizados com `AGENTS.md`. |

---

## 8. Comando PowerShell Obrigatório para Walkthroughs

```powershell
& "C:\Users\deoli\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.4.1-stable_win64.exe" --path "$PWD\src"
```
