# Especificação do Vertical Slice — Recepção de Santa Áurea (`preview/vertical_slice_spec.md`)

> **Capítulo:** Prólogo / Vertical Slice Jogável  
> **Local:** Recepção do Sanatório & Hotel Santa Áurea (Bloco Térreo)  
> **Protagonista:** Miriam (Restauradora de Áudio Forense)  
> **Objetivo Principal:** Investigar o saguão, recuperar e reproduzir a **Fita #01 ("Voz de Clara")**, sobreviver ao **Eco da Triagem** e destrancar a **Porta da Ala Oeste**.

---

## 1. Paleta Oficial em Hex (Eastward × Signalis × Santa Áurea)

A paleta equilibra **sombras frias e abissais** com **focos quentes de tungstênio**, mantendo alto contraste de silhueta em `640×360`.

| Token | Hex | Uso Visual |
| :--- | :---: | :--- |
| `BG_ABYSS` | `#07090e` | Escuridão profunda fora do alcance da luz e *letterbox* |
| `SHADOW_SLATE` | `#0d121c` | Modulação ambiente do cenário e sombras frias |
| `TILE_DARK` | `#1b2232` | Ladrilho ardósia escuro do piso quadriculado |
| `TILE_LIGHT` | `#263044` | Ladrilho ardósia claro / gasto do piso |
| `WALL_BASE` | `#1e202b` | Estrutura de parede e pilares em alvenaria úmida |
| `WALL_TRIM` | `#343b4f` | Rodapé e friso superior das paredes (leitura isométrica) |
| `CARPET_CRIMSON` | `#5a1f28` | Passadeira gasta da recepção |
| `CARPET_HIGHLIGHT` | `#7d2d38` | Borda/desgaste sob luz na passadeira |
| `WOOD_COUNTER` | `#4a3228` | Balcão da recepção e portas de madeira |
| `WOOD_EDGE` | `#734f3d` | Quina iluminada do balcão/móveis |
| `LIGHT_TUNGSTEN` | `#ffaa52` | Luminária pendente da recepção (calor *Eastward*) |
| `LIGHT_FLASHLIGHT` | `#fff0c4` | Feixe da lanterna direcional da Miriam |
| `MIRIAM_COAT` | `#3e4c5e` | Casaco longo de investigadora |
| `MIRIAM_SCARF` | `#b84a39` | Lenço/cachecol (ponto focal quente do sprite) |
| `MIRIAM_SKIN` | `#e0b89c` | Rosto e mãos em pixel art |
| `ANOMALY_CORE` | `#8f2433` | Massa instável / distorção do Eco da Triagem |
| `ANOMALY_EYE` | `#ff4d4d` | Fissura luminescente hostil na escuridão |
| `UI_PANEL` | `#0c1018` | Fundo do terminal de inventário `6×4` (*Signalis*) |
| `UI_BORDER` | `#39465e` | Borda técnica de `1 px` da interface |
| `UI_CYAN` | `#66d9b8` | ECG estável, slot válido, telemetria de fita |
| `UI_AMBER` | `#e8a838` | **Foco Crítico** travado, alerta médio, prompts `[E]` |
| `UI_CRIMSON` | `#d93848` | Colisão na grade, ECG crítico, dano/alerta máximo |
| `UI_TEXT` | `#dde4f0` | Texto principal nítido em pt-BR |
| `UI_MUTED` | `#7c8ba3` | Metadados técnicos e dicas secundárias |

---

## 2. Planta Isométrica `2:1` (`14 × 14` Tiles)

- **Tile isométrico:** `32 × 16 px`.
- **Origem `(0,0)`:** Canto superior-norte do saguão.

