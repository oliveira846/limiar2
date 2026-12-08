# Bíblia de Arte V2 — Depósito Industrial Sombrio (`preview/art_bible_spec.md`)

> **Fase:** Fase 0 — Arte Primeiro (Zero código de gameplay em `src/` até aprovação do criador + `PG-V2-01 >= 9.0`)  
> **Resolução Nativa:** `640 × 360 px` (`16:9`, filtro `Nearest`, escala `1:1`, zero *mixels*)  
> **Projeção:** Isométrica `2:1` — tiles `64 × 32 px` (`Y-sort` na base de contato)  
> **Clima:** **Escuridão densa** índigo-ardósia + **cone de lanterna quente** + **pontos de luz raros** (*Enigma do Medo* × *Resident Evil* × acabamento artesanal *Eastward*)

---

## 1. Contrato Visual & Critérios Anti-"IA Slop"

Todos os assets produzidos nesta fase passam por validação determinística em [`tools/validate_assets.py`](../tools/validate_assets.py) e [`tools/build_warehouse_art_v2.py`](../tools/build_warehouse_art_v2.py):

| Métrica | Meta Obrigatória | Resultado Auditado Atual |
| :--- | :---: | :---: |
| Alfa binário (`0` ou `255`) em Difuso e Normal Map | `0` pixels semitransparentes | **`0`** (`54` PNGs cenário + `2` PNGs protagonista) |
| Preto puro `#000000` (proibido — usar *sel-out* colorido) | `0` pixels `#000000` | **`0`** |
| Correspondência de máscara Difuso ↔ Normal Map (`*_n.png`) | `100%` exata (`0` divergências) | **`100%`** (`25` pares cenário + `1` spritesheet) |
| Protagonista — paleta curada Aseprite | `<= 22` cores, `0` chroma-blue | **`21/22` cores**, `0` fora da paleta, `0` chroma-blue |
| Protagonista — taxa de pixels órfãos (*zero pixel soup*) | `< 1.5%` | **`0.77%`** (`88/11366` px) |
| Protagonista — estabilidade de pivô `(32, 60)` | `foot_y` sem jitter | **`59..59` px**, `torso_cx = 32.0..33.0` |
| Normal Maps 2.5D — norma unitária e `nz_min` | `norma ≈ 1.0`, `nz >= 0.45` | **`norma = 1.000`**, `nz_min = 0.718` (protagonista) / `>= 0.48` (cenário) |

---

## 2. Paleta Mestre Curada (47 Cores Cenário + 22 Cores Protagonista)

### 2.1. Cenário Depósito Industrial (Sombras Frias × Materiais Desgastados × Pontos Raros)
| Família | Tokens & Hex | Uso Artístico |
| :--- | :--- | :--- |
| **Sel-Out & AO** | `OUT_INDIGO #0f1420`, `OUT_SAGE #151e22`, `OUT_WARM #241716` | Contornos finos de 1px harmonizados ao material (zero `#000000`). |
| **Concreto (Piso & Pilar)** | `CONC_0 #1a212e` → `CONC_1 #2b3442` → `CONC_2 #3e4958` → `CONC_3 #566270` → `CONC_4 #707c88` | Lajes `64×32` com juntas chanfradas, desgaste orgânico e fissuras com Normal Map. |
| **Reboco Verde-Sálvia** | `WALL_0 #1c2629` → `WALL_1 #2e3c3c` → `WALL_2 #445450` → `WALL_3 #5e6e66` → `WALL_4 #76847a` | Paredes industriais úmidas descascando (parede NE um tom mais fria/sombreada que NW). |
| **Tijolo Exposto** | `MORTAR #282b30`, `BRICK_0 #462a26`, `BRICK_1 #6a3c2e`, `BRICK_2 #8a5038` | Rasgos orgânicos no reboco com juntas de argamassa em relevo no Normal Map. |
| **Aço & Ferrugem** | `STEEL_0 #1f2732` → `STEEL_3 #788898` • `RUST_0 #48251b` → `RUST_2 #9c562e` | Canos, estante 3 níveis, armário, porta rebitada, caixa de disjuntores e vergalhões. |
| **Madeira & Papelão** | `WOOD_0 #36251b` → `WOOD_3 #a2764a` • `CARD_0 #54402e` → `CARD_2 #947654` | Caixotes com trava diagonal em X, bancada e caixas de suprimentos. |
| **Poça & Tambores** | `WATER_0 #101826` → `WATER_2 #48627e` • `DRUM_0 #1a2d34` → `DRUM_2 #46686e` | Poças escuras com reflexo frio especular e tambores de óleo cilíndricos. |
| **Emissivos Raros** | Luar `#789cbe`/`#bcdcf4`, LED `#9c1c26`/`#ff4852`, Luminária `#c07a2a`/`#ffd47a` | Únicos pontos de luz fixos do mapa (camada `*_emit.png` unshaded). |

### 2.2. Protagonista Ruiva (Harmonizada na Escuridão Densa)
- **Âncoras Quentes de Leitura no Escuro:** Cabelo ruivo (`#f57238` / `#ca4428` / `#8a2824`), óculos vintage & cachecol mostarda (`#f8ce52` / `#d69832`) e rosto (`#f8d6b8` / `#dea888`).
- **Corpo Harmonizado ao Ambiente:** Jaqueta verde-oliva (`#889460` / `#5a684a` / `#34423a`), mochila de lona marrom (`#ac7a50` / `#7a5236` / `#4a3026`), calça cargo grafite com sombras frias azul-ardósia (`#546076` / `#343e54` / `#1e2638`) e *sel-out* (`#301c22` / `#161c2c`).

