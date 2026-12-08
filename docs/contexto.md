# Limiar 2 — Documento Mestre de Contexto e Arquitetura (`docs/contexto.md`)

> **Status do Projeto:** Fase 2 — Vertical Slice promovido para `src/` (`PG-02: 9.5 / 10`, `RG-02: 9.5 / 10`) + Protagonista Ruiva `64×64` (paleta Aseprite 22 cores + Normal Map 2.5D) aprovada (`PG-03: 9.4 / 10`, `RG-03: 9.5 / 10`) e integrada em `src/`.  
> **Engine Alvo:** Godot `4.4.1-stable` (`GL Compatibility`, Web Single-Threaded).  
> **Resolução Nativa:** `640×360` (16:9 pixel-perfect, filtro `Nearest`).  
> **Repositório:** `https://github.com/oliveira846/limiar2`  
> **Deploy Público:** `https://oliveira846.github.io/limiar2/`

---

## 1. Visão do Jogo e Universo Narrativo

**Limiar 2** é um *survival horror* isométrico investigativo construído em Godot 4.4.1. Ele expande o universo de *Limiar*, acompanhando **Miriam** (jovem sobrevivente ruiva de rabo de cavalo alto, óculos vintage amarelos na testa, cachecol mostarda de tricô, jaqueta militar verde-oliva, mochila de lona marrom com saco de dormir verde enrolado, calça cargo grafite e botas marrons), uma restauradora de áudio forense que retorna à cidade abandonada de **Santa Áurea** após receber uma fita cassete anônima contendo a voz de uma irmã que ela não se lembra de ter tido.

Em Santa Áurea, gravações magnéticas, arquivos clínicos e lembranças humanas contam versões incompatíveis da mesma realidade. Cada fita restaurada revela pistas ambientais e distorce a fronteira entre memória e registro físico.

### Pipeline da Protagonista (`Google Flow -> Pixel Art 64×64`)
- Extração determinística em [`tools/extract_flow_walk.py`](../tools/extract_flow_walk.py) e auditoria anti-*IA slop* em [`tools/validate_assets.py`](../tools/validate_assets.py) sobre os vídeos Chroma Blue (`1080p`, 30° isométrico).
- Spritesheet `512×256` (`8×4` células `64×64`, pivô fixo nos pés `(32, 60)`, escala `1:1` sem *mixels*), paleta fixa curada de **22 cores** estilo Aseprite (*sel-out* colorido, zero `#000000` chapado, alfa `0/255`), proporção *Eastward* (`1.12×`), ciclos `walk_front`/`walk_back` sem giro nos frames 7–8 com passos sincronizados em `[1, 5]`, e Normal Map 2.5D (`player_iso_n.png`) via `CanvasTexture` + `PointLight2D.height > 0` + [`src/shaders/hit_flash.gdshader`](../src/shaders/hit_flash.gdshader).
- Especificação completa em [`preview/protagonist_sprite_spec.md`](../preview/protagonist_sprite_spec.md) e preview interativo em [`preview/protagonist_preview.html`](../preview/protagonist_preview.html).

### Escopo do Vertical Slice
O primeiro marco jogável (*Vertical Slice*) concentra-se na **Recepção do Sanatório / Hotel Santa Áurea**:
- Exploração com lanterna direcional em ambiente opressivo.
- Coleta e reprodução da **Fita #01 ("Voz de Clara")** no balcão da recepção.
- Gerenciamento tático de recursos em **inventário em grade `6×4`**.
- Enfrentamento ou evasão de uma entidade hostil (**Eco da Triagem**) utilizando **mira cadenciada**.
- Desbloqueio da **Porta da Ala Oeste** mediante exame de pistas e uso de chave física.

---

## 2. Os Cinco Pilares Estéticos e Mecânicos