```text
     0  1  2  3  4  5  6  7  8  9 10 11 12 13  (gx)
 0 [ #  #  #  #  #  #  #  #  #  #  #  #  #  # ]
 1 [ #  .  .  .  .  #  .  .  .  .  .  K  .  # ]  K = Mesa Arquivo (Chave Ala Oeste + Munição)
 2 [ #  .  P  .  .  #  .  .  .  .  .  .  .  # ]  P = Ponto de Entrada (Spawn Miriam: 2,2)
 3 [ #  .  .  .  .  .  .  .  T  B  B  .  .  # ]  B = Balcão da Recepção (8..10, 3) e (10, 4)
 4 [ #  .  .  .  .  .  .  .  .  .  B  .  .  # ]  T = Fita #01 sobre o Balcão (8.5, 3.5; alcance em 8.5, 4.4)
 5 [ #  .  .  =  =  =  .  .  .  L  .  .  .  # ]  L = Luminária Tungstênio Piscando (9,5)
 6 [ #  .  .  =  =  =  .  .  .  .  .  #  D  # ]  D = Porta Trancada Ala Oeste (12,6)
 7 [ #  .  .  .  .  .  .  .  .  .  .  #  .  # ]  = = Tapete Carmesim Central
 8 [ #  #  #  .  .  #  #  .  .  .  .  .  .  # ]
 9 [ #  A  .  .  .  .  #  .  .  .  E  .  .  # ]  E = Anomalia "Eco da Triagem" (Patrulha livre 10.5, gy 5.3 <-> 10.6)
10 [ #  .  .  M  .  .  .  .  .  .  .  .  .  # ]  A = Armário Enfermaria (Kit Médico)
11 [ #  .  .  .  .  .  #  .  .  .  .  .  .  # ]  M = Caixa de Suprimentos (Munição .38)
12 [ #  .  .  .  .  .  #  .  .  .  .  .  .  # ]
13 [ #  #  #  #  #  #  #  #  #  #  #  #  #  # ]
(gy)
```

### Regras de Cenário & Y-Sort
- `#` = Parede/Pilar com colisor sólido isométrico e altura visual de `28 px` em `WorldYSort`.
- `B` = Balcão de madeira com sombra projetada e colisão sólida; permite mirar por cima sem bloquear visão.
- `L` = Luminária pendente com ciclo de *flicker* determinístico (pulsa entre `75%` e `100%` com micro-apagões aleatórios a cada `4–7 s`).
- `D` = Porta Trancada da Ala Oeste; interação `[E]` verifica presença da `chave_ala_oeste` no inventário `6×4`.

---

## 3. Entidades e Comportamentos

### 3.1. Miriam (Jogadora)
- **HP Máximo:** `100` (Regime ECG: `70–100` Estável/Ciano, `35–69` Tensão/Âmbar, `1–34` Crítico/Carmesim).
- **Arma Inicial:** Revólver `.38` (`6` munições no tambor + reserva no inventário).
- **Lanterna Direcional:** Ângulo de abertura `48°`, alcance `175 px`, segue suavemente o cursor do mouse.

### 3.2. Anomalia — "Eco da Triagem"
- **Aparência:** Figura esguia fragmentada com silhueta clínica distorcida, estática visual em volta e fenda ocular carmesim brilhando na penumbra.
- **HP:** `120`
- **Estados de IA:**
  1. `PATRULHA`: Move-se lentamente (`24 px/s`) entre pontos do corredor leste emitindo ruído estático sutil.
  2. `ALERTA`: Ativado ao entrar no feixe direto da lanterna por `> 0.55 s` ou ouvir disparo sem estar no limite extremo do mapa. Avança com passos irregulares (`48 px/s`).
  3. `STAGGER`: Interrompe avanço por `0.45 s` ao receber disparo com **Foco Crítico** (`focus >= 0.95`).
  4. `INVESTIDA / GOLPE`: A `< 22 px` de distância, aplica ataque causando `28` de dano + tremor de câmera (`trauma = 0.65`) com cooldown de `1.25 s`.
  5. `DISSOLVIDA`: Ao zerar HP, desfaz-se em partículas de estática/cinza deixando o corredor livre.

### 3.3. Pontos de Investigação e Eventos
- **Fita #01 ("Voz de Clara") — Sobre o Balcão `(8.5, 3.5)` (acessível do piso em `(8.5, 4.4)`):**
  - Ao interagir (`[E]`): adiciona o item `fita_01` ao inventário (ou vincula ao Gravador) e dispara legenda temporizada de rádio/fita na base da tela:
    - *"[CHIADO DE FITA] '...Miriam, se você ainda estiver ouvindo na recepção... eles apagaram o registro da ala oeste antes da evacuação. A chave ficou no arquivo dos fundos...'"*
- **Mesa do Arquivo `(11,1)`:** Contém `chave_ala_oeste` (`1×1`) e `municao_38` (`1×1`, `×4`).
- **Armário Enfermaria `(1,9)`:** Contém `kit_medico` (`1×2`, restaura `50 HP`).
- **Porta da Ala Oeste `(12,6)`:**
  - Sem chave: exibe aviso diegético *"Trancada por dentro. Fechadura de latão — Ala Oeste."*
  - Com chave no inventário: destranca, exibe tela/card de conclusão do Vertical Slice (*"Acesso à Ala Oeste liberado — Fim do Vertical Slice"*).

---

## 4. Tabelas de Balanceamento (Mira Cadenciada & Combate)

