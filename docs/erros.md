# Registro de Erros e Lições Aprendidas — Limiar 2 (`docs/erros.md`)

> **Documento vivo obrigatório.** Todo bug, falha de exportação, regressão visual, erro de GDScript/shader ou reprovação do Avaliador (`< 9.0`) deve ser registrado aqui com causa raiz, correção e medida preventiva.

---

## Formato Padrão de Registro

```markdown
### ERR-XXX — Título curto do problema
- **Data:** YYYY-MM-DD
- **Fase:** preview / src / export-web / ci-cd
- **Sintoma:** O que aconteceu (mensagem de erro, comportamento visual/mecânico).
- **Causa Raiz:** Por que ocorreu tecnicamente.
- **Correção Aplicada:** Alteração exata que resolveu o problema.
- **Prevenção:** Regra ou verificação adicionada para evitar recorrência.
```

---

## Prevenções Estruturais Já Mapeadas (Baseline Godot 4.4.1 Web)

### ERR-001 — SharedArrayBuffer / COOP-COEP em GitHub Pages (Prevenção)
- **Data:** 2026-12-07
- **Fase:** export-web / ci-cd
- **Sintoma:** Builds Web multi-threaded do Godot 4 falham no GitHub Pages com erro `SharedArrayBuffer is not defined` ou exigem headers `Cross-Origin-Opener-Policy` / `Cross-Origin-Embedder-Policy`, que o GitHub Pages não permite configurar nativamente.
- **Causa Raiz:** `variant/thread_support=true` no `export_presets.cfg`.
- **Correção Aplicada:** Configurar obrigatoriamente `variant/thread_support=false` (Godot 4.4.1 Web single-threaded) e `variant/extensions_support=false` em `export_presets.cfg`, e incluir arquivo `.nojekyll` no diretório publicado.
- **Prevenção:** O Auditor Web (`flash`) valida `variant/thread_support=false` e o workflow CI testa exportação real antes de publicar no GitHub Pages.

### ERR-002 — Renderer Vulkan (`forward_plus` / `mobile`) incompatível com WebGL 2 (Prevenção)
- **Data:** 2026-12-07
- **Fase:** export-web
- **Sintoma:** Exportação Web falha ou exibe tela preta/erros de shader no navegador quando o projeto usa `forward_plus`.
- **Causa Raiz:** Navegadores suportam apenas WebGL 2 (`gl_compatibility`) no Godot 4.4.1.
- **Correção Aplicada:** Fixar `renderer/rendering_method="gl_compatibility"` e `renderer/rendering_method.mobile="gl_compatibility"` em `project.godot`.
- **Prevenção:** Não utilizar recursos exclusivos de Forward+ (ex.: shaders compute ou `Glow` HDR dependente de Vulkan sem fallback Compatibility).

### ERR-003 — Colisão de `class_name` entre `preview/` e `src/` (Prevenção)
- **Data:** 2026-12-07
- **Fase:** preview / src
- **Sintoma:** Godot 4 reporta erro de parse `Class "..." hides a global script class` quando o mesmo `class_name` existe simultaneamente em `preview/` e `src/`.
- **Causa Raiz:** O escopo de `class_name` no Godot é global em todo o projeto `res://`.
- **Correção Aplicada:** Durante o desenvolvimento em `preview/`, scripts experimentais ou usam caminhos explícitos / prefixo `Preview*` ou são promovidos atomicamente (move + reescrita de paths `res://preview/` → `res://src/`) via `tools/promote_preview.sh`, mantendo `src/` como única fonte ativa dos `class_name` de produção.
- **Prevenção:** Sempre rodar `godot --headless --quit --path .` após alterações em `preview/` ou promoções para `src/` para garantir zero conflitos de classe.

---

## Histórico de Ocorrências da Sessão