| Referência | Contribuição Direta para *Limiar 2* |
| :--- | :--- |
| **Eastward** | Pixel art densa em baixa resolução (`640×360`), paleta com sombras frias em azul-ardósia contrastando com luzes quentes de tungstênio/âmbar, profundidade por camadas e partículas atmosféricas sutis. |
| **Resident Evil** | Tensão clássica de sobrevivência: munição escassa, portas trancadas com chaves temáticas, combinação de suprimentos, ritmo deliberado e vulnerabilidade ao entrar em salas desconhecidas. |
| **The Last of Us** | Peso corporal na movimentação (inércia na partida e frenagem), lentidão tática ao erguer a arma, recuo palpável, disparos punitivos quando apressados e sensação física de impacto. |
| **Signalis** | Horror psicológico melancólico, estética industrial/clínica dos anos 80–90, interface diegética fria em grade com acentos vermelho-carmesim, âmbar e ciano-fósforo, monitor cardíaco (ECG) e leituras documentais. |
| **Enigma do Medo** | Exploração investigativa isométrica guiada pelo cone da lanterna, pontos de inspeção contextuais, escuta ativa de fitas/registros e decifração ambiental de pistas. |

---

## 3. Especificações Técnicas (Godot 4.4.1 & Web Single-Threaded)

### 3.1. Display e Pixel Art (`project.godot`)
- **Viewport Base:** `640 × 360` (`display/window/size/viewport_width = 640`, `viewport_height = 360`).
- **Stretch Mode:** `viewport` (`display/window/stretch/mode = "viewport"`).
- **Stretch Aspect:** `keep` (`display/window/stretch/aspect = "keep"`, preservando 16:9 com *letterbox* limpo).
- **Filtro Padrão de Texturas:** `Nearest` (`rendering/textures/canvas_textures/default_texture_filter = 0`) — proibido filtro linear em sprites, tiles ou UI pixelada.
- **Snap de Pixel:** `rendering/2d/snap/snap_2d_transforms_to_pixel = true` e `snap_2d_vertices_to_pixel = true` para evitar cintilação (*shimmering*) subpixel.

### 3.2. Renderização e Compatibilidade Web
- **Renderer:** `gl_compatibility` (`rendering/renderer/rendering_method = "gl_compatibility"` e `rendering_method.mobile = "gl_compatibility"`).
- **Exportação Web Single-Threaded:** `variant/thread_support = false` no `export_presets.cfg`.
  - **Motivo arquitetural:** O GitHub Pages não permite configurar cabeçalhos HTTP `Cross-Origin-Opener-Policy: same-origin` (COOP) nem `Cross-Origin-Embedder-Policy: require-corp` (COEP), necessários para `SharedArrayBuffer`. Desativar threads garante execução nativa imediata em todos os navegadores modernos diretamente na URL do GitHub Pages.
- **Áudio em Single-Thread:** Proibido usar `AudioStreamGenerator` em tempo real no loop principal (risco de *buffer underrun* sem thread dedicada). Todo SFX/ambiente deve usar `AudioStreamWAV` (PCM pré-carregado/pré-sintetizado) ou `.ogg` curtos via `AudioStreamPlayer` / `AudioStreamPlayer2D`.
- **Idioma:** Todos os textos de UI, pistas, nomes de itens, legendas e documentação devem ser escritos em **português brasileiro (pt-BR)**.

---

## 4. Projeção Isométrica `2:1`, Câmera e Movimentação com Peso

### 4.1. Projeção Isométrica `2:1`
- **Dimensão lógica do tile:** `32 × 16` pixels.
- **Conversão Grade → Mundo (`px`):**
  - `iso_x = (grid_x - grid_y) * 16.0`
  - `iso_y = (grid_x + grid_y) * 8.0`
- **Conversão Mundo (`px`) → Grade:**
  - `grid_x = (iso_x / 16.0 + iso_y / 8.0) * 0.5`
  - `grid_y = (iso_y / 8.0 - iso_x / 16.0) * 0.5`
- **Ordenação de Profundidade (`Y-Sort`):**
  - O nó raiz do cenário (`LevelYSort`) deve operar com `y_sort_enabled = true`.
  - Todo sprite de personagem, mobília, pilar ou item no chão deve ter seu ponto de origem (`offset` / pivô) alinhado exatamente à **base de contato com o piso**.
- **Iluminação e Lanterna Direcional:**
  - Camada escura global (`CanvasModulate` em azul-ardósia abissal `#0d121c`) combinada com luzes pontuais quentes (`PointLight2D` em tungstênio `#ff9e4a`) e o cone direcional da lanterna da Miriam orientado em direção ao cursor no espaço do mundo isométrico.

