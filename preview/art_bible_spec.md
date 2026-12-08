# Bíblia de Arte V3 (Hi-Bit HD `960×540`) — Depósito Industrial Sombrio (`preview/art_bible_spec.md`)

> **Fase:** Fase 0 — Arte Primeiro (Zero código de gameplay em `src/` até aprovação visual do criador + `PG-V3-01 >= 9.0`)  
> **Resolução Nativa:** `960 × 540 px` (`16:9` pixel-perfect, divisor inteiro `2×` de `1920×1080`, enquadramento **full-bleed próximo** sem vazio preto ao redor do depósito, filtro `Nearest`)  
> **Projeção & Escala Hi-Bit HD:** Isométrica `2:1` — tiles **`144 × 72 px`**, paredes **`144 × 216 px`** e protagonista **`160 × 160 px` (`142 px` úteis, paleta global fixa de `64` cores)**  
> **Clima:** **Escuridão densa nítida** índigo-ardósia + **cone marcado de lanterna quente** + **pontos de luz raros** (*Enigma do Medo* × *Resident Evil* × acabamento artesanal *Eastward*)

---

## 1. Contrato Visual & Critérios Anti-"AI Slop"

Todos os assets passam por validação automática em `python testes/rodar_testes.py`:

| Métrica | Meta Obrigatória | Resultado Auditado (V3 Hi-Bit HD) |
| :--- | :---: | :---: |
| Alfa binário (`0` ou `255`) em Difuso e Normal Map | `0` pixels semitransparentes | **`0`** (`62` PNGs totais) |
| Preto puro `#000000` (proibido — usar *sel-out* escuro) | `0` pixels `#000000` | **`0`** |
| Correspondência de máscara Difuso ↔ Normal Map (`*_n.png`) | `100%` exata (`0` divergências) | **`100%`** (`23` pares cenário + `1` protagonista) |
| Protagonista `160×160` — paleta global fixa Hi-Bit HD | `<= 64` cores, `0` chroma-blue | **`62/64` cores**, `0` fora da paleta, `0` chroma-blue |
| Protagonista — taxa de pixels órfãos (*zero pixel soup*) | `< 2.0%` | **`0.03%`** (`31/93088`) |
| Protagonista — estabilidade de pivô `(80, 155)` | `foot_y` sem jitter | **`154..154` px**, `torso_cx = 80.0..81.0` |
| Normal Maps 2.5D — norma unitária e `nz_min` | `norma ≈ 1.0`, `nz >= 0.45` | **`norma = 1.000`**, `nz_min >= 0.76` (protagonista) / `>= 0.48` (cenário) |

---

## 2. Paleta Mestre Curada (47 Cores Cenário + 64 Cores Protagonista)

### 2.1. Cenário Depósito Industrial (Sombras Frias Nítidas × Materiais Desgastados × Pontos Raros)
| Família | Tokens & Hex | Uso Artístico |
| :--- | :--- | :--- |
| **Sel-Out & AO** | `OUT_INDIGO #0e1320`, `OUT_SAGE #141d22`, `OUT_WARM #241614` | Contornos finos nítidos harmonizados ao material (zero `#000000`). |
| **Concreto (Piso & Pilar)** | `CONC_0 #181f2c` → `CONC_1 #2a3442` → `CONC_2 #3e4a5a` → `CONC_3 #586676` → `CONC_4 #7a8896` | Lajes `144×72` com juntas chanfradas marcadas, desgaste limpo e fissuras em relevo. |
| **Reboco Verde-Sálvia** | `WALL_0 #1c262a` → `WALL_1 #303f40` → `WALL_2 #485a56` → `WALL_3 #62746c` → `WALL_4 #7e8e84` | Paredes `144×216` com umidade ascendente e contraste claro entre plano NW e NE. |
| **Tijolo Exposto** | `MORTAR #282b30`, `BRICK_0 #482b26`, `BRICK_1 #6e3e2e`, `BRICK_2 #90543a` | Rasgos orgânicos no reboco com tijolos individuais e argamassa no Normal Map. |
| **Aço & Ferrugem** | `STEEL_0 #1e2632` → `STEEL_3 #8092a2` • `RUST_0 #4a261c` → `RUST_2 #a45a30` | Canos grossos, estante 3 níveis, armário, porta rebitada, disjuntor e vergalhões. |
| **Madeira & Papelão** | `WOOD_0 #36241a` → `WOOD_3 #a87a4c` • `CARD_0 #56412e` → `CARD_2 #9c7c58` | Caixotes com tábuas, trava em X, pregos de ferro, bancada e caixas de papelão. |
| **Poça & Tambores** | `WATER_0 #0e1624` → `WATER_2 #4e6c8a` • `DRUM_0 #1a2e36` → `DRUM_2 #4a7076` | Poças úmidas com reflexo especular nítido e tambores cilíndricos com faixa limpa. |
| **Emissivos Raros** | Luar `#80a6ca`/`#c6e4fa`, LED `#a81c26`/`#ff4c56`, Luminária `#ca802c`/`#ffdc80` | Únicos pontos fixos de luz da sala (`*_emit.png` unshaded). |