### ERR-004 — `Control` sob `CanvasLayer` com `size = (0, 0)` bloqueava `_gui_input()` do Inventário e ocultava o shader `HorrorPost`
- **Data:** 2026-12-07
- **Fase:** preview (validação ao vivo no navegador WebGL 2)
- **Sintoma:** No teste interativo em navegador, o Inventário em Grade `6×4` desenhava normalmente via `_draw()`, mas cliques de mouse sobre células e botões não disparavam `_gui_input()`; além disso, o `ColorRect` do shader `HorrorPost` não cobria o viewport.
- **Causa Raiz:** No Godot 4, criar `Control.new()` / `ColorRect.new()` dinamicamente como filho direto de `CanvasLayer` (que não é um `Control`) chamando apenas `set_anchors_preset(PRESET_FULL_RECT)` mantém `size = Vector2(0, 0)` até um resize explícito.
- **Correção Aplicada:** Definidos `set_anchors_and_offsets_preset(PRESET_FULL_RECT)`, `position = Vector2.ZERO` e `size = Vector2(640, 360)` em `grid_inventory.gd`, `hud.gd` e `crt_overlay.gd`.
- **Prevenção:** Todo `Control` fullscreen instanciado via script sob `CanvasLayer` deve atribuir explicitamente `size = Vector2(640, 360)` e ser validado por clique real em navegador antes de promoção para `src/`.

### ERR-005 — Teclas `Tab` / `I` e menu de contexto `RMB` na build Web
- **Data:** 2026-12-07
- **Fase:** preview (validação WebGL 2 + Auditor QA `flash`)
- **Sintoma:** Pressionar `Tab` ou `I` no navegador não alternava o inventário em grade; clicar com `RMB` nas bordas podia invocar o menu de contexto do navegador.
- **Causa Raiz:** `Tab` é capturado pelo foco DOM do navegador e por `ui_focus_next` antes de `_unhandled_input()`; `export_presets.cfg` não incluía guard JS explícito para `contextmenu` e `Tab`.
- **Correção Aplicada:** Movido o toggle de inventário para `_input(event)` em `main.gd` (aceitando ação `inventory` e `KEY_TAB`/`KEY_I` com `set_input_as_handled()`) e adicionado listener JS em `export_presets.cfg` (`html/head_include`) bloqueando `contextmenu` e roubo de foco por `Tab`.
- **Prevenção:** Testar atalhos críticos (`Tab`, `R`, `RMB`, `Space`) diretamente no build Web exportado em navegador.

### ERR-006 — Desalinhamento vertical do hitscan isométrico em relação ao `Eco` e oclusão de paredes
- **Data:** 2026-12-07
- **Fase:** preview (Auditoria QA `flash`)
- **Sintoma:** Raycast da Voss-9 em `muzzle_origin (y = -16)` podia passar acima do colisor de pé do `Eco` (`y = -4, radius = 9`) ao mirar no tronco/cabeça e atravessar a parte alta das paredes.
- **Causa Raiz:** Ausência de hurtbox corporal dedicada no `Eco` e uso de um único raycast em altura elevada contra colisores posicionados no plano do piso.
- **Correção Aplicada:** Adicionada `Area2D` hurtbox corporal (`CapsuleShape2D`, Layer 8, `y = -18`) em `enemy_eco.gd` e hitscan sincronizado em duas camadas em `player.gd` (oclusão de paredes no plano do piso + checagem corporal no alcance recortado).
- **Prevenção:** Todo inimigo isométrico deve separar colisor de navegação no chão (Layer 2) e hurtbox de silhueta (Layer 8).

### ERR-007 — IA do `Eco` prendendo na divisória interna e distorção de vetor de perseguição
- **Data:** 2026-12-07
- **Fase:** preview (Auditoria QA `flash`)
- **Sintoma:** O `Eco` tentava atravessar a parede interna (`gx = 7`) em linha reta sem usar a passagem central (`gy = 4..5`), ignorava `_investigate_pos` e aplicava `ISO_Y_SCALE` sobre vetores já em espaço de mundo.
- **Causa Raiz:** Perseguição direta sem roteamento por passagem nem desvio local de obstáculos, e reuso indevido de `IsoMath.input_to_iso_velocity`.
- **Correção Aplicada:** Implementado `State.INVESTIGATE` funcional, roteamento pela passagem da divisória (`gx=7, gy=4.5`), 3 sensores (*whiskers*) de desvio de móveis/paredes e velocidade normalizada em espaço de mundo em `enemy_eco.gd`.
- **Prevenção:** Usar `input_to_iso_velocity` exclusivamente para input de tela (`WASD`) e validar navegação em cenários com divisórias.

