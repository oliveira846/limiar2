# Especificação da Protagonista & Pipeline Google Flow (`preview/protagonist_sprite_spec.md`)

> **Alvo:** Protagonista ruiva (Miriam — *Limiar 2*) em Hi-Bit Pixel Art estilo *Eastward × Signalis*  
> **Fontes atuais (raiz do repositório):**
> - [`Woman_walking_in_place_56a602ec_1080p.mp4`](../Woman_walking_in_place_56a602ec_1080p.mp4) — Caminhada Frente 3/4 (`SE`, 30° isométrico, Chroma Blue `#0055F8`, 1920×1080, 24 fps, 143 frames)
> - [`Redheaded_survivor_walking_in_place_6c207c36_1080p.mp4`](../Redheaded_survivor_walking_in_place_6c207c36_1080p.mp4) — Caminhada Costas 3/4 (`NE`, 30° isométrico, Chroma Blue `#0055F8`, 1920×1080, 24 fps, 143 frames)
> **Saída Preview:** `preview/assets/player_iso.png`, `preview/assets/player_iso_n.png`, `preview/assets/player_iso.json`  
> **Promoção (somente após `PG-03 >= 9.0`):** `src/assets/sprites/`

---

## 1. Contrato de Grade, Escala & Zero Mixels (`640×360`)

Para eliminar completamente *mixels* no viewport nativo `640×360` (`stretch/mode="viewport"`, `Nearest`, `snap_2d_transforms_to_pixel=true`), a spritesheet é renderizada na Godot **em escala exata `1:1`** (`scale = Vector2(1, 1)`):

| Parâmetro | Valor Oficial | Racional |
| :--- | :---: | :--- |
| Dimensão da célula | **`64 × 64 px`** | Margem generosa para animações futuras (mira, faca, agachada) sem recorte. |
| Dimensão da folha (`player_iso.png`) | **`512 × 256 px`** | `8 colunas × 4 linhas` (32 células totais, `Nearest`, alfa binário `0/255`). |
| Pivô fixo nos pés | **`(32, 60)`** | `offset = Vector2(-32, -60)` no `Sprite2D` (`centered = false`). Como `x = 32` é o centro exato da célula `64px`, `flip_h = true` mantém os pés cravados em `(0, 0)` com **zero deslocamento lateral**! |
| Altura visual útil | **`40–43 px`** efetivos (`target_h = 45 px`) | ~37 px corpo + ~5 px rabo de cavalo alto (`y = 16..59`). Encaixa com naturalidade sobre os ladrilhos `32×16`, ultrapassa o balcão (`11 px` face vertical / `27 px` prisma total) mostrando cachecol/rosto/óculos e mantém silhueta heroica estilo *Eastward* ao lado das paredes (`22 px` face vertical / `38 px` prisma total). |
| Reforço de proporção *Eastward* | **`1.12×` horizontal** | Silhueta menos esguia/vertical, ampliando leitura de cabeça, óculos, cachecol, ombros e mochila em `640×360`. |
| Escala na Godot | **`Vector2(1, 1)`** | Razão pixel-a-pixel exata (`1:1`), **zero mixels**. |

---

## 2. As 5 Melhorias de Qualidade Aplicadas (Zero "IA Slop")

1. **Fim da *Pixel Soup* (Paleta Curada Fixa de 22 Cores estilo Aseprite):**
   - Remoção do Chroma Blue + *despill* em 1080p **antes** de qualquer redução.
   - Redução *mask-weighted* (pré-multiplicada pelo alfa) impedindo sangramento do azul de fundo nas bordas.
   - Quantização travada por rampa de material para **exatamente 22 cores curadas** (3–4 tons por material) + 2 passagens de eliminação de pixels órfãos isolados (preservando detalhes faciais/olhos).
   - *Sel-Out* (contorno colorido seletivo por material) no perímetro da silhueta — **zero contorno preto chapado `#000000`** estilo recorte de revista.
2. **Leitura Superior no Escuro (`#151c2b` de Santa Áurea):**
   - Preservação e realce seletivo de brilho quente nos pontos focais: **cabelo ruivo vibrante**, **óculos vintage amarelos**, **cachecol mostarda de tricô** e **rosto**.
   - Harmonização fria em azul-ardósia nas sombras da **calça cargo grafite**, **jaqueta militar verde-oliva** e **contorno inferior**, mantendo a **mochila de lona marrom** em tons terrosos quentes sem contaminar com cinza-azulado.
