# Contexto do Projeto — Limiar 2 (`limiar2`)

> **Documento vivo obrigatório.** Toda alteração estrutural, mecânica, artística ou de infraestrutura deve atualizar este arquivo antes do encerramento da tarefa.

---

## 1. Visão Geral

- **Título:** Limiar 2 (`limiar2`)
- **Gênero:** Survival Horror Isométrico (2.5D Pixel Art / Projeção Dimétrica 2:1)
- **Engine:** Godot **4.4.1-stable** (Renderer `gl_compatibility` para paridade Desktop + WebGL 2)
- **Resolução Nativa:** `640×360` (16:9 pixel-perfect, `stretch/mode = "viewport"`, filtro `Nearest`, pixel snapping ativado)
- **Repositório:** `https://github.com/oliveira846/limiar2`
- **Deploy Web (GitHub Pages):** `https://oliveira846.github.io/limiar2/` (Web **single-threaded**, `variant/thread_support=false`)

### Universo e Lore (Continuidade de *Limiar*)
- **Protagonista:** **Miriam**, especialista em restauração de áudio que chega à cidade abandonada de **Santa Áurea** após receber uma fita magnética com a voz de **Elisa**, uma irmã que ela não se lembra de ter tido.
- **Cenário do Vertical Slice:** **Ala Leste — Hospital Santa Áurea (1998)** — área interditada sem energia estável, ligada aos incidentes registrados no *File #001* e ao acesso restrito do **Subsolo — Setor B** (*Projeto Limiar*).

---

## 2. Pilares de Direção de Arte e Gameplay

| Pilar | Referências | Implementação em `limiar2` |
|---|---|---|
| **Arte & Atmosfera** | *Eastward*, *Signalis*, *Enigma do Medo* | Pixel art 640×360 com contraste frio/quente (sombras índigo/petróleo `#080c12`–`#182633` rasgadas por cones de lanterna e lâmpadas tungstênio `#f2b66d` + LEDs fósforo `#6fd4b8`), ordenação Y-Sort isométrica 2:1, poeira em suspensão, pós-processamento sutil (vinheta, grão, pulso de tensão). |
| **Câmera Isométrica** | *Enigma do Medo*, *Signalis* | Projeção isométrica/dimétrica 2:1 (`TILE_W = 48, TILE_H = 24`), câmera suave com *aim-lead* ao mirar, micro-shake de impacto/disparo e *pixel snap*. |
| **Movimentação Pesada** | *Eastward*, *Resident Evil*, *The Last of Us* | Movimento 8 direções com aceleração/desaceleração tátil, corrida contida (`Shift`) com estamina e recuperação cadenciada, redução para passo cauteloso em postura de mira, lanterna direcional (`F`). |
| **Mira Cadenciada** | *Resident Evil 2 Remake*, *The Last of Us*, *Signalis* | Segurar `RMB` (ou `Espaço`) entra em postura de mira. O retículo inicia aberto e converge gradualmente (`focus: 0.0 → 1.0`) ao manter estabilidade; mover penaliza o foco (teto `0.72`). Em **Trava Cadenciada (`focus >= 0.88`)**, o disparo ganha precisão cirúrgica, **2.0× dano crítico (`44` vs `22`)** e **stagger garantido (`0.88s`)**; o recuo (`-0.62`) exige cadência real entre tiros. |
| **Inventário em Grade** | *Resident Evil 4*, *Signalis* | Grade tática `6×4` com itens multi-célula (`2×1`, `1×2`, `1×1`), movimentação por clique, rotação (`R`), combinação de munição/recarga, uso de itens de cura, exame de documentos/fitas e verificação atômica de espaço físico ao coletar pickups no mundo. |

---

## 3. Arquitetura de Pastas e Fluxo `preview/` → `src/`

