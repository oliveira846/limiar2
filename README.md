# Limiar 2 (`limiar2`)

> **Survival Horror Isométrico** em **Godot 4.4.1** (`640×360`, pixel-perfect, WebGL 2 single-threaded) com deploy automático no **GitHub Pages**.

- **Jogar no Navegador (GitHub Pages):** `https://oliveira846.github.io/limiar2/`
- **Ambientação:** *Ala Leste — Hospital Santa Áurea (1998)* (continuidade narrativa de *Limiar*, com Miriam investigando a fita magnética de Elisa e o acesso restrito ao Setor B).
- **Direção Artística & Gameplay:** *Eastward* (iluminação quente/fria, pixel art expressivo) + *Resident Evil* / *The Last of Us* (movimentação pesada, tensão, gestão de recursos) + *Signalis* / *Enigma do Medo* (câmera isométrica atmosférica, mira cadenciada, inventário em grade e arquivos de investigação).

---

## Principais Sistemas Implementados

- **Resolução `640×360` Isométrica 2:1 (`gl_compatibility`):** Projeção dimétrica `48×24`, ordenação `Y-Sort`, filtro `Nearest`, *pixel snapping*, lanterna direcional dinâmica (`PointLight2D`), lâmpadas tungstênio piscantes, poeira em suspensão (`CPUParticles2D`) e shader pós-processamento WebGL 2 (`vignette`, grão fino, pulso de tensão).
- **Movimentação Tátil & Furtividade de Luz:** 8 direções com aceleração/desaceleração pesada, corrida contida com estamina (`Shift`), alternância da lanterna (`F`) que reduz o alcance de detecção do *Eco da Ala Leste* e câmera com *aim-lead* + *trauma shake*.
- **Mira Cadenciada:** Segure `RMB` ou `Espaço` para estabilizar o retículo (`focus: 0.0 → 1.0`). Andar limita o foco; manter firmeza ativa **Trava Cadenciada (`≥ 88%`)**, garantindo precisão cirúrgica, **2.0× dano crítico** e **stagger garantido**; o recuo exige cadência real entre disparos.
- **Inventário em Grade `6×4`:** Itens multi-célula (`2×1` Pistola Voss-9, `2×1` Lanterna Tática, `1×2` Kit Médico, `1×1` Munição 9mm / Fita #01 / Cartão Setor B), movimentação com preview verde/âmbar/vermelho, rotação (`R`), combinação direta de munição/recarga, uso de cura e leitura de fitas/registros.

---

## Controles

| Ação | Tecla / Botão |
|---|---|
| Mover (8 direções isométricas) | `W A S D` ou Setas |
| Corrida contida (usa estamina) | `Shift` |
| **Mira Cadenciada** (manter pressionado) | `Botão Direito (RMB)` ou `Espaço` |
| Disparar (enquanto mira) | `Botão Esquerdo (LMB)` |
| Recarregar (puxa 9mm da Grade) | `R` |
| Examinar / Coletar / Destrancar | `E` |
| Alternar Lanterna | `F` |
| **Inventário em Grade `6×4`** | `Tab` ou `I` (ou clique em `[TAB] GRADE`) |
| Rotacionar item na Grade | `R` (com inventário aberto) |

---

## Governança Multi-Agentes & Fluxo `preview/` → `src/`

Este repositório segue estritamente as regras em [`AGENTS.md`](AGENTS.md):

1. **Multi-agentes em Tier `flash`:** Delegações de desenvolvimento, auditoria QA/Web, testes em navegador e avaliação utilizam tier `flash`.
2. **`preview/` antes de `src/`:** Toda entrega nasce e é testada em [`preview/`](preview/README.md).
3. **Avaliador 1–10 com Corte `≥ 9.0`:** Promoção via `./tools/promote_preview.sh --approved` somente após parecer `≥ 9.0` em [`docs/avaliacao.md`](docs/avaliacao.md).
4. **Memória Documental Obrigatória:** [`docs/contexto.md`](docs/contexto.md) (arquitetura/estado vivo) e [`docs/erros.md`](docs/erros.md) (registro de bugs, causas raiz e prevenções).
5. **Deploy Automático Web Single-Threaded:** [`.github/workflows/deploy-pages.yml`](.github/workflows/deploy-pages.yml) executa testes headless (`tools/verify_systems.gd`), smoke test e exportação Godot **4.4.1** com `variant/thread_support=false` direto para o GitHub Pages.

---

## Executar Localmente no Windows (PowerShell — 1 Linha)

```powershell
if (-not (Test-Path "$HOME\limiar2")) { git clone https://github.com/oliveira846/limiar2.git "$HOME\limiar2" } else { git -C "$HOME\limiar2" pull origin main }; & "C:\Users\deoli\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.4.1-stable_win64.exe" --path "$HOME\limiar2"
```