3. **Proporção Expressiva Estilo *Eastward*:**
   - Largura ajustada em **`1.12×`** com limiar de alfa sólido (`>= 0.42`) e limpeza de picos de 1px, mantendo tornozelos, botas, braços, mochila e cabeça encorpados e nítidos em `640×360`.
4. **Correção do Leve Giro nos Frames 7–8 de `walk_front`:**
   - Em vez de usar os extremos de entrada/saída do vídeo (onde a personagem faz transição com a pose parada), selecionamos janelas de estado estacionário auditadas com menor erro de fechamento cíclico (`rgbErr = 1.71`, `hcStd = 0.58`) e orientação de tronco **100% travada em 3/4**:
     - `walk_front` (SE 3/4): frames **`[75, 79, 83, 87, 90, 94, 98, 102]`** (período `P = 31`, contatos de pé nos índices **`1`** e **`5`**).
     - `walk_back` (NE 3/4): frames **`[75, 78, 82, 85, 88, 91, 94, 98]`** (período `P = 26`, contatos de pé nos índices **`1`** e **`5`**).
5. **Arquitetura Extensível para Vídeos Dedicados Futuros (`videos_flow/`):**
   - `idle_front` e `idle_back` usam a pose real em pé de alerta já presente no frame `f000` de ambos os vídeos (com respiração sutil de 1px em 4 frames), evitando frames congelados no meio da passada.
   - `tools/extract_flow_walk.py` aceita vídeos dedicados opcionais em `videos_flow/` (`idle_front.mp4`, `idle_back.mp4`, `aim_front.mp4`, `aim_back.mp4`, `run_front.mp4`, `run_back.mp4`, `crouch_front.mp4`, `melee_front.mp4`), substituindo automaticamente as faixas derivadas assim que o criador gravar novos clipes no Google Flow.

---

## 3. Paleta Curada Oficial (22 Cores Exatas — Aseprite)

| Índice | Token | Hex | Material / Rampa | Função no Escuro (`#151c2b`) |
| :---: | :--- | :---: | :--- | :--- |
| `00` | `HAIR_HI` | `#f57238` | Cabelo Ruivo (Luz) | Âncora quente luminosa no topo da silhueta |
| `01` | `HAIR_MID` | `#ca4428` | Cabelo Ruivo (Base) | Massa principal do rabo de cavalo alto |
| `02` | `HAIR_SHAD` | `#8a2824` | Cabelo Ruivo (Sombra) | Volume interno das mechas |
| `03` | `HAIR_DARK` | `#4e1a22` | Cabelo Ruivo (Sel-Out) | Contorno vinho-cobre do cabelo |
| `04` | `SCARF_HI` | `#f8ce52` | Óculos / Cachecol (Luz) | Lentes dos goggles e brilho dourado do tricô |
| `05` | `SCARF_MID` | `#d69832` | Óculos / Cachecol (Base) | Mostarda quente de alto contraste |
| `06` | `SCARF_SHAD` | `#905c24` | Óculos / Cachecol (Sombra) | Dobras e *sel-out* ocre-âmbar |
| `07` | `SKIN_HI` | `#f8d6b8` | Pele (Luz) | Leitura nítida do rosto sob a lanterna |
| `08` | `SKIN_MID` | `#dea888` | Pele (Base) | Tom natural da face e mãos |
| `09` | `SKIN_SHAD` | `#a06a5e` | Pele (Sombra) | Sombra suave de queixo e pescoço |
| `10` | `JACKET_HI` | `#889460` | Jaqueta / Saco de Dormir (Luz) | Dobras superiores verde-oliva |
| `11` | `JACKET_MID` | `#5a684a` | Jaqueta / Saco de Dormir (Base) | Corpo da jaqueta militar e rolo superior |
| `12` | `JACKET_SHAD` | `#34423a` | Jaqueta (Sombra Fria) | Transição harmonizada ao azul-ardósia |
| `13` | `PACK_HI` | `#ac7a50` | Mochila / Botas (Luz) | Lona marrom iluminada e fivelas |
| `14` | `PACK_MID` | `#7a5236` | Mochila / Botas (Base) | Corpo da mochila de sobrevivência |
| `15` | `PACK_SHAD` | `#4a3026` | Mochila / Botas (Sombra) | Bolsos fundos e couro das botas |
| `16` | `PANTS_HI` | `#546076` | Calça Cargo (Luz) | Pregas da calça grafite azulada |
| `17` | `PANTS_MID` | `#343e54` | Calça Cargo (Base) | Grafite ardósia integrado à sala |
| `18` | `PANTS_SHAD` | `#1e2638` | Calça Cargo (Sombra) | Sombra fria profunda das pernas |
| `19` | `OUTLINE_WARM` | `#301c22` | *Sel-Out* Quente | Contorno ameixa-escuro (cabelo/mochila/pele) |
| `20` | `OUTLINE_COOL` | `#161c2c` | *Sel-Out* Frio | Contorno ardósia-abissal (botas/calça/base) |
| `21` | `EYE_LIGHT` | `#f2ece0` | Brilho Ocular / Lente | Micro reflexo facial (restrito à zona da cabeça) |