---

## 3. Inventário Completo de Assets Gerados (`preview/assets/`)

### 3.1. Tiles de Piso (`64×32`, pivô `(32, 16)`)
- `tile_slab_a`, `tile_slab_b`: lajes de concreto com chanfro NW/SE e desgaste orgânico suave.
- `tile_slab_cracked`: fissura ramificada com relevo de lábio chanfrado no Normal Map.
- `tile_puddle`: poça escura de dois lobos com borda úmida e reflexo frio.
- `tile_drain`: ralo industrial de ferro fundido embutido com grade isométrica.
- `tile_oil_stain`: mancha viscosa escura de óleo próxima aos tambores.

### 3.2. Paredes (`64×96`, pivô `(32, 80)`) & Corte Frontal (`64×40`, pivô `(32, 16)`)
- **NW (Esquerda Superior):** `wall_nw_plaster`, `wall_nw_brick`, `wall_nw_pipes`, `wall_nw_window` (+ `_emit`), `wall_nw_breaker` (+ `_emit`).
- **NE (Direita Superior):** `wall_ne_plaster`, `wall_ne_brick`, `wall_ne_pipes`, `wall_ne_door` (+ `_emit`).
- **Bordas Cutaway Rentíssimas ao Piso:** `wall_cut_sw`, `wall_cut_se` (zero vão flutuante).

### 3.3. Props 3D Isométricos (`*_n.png` + AO de contato no piso)
| Asset | Dimensão | Pivô | Papel Visual no Depósito |
| :--- | :---: | :---: | :--- |
| `prop_crate_wood` | `48×48` | `(24, 38)` | Caixote de madeira com tábuas, trava em X e pregos de ferro. |
| `prop_crate_stack` | `56×68` | `(28, 56)` | Pilha de dois caixotes deslocados para silhueta vertical. |
| `prop_shelf_industrial` | `64×72` | `(32, 58)` | Estante metálica 3 níveis com latas e caixas de papelão (aberta e fechada). |
| `prop_pillar_rebar` | `44×88` | `(22, 76)` | Pilar de concreto quebrado com 4 vergalhões enferrujados e fenda lateral. |
| `prop_barrel_upright` | `36×46` | `(18, 36)` | Tambor cilíndrico petróleo-aço com faixa desgastada e Normal Map curvo. |
| `prop_barrel_tipped` | `48×36` | `(24, 26)` | Tambor tombado derramando óleo escuro brilhante. |
| `prop_locker_rusted` | `44×76` | `(22, 64)` | Armário metálico duplo com venezianas de ventilação e ferrugem na base. |
| `prop_workbench_lamp` | `64×56` | `(32, 44)` | Bancada industrial com registro de papel e luminária âmbar emissiva (`_emit`). |

### 3.4. Protagonista (`preview/assets/sprites/`)
- `player_iso.png` + `player_iso_n.png` + `player_iso.json` (`512×256`, grade `8×4` de células `64×64`, altura útil `54 px` em escala `1:1` para tiles `64×32`):
  - `walk_front` (8f, passos `[1, 5]`), `walk_back` (8f, passos `[1, 5]`), `idle_front` (4f), `aim_front` (2f), `idle_back` (4f), `aim_back` (2f).

---

## 4. Contrato de Iluminação 2.5D (Parâmetros de Referência para Godot 4.4.1)

| Fonte | Cor / Temperatura | Raio / Alcance | Altura 2.5D (`height`) | Função Atmosférica |
| :--- | :--- | :---: | :---: | :--- |
| **Ambiente Global (`CanvasModulate`)** | `#182136` (~10% lum) | Global | — | Escuridão densa índigo-ardósia (*Enigma do Medo*). |
| **Lanterna Direcional (Cone)** | `#ffca74` (tungstênio) | `245 px`, cone `~36°` | `46 px` | Foco principal; revela relevo 2.5D em concreto, tijolos e props. |
| **Spill Próximo da Protagonista** | `#ffc674` (suave) | `64 px` | `36 px` | Mantém cabelo ruivo, cachecol e postura legíveis no breu. |
| **Luar da Janela NW** | `#7ab4f5` (frio) | `136 px` + feixe `120 px` | `48 px` | Contraste frio de janela alta + poeira flutuante sutil. |
| **LED Disjuntor (Emergência)** | `#ff2e38` (carmesim) | `46 px` (pulso lento) | `22 px` | Ponto focal industrial sutil (*Signalis* / *RE*). |
| **Luminária da Bancada** | `#ffa847` (âmbar) | `98 px` (leve flicker) | `28 px` | Ponto de luz raro acolhedor / âncora de exploração. |

---

## 5. Checklist de Aprovação Antes de Criar `src/`

- [ ] Escuridão densa + lanterna + pontos de luz raros estão exatamente no clima desejado?
- [ ] Proporção e leitura da protagonista ruiva (`54 px`) sobre os tiles `64×32` estão aprovadas?
- [ ] Acabamento dos tiles de piso, paredes descascando, porta, janela, pilar, caixotes, estante e tambores está aprovado?
- [ ] Preview Gate `PG-V2-01 >= 9.0` aprovado pelo Avaliador Independente (`tier flash`)?
- [ ] Autorização explícita do criador para avançar da **Fase 0 (Arte)** para a **Fase 1 (Fundação Godot em `src/`)**?