### 4.2. Câmera Tática
- **Suavização exponencial:** `cam_pos = cam_pos.lerp(target_pos, 1.0 - exp(-follow_speed * delta))` com `follow_speed = 7.5`.
- **Look-Ahead na Mira:**
  - Em exploração livre: deslocamento sutil (`max_offset = 18 px`) em direção ao cursor/lanterna.
  - Em modo de mira (`RMB` / `Shift`): deslocamento ampliado (`max_offset = 44 px`) na direção do vetor de mira, permitindo enxergar corredores à frente mantendo Miriam fora do centro absoluto.
- **Micro Screen Shake:**
  - Sistema baseado em `trauma` ∈ `[0.0, 1.0]` com decaimento quadrático (`trauma = max(0.0, trauma - decay * delta)`).
  - Amplitudes sutis para manter legibilidade em `640×360`: disparo focado (`trauma += 0.22`, máx `2 px`), disparo apressado (`trauma += 0.40`, máx `4 px`), dano recebido (`trauma += 0.65`, máx `5 px`).

### 4.3. Movimentação com Peso Corporal (Estilo *TLOU* / *RE*)
- **Vetor isométrico normalizado:** Input WASD/Setas normalizado no plano da tela e compensado para não acelerar na diagonal (`input_dir.normalized()`).
- **Parâmetros de Inércia:**
  - `MAX_SPEED_WALK = 76.0 px/s`
  - `MAX_SPEED_AIM = 34.0 px/s` (45% da velocidade de caminhada — peso tático ao sustentar o revólver)
  - `ACCEL = 620.0 px/s²` (tempo até velocidade plena ~`0.12 s`)
  - `FRICTION = 780.0 px/s²` (desaceleração firme ao soltar teclas, sem deslizar como gelo)
  - `TURN_DRAG = 0.85` (micro-frenagem em inversões bruscas de `180°`).

---

## 5. Especificação Matemática da Mira Cadenciada (*Aim Focus*)

A mira cadenciada recompensa paciência e posicionamento sob pressão, penalizando tiros em pânico.

### 5.1. Variáveis de Estado
- `is_aiming: bool` — Ativo enquanto o jogador segura `Botão Direito (RMB)` ou `Shift`.
- `focus: float ∈ [0.0, 1.0]` — Nível de concentração da mira.
- `recoil_penalty: float ∈ [0.0, 1.0]` — Penalidade transitória após disparo.

### 5.2. Taxas de Convergência e Decaimento
| Condição do Jogador | Taxa de `focus` (`Δ/s`) | Observação |
| :--- | :---: | :--- |
| Mirando **parado** (`speed < 6 px/s`) | `+0.72 / s` | Atinge `1.0` em ~`1.39 s` |
| Mirando **em movimento** | `+0.30 / s` | Foco mais lento (~`3.33 s`), penaliza "andar e atirar" |
| Soltar botão de mira | `-1.90 / s` | Perde postura rapidamente |
| Tiro disparado | `focus = max(0.0, focus - 0.62)` | Quebra o alinhamento exigindo nova cadência |

### 5.3. Curva de Dispersão, Dano e Estado Crítico
- **Ângulo de dispersão máxima (`focus = 0.0`):** `θ_max = 14.0°` (cone largo, tiro apressado pode errar até a média distância).
- **Ângulo de dispersão mínima (`focus = 1.0`):** `θ_min = 1.0°` (precisão cirúrgica).
- **Fórmula de dispersão:**
  `spread_deg(focus) = θ_min + (θ_max - θ_min) * pow(1.0 - focus, 1.45)`
- **Patamares Táticos:**
  - `focus < 0.45` — **Tiro Apressado:** Dano base (`22`), sem *stagger*, dispersão alta (`> 6.5°`), *shake* alto.
  - `0.45 <= focus < 0.95` — **Mira Estabilizada:** Dano padrão (`30`), *stagger* leve (`0.18 s`).
  - `focus >= 0.95` — **Foco Crítico (Travado):** Indicador visual muda para âmbar/ouro técnico (`#e5a93c`), dano multiplicado para `52` (`~1.73×`), *stagger* garantido (`0.45 s`) e perfuração/impacto seco na anomalia.

