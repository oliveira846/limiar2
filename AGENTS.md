# AGENTS.md — Protocolo Multi-Agentes do Projeto `limiar2`

Este repositório segue um fluxo rigoroso de engenharia para o desenvolvimento de **Limiar 2** (Survival Horror Isométrico em Godot 4.4.1, 640×360, Web single-threaded).

---

## 1. Regras Invioláveis

1. **Multi-agentes em Tier `flash`:** Toda delegação a subagentes (especialistas, QA, browser, avaliador) deve utilizar o tier **`flash`**, salvo instrução explícita diferente do usuário.
2. **Preview antes de `src/`:** Todo recurso, cena, shader ou sistema deve ser desenvolvido e validado primeiro em `preview/`. Somente após aprovação formal do Avaliador (`>= 9.0`) o conteúdo é promovido para `src/`.
3. **Avaliador 1–10 com corte `>= 9.0`:** Nenhuma promoção `preview/ → src/` é permitida com média abaixo de `9.0` ou com qualquer critério crítico abaixo de `8.5`.
4. **Memória Documental Obrigatória:**
   - Ler e atualizar `docs/contexto.md` em toda entrega relevante.
   - Registrar todo bug, falha de exportação, erro de script ou nota `< 9.0` em `docs/erros.md`.
   - Registrar todo parecer numérico em `docs/avaliacao.md`.
5. **Paridade Godot 4.4.1 Web Single-Threaded:**
   - Resolução base `640×360` (`viewport`, `Nearest`, pixel snapping).
   - Renderer `gl_compatibility`.
   - `export_presets.cfg` sempre com `variant/thread_support=false`.
   - Testar carregamento headless (`--headless --quit`) e exportação Web sem erros antes do deploy.
6. **Comando PowerShell Obrigatório ao Final de Todo Walkthrough:**
   Sempre finalizar o walkthrough/resumo ao usuário com o comando PowerShell de **1 linha** usando o executável local do usuário:
   ```powershell
   if (-not (Test-Path "$HOME\limiar2")) { git clone https://github.com/oliveira846/limiar2.git "$HOME\limiar2" } else { git -C "$HOME\limiar2" pull origin main }; & "C:\Users\deoli\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.4.1-stable_win64.exe" --path "$HOME\limiar2"
   ```

---

## 2. Papéis dos Subagentes (Tier `flash`)

| Agente | Tier | Responsabilidade |
|---|---|---|
| **Agente de Gameplay & Sistemas** | `flash` | Movimentação isométrica pesada, mira cadenciada, IA de inimigos, inventário em grade, interações. |
| **Agente de Arte & Atmosfera** | `flash` | Sprites pixel art 640×360, tiles isométricos 2:1, iluminação dinâmica (`PointLight2D`), shaders pós-processamento, SFX. |
| **Agente Auditor QA & Web** | `flash` | Validação Godot 4.4.1 headless, exportação Web single-threaded, inspeção visual em navegador WebGL 2, verificação de CI/CD. |
| **Agente Avaliador 1–10** | `flash` | Avaliação independente pela rubrica de `docs/avaliacao.md`. Emite nota `1.0–10.0`, parecer detalhado e veredito `APROVADO (>= 9.0)` ou `REPROVADO (< 9.0)`. |

---

## 3. Ciclo de Entrega Obrigatório

1. **Contextualizar:** Ler `docs/contexto.md` e `docs/erros.md`.
2. **Construir em `preview/`:** Implementar a entrega isolada em `preview/`.
3. **Validar Tecnica e Visualmente:** Rodar Godot 4.4.1 headless + exportação Web + inspeção visual no navegador (capturas reais).
4. **Avaliar (Tier `flash`):** Invocar o **Agente Avaliador 1–10** (`flash`).
   - Se **nota < 9.0**: registrar falhas em `docs/erros.md` e `docs/avaliacao.md`, corrigir em `preview/` e repetir a avaliação.
   - Se **nota >= 9.0**: registrar aprovação em `docs/avaliacao.md` e promover via `tools/promote_preview.sh` para `src/`.
5. **Publicar e Documentar:** Atualizar `docs/contexto.md`, confirmar CI/CD GitHub Pages verde e entregar o walkthrough encerrando com o comando PowerShell de 1 linha.
