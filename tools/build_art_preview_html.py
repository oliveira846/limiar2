#!/usr/bin/env python3
"""
Gera preview/art_bible_preview.html — Estudio Interativo Autocontido de Direcao de Arte V2 (Limiar 2)
Zero dependencias externas: embute os PNGs reais (Difuso, Normal Map 2.5D, Emissivo, Protagonista e Atlas)
+ imagem conceito redimensionada em base64, permitindo testar a lanterna 2.5D em tempo real no navegador!
"""

from __future__ import annotations

import base64
import io
import json
from pathlib import Path
from PIL import Image


def b64_png(path: Path) -> str:
    return "data:image/png;base64," + base64.b64encode(path.read_bytes()).decode("ascii")


def b64_concept_jpg(path: Path) -> str:
    if not path.exists():
        return ""
    im = Image.open(path).convert("RGB")
    im = im.resize((960, 540), Image.Resampling.LANCZOS)
    buf = io.BytesIO()
    im.save(buf, format="JPEG", quality=82, optimize=True)
    return "data:image/jpeg;base64," + base64.b64encode(buf.getvalue()).decode("ascii")


def main() -> None:
    repo_root = Path(__file__).resolve().parent.parent
    assets = repo_root / "preview/assets"
    pal_meta = json.loads((assets / "warehouse_palette.json").read_text(encoding="utf-8"))
    player_meta = json.loads((assets / "sprites/player_iso.json").read_text(encoding="utf-8"))

    # Procura conceito gerado mais recente se existir em preview/assets/warehouse_mood_concept.jpg
    concept_path = assets / "warehouse_mood_concept.jpg"
    concept_b64 = b64_concept_jpg(concept_path)

    payload = {
        "bgDiff": b64_png(assets / "diorama_bg_diff.png"),
        "bgNorm": b64_png(assets / "diorama_bg_norm.png"),
        "fgDiff": b64_png(assets / "diorama_fg_diff.png"),
        "fgNorm": b64_png(assets / "diorama_fg_norm.png"),
        "emit":   b64_png(assets / "diorama_emissive.png"),
        "darkStatic": b64_png(assets / "diorama_dark_flashlight.png"),
        "playerDiff": b64_png(assets / "sprites/player_iso.png"),
        "playerNorm": b64_png(assets / "sprites/player_iso_n.png"),
        "atlasSheet": b64_png(assets / "tileset_atlas_sheet.png"),
        "protagSheet": b64_png(assets / "protagonist_showcase_sheet.png"),
        "conceptJpg": concept_b64,
        "anchors": pal_meta["anchors"],
        "envPalette": pal_meta["palette"],
        "playerPalette": player_meta["palette"],
        "playerAnims": player_meta["animations"],
        "playerCell": [player_meta["cell_width"], player_meta["cell_height"]],
        "playerSheetW": player_meta["sheet_width"],
        "playerPivot": [player_meta["pivot"]["x"], player_meta["pivot"]["y"]],
        "audit": pal_meta["audit"],
    }

    html = f"""<!DOCTYPE html>
<html lang="pt-BR">
<head>
<meta charset="UTF-8" />
<meta name="viewport" content="width=device-width, initial-scale=1.0" />
<title>Limiar 2 (V2) — Estúdio Interativo de Direção de Arte 640×360</title>
<style>
  :root {{
    --bg: #080c14;
    --surface: #0f1624;
    --surface2: #151f32;
    --border: #26354f;
    --text: #e2e9f5;
    --muted: #8ea1bd;
    --accent: #f0b24a;
    --teal: #5fd6b6;
    --danger: #f0525c;
  }}
  * {{ box-sizing: border-box; }}
  body {{
    margin: 0;
    background: var(--bg);
    color: var(--text);
    font-family: system-ui, -apple-system, "Segoe UI", Roboto, sans-serif;
    line-height: 1.45;
  }}
  header {{
    border-bottom: 1px solid var(--border);
    background: linear-gradient(180deg, #111a2b, #0a101b);
    padding: 14px 20px;
    display: flex;
    flex-wrap: wrap;
    align-items: center;
    justify-content: space-between;
    gap: 12px;
  }}
  .brand h1 {{
    margin: 0;
    font-size: 18px;
    letter-spacing: 0.4px;
    color: #f3f7ff;
  }}
  .brand p {{
    margin: 2px 0 0;
    font-size: 12px;
    color: var(--muted);
  }}
  .badges {{
    display: flex;
    flex-wrap: wrap;
    gap: 6px;
  }}
  .badge {{
    font-size: 11px;
    font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
    padding: 3px 8px;
    border-radius: 4px;
    border: 1px solid var(--border);
    background: var(--surface2);
    color: var(--teal);
  }}
  .badge.warn {{ color: var(--accent); }}
  nav.tabs {{
    display: flex;
    flex-wrap: wrap;
    gap: 6px;
    padding: 10px 20px 0;
    border-bottom: 1px solid var(--border);
    background: var(--surface);
  }}
  nav.tabs button {{
    background: transparent;
    border: 1px solid transparent;
    border-bottom: none;
    color: var(--muted);
    padding: 8px 14px;
    font-size: 13px;
    font-weight: 600;
    cursor: pointer;
    border-radius: 6px 6px 0 0;
  }}
  nav.tabs button.active {{
    background: var(--bg);
    color: var(--accent);
    border-color: var(--border);
  }}
  main {{
    max-width: 1180px;
    margin: 0 auto;
    padding: 18px 20px 42px;
  }}
  section.tab-panel {{ display: none; }}
  section.tab-panel.active {{ display: block; }}
  .stage-wrap {{
    background: #04060c;
    border: 1px solid var(--border);
    border-radius: 8px;
    padding: 10px;
    display: flex;
    flex-direction: column;
    align-items: center;
  }}
  canvas.pixel {{
    image-rendering: -moz-crisp-edges;
    image-rendering: pixelated;
    width: 100%;
    max-width: 960px;
    aspect-ratio: 16 / 9;
    background: #060910;
    border: 1px solid #1b273d;
    cursor: crosshair;
    display: block;
  }}
  .controls-bar {{
    width: 100%;
    max-width: 960px;
    margin-top: 10px;
    display: flex;
    flex-wrap: wrap;
    gap: 8px;
    align-items: center;
    justify-content: space-between;
    font-size: 12px;
  }}
  .ctrl-group {{
    display: flex;
    flex-wrap: wrap;
    gap: 6px;
    align-items: center;
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: 6px;
    padding: 6px 10px;
  }}
  .ctrl-btn {{
    background: var(--surface2);
    border: 1px solid var(--border);
    color: var(--text);
    padding: 4px 9px;
    border-radius: 4px;
    font-size: 12px;
    cursor: pointer;
  }}
  .ctrl-btn.on {{
    background: #1a2d35;
    border-color: var(--teal);
    color: var(--teal);
  }}
  .ctrl-btn.amber.on {{
    background: #2f2314;
    border-color: var(--accent);
    color: var(--accent);
  }}
  .ctrl-btn.red.on {{
    background: #33161b;
    border-color: var(--danger);
    color: #ff7c84;
  }}
  select, input[type="range"] {{
    background: var(--surface2);
    color: var(--text);
    border: 1px solid var(--border);
    border-radius: 4px;
    padding: 3px 6px;
    font-size: 12px;
  }}
  .hint {{
    margin-top: 8px;
    font-size: 12px;
    color: var(--muted);
    text-align: center;
  }}
  .grid-2 {{
    display: grid;
    grid-template-columns: repeat(auto-fit, minmax(320px, 1fr));
    gap: 14px;
  }}
  .card {{
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: 8px;
    padding: 14px;
  }}
  .card h2 {{
    margin: 0 0 8px;
    font-size: 15px;
    color: #f3f7ff;
  }}
  .card p {{
    margin: 0 0 10px;
    font-size: 12px;
    color: var(--muted);
  }}
  img.pixel-img {{
    image-rendering: pixelated;
    width: 100%;
    height: auto;
    border: 1px solid var(--border);
    border-radius: 6px;
    background: #060910;
    display: block;
  }}
  img.concept-img {{
    width: 100%;
    height: auto;
    border: 1px solid var(--border);
    border-radius: 6px;
    display: block;
  }}
  .swatches {{
    display: grid;
    grid-template-columns: repeat(auto-fill, minmax(112px, 1fr));
    gap: 6px;
    margin-top: 8px;
  }}
  .swatch {{
    display: flex;
    align-items: center;
    gap: 6px;
    padding: 4px 6px;
    border: 1px solid var(--border);
    border-radius: 4px;
    background: var(--surface2);
    cursor: pointer;
    font-size: 11px;
    font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
  }}
  .swatch-box {{
    width: 18px;
    height: 18px;
    border-radius: 3px;
    border: 1px solid rgba(255,255,255,0.25);
    flex-shrink: 0;
  }}
  .inspector-canvas-row {{
    display: flex;
    flex-wrap: wrap;
    gap: 12px;
    justify-content: center;
    margin: 10px 0;
  }}
  .mini-frame {{
    display: flex;
    flex-direction: column;
    align-items: center;
    gap: 4px;
    background: #060910;
    border: 1px solid var(--border);
    border-radius: 6px;
    padding: 8px;
  }}
  .mini-frame canvas {{
    image-rendering: pixelated;
    width: 192px;
    height: 192px;
    background: #080d17;
    border: 1px solid #1f2b42;
  }}
  .mini-frame span {{
    font-size: 11px;
    color: var(--muted);
    font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
  }}
  #toast {{
    position: fixed;
    bottom: 16px;
    right: 16px;
    background: #132234;
    border: 1px solid var(--teal);
    color: var(--teal);
    padding: 6px 12px;
    border-radius: 6px;
    font-size: 12px;
    opacity: 0;
    pointer-events: none;
    transition: opacity 0.2s;
  }}
</style>
</head>
<body>
<header>
  <div class="brand">
    <h1>LIMIAR 2 — Bíblia de Arte V2 (Fase 0: Arte Primeiro)</h1>
    <p>Depósito Industrial Abandonado • Escuridão Densa + Lanterna 2.5D + Pontos de Luz Raros (Eastward × Enigma do Medo × Resident Evil)</p>
  </div>
  <div class="badges">
    <span class="badge">640×360 Full-Bleed 1:1</span>
    <span class="badge">Hi-Bit 96×48 • Protag 96×96</span>
    <span class="badge">Alfa 0/255 • 0 Preto Puro</span>
    <span class="badge warn">Fase 0 — Arte Primeiro</span>
  </div>
</header>

<nav class="tabs" role="tablist">
  <button class="active" data-tab="diorama">1. Diorama Interativo 2.5D (Lanterna)</button>
  <button data-tab="protagonist">2. Protagonista Ruiva (96×96 • 3×)</button>
  <button data-tab="tileset">3. Tileset 96×48, Props &amp; Paleta Mestre</button>
  <button data-tab="compare">4. Conceito-Alvo × Pixels Reais 1:1</button>
</nav>

<main>
  <!-- TAB 1: DIORAMA INTERATIVO -->
  <section id="tab-diorama" class="tab-panel active">
    <div class="stage-wrap">
      <canvas id="dioramaCanvas" class="pixel" width="640" height="360"></canvas>
      <div class="controls-bar">
        <div class="ctrl-group">
          <span>Modo:</span>
          <button class="ctrl-btn amber on" data-mode="dark">Escuridão + Lanterna 2.5D</button>
          <button class="ctrl-btn" data-mode="diffuse">Difuso 1:1</button>
          <button class="ctrl-btn" data-mode="normal">Normal Map 2.5D</button>
        </div>
        <div class="ctrl-group">
          <span>Luzes:</span>
          <button id="btnFlashlight" class="ctrl-btn amber on">Lanterna</button>
          <button id="btnMoon" class="ctrl-btn on">Luar NW</button>
          <button id="btnLed" class="ctrl-btn red on">LED Disjuntor</button>
          <button id="btnLamp" class="ctrl-btn amber on">Luminária</button>
        </div>
        <div class="ctrl-group">
          <label>Pose:
            <select id="selAnim">
              <option value="idle_front">Idle Frente (4f)</option>
              <option value="walk_front">Caminhada Frente (8f)</option>
              <option value="idle_back">Idle Costas (4f)</option>
              <option value="walk_back">Caminhada Costas (8f)</option>
              <option value="aim_front">Postura Mira Frente (2f)</option>
              <option value="aim_back">Postura Mira Costas (2f)</option>
            </select>
          </label>
          <label>Escuridão:
            <input id="rngAmbient" type="range" min="6" max="35" value="15" />
            <span id="lblAmbient">15%</span>
          </label>
        </div>
      </div>
      <div class="hint">
        Mova o mouse (ou toque) sobre o depósito para varrer o <strong>cone nítido da lanterna quente sobre o Normal Map 2.5D real</strong>.
        Enquadramento próximo <em>full-bleed</em> (sem vazio preto) com protagonista Hi-Bit 96×96 em Y-Sort real.
      </div>
    </div>
  </section>

  <!-- TAB 2: PROTAGONISTA -->
  <section id="tab-protagonist" class="tab-panel">
    <div class="card">
      <h2>Protagonista Ruiva — Google Flow → Hi-Bit Pixel Art 96×96 (24/24 Cores Curadas — V2.2 Artesanal)</h2>
      <p>Altura útil 86 px (escala 1:1 para tiles 96×48), óculos vintage de latão dourado com lentes azul-gelo, rosto/olhos expressivos, botas marrons de combate, jaqueta/mochila sem manchas azuis, poses reais com lanterna tática e mira, pivô fixo (48, 91), passos [1, 5], taxa de órfãos ~0.40% e Normal Map 2.5D unitário.</p>
      <div class="controls-bar" style="max-width:none; margin-bottom:10px;">
        <div class="ctrl-group">
          <button class="ctrl-btn on" data-panim="walk_front">walk_front (8f)</button>
          <button class="ctrl-btn" data-panim="walk_back">walk_back (8f)</button>
          <button class="ctrl-btn" data-panim="idle_front">idle_front (4f)</button>
          <button class="ctrl-btn" data-panim="idle_back">idle_back (4f)</button>
          <button class="ctrl-btn" data-panim="aim_front">aim_front (2f)</button>
          <button class="ctrl-btn" data-panim="aim_back">aim_back (2f)</button>
        </div>
        <div class="ctrl-group">
          <button id="btnPlayPause" class="ctrl-btn amber on">Pausar</button>
          <label>FPS: <input id="rngFps" type="range" min="2" max="14" value="9" /> <span id="lblFps">9</span></label>
          <span id="lblStep" style="font-family:monospace; color:var(--teal);">Frame 0</span>
        </div>
      </div>
      <div class="inspector-canvas-row">
        <div class="mini-frame">
          <canvas id="cProtagLit" width="96" height="96"></canvas>
          <span>No Escuro + Lanterna 2.5D (2×)</span>
        </div>
        <div class="mini-frame">
          <canvas id="cProtagDiff" width="96" height="96"></canvas>
          <span>Difuso Aseprite Hi-Bit (2×)</span>
        </div>
        <div class="mini-frame">
          <canvas id="cProtagNorm" width="96" height="96"></canvas>
          <span>Normal Map 2.5D (2×)</span>
        </div>
      </div>
      <img id="imgProtagSheet" class="pixel-img" alt="Folha de inspeção da protagonista" style="margin-top:12px;" />
      <h2 style="margin-top:14px;">Paleta da Protagonista (24 Cores — Clique para copiar Hex)</h2>
      <div id="protagSwatches" class="swatches"></div>
    </div>
  </section>

  <!-- TAB 3: TILESET & PALETA -->
  <section id="tab-tileset" class="tab-panel">
    <div class="card">
      <h2>Atlas Hi-Bit de Tiles (96×48), Paredes (96×144) e Props 3D Isométricos</h2>
      <p>23 pares Diffuse + Normal Map (*_n.png) + 4 camadas emissivas (luar na janela, LED do disjuntor, trava da porta e luminária de bancada). Auditoria: 0 pixels semitransparentes, 0 preto puro #000000.</p>
      <img id="imgAtlas" class="pixel-img" alt="Atlas completo do depósito" />
    </div>
    <div class="card" style="margin-top:14px;">
      <h2>Paleta Mestre do Depósito (47 Cores Curadas — Sombras Frias × Luz Quente)</h2>
      <p>Clique em qualquer cor para copiar o código Hex.</p>
      <div id="envSwatches" class="swatches"></div>
    </div>
  </section>

  <!-- TAB 4: CONCEITO VS PIXELS REAIS -->
  <section id="tab-compare" class="tab-panel">
    <div class="grid-2">
      <div class="card">
        <h2>Conceito-Alvo de Direção de Arte (Mood Benchmark)</h2>
        <p>Referência estética travada: enquadramento próximo, escuridão densa índigo-ardósia, luar frio pela janela gradeada, LED vermelho no disjuntor, cone nítido de lanterna e acabamento Eastward.</p>
        <img id="imgConcept" class="concept-img" alt="Conceito visual do depósito" />
      </div>
      <div class="card">
        <h2>Pixels Reais 1:1 Hi-Bit (640×360 • Tiles 96×48 + Protag 96×96)</h2>
        <p>Render real montado exclusivamente com os tiles 96×48, paredes 96×144, props 3D Hi-Bit e protagonista 96×96 extraída de raw_videos/.</p>
        <img id="imgReal11" class="pixel-img" alt="Render real 640x360" />
      </div>
    </div>
  </section>
</main>

<div id="toast">Copiado!</div>

<script>
const ART = {json.dumps(payload, ensure_ascii=False)};

const W = 640, H = 360;
let renderMode = "dark";
let lightFlags = {{ flashlight: true, moon: true, led: true, lamp: true }};
let ambientPct = 15;
let currentAnim = "idle_front";
let mouseX = 455, mouseY = 298;
let timeSec = 0;

// Inspector state
let pAnim = "walk_front";
let pPlaying = true;
let pFps = 9;
let pFrameAcc = 0;
let pFrameIdx = 0;

function showToast(msg) {{
  const el = document.getElementById("toast");
  el.textContent = msg;
  el.style.opacity = "1";
  clearTimeout(window._toastTid);
  window._toastTid = setTimeout(() => {{ el.style.opacity = "0"; }}, 1400);
}}

function renderSwatches(containerId, list) {{
  const el = document.getElementById(containerId);
  el.innerHTML = "";
  for (const c of list) {{
    const div = document.createElement("div");
    div.className = "swatch";
    div.innerHTML = `<span class="swatch-box" style="background:${{c.hex}}"></span><span>${{c.hex}}</span>`;
    div.title = `${{c.name}} — ${{c.hex}}`;
    div.onclick = () => {{
      if (navigator.clipboard) navigator.clipboard.writeText(c.hex).catch(() => {{}});
      showToast(`${{c.name}} (${{c.hex}}) copiado!`);
    }};
    el.appendChild(div);
  }}
}}

function loadImg(src) {{
  return new Promise((resolve, reject) => {{
    const im = new Image();
    im.onload = () => resolve(im);
    im.onerror = reject;
    im.src = src;
  }});
}}

function extractData(im) {{
  const cv = document.createElement("canvas");
  cv.width = im.width;
  cv.height = im.height;
  const ctx = cv.getContext("2d");
  ctx.drawImage(im, 0, 0);
  return ctx.getImageData(0, 0, im.width, im.height);
}}

// Poeira flutuante deterministica
const DUST = Array.from({{ length: 42 }}, (_, i) => ({{
  x: 60 + ((i * 73) % 520),
  y: 45 + ((i * 47) % 270),
  sp: 4 + (i % 5) * 2.2,
  ph: i * 1.37
}}));

async function boot() {{
  document.getElementById("imgAtlas").src = ART.atlasSheet;
  document.getElementById("imgProtagSheet").src = ART.protagSheet;
  document.getElementById("imgReal11").src = ART.darkStatic;
  if (ART.conceptJpg) {{
    document.getElementById("imgConcept").src = ART.conceptJpg;
  }} else {{
    document.getElementById("imgConcept").alt = "Conceito externo não embutido.";
  }}
  renderSwatches("envSwatches", ART.envPalette);
  renderSwatches("protagSwatches", ART.playerPalette);

  const [bgDIm, bgNIm, fgDIm, fgNIm, emIm, plDIm, plNIm] = await Promise.all([
    loadImg(ART.bgDiff),
    loadImg(ART.bgNorm),
    loadImg(ART.fgDiff),
    loadImg(ART.fgNorm),
    loadImg(ART.emit),
    loadImg(ART.playerDiff),
    loadImg(ART.playerNorm),
  ]);

  const bgD = extractData(bgDIm).data;
  const bgN = extractData(bgNIm).data;
  const fgD = extractData(fgDIm).data;
  const fgN = extractData(fgNIm).data;
  const emD = extractData(emIm).data;
  const plD = extractData(plDIm).data;
  const plN = extractData(plNIm).data;

  const CW = ART.playerCell[0];
  const CH = ART.playerCell[1];
  const SW = ART.playerSheetW;
  const PIVX = ART.playerPivot[0];
  const PIVY = ART.playerPivot[1];

  const compD = new Uint8ClampedArray(W * H * 4);
  const compN = new Uint8ClampedArray(W * H * 4);

  const dioramaCanvas = document.getElementById("dioramaCanvas");
  const dCtx = dioramaCanvas.getContext("2d");
  const outImg = dCtx.createImageData(W, H);
  const outBuf = outImg.data;

  const cLit = document.getElementById("cProtagLit").getContext("2d");
  const cDiff = document.getElementById("cProtagDiff").getContext("2d");
  const cNorm = document.getElementById("cProtagNorm").getContext("2d");
  const pOutLit = cLit.createImageData(CW, CH);
  const pOutDiff = cDiff.createImageData(CW, CH);
  const pOutNorm = cNorm.createImageData(CW, CH);

  const feet = ART.anchors.player_feet;
  const winPos = ART.anchors.window;
  const brkPos = ART.anchors.breaker;
  const lampPos = ART.anchors.lamp;
  const doorPos = ART.anchors.door;

  function updateComposite(animName, frameIdx, flipH) {{
    compD.set(bgD);
    compN.set(bgN);

    // Sombra eliptica sob as botas da protagonista
    for (let dy = -7; dy <= 7; dy++) {{
      for (let dx = -15; dx <= 15; dx++) {{
        if ((dx * dx) / 225 + (dy * dy) / 49 <= 1.0) {{
          const sx = feet[0] + dx, sy = feet[1] + dy;
          if (sx >= 0 && sx < W && sy >= 0 && sy < H) {{
            const idx = (sy * W + sx) * 4;
            compD[idx] = (compD[idx] * 0.46) | 0;
            compD[idx + 1] = (compD[idx + 1] * 0.46) | 0;
            compD[idx + 2] = (compD[idx + 2] * 0.46) | 0;
          }}
        }}
      }}
    }}

    // Blit protagonista Hi-Bit 96x96 animada (flip_h automatico conforme lado da mira!)
    const cfg = ART.playerAnims[animName] || ART.playerAnims.idle_front;
    const col = cfg.start_col + (frameIdx % cfg.frames);
    const row = cfg.row;
    const dstX0 = feet[0] - PIVX;
    const dstY0 = feet[1] - PIVY;
    for (let py = 0; py < CH; py++) {{
      const sy = dstY0 + py;
      if (sy < 0 || sy >= H) continue;
      for (let px = 0; px < CW; px++) {{
        const srcX = col * CW + (flipH ? (CW - 1 - px) : px);
        const srcY = row * CH + py;
        const sIdx = (srcY * SW + srcX) * 4;
        if (plD[sIdx + 3] === 255) {{
          const sx = dstX0 + px;
          if (sx >= 0 && sx < W) {{
            const dIdx = (sy * W + sx) * 4;
            compD[dIdx] = plD[sIdx];
            compD[dIdx + 1] = plD[sIdx + 1];
            compD[dIdx + 2] = plD[sIdx + 2];
            compD[dIdx + 3] = 255;
            compN[dIdx] = flipH ? (255 - plN[sIdx]) : plN[sIdx];
            compN[dIdx + 1] = plN[sIdx + 1];
            compN[dIdx + 2] = plN[sIdx + 2];
            compN[dIdx + 3] = 255;
          }}
        }}
      }}
    }}

    // Blit FG (pilar, caixote frontal e estante direita em Y-sort!)
    for (let i = 0; i < fgD.length; i += 4) {{
      if (fgD[i + 3] === 255) {{
        compD[i] = fgD[i];
        compD[i + 1] = fgD[i + 1];
        compD[i + 2] = fgD[i + 2];
        compD[i + 3] = 255;
        compN[i] = fgN[i];
        compN[i + 1] = fgN[i + 1];
        compN[i + 2] = fgN[i + 2];
        compN[i + 3] = 255;
      }}
    }}
  }}

  function drawDiorama(t) {{
    const flipH = mouseX < feet[0] - 10;
    const aCfg = ART.playerAnims[currentAnim];
    const fIdx = Math.floor(t * (aCfg.fps || 6)) % aCfg.frames;
    updateComposite(currentAnim, fIdx, flipH);

    if (renderMode === "diffuse") {{
      outBuf.set(compD);
      dCtx.putImageData(outImg, 0, 0);
      return;
    }}
    if (renderMode === "normal") {{
      outBuf.set(compN);
      dCtx.putImageData(outImg, 0, 0);
      return;
    }}

    // Iluminacao 2.5D nitida sobre os buffers reais Hi-Bit!
    const ambScale = ambientPct / 100.0;
    const ambR = ambScale * 0.96;
    const ambG = ambScale * 1.30;
    const ambB = ambScale * 1.96;

    // Origem do cone alinhada exatamente a lente da lanterna / modulo sob o cano da pose atual!
    let flOffX = 26, flOffY = -39;
    if (currentAnim === "aim_front") {{ flOffX = 26; flOffY = -50; }}
    else if (currentAnim === "aim_back") {{ flOffX = 25; flOffY = -58; }}
    else if (currentAnim === "walk_front" || currentAnim === "walk_back" || currentAnim === "idle_back") {{ flOffX = 14; flOffY = -40; }}
    const flX = feet[0] + (flipH ? -flOffX : flOffX);
    const flY = feet[1] + flOffY;
    const adx = mouseX - flX;
    const ady = mouseY - flY;
    const alen = Math.hypot(adx, ady) || 1;
    const ax = adx / alen;
    const ay = ady / alen;

    const lampFlicker = 0.90 + 0.10 * Math.sin(t * 9.5) * Math.cos(t * 23.0);
    const ledPulse = 0.74 + 0.26 * Math.sin(t * 2.8);

    const wx = winPos[0] + 36, wy = winPos[1] + 40;
    const bx = brkPos[0] + 2, by = brkPos[1] + 2;
    const lx = lampPos[0], ly = lampPos[1] + 10;
    const dxD = doorPos[0] - 16, dyD = doorPos[1] + 8;

    for (let y = 0; y < H; y++) {{
      const vny = (y - H * 0.5) / (H * 0.60);
      for (let x = 0; x < W; x++) {{
        const i = (y * W + x) * 4;
        // Emissivos puros unshaded com deteccao por ancora real
        if (emD[i + 3] === 255) {{
          const isWin = Math.abs(x - winPos[0]) < 36 && Math.abs(y - winPos[1]) < 38;
          const isLed = Math.abs(x - brkPos[0]) < 24 && Math.abs(y - brkPos[1]) < 24;
          const isLamp = (Math.abs(x - lampPos[0]) < 28 && Math.abs(y - lampPos[1]) < 28)
                      || (Math.abs(x - doorPos[0]) < 36 && Math.abs(y - doorPos[1]) < 36);
          let keep = true;
          if (isWin && !lightFlags.moon) keep = false;
          if (isLed && !lightFlags.led) keep = false;
          if (isLamp && !lightFlags.lamp) keep = false;
          if (keep) {{
            const mult = isLamp ? lampFlicker : (isLed ? ledPulse : 1.0);
            outBuf[i] = Math.min(255, (emD[i] * mult) | 0);
            outBuf[i + 1] = Math.min(255, (emD[i + 1] * mult) | 0);
            outBuf[i + 2] = Math.min(255, (emD[i + 2] * mult) | 0);
            outBuf[i + 3] = 255;
            continue;
          }}
        }}

        const nx = compN[i] * (2.0 / 255.0) - 1.0;
        const ny = compN[i + 1] * (2.0 / 255.0) - 1.0;
        const nz = compN[i + 2] * (2.0 / 255.0) - 1.0;

        let lr = ambR, lg = ambG, lb = ambB;
        let volR = 0, volG = 0, volB = 0;

        // 1. Cone NITIDO da Lanterna Quente
        if (lightFlags.flashlight) {{
          const vx = x - flX, vy = y - flY;
          const d2 = vx * vx + vy * vy;
          if (d2 < 310 * 310) {{
            const dist = Math.sqrt(d2) + 0.001;
            const cosA = (vx * ax + vy * ay) / dist;
            let cone = (cosA - 0.85) / 0.08;
            if (cone > 0) {{
              if (cone > 1) cone = 1;
              const att = Math.max(0, 1 - dist / 310);
              const cAtt = att * Math.pow(att, 0.15) * cone * 1.52;
              const d3 = Math.sqrt(d2 + 58 * 58);
              let ndl = (-nx * vx - ny * vy + nz * 58) / d3;
              if (ndl < 0.22) ndl = 0.22;
              const f = cAtt * (0.36 + 0.64 * ndl);
              lr += f * 1.08; lg += f * 0.80; lb += f * 0.44;
              const vol = Math.max(0, 1 - dist / 260) * cone * cone * 0.15;
              volR += vol * 255; volG += vol * 184; volB += vol * 88;
            }}
            // Spill proximo para rosto/oculos/roupa nitidos no escuro
            if (dist < 88) {{
              const sp = (1 - dist / 88);
              const sp2 = sp * sp * 0.72;
              lr += sp2 * 1.06; lg += sp2 * 0.80; lb += sp2 * 0.46;
            }}
          }}
        }}

        // 2. Luar Frio (Janela NW)
        if (lightFlags.moon) {{
          const dx = wx - x, dy = wy - y;
          const d2 = dx * dx + dy * dy;
          if (d2 < 195 * 195) {{
            const dist = Math.sqrt(d2);
            const att = (1 - dist / 195);
            const a2 = att * Math.sqrt(att) * 0.68;
            const d3 = Math.sqrt(d2 + 62 * 62);
            let ndl = (nx * dx + ny * dy + nz * 62) / d3;
            if (ndl < 0.18) ndl = 0.18;
            const c = a2 * (0.34 + 0.66 * ndl);
            lr += c * 0.50; lg += c * 0.74; lb += c * 1.00;
          }}
          const mvx = x - winPos[0], mvy = y - winPos[1];
          const md2 = mvx * mvx + mvy * mvy;
          if (md2 < 170 * 170) {{
            const md = Math.sqrt(md2) + 0.001;
            const mc = (mvx * 0.72 + mvy * 0.69) / md;
            if (mc > 0.88) {{
              const mb = Math.min(1, (mc - 0.88) / 0.10) * (1 - md / 170) * 0.12;
              volR += mb * 158; volG += mb * 208; volB += mb * 255;
            }}
          }}
        }}

        // 3. LED Vermelho Disjuntor
        if (lightFlags.led) {{
          const dx = bx - x, dy = by - y;
          const d2 = dx * dx + dy * dy;
          if (d2 < 68 * 68) {{
            const dist = Math.sqrt(d2);
            const att = (1 - dist / 68);
            const c = att * att * 0.78 * ledPulse;
            lr += c * 1.00; lg += c * 0.18; lb += c * 0.22;
          }}
        }}

        // 4. Luminaria Ambar Bancada + Trava da Porta
        if (lightFlags.lamp) {{
          const dx = lx - x, dy = ly - y;
          const d2 = dx * dx + dy * dy;
          if (d2 < 132 * 132) {{
            const dist = Math.sqrt(d2);
            const att = (1 - dist / 132);
            const d3 = Math.sqrt(d2 + 36 * 36);
            let ndl = (nx * dx + ny * dy + nz * 36) / d3;
            if (ndl < 0.18) ndl = 0.18;
            const c = att * Math.sqrt(att) * (0.34 + 0.66 * ndl) * 0.82 * lampFlicker;
            lr += c * 1.00; lg += c * 0.68; lb += c * 0.30;
          }}
          const ddx = dxD - x, ddy = dyD - y;
          const dd2 = ddx * ddx + ddy * ddy;
          if (dd2 < 46 * 46) {{
            const att = (1 - Math.sqrt(dd2) / 46);
            const c = att * att * 0.38;
            lr += c * 0.98; lg += c * 0.66; lb += c * 0.26;
          }}
        }}

        const vnx = (x - W * 0.5) / (W * 0.60);
        let vig = 1.0 - (vnx * vnx + vny * vny) * 0.24;
        if (vig < 0.58) vig = 0.58;

        let r = (compD[i] * lr + volR) * vig;
        let g = (compD[i + 1] * lg + volG) * vig;
        let b = (compD[i + 2] * lb + volB) * vig;
        outBuf[i] = r > 255 ? 255 : (r | 0);
        outBuf[i + 1] = g > 255 ? 255 : (g | 0);
        outBuf[i + 2] = b > 255 ? 255 : (b | 0);
        outBuf[i + 3] = 255;
      }}
    }}

    // Particulas sutis de poeira dentro dos feixes ativos
    for (const d of DUST) {{
      const px = Math.floor((d.x + Math.sin(t * 0.6 + d.ph) * 6 + t * d.sp * 0.3) % W);
      const py = Math.floor(d.y + Math.cos(t * 0.8 + d.ph) * 4);
      if (px < 0 || px >= W || py < 0 || py >= H) continue;
      let litDust = false;
      if (lightFlags.flashlight) {{
        const vx = px - flX, vy = py - flY;
        const dist = Math.hypot(vx, vy) + 0.001;
        if (dist < 250 && (vx * ax + vy * ay) / dist > 0.88) litDust = true;
      }}
      if (lightFlags.moon) {{
        const mvx = px - winPos[0], mvy = py - winPos[1];
        const md = Math.hypot(mvx, mvy) + 0.001;
        if (md < 160 && (mvx * 0.72 + mvy * 0.69) / md > 0.90) litDust = true;
      }}
      if (litDust) {{
        const i = (py * W + px) * 4;
        outBuf[i] = Math.min(255, outBuf[i] + 105);
        outBuf[i + 1] = Math.min(255, outBuf[i + 1] + 88);
        outBuf[i + 2] = Math.min(255, outBuf[i + 2] + 60);
      }}
    }}

    dCtx.putImageData(outImg, 0, 0);
  }}

  function drawProtagInspector(t) {{
    const cfg = ART.playerAnims[pAnim];
    const col = cfg.start_col + (pFrameIdx % cfg.frames);
    const row = cfg.row;
    const isStep = (cfg.footstep_frames || []).includes(pFrameIdx % cfg.frames);
    document.getElementById("lblStep").textContent =
      `Frame ${{pFrameIdx % cfg.frames}}/${{cfg.frames - 1}}${{isStep ? " ★ PASSO" : ""}}`;

    const lx = CW * 0.5 + Math.cos(t * 1.4) * (CW * 0.42);
    const ly = CH * 0.40 + Math.sin(t * 1.4) * (CH * 0.25);

    for (let y = 0; y < CH; y++) {{
      for (let x = 0; x < CW; x++) {{
        const sIdx = ((row * CH + y) * SW + (col * CW + x)) * 4;
        const dIdx = (y * CW + x) * 4;
        if (plD[sIdx + 3] === 255) {{
          pOutDiff.data[dIdx] = plD[sIdx];
          pOutDiff.data[dIdx + 1] = plD[sIdx + 1];
          pOutDiff.data[dIdx + 2] = plD[sIdx + 2];
          pOutDiff.data[dIdx + 3] = 255;

          pOutNorm.data[dIdx] = plN[sIdx];
          pOutNorm.data[dIdx + 1] = plN[sIdx + 1];
          pOutNorm.data[dIdx + 2] = plN[sIdx + 2];
          pOutNorm.data[dIdx + 3] = 255;

          const nx = plN[sIdx] * (2 / 255) - 1;
          const ny = plN[sIdx + 1] * (2 / 255) - 1;
          const nz = plN[sIdx + 2] * (2 / 255) - 1;
          const dx = lx - x, dy = ly - y, dz = 40;
          const d3 = Math.sqrt(dx * dx + dy * dy + dz * dz);
          const ndl = Math.max(0.18, (nx * dx + ny * dy + nz * dz) / d3);
          const lr = 0.24 + ndl * 1.15;
          const lg = 0.27 + ndl * 0.90;
          const lb = 0.40 + ndl * 0.58;
          pOutLit.data[dIdx] = Math.min(255, (plD[sIdx] * lr) | 0);
          pOutLit.data[dIdx + 1] = Math.min(255, (plD[sIdx + 1] * lg) | 0);
          pOutLit.data[dIdx + 2] = Math.min(255, (plD[sIdx + 2] * lb) | 0);
          pOutLit.data[dIdx + 3] = 255;
        }} else {{
          pOutDiff.data[dIdx + 3] = 0;
          pOutNorm.data[dIdx + 3] = 0;
          pOutLit.data[dIdx] = 8; pOutLit.data[dIdx + 1] = 12; pOutLit.data[dIdx + 2] = 22; pOutLit.data[dIdx + 3] = 255;
        }}
      }}
    }}
    cDiff.putImageData(pOutDiff, 0, 0);
    cNorm.putImageData(pOutNorm, 0, 0);
    cLit.putImageData(pOutLit, 0, 0);
  }}

  // Mouse / touch tracking on diorama
  function updatePointer(ev) {{
    const rect = dioramaCanvas.getBoundingClientRect();
    const cx = ev.touches ? ev.touches[0].clientX : ev.clientX;
    const cy = ev.touches ? ev.touches[0].clientY : ev.clientY;
    mouseX = Math.max(0, Math.min(W, (cx - rect.left) * (W / rect.width)));
    mouseY = Math.max(0, Math.min(H, (cy - rect.top) * (H / rect.height)));
  }}
  dioramaCanvas.addEventListener("mousemove", updatePointer);
  dioramaCanvas.addEventListener("touchstart", (e) => {{ updatePointer(e); e.preventDefault(); }}, {{ passive: false }});
  dioramaCanvas.addEventListener("touchmove", (e) => {{ updatePointer(e); e.preventDefault(); }}, {{ passive: false }});

  // UI Events
  document.querySelectorAll("nav.tabs button").forEach((btn) => {{
    btn.onclick = () => {{
      document.querySelectorAll("nav.tabs button").forEach((b) => b.classList.remove("active"));
      document.querySelectorAll("section.tab-panel").forEach((s) => s.classList.remove("active"));
      btn.classList.add("active");
      document.getElementById("tab-" + btn.dataset.tab).classList.add("active");
    }};
  }});
  document.querySelectorAll("[data-mode]").forEach((btn) => {{
    btn.onclick = () => {{
      renderMode = btn.dataset.mode;
      document.querySelectorAll("[data-mode]").forEach((b) => b.classList.remove("on"));
      btn.classList.add("on");
    }};
  }});
  function bindToggle(id, key) {{
    const b = document.getElementById(id);
    b.onclick = () => {{
      lightFlags[key] = !lightFlags[key];
      b.classList.toggle("on", lightFlags[key]);
    }};
  }}
  bindToggle("btnFlashlight", "flashlight");
  bindToggle("btnMoon", "moon");
  bindToggle("btnLed", "led");
  bindToggle("btnLamp", "lamp");

  document.getElementById("selAnim").onchange = (e) => {{ currentAnim = e.target.value; }};
  document.getElementById("rngAmbient").oninput = (e) => {{
    ambientPct = Number(e.target.value);
    document.getElementById("lblAmbient").textContent = ambientPct + "%";
  }};
  document.querySelectorAll("[data-panim]").forEach((btn) => {{
    btn.onclick = () => {{
      pAnim = btn.dataset.panim;
      pFrameIdx = 0;
      document.querySelectorAll("[data-panim]").forEach((b) => b.classList.remove("on"));
      btn.classList.add("on");
    }};
  }});
  document.getElementById("btnPlayPause").onclick = (e) => {{
    pPlaying = !pPlaying;
    e.target.textContent = pPlaying ? "Pausar" : "Reproduzir";
    e.target.classList.toggle("on", pPlaying);
  }};
  document.getElementById("rngFps").oninput = (e) => {{
    pFps = Number(e.target.value);
    document.getElementById("lblFps").textContent = String(pFps);
  }};

  let lastTs = performance.now();
  function tick(ts) {{
    const dt = Math.min(0.1, (ts - lastTs) / 1000);
    lastTs = ts;
    timeSec += dt;
    if (pPlaying) {{
      pFrameAcc += dt * pFps;
      if (pFrameAcc >= 1) {{
        pFrameIdx += Math.floor(pFrameAcc);
        pFrameAcc -= Math.floor(pFrameAcc);
      }}
    }}
    if (document.getElementById("tab-diorama").classList.contains("active")) {{
      drawDiorama(timeSec);
    }} else if (document.getElementById("tab-protagonist").classList.contains("active")) {{
      drawProtagInspector(timeSec);
    }}
    requestAnimationFrame(tick);
  }}
  requestAnimationFrame(tick);
}}
boot();
</script>
</body>
</html>
"""

    out_path = repo_root / "preview/art_bible_preview.html"
    out_path.write_text(html, encoding="utf-8")
    print(f"[build_art_preview_html] OK -> {out_path} ({out_path.stat().st_size // 1024} KB)")


if __name__ == "__main__":
    main()