| Parâmetro | Valor | Unidade / Regra |
| :--- | :---: | :--- |
| Velocidade Caminhada | `76` | `px/s` |
| Velocidade Mirando | `34` | `px/s` |
| Aceleração / Atrito | `620 / 780` | `px/s²` |
| Look-Ahead Exploração | `18` | `px` máximo |
| Look-Ahead Mirando | `44` | `px` máximo |
| Taxa Foco (Parado) | `+0.72` | `/ s` (~`1.39 s` para 100%) |
| Taxa Foco (Andando) | `+0.30` | `/ s` (~`3.33 s` para 100%) |
| Decaimento sem Mira | `-1.90` | `/ s` |
| Penalidade Pós-Tiro | `-0.62` | Subtrai diretamente de `focus` |
| Dispersão Mínima / Máxima | `1.0°` / `14.0°` | Curva exponencial `p = 1.45` |
| Dano Tiro Apressado (`focus < 0.45`) | `22` | Sem *stagger* |
| Dano Mira Estável (`0.45..0.94`) | `30` | *Stagger* `0.18 s` |
| Dano Foco Crítico (`>= 0.95`) | `52` | *Stagger* `0.45 s`, flash âmbar |
| Tempo de Recarga do Tambor (`R`) | `1.15` | `s` (ou combinação imediata no inventário) |

---

## 5. Matriz de Itens do Inventário em Grade (`6 × 4`)

| ID | Nome (pt-BR) | Dimensão | Rotacionável | Stack Máx | Ações Disponíveis | Descrição de Exame (pt-BR) |
| :--- | :--- | :---: | :---: | :---: | :--- | :--- |
| `revolver_38` | Revólver .38 | `2 × 2` | Sim | `1` (6 câmaras) | Equipar, Examinar, Combinar (com Munição) | *"Revólver de serviço oxidado. O tambor gira com peso metálico seco."* |
| `gravador_fita` | Gravador Portátil | `2 × 1` | Sim | `1` | Usar (Reproduzir), Examinar, Combinar (com Fitas) | *"Gravador de campo da Miriam. Cabeçote calibrado para fitas magnéticas antigas."* |
| `fita_01` | Fita #01: Voz de Clara | `1 × 1` | Não | `1` | Usar / Ouvir, Examinar | *"Etiqueta datilografada: 'TRIAGEM 04 — CLARA'. A voz soa idêntica a uma irmã que Miriam não recorda."* |
| `municao_38` | Cartuchos .38 | `1 × 1` | Não | `12` | Combinar (com Revólver), Examinar | *"Munição de chumbo ponta oca. Escassa o suficiente para exigir calma antes do gatilho."* |
| `kit_medico` | Kit de Campo | `1 × 2` | Sim | `1` | Usar (`+50 HP`), Examinar, Descartar | *"Compressa estéril presa com esparadrapo e frasco antisséptico."* |
| `gaze_esteril` | Gaze Estéril *(planejado pós-vertical-slice)* | `1 × 1` | Não | `2` | Usar (`+18 HP`), Combinar (com Antisséptico) | *"Rolo de atadura limpa com cheiro fraco de iodo."* |
| `antisseptico` | Solução Antisséptica *(planejado pós-vertical-slice)* | `1 × 1` | Não | `1` | Usar (`+20 HP`), Combinar (com Gaze) | *"Frasco âmbar de farmácia hospitalar. Pode ser combinado com gaze para ampliar efeito."* |
| `chave_ala_oeste` | Chave da Ala Oeste | `1 × 1` | Não | `1` | Examinar *(não descartável)* | *"Chave pesada de latão com plaqueta gravada: 'ALA OESTE — CORREDOR B'."* |

---

## 6. Critérios de Aceite do Vertical Slice (Definition of Done)

1. **Estética `640×360` impecável:** Zero borrões, zero fontes fora da grade de pixel, leitura clara de paredes, balcão, luz quente e cone da lanterna.
2. **Peso e Câmera:** Movimentação com inércia nítida, look-ahead perceptível ao segurar mira e micro-shake coerente.
3. **Mira Cadenciada:** Diferença clara e tátil entre tiro apressado (dispersão larga, dano baixo) e tiro com **Foco Crítico** (travamento âmbar, precisão cirúrgica, *stagger*).
4. **Inventário `6×4` completo:** Drag & drop, rotação com `R` sem falso-bloqueio de auto-colisão, combinar munição/cura e examinar em pt-BR.
5. **Loop Investigativo Completo:** Coletar e ouvir Fita #01 -> enfrentar/desviar do Eco da Triagem -> coletar Chave da Ala Oeste -> destrancar Porta da Ala Oeste.
6. **Nota `>= 9.0`** no Avaliador (`tier flash`) antes da promoção para `src/`.