---

## 6. Especificação Completa do Inventário em Grade (`6×4`)

Inspirado diretamente em *Resident Evil 4* e *Signalis*, o inventário é uma grade física limitada que exige organização espacial sob tensão.

### 6.1. Estrutura de Dados
- **Dimensões da Grade:** `GRID_COLS = 6`, `GRID_ROWS = 4` (`24` células totais).
- **Tamanho Visual no Viewport `640×360`:** Cada célula mede `28 × 28 px` (grade total `168 × 112 px`, com bordas de `1 px` e folga confortável para o painel de inspeção ao lado).
- **Representação:**
  - Matriz `grid[y][x]` armazenando `null` ou referência ao `item_instance_id`.
  - Cada item possui: `id`, `name_pt`, `category` (`arma`, `municao`, `cura`, `chave`, `pista`), `base_w`, `base_h`, `rotated: bool`, `grid_x`, `grid_y`, `stack_count`, `max_stack`, `description_pt`.
  - Dimensão efetiva: `eff_w = rotated ? base_h : base_w`, `eff_h = rotated ? base_w : base_h`.

### 6.2. Regras de Interação
1. **Abrir / Fechar (`Tab` ou `I`):** Pausa a ação da cena de exploração (ou ativa câmera de inspeção diegética) e exibe o terminal de inventário.
2. **Arrastar e Soltar (*Drag & Drop*):**
   - Ao iniciar arraste, as células originais do item ficam logicamente livres para validação (evitando falso bloqueio contra si mesmo).
   - O cursor projeta o retângulo `eff_w × eff_h` sobre a grade: destaque **ciano/verde** se válido, **vermelho-carmesim** se colidir com outro item ou exceder `[0..5, 0..3]`.
3. **Rotação (`R`):**
   - Pode ser pressionado **durante o arraste** ou com um **item selecionado**.
   - Troca `eff_w ↔ eff_h`. Se o item estiver posicionado na grade e a rotação bater na borda direita/inferior por 1 célula, aplica *nudging* atômico (`-1` em X ou Y se livre); caso contrário, bloqueia a rotação com feedback sonoro/visual sem corromper a matriz.
4. **Ações Contextuais:**
   - **Usar:** Cura HP (Kit Médico / Ampola), reproduz Fita #01 no Gravador ou equipa arma principal.
   - **Combinar:** Permite unir itens compatíveis (ex.: `Munição .38` + `Revólver .38` = recarrega tambor e libera célula se zerar; `Gaze Estéril` + `Antisséptico` = `Kit Médico 1×2`).
   - **Examinar:** Exibe ilustração ampliada e texto investigativo/clínico completo no painel direito.
   - **Descartar:** Bloqueado para itens-chave (`chave`, `pista` essencial) para evitar *soft-lock*.

---

## 7. Arquitetura de Pastas (`preview/` vs `src/`)

A separação física entre prototipagem validada e código de produção é obrigatória:

```text
limiar2/
├── AGENTS.md                        # Regras vinculantes para qualquer agente
├── README.md                        # Visão geral do repositório
├── docs/
│   ├── contexto.md                  # Este documento mestre
│   └── erros.md                     # Diário vivo de erros, causas e prevenções
├── preview/                         # FASE PREVIEW (nasce aqui antes de src/)
│   ├── README.md                    # Fluxo preview -> Avaliador -> src/
│   ├── vertical_slice_spec.md       # Spec numérica, mapa e tabela de itens
│   ├── art_direction_preview.html   # Contrato visual interativo 640x360
│   └── (outros previews futuros)
└── src/                             # SOMENTE após Preview Gate >= 9.0
    ├── project.godot
    ├── export_presets.cfg
    ├── scenes/
    ├── scripts/
    ├── resources/
    ├── shaders/
    └── assets/
```

**Regra Estrita (`preview/` antes de `src/`):**
Nenhuma cena, shader, sistema de UI ou mecânica entra em `src/` sem antes possuir especificação e/ou protótipo interativo em `preview/` avaliado com nota **`>= 9.0`**.

---