```text
limiar2/
├── .github/workflows/deploy-pages.yml   # CI/CD Godot 4.4.1 Web single-threaded → GitHub Pages
├── AGENTS.md                            # Protocolo multi-agentes (tier flash, avaliador >= 9)
├── project.godot                        # Configuração Godot 4.4.1 (640x360, gl_compatibility)
├── export_presets.cfg                   # Preset Web single-threaded (thread_support=false)
├── docs/
│   ├── contexto.md                      # Este documento (estado vivo do projeto)
│   ├── erros.md                         # Registro obrigatório de erros e lições aprendidas
│   └── avaliacao.md                     # Rubrica 1-10 e histórico de avaliações (corte >= 9.0)
├── tools/
│   ├── generate_assets.py               # Gerador determinístico de sprites pixel art e SFX WAV
│   ├── verify_systems.gd                # Suite automatizada headless (14 verificações)
│   └── promote_preview.sh               # Promoção controlada preview/ → src/ após nota >= 9.0
├── assets/                              # Sprites, tiles isométricos, ícones UI, luzes, shaders, áudio
├── preview/                             # ÁREA OBRIGATÓRIA DE STAGING (tudo nasce e é validado aqui)
└── src/                                 # CÓDIGO DE PRODUÇÃO (somente promovido após Avaliador >= 9.0)
```

### Regra de Ouro — `preview/` antes de `src/`
1. **Nenhuma funcionalidade, cena ou refatoração entra diretamente em `src/`.**
2. Toda entrega nasce e é iterada dentro de `preview/`.
3. **Atenção Godot 4 (`class_name`):** nunca duplicar `class_name` simultaneamente entre `preview/` e `src/`; ao promover via `tools/promote_preview.sh --approved`, os arquivos validados são movidos atomicamente para `src/` e o staging é limpo.
4. A promoção só ocorre após aprovação do **Agente Avaliador (tier `flash`)** com nota média **≥ 9.0 / 10** (e nenhum critério crítico abaixo de 8.5), registrada em `docs/avaliacao.md`.

---

## 4. Pipeline Multi-Agentes (Tier `flash`)

- **Padrão de execução:** todos os subagentes operam no **tier `flash`**.
- **Papéis:**
  1. **Orquestrador:** coordena entregas, mantém `docs/contexto.md` e `docs/erros.md`, executa promoção `preview/ → src/`.
  2. **Especialista de Gameplay & Sistemas (`flash`):** movimentação isométrica, mira cadenciada, IA de inimigo, inventário em grade.
  3. **Especialista de Arte, Iluminação & Shaders (`flash`):** paleta, tiles/sprites 640×360, iluminação 2D, atmosfera.
  4. **Auditor Técnico / Export Web (`flash`):** validação Godot 4.4.1 headless, Web single-threaded (`gl_compatibility`, `thread_support=false`), CI/CD GitHub Pages.
  5. **Avaliador 1–10 (`flash`):** juiz independente com corte rigoroso **≥ 9.0** antes de qualquer promoção para `src/`.

---

## 5. Estado Atual e Marcos

- **Fase Atual:** Vertical Slice (*Ala Leste — Hospital Santa Áurea*) **APROVADO com nota `9.38 / 10.0`** pelo Avaliador independente (`flash`) após correção de `ERR-004` a `ERR-010`, promovido atomicamente de `preview/` para `src/` e publicado via GitHub Actions no GitHub Pages (`https://oliveira846.github.io/limiar2/`).
- **Próximo Marco (nova iteração em `preview/`):**
  1. Ambiência sonora contínua (zumbido elétrico/vento hospitalar Web-safe).
  2. Expansão do **Subsolo — Setor B** com novo quebra-cabeça de restauração de fita magnética.
  3. Refinamentos de câmera (`aim_lead` independente de `delta`) e histerese nos sensores do *Eco*.

---

## 6. Comando Rápido Local (Windows / PowerShell — Godot 4.4.1)

```powershell
if (-not (Test-Path "$HOME\limiar2")) { git clone https://github.com/oliveira846/limiar2.git "$HOME\limiar2" } else { git -C "$HOME\limiar2" pull origin main }; & "C:\Users\deoli\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.4.1-stable_win64.exe" --path "$HOME\limiar2"
```