### ERR-008 — Casos de borda do Inventário em Grade `6×4` (inspetor vazio pós-combinação, coleta parcial infinita e preview excedendo borda direita)
- **Data:** 2026-12-07
- **Fase:** preview (Auditoria QA `flash`)
- **Sintoma:** (a) Arrastar `Voss-9` sobre a última caixa de munição deixava `_selected_uid` apontando para o item consumido; (b) coletar munição com grade cheia e pilha parcial podia somar parte das balas sem consumir o pickup; (c) preview `2×1` na coluna 5 invadia o inspetor à direita.
- **Causa Raiz:** Falta de fallback de seleção pós-combinação, mutação antes de validar capacidade atômica total e retângulo de preview sem recorte aos limites da grade.
- **Correção Aplicada:** Fallback de `_selected_uid` em `grid_inventory.gd`, pré-validação simulada `_can_fit_world_item()` em `game_state.gd` (coberta por teste em `tools/verify_systems.gd`) e recorte `intersection(grid_bounds)` com rótulo `FORA`.
- **Prevenção:** Manter teste automatizado de coleta parcial com grade cheia em `tools/verify_systems.gd` rodando no CI.

### ERR-009 — Disparo acidental ao fechar modais, race condition na porta do Setor B e precisão `mediump` no shader
- **Data:** 2026-12-07
- **Fase:** preview (Auditoria QA `flash`)
- **Sintoma:** Fechar documento com clique/Espaço podia disparar no mesmo frame; durante `0.85s` após abrir a porta do Setor B o jogador ainda podia sofrer dano; `TIME` sem `mod` no shader podia degradar em GPUs WebGL 2 `mediump`.
- **Causa Raiz:** Leitura de tiro em `_physics_process` sem cooldown pós-modal, transição sem flag `exit_unlocking` e ausência de `mod(TIME, 120.0)` no fragment shader.
- **Correção Aplicada:** Disparo migrado para `_unhandled_input` com `modal_close_cooldown` + `NOTIFICATION_APPLICATION_FOCUS_OUT` em `player.gd`, flag `exit_unlocking` em `game_state.gd`/`main.gd` e `mod(TIME, 120.0)` em `horror_post.gdshader`.
- **Prevenção:** Qualquer modal que feche via clique/tecla deve aplicar breve janela de cooldown de ação de combate.

### ERR-010 — Duplo disparo de teclas de alternância (`Tab`/`I` e `R`) em eventos rápidos na Web
- **Data:** 2026-12-07
- **Fase:** preview (revalidação ao vivo no navegador WebGL 2)
- **Sintoma:** Um toque rápido em `R` no inventário rotacionava duas vezes (`1×2 → 2×1 → 1×2`), e um toque em `Tab`/`I` alternava duas vezes (`aberto → fechado`) no navegador.
- **Causa Raiz:** Ausência de trava de borda (*key-held latch*) e debounce contra eventos duplicados rápidos no ciclo Web/Chromium, somado ao listener duplicado de `Tab` em `window`.
- **Correção Aplicada:** Adicionados *key-held latch* (`_inv_key_held` / `_rot_key_held`) + debounce de `140 ms` em `main.gd` e `grid_inventory.gd`, removendo o listener redundante de `Tab` em `export_presets.cfg` (o canvas do Godot 4.4.1 já executa `evt.preventDefault()`).
- **Prevenção:** Ações de alternância/rotação por tecla na Web devem sempre usar trava de borda (*latch*) + debounce mínimo.


