# Bíblia de Arte V2.1 (Hi-Bit Nítido) — Depósito Industrial Sombrio (`preview/art_bible_spec.md`)

> **Fase:** Fase 0 — Arte Primeiro (Zero código de gameplay em `src/` até aprovação visual do criador + `PG-V2-02 >= 9.0`)  
> **Resolução Nativa:** `640 × 360 px` (`16:9` pixel-perfect, enquadramento **full-bleed próximo** sem vazio preto ao redor do depósito, filtro `Nearest`)  
> **Projeção & Escala Hi-Bit:** Isométrica `2:1` — tiles **`96 × 48 px`**, paredes **`96 × 144 px`** e protagonista **`96 × 96 px` (`86 px` útil)**  
> **Clima:** **Escuridão densa nítida** índigo-ardósia + **cone marcado de lanterna quente** + **pontos de luz raros** (*Enigma do Medo* × *Resident Evil* × acabamento artesanal *Eastward*)

---

## 1. Contrato Visual & Critérios Anti-"AI Slop"

Todos os assets passam por validação automática em `python3 testes/rodar_testes.py`:

| Métrica | Meta Obrigatória | Resultado Auditado (V2.1 Hi-Bit) |
| :--- | :---: | :---: |
| Alfa binário (`0` ou `255`) em Difuso e Normal Map | `0` pixels semitransparentes | **`0`** (`62` PNGs totais) |
| Preto puro `#000000` (proibido — usar *sel-out* colorido) | `0` pixels `#000000` | **`0`** |
| Correspondência de máscara Difuso ↔ Normal Map (`*_n.png`) | `100%` exata (`0` divergências) | **`100%`** (`23` pares cenário + `1` protagonista) |
| Protagonista `96×96` — paleta curada Aseprite | `<= 24` cores, `0` chroma-blue | **`24/24` cores**, `0` fora da paleta, `0` chroma-blue |
| Protagonista — taxa de pixels órfãos (*zero pixel soup*) | `< 1.5%` | **`0.40%`** (`119/30060`) |
| Protagonista — estabilidade de pivô `(48, 91)` | `foot_y` sem jitter | **`90..90` px**, `torso_cx = 47.0..49.0` |
| Normal Maps 2.5D — norma unitária e `nz_min` | `norma ≈ 1.0`, `nz >= 0.45` | **`norma = 1.000`**, `nz_min >= 0.72` (protagonista) / `>= 0.48` (cenário) |

---

## 2. Paleta Mestre Curada (47 Cores Cenário + 24 Cores Protagonista)

### 2.1. Cenário Depósito Industrial (Sombras Frias Nítidas × Materiais Desgastados × Pontos Raros)
| Família | Tokens & Hex | Uso Artístico |
| :--- | :--- | :--- |
| **Sel-Out & AO** | `OUT_INDIGO #0e1320`, `OUT_SAGE #141d22`, `OUT_WARM #241614` | Contornos finos nítidos de 1px harmonizados ao material (zero `#000000`). |
| **Concreto (Piso & Pilar)** | `CONC_0 #181f2c` → `CONC_1 #2a3442` → `CONC_2 #3e4a5a` → `CONC_3 #586676` → `CONC_4 #7a8896` | Lajes `96×48` com juntas chanfradas marcadas, desgaste limpo e fissuras em relevo. |
| **Reboco Verde-Sálvia** | `WALL_0 #1c262a` → `WALL_1 #303f40` → `WALL_2 #485a56` → `WALL_3 #62746c` → `WALL_4 #7e8e84` | Paredes `96×144` com umidade ascendente e contraste claro entre plano NW e NE. |
| **Tijolo Exposto** | `MORTAR #282b30`, `BRICK_0 #482b26`, `BRICK_1 #6e3e2e`, `BRICK_2 #90543a` | Rasgos orgânicos no reboco com tijolos individuais e argamassa no Normal Map. |
| **Aço & Ferrugem** | `STEEL_0 #1e2632` → `STEEL_3 #8092a2` • `RUST_0 #4a261c` → `RUST_2 #a45a30` | Canos grossos, estante 3 níveis, armário, porta rebitada, disjuntor e vergalhões. |
| **Madeira & Papelão** | `WOOD_0 #36241a` → `WOOD_3 #a87a4c` • `CARD_0 #56412e` → `CARD_2 #9c7c58` | Caixotes com tábuas, trava em X, pregos de ferro, bancada e caixas de papelão. |
| **Poça & Tambores** | `WATER_0 #0e1624` → `WATER_2 #4e6c8a` • `DRUM_0 #1a2e36` → `DRUM_2 #4a7076` | Poças úmidas com reflexo especular nítido e tambores cilíndricos com faixa limpa. |
| **Emissivos Raros** | Luar `#80a6ca`/`#c6e4fa`, LED `#a81c26`/`#ff4c56`, Luminária `#ca802c`/`#ffdc80` | Únicos pontos fixos de luz da sala (`*_emit.png` unshaded). |