### 2.2. Protagonista Ruiva Hi-Bit HD (`160×160`, 64 Cores Fixas — V3)
- **Fidelidade Total ao Vídeo 1080p:** `142 px` de altura útil (em célula `160×160`) com **paleta híbrida global fixa de 64 cores** (`16` âncoras curadas para pele rosada/quente sem esverdeado, cachecol mostarda vibrante, íris/brilho ocular e contornos escuros sem `#000000` + `48` cores adaptativas `MEDIANCUT` calculadas sobre todos os frames).
- **Zero Halo Azul & Zero Color Flicker:** dilatação de cor `fg` antes do `LANCZOS` elimina 100% do halo Chroma Blue; a paleta única para frente+costas mantém cores idênticas em toda a animação.

---

## 3. Inventário Completo de Assets Hi-Bit HD (`preview/assets/`)

### 3.1. Pisos (`144×72`, pivô `(72, 36)`) e Paredes (`144×216`, pivô `(72, 180)`)
- **Pisos:** `tile_slab_a`, `tile_slab_b`, `tile_slab_cracked`, `tile_puddle`, `tile_drain`, `tile_oil_stain`.
- **Paredes NW:** `wall_nw_plaster`, `wall_nw_brick`, `wall_nw_pipes`, `wall_nw_window` (+ `_emit`), `wall_nw_breaker` (+ `_emit`).
- **Paredes NE:** `wall_ne_plaster`, `wall_ne_brick`, `wall_ne_pipes`, `wall_ne_door` (+ `_emit`).

### 3.2. Props 3D Isométricos Hi-Bit HD (`*_n.png` + AO de contato)
| Asset | Dimensão | Pivô | Papel Visual no Depósito |
| :--- | :---: | :---: | :--- |
| `prop_crate_wood` | `102×102` | `(51, 89)` | Caixote de madeira com moldura chanfrada, trava em X e pregos. |
| `prop_crate_stack` | `124×148` | `(62, 129)` | Pilha dupla de caixotes deslocados no lado esquerdo. |
| `prop_shelf_industrial` | `144×162` | `(72, 135)` | Estante metálica 3 níveis com latas rotuladas e caixas de papelão. |
| `prop_pillar_rebar` | `90×192` | `(45, 177)` | Pilar de concreto quebrado em 1º plano com 4 vergalhões e fenda lateral. |
| `prop_barrel_upright` | `78×102` | `(39, 81)` | Tambor cilíndrico com nervuras, faixa industrial limpa e Normal Map curvo. |
| `prop_barrel_tipped` | `106×78` | `(53, 59)` | Tambor tombado derramando poça escura brilhante. |
| `prop_locker_rusted` | `96×168` | `(48, 150)` | Armário metálico duplo com venezianas nítidas e ferrugem na base. |
| `prop_workbench_lamp` | `142×120` | `(71, 96)` | Bancada industrial com prancheta/papel e luminária âmbar emissiva (`_emit`). |

### 3.3. Protagonista (`preview/assets/sprites/`)
- `player_iso.png` + `player_iso_n.png` + `player_iso.json` (`1280×640`, grade `8×4` de células **`160×160`**, altura útil **`142 px`** em escala `1:1` para `960×540` / tiles `144×72`, pivô `(80, 155)`):
  - `walk_front` (8f, passos `[1, 5]`), `walk_back` (8f, passos `[1, 5]`), `idle_front` (4f), `aim_front` (2f), `idle_back` (4f), `aim_back` (2f).

---

## 4. Contrato de Iluminação 2.5D Nítida (Parâmetros para Godot 4.4.1 em `960×540`)

| Fonte | Cor / Temperatura | Raio / Alcance | Altura 2.5D (`height`) | Função Atmosférica |
| :--- | :--- | :---: | :---: | :--- |
| **Ambiente Global (`CanvasModulate`)** | `#25324b` (~15% lum) | Global | — | Escuridão densa índigo-ardósia **nítida** (silhuetas limpas, zero lama). |
| **Lanterna Direcional (Cone)** | `#ffbe5c` (tungstênio) | `465 px`, borda marcada | `87 px` | Recorte luminoso limpo revelando Normal Map 2.5D em concreto e props. |
| **Spill Próximo da Protagonista** | `#ffc674` (suave) | `145 px` | `68 px` | Mantém rosto, óculos, cabelo ruivo e cachecol cristalinos no escuro. |
| **Luar da Janela NW** | `#80bdfc` (frio) | `292 px` + feixe `255 px` | `93 px` | Contraste frio na parede/piso sob a janela gradeada. |
| **LED Disjuntor (Emergência)** | `#ff2e38` (carmesim) | `102 px` (pulso lento) | `39 px` | Ponto focal vermelho dramático no reboco. |
| **Luminária da Bancada** | `#ffa847` (âmbar) | `198 px` (leve flicker) | `54 px` | Ponto de luz raro acolhedor próximo à porta metálica. |
