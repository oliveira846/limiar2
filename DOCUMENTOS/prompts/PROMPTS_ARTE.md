# Prompts Validados de Arte & Vídeo (`DOCUMENTOS/prompts/PROMPTS_ARTE.md`)

> **Regra de ouro:** sempre anexar a imagem de referência correta na ordem indicada. Para a protagonista ruiva, usar **SEMPRE Chroma Blue (`#0044FF`)** — nunca verde, por causa da jaqueta militar verde-oliva.

---

## 1. Protagonista — Google Flow (Chroma Blue `#0044FF`, 30° Isométrico)

### 1.1. Base Frente 3/4 (IMG A — anexar foto de referência da protagonista como Ingredient)
```text
Full-body 2D indie game character sprite of the exact same redheaded young female survival-horror protagonist from the reference image, viewed from a strict 30-degree elevated isometric three-quarter top-down angle facing down-right (southeast). She has messy fiery auburn-red hair in a high ponytail, vintage brass-yellow goggles on her forehead, a weathered mustard-yellow knit scarf, an olive-green military field jacket, a large worn brown canvas survival backpack with a rolled olive sleeping bag on top and bottom, dark charcoal cargo pants, and dark brown lace-up combat boots. Standing in a natural alert idle stance with feet aligned to an isometric 2:1 ground plane. Clean Hi-Bit Eastward indie game art style with crisp cel-shaded color clusters, subtle colored outlines (sel-out, no thick pure black sticker outline), muted moody survival-horror palette with cool slate-blue shadows. Character centered taking 65% of frame height with generous margin on all sides. Background is 100% pure flat uniform solid chroma-key royal blue (#0044FF) void with NO floor, NO ground shadow, NO gradient, NO vignette, NO props, NO text. Crisp sharp edges, zero blur.
```

### 1.2. Base Costas 3/4 (IMG B — anexar IMG A como referência)
```text
Full-body 2D indie game character sprite of the exact same redheaded female survival-horror protagonist from the reference image, seen strictly from the ISOMETRIC BACK three-quarter top-down angle (30-degree elevated camera looking down from above), facing up-right (northeast, away from camera). Shows the back of her messy fiery auburn-red high ponytail, yellow goggles strap, weathered mustard scarf peeking at the collar, her large detailed brown canvas survival backpack with rolled olive sleeping bag and dangling straps, olive military jacket sleeves, dark charcoal cargo pants, and dark brown combat boots aligned to a 2:1 isometric plane. Identical scale, proportions, muted Eastward cel-shaded style, and colored outlines (sel-out) as the reference image. Centered at 65% of frame height with generous margin. Background is 100% pure flat uniform solid chroma-key royal blue (#0044FF) void with NO floor, NO ground shadow, NO gradient, NO vignette, NO props, NO text. Crisp sharp edges, zero blur.
```

### 1.3. Cláusula Obrigatória de Vídeos de Animação (Google Flow — Frames to Video)
Manter em **todos** os prompts de vídeo (`walk`, `run`, `idle`, `aim`, `crouch`, `melee`):
```text
Completely locked-off static orthographic camera, zero camera movement, zero zoom, zero pan, zero tilt, action performed IN PLACE on an invisible treadmill, 30-degree elevated isometric angle, Solid flat uniform chroma-key royal blue (#0044FF) background, NO floor, NO shadow, NO dust particles, ZERO motion blur, sharp crisp edges on every single frame.
```

### 1.4. Vídeos Já Gravados (`raw_videos/`) e Próximos Slots
- **Prontos em `raw_videos/`:**
  - `Woman_walking_in_place_56a602ec_1080p.mp4` (Caminhada Frente 3/4 SE — frames estacionários `[75, 79, 83, 87, 90, 94, 98, 102]`, passos `[1, 5]`).
  - `Redheaded_survivor_walking_in_place_6c207c36_1080p.mp4` (Caminhada Costas 3/4 NE — frames estacionários `[75, 78, 82, 85, 88, 91, 94, 98]`, passos `[1, 5]`).
- **Slots futuros opcionais (salvar em `raw_videos/` com estes nomes para `tools/extract_flow_walk.py`):**
  - `idle_front.mp4`, `idle_back.mp4`, `aim_front.mp4`, `aim_back.mp4`, `run_front.mp4`, `run_back.mp4`, `crouch_front.mp4`, `melee_front.mp4`.

---

## 2. Cenário — Conceito-Alvo do Depósito Sombrio (16:9, `640×360` Hi-Bit)

Salvo em `preview/assets/warehouse_mood_concept.jpg` (usado como benchmark visual da Fase 0):
```text
Authentic 16-bit / Hi-Bit indie game pixel art screenshot at 640x360 resolution, strict 30-degree isometric 2:1 projection, Eastward pixel art craft fused with Resident Evil and Enigma do Medo survival horror atmosphere. Scene: an abandoned industrial warehouse interior plunged into dense deep indigo-slate darkness (#070b14), illuminated primarily by a single warm amber-tungsten directional flashlight cone cutting through dusty air and casting dramatic shadows, plus two subtle rare light sources: pale cold moonlight filtering softly through a high barred warehouse window on the upper-left wall, and a tiny glowing crimson emergency LED on an old rusted breaker box. Features weathered concrete floor slabs with cracks, damp dark puddle reflections, peeling muted sage-grey plaster walls revealing aged brick patches and rusted vertical pipes, a heavy locked steel industrial door on the upper-right wall, solid wooden crates with iron brackets, rusted metal shelving with dusty cans and cardboard boxes, a cracked concrete pillar with exposed rebar, and a tipped oil drum. Standing in the center-left in 3/4 isometric view is a young redheaded female survivor in a high messy auburn ponytail, brass vintage goggles on her forehead, weathered mustard knit scarf, olive military jacket, brown canvas survival backpack with rolled olive sleeping bag, dark charcoal cargo pants, and brown boots, holding a flashlight aimed into the dark aisle. Crisp pixel clusters, colored sel-out outlines (zero pure black sticker outlines), zero blur, zero UI or HUD text, cohesive muted moody palette with warm amber light vs deep cold shadow.
```