### 2.2. Protagonista Ruiva Hi-Bit (`96×96`, 24 Cores — V2.2 Artesanal)
- **Âncoras Quentes & Rosto Nítido:** Cabelo ruivo (`#f6763a` / `#cc4628` / `#8a2824`), óculos vintage de latão dourado na testa com 2 lentes azul-gelo (`#f8d054` / `#d89a32` + `#7c9cac` + brilho `#f6f0e4`), cachecol mostarda, rosto 3/4 expressivo com olhos definidos (`#fadabc`, `#e0aa8a`, `#f6f0e4`, `#22161e`) e orelha/perfil visíveis nas costas.
- **Corpo Harmonizado & Poses Reais:** Jaqueta militar verde-oliva e sacos de dormir sem contaminação azul (`#8c9a64` / `#5c6c4c` / `#34423a`), mochila de lona marrom e **botas de combate marrons** (`#b07e52` / `#7c5438` / `#4a3026`), calça cargo grafite com sombras frias (`#566278` / `#343e54` / `#1e2638`), *sel-out* completo (`#2e1a20` / `#141a2a`), `idle_front` segurando lanterna tática acesa e `aim_front`/`aim_back` com pistola tática + lanterna erguidas.

---

## 3. Inventário Completo de Assets Hi-Bit (`preview/assets/`)

### 3.1. Pisos (`96×48`, pivô `(48, 24)`) e Paredes (`96×144`, pivô `(48, 120)`)
- **Pisos:** `tile_slab_a`, `tile_slab_b`, `tile_slab_cracked`, `tile_puddle`, `tile_drain`, `tile_oil_stain`.
- **Paredes NW:** `wall_nw_plaster`, `wall_nw_brick`, `wall_nw_pipes`, `wall_nw_window` (+ `_emit`), `wall_nw_breaker` (+ `_emit`).
- **Paredes NE:** `wall_ne_plaster`, `wall_ne_brick`, `wall_ne_pipes`, `wall_ne_door` (+ `_emit`).

### 3.2. Props 3D Isométricos Hi-Bit (`*_n.png` + AO de contato)
| Asset | Dimensão | Pivô | Papel Visual no Depósito |
| :--- | :---: | :---: | :--- |
| `prop_crate_wood` | `68×68` | `(34, 59)` | Caixote de madeira com moldura chanfrada, trava em X e pregos. |
| `prop_crate_stack` | `82×98` | `(41, 86)` | Pilha dupla de caixotes deslocados no lado esquerdo. |
| `prop_shelf_industrial` | `96×108` | `(48, 90)` | Estante metálica 3 níveis com latas rotuladas e caixas de papelão. |
| `prop_pillar_rebar` | `60×128` | `(30, 118)` | Pilar de concreto quebrado em 1º plano com 4 vergalhões grossos e fenda lateral. |
| `prop_barrel_upright` | `52×68` | `(26, 54)` | Tambor cilíndrico com nervuras, faixa industrial limpa e Normal Map curvo. |
| `prop_barrel_tipped` | `70×52` | `(35, 39)` | Tambor tombado derramando poça escura brilhante. |
| `prop_locker_rusted` | `64×112` | `(32, 100)` | Armário metálico duplo com venezianas nítidas e ferrugem na base. |
| `prop_workbench_lamp` | `94×80` | `(47, 64)` | Bancada industrial com prancheta/papel e luminária âmbar emissiva (`_emit`). |

### 3.3. Protagonista (`preview/assets/sprites/`)
- `player_iso.png` + `player_iso_n.png` + `player_iso.json` (`768×384`, grade `8×4` de células **`96×96`**, altura útil **`86 px`** em escala `1:1` para tiles `96×48`, pivô `(48, 91)`):
  - `walk_front` (8f, passos `[1, 5]`), `walk_back` (8f, passos `[1, 5]`), `idle_front` (4f), `aim_front` (2f), `idle_back` (4f), `aim_back` (2f).

---

## 4. Contrato de Iluminação 2.5D Nítida (Parâmetros para Godot 4.4.1)

| Fonte | Cor / Temperatura | Raio / Alcance | Altura 2.5D (`height`) | Função Atmosférica |
| :--- | :--- | :---: | :---: | :--- |
| **Ambiente Global (`CanvasModulate`)** | `#25324b` (~15% lum) | Global | — | Escuridão densa índigo-ardósia **nítida** (silhuetas limpas, zero lama). |
| **Lanterna Direcional (Cone)** | `#ffbe5c` (tungstênio) | `310 px`, borda marcada | `58 px` | Recorte luminoso limpo revelando Normal Map 2.5D em concreto e props. |
| **Spill Próximo da Protagonista** | `#ffc674` (suave) | `88 px` | `46 px` | Mantém rosto, olhos, óculos e cachecol cristalinos no escuro. |
| **Luar da Janela NW** | `#80bdfc` (frio) | `195 px` + feixe `170 px` | `62 px` | Contraste frio na parede/piso sob a janela gradeada. |
| **LED Disjuntor (Emergência)** | `#ff2e38` (carmesim) | `68 px` (pulso lento) | `26 px` | Ponto focal vermelho dramático no reboco. |
| **Luminária da Bancada** | `#ffa847` (âmbar) | `132 px` (leve flicker) | `36 px` | Ponto de luz raro acolhedor próximo à porta metálica. |