## 8. Protocolo Multi-Agentes (`tier flash`) e Rubrica do Avaliador (`>= 9.0`)

### 8.1. Fluxo Multi-Agentes
Toda entrega relevante deve operar com divisão clara de papéis em **tier `flash`** para máxima velocidade com controle rigoroso de qualidade:
1. **Arquiteto / Spec:** Atualiza `docs/contexto.md`, `preview/*.md` e contratos de dados.
2. **Designer Visual / Preview:** Constrói ou refina o contrato visual em `preview/*.html` ou mockups `640×360`.
3. **Implementador Godot:** Promove apenas itens aprovados para `src/` respeitando `GL Compatibility`, `640×360`, `Nearest` e single-thread.
4. **QA / Verifier:** Executa validação sintática, Godot `--headless --quit` e checagem de `docs/erros.md`.
5. **Avaliador Independente (Tier `flash`, nota 1–10):** Audita a entrega sem condescendência contra a rubrica abaixo.

### 8.2. Rubrica do Avaliador (Corte Obrigatório `>= 9.0`)
| Critério | Peso | Exigência para Nota >= 9.0 |
| :--- | :---: | :--- |
| **1. Fidelidade Estética & `640×360`** | `2.5` | Pixel art nítida, iluminação quente/fria coerente (Eastward/Signalis), zero borrões ou fontes fora de escala. |
| **2. Mecânica & *Game Feel*** | `2.5` | Peso corporal perceptível, câmera com look-ahead, mira cadenciada responsiva, inventário `6×4` funcional sem falhas de rotação/colisão. |
| **3. Arquitetura & Web Single-Thread** | `2.0` | Zero violações de `gl_compatibility`, `variant/thread_support=false`, sem `AudioStreamGenerator`, código limpo e modular. |
| **4. UI Diegética & Narrativa pt-BR** | `1.5` | Textos imersivos em pt-BR (Miriam / Santa Áurea), ECG, tambor e inspeções sem placeholders nem jargão genérico. |
| **5. Confiabilidade & Documentação** | `1.5` | Zero erros de console/headless, `docs/contexto.md` e `docs/erros.md` atualizados e aderência ao `AGENTS.md`. |

### 8.3. Os Dois Gates Obrigatórios
- **Preview Gate (`>= 9.0`):** Bloqueia a criação ou modificação em `src/`. Se nota `< 9.0`, corrige em `preview/` e reavalia.
- **Release Gate (`>= 9.0`):** Bloqueia a conclusão da tarefa e o deploy final no GitHub Pages. Exige validação headless, ausência de regressões e nota `>= 9.0`.

---

## 9. Pipeline GitHub Pages Web Single-Threaded

Quando `src/` for promovido e o workflow de CI/CD for configurado:
1. **Preset Web (`src/export_presets.cfg`):**
   - `export_path="../build/web/index.html"` (gera a saída na pasta raiz `build/web/`).
   - `variant/thread_support=false` (Web single-threaded, sem dependência de COOP/COEP).
2. **Workflow `.github/workflows/deploy-web.yml`:**
   - Baixa Godot `4.4.1-stable` Linux headless e os *Export Templates* `4.4.1-stable`.
   - Exporta o preset `"Web"` executando exatamente:
     `godot --headless --path src --export-release "Web" ../build/web/index.html`
   - Cria o arquivo vazio `.nojekyll` dentro da pasta de saída (`touch build/web/.nojekyll`) antes de empacotar o artifact do GitHub Pages.
   - Faz deploy via `actions/upload-pages-artifact` (apontando para `build/web`) + `actions/deploy-pages` para `https://oliveira846.github.io/limiar2/`.

---

## 10. Comando PowerShell Obrigatório para Walkthroughs

> **REGRA INEGOCIÁVEL DE ENTREGA:** Ao final de **todo walkthrough** entregue ao usuário neste projeto, é obrigatório incluir exatamente o comando PowerShell de 1 linha abaixo (adaptando apenas os argumentos de `--path` / cena se aplicável, mantendo intacto o caminho do executável Godot 4.4.1):

```powershell
& "C:\Users\deoli\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.4.1-stable_win64.exe" --path "$PWD\src"
```