---

## 4. Layout da Spritesheet (`512 × 256 px`, células `64 × 64 px`)

| Linha | `y` (`px`) | Colunas | Animação | Frames | FPS | Passos (`footstep_frames`) | Direção Base (Flip) |
| :---: | :---: | :---: | :--- | :---: | :---: | :---: | :--- |
| `0` | `0` | `0..7` | `walk_front` | `8` | `10.0` | `[1, 5]` | `SE` (`flip_h` → `SW`) |
| `1` | `64` | `0..7` | `walk_back` | `8` | `10.0` | `[1, 5]` | `NE` (`flip_h` → `NW`) |
| `2` | `128` | `0..3` | `idle_front` | `4` | `4.5` | `[]` | `SE` (`flip_h` → `SW`) |
| `2` | `128` | `4..5` | `aim_front` | `2` | `3.5` | `[]` | `SE` (`flip_h` → `SW`) |
| `3` | `192` | `0..3` | `idle_back` | `4` | `4.5` | `[]` | `NE` (`flip_h` → `NW`) |
| `3` | `192` | `4..5` | `aim_back` | `2` | `3.5` | `[]` | `NE` (`flip_h` → `NW`) |

---

## 5. Normal Map 2.5D (`player_iso_n.png`) & Integração Godot 4.4.1 (`GL Compatibility`)

- **Formato:** `512 × 256 px`, RGBA8, mesma máscara alfa binária (`0` ou `255`) de `player_iso.png`.
- **Convenção Godot 4 2D (`CanvasTexture`):**
  - `R` (`+X` direita), `G` (`+Y` baixo; leve viés `-Y` para captar luz de teto/luminária), `B` (`+Z` câmera, `> 0.5`).
  - Combina curvatura cilíndrica por transformada de distância da silhueta (`78%`) + micro-relevo de luminância das dobras (`22%`).
- **Iluminação compatível na Godot:**
  - `Sprite2D.texture` usa `CanvasTexture` com `diffuse_texture = player_iso.png`, `normal_texture = player_iso_n.png` e `texture_filter = TEXTURE_FILTER_NEAREST`.
  - Todos os `PointLight2D` do mundo (`PersonalHalo`, `FlashlightCone`, `LampTungstenLight`, `MuzzleLight`) recebem `height > 0` (`24.0`–`44.0`) para iluminação volumétrica 2.5D sem escurecimento invertido.
  - Sombra projetada da silhueta no chão (`CastShadow` sob os pés) + shader `hit_flash.gdshader` 100% compatível com `gl_compatibility` / WebGL2.

---

## 6. Critérios de Aceite (`tools/validate_assets.py` + `PG-03 >= 9.0`)

1. **Alfa 100% binário:** Zero pixels com `0 < alpha < 255` em `player_iso.png` e `player_iso_n.png`.
2. **Paleta travada:** `<= 22` cores opacas únicas, 100% contidas na tabela oficial; zero `#000000` puro e zero chroma-blue residual.
3. **Sem *pixel soup*:** Taxa de pixels órfãos isolados `< 1.5%` (excetuando micro-detalhes faciais).
4. **Pivô e alinhamento:** Pés ancorados em `y ∈ [58, 60]` e centro horizontal estável (`x ∈ [30, 34]`) em todos os frames; zero giro de tronco nos frames 7–8 de `walk_front`.
5. **Normal Map válido:** 100% de correspondência de máscara alfa com o difuso e vetores normais unitários válidos (`0.95 <= |n| <= 1.05`, `nz >= 0.45`).
6. **Preview interativo `640×360`:** `preview/protagonist_preview.html` demonstrando Antes × Depois, iluminação Normal Map em tempo real no escuro de Santa Áurea, passos nos frames `[1, 5]` e inspeção frame-a-frame.
