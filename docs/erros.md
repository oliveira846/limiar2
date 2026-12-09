# Limiar 2 — Diário Vivo de Erros e Armadilhas (`docs/erros.md`)

> **Propósito:** Registrar toda armadilha técnica conhecida, erro de build/exportação, falha de CI ou bug de jogabilidade descoberto durante o desenvolvimento de *Limiar 2*, impedindo reincidências entre sessões e agentes.

---

## Formato Padronizado de Registro

Todo novo erro adicionado a este arquivo deve seguir exatamente os campos abaixo:

- **ID:** `ERR-XXX` (sequencial)
- **Data:** `AAAA-MM-DD`
- **Categoria:** `Web/Export` | `Render/PixelArt` | `Áudio` | `Godot4.4/Resources` | `Input/Viewport` | `Gameplay/UI` | `CI/Pages`
- **Sintoma:** O que foi observado pelo usuário, no console ou no CI.
- **Causa Raiz:** Explicação técnica objetiva do porquê ocorreu.
- **Solução:** Correção exata aplicada (arquivos, flags, código).
- **Prevenção:** Regra ou checagem para evitar que o problema retorne.

---

## Armadilhas Críticas Pré-Catalogadas (Godot 4.4.1 & Arquitetura)

### `ERR-001` — Tela preta ou erro de `SharedArrayBuffer` no GitHub Pages
- **Data:** `2026-12-08`
- **Categoria:** `Web/Export`
- **Sintoma:** Ao abrir o jogo publicado no GitHub Pages (`https://oliveira846.github.io/limiar2/`), o carregamento trava na barra inicial ou exibe `Error: SharedArrayBuffer is not defined` / `Cross-Origin Isolation missing`.
- **Causa Raiz:** Exportar o preset Web do Godot 4.4.1 com suporte a threads habilitado (`variant/thread_support=true`) exige cabeçalhos HTTP `Cross-Origin-Opener-Policy: same-origin` (COOP) e `Cross-Origin-Embedder-Policy: require-corp` (COEP), que o servidor estático do GitHub Pages não envia.
- **Solução:** Configurar explicitamente `variant/thread_support=false` no `src/export_presets.cfg` para gerar build Web **single-threaded**.
- **Prevenção:** Nunca habilitar threads no preset Web; validar no CI que `variant/thread_support=false` está presente antes do export.

---

### `ERR-002` — Falha de inicialização WebGL2 / shader inválido no navegador
- **Data:** `2026-12-08`
- **Categoria:** `Render/PixelArt`
- **Sintoma:** Navegador acusa falha ao criar contexto gráfico (`Forward+` / `Mobile` não suportado na Web) ou shaders 2D quebram no export HTML5.
- **Causa Raiz:** Godot 4.4.1 na Web suporta exclusivamente o backend `GL Compatibility` (`WebGL2`). Projetos criados com `forward_plus` falham ou exigem conversão incompatível no export.
- **Solução:** Definir `rendering/renderer/rendering_method="gl_compatibility"` e `rendering/renderer/rendering_method.mobile="gl_compatibility"` em `project.godot`, evitando recursos exclusivos de Vulkan/Forward+.
- **Prevenção:** Testar todo shader e `PointLight2D` no modo `gl_compatibility` desde o primeiro protótipo.

---

### `ERR-003` — Assets ou scripts `.wasm`/internos retornam `404` no GitHub Pages
- **Data:** `2026-12-08`
- **Categoria:** `CI/Pages`
- **Sintoma:** Deploy conclui no GitHub Actions, mas arquivos ou subdiretórios iniciados por `_` (ou extensões específicas) falham ao carregar no navegador com HTTP 404.
- **Causa Raiz:** Por padrão, o GitHub Pages passa o site pelo processador **Jekyll**, que ignora diretórios e arquivos prefixados com `_` ou aplica transformações indevidas.
- **Solução:** Criar um arquivo vazio `.nojekyll` na raiz do diretório de saída Web (`build/web/.nojekyll`) antes do `actions/upload-pages-artifact`.
- **Prevenção:** Incluir `touch build/web/.nojekyll` como passo fixo no workflow `.github/workflows/deploy-web.yml`.

---

### `ERR-004` — Engasgos, estalos ou silêncio com `AudioStreamGenerator` no Web Single-Thread
- **Data:** `2026-12-08`
- **Categoria:** `Áudio`
- **Sintoma:** Efeitos sonoros gerados proceduralmente via `AudioStreamGenerator` falham, picotam (*buffer underrun*) ou causam queda severa de FPS no navegador.
- **Causa Raiz:** Sem threads dedicadas (`variant/thread_support=false`), o preenchimento contínuo do ring-buffer no `_process()` disputa o mesmo loop principal de renderização/JS do navegador, tornando o streaming procedural frágil.
- **Solução:** Substituir `AudioStreamGenerator` por `AudioStreamWAV` (buffers PCM pré-sintetizados na inicialização ou gravados em disco) e arquivos `.ogg` curtos reproduzidos por `AudioStreamPlayer` / `AudioStreamPlayer2D`.
- **Prevenção:** Regra estrita de arquitetura: proibido `AudioStreamGenerator` em runtime no `limiar2`.

---

### `ERR-005` — `uid://` órfãos e `Failed to load resource` no Godot 4.4
- **Data:** `2026-12-08`
- **Categoria:** `Godot4.4/Resources`
- **Sintoma:** Ao rodar `godot --headless --quit` ou exportar no CI, surgem erros `ERROR: Cannot open file 'uid://...'` ou cenas apontam para scripts/texturas inexistentes após renomear arquivos.
- **Causa Raiz:** O Godot 4.4 gera arquivos `.uid` para scripts/recursos e grava referências `uid://...` dentro de `.tscn` e `.tres`. Mover ou renomear arquivos via terminal/git sem atualizar o `.uid` correspondente ou referências textuais deixa UIDs órfãos.
- **Solução:** Ao criar ou mover recursos fora do editor Godot, manter pares `arquivo.gd` + `arquivo.gd.uid` consistentes (ou referenciar por caminho `res://...` válido quando gerado via texto) e rodar validação headless para reimportar/verificar integridade.
- **Prevenção:** Sempre executar `godot --headless --path src --import` / `--quit` após alterações estruturais em `src/` e checar ausência de erros de UID no log.

---

### `ERR-006` — Coordenadas de mouse dessincronizadas no Viewport `640×360` (`keep`)
- **Data:** `2026-12-08`
- **Categoria:** `Input/Viewport`
- **Sintoma:** O cone da lanterna, o retículo de mira ou o *drag & drop* do inventário `6×4` ficam deslocados do cursor real quando a janela está maximizada, em tela cheia ou com barras pretas (*letterbox*).
- **Causa Raiz:** Misturar coordenadas da janela física (`DisplayServer.mouse_get_position()` / `event.position` sem transformação de viewport) com coordenadas lógicas da câmera `640×360` quando `stretch/mode="viewport"` e `stretch/aspect="keep"` estão ativos.
- **Solução:**
  - Para mira e lanterna no mundo isométrico: usar `get_global_mouse_position()` a partir de um `Node2D` dentro do mundo.
  - Para UI do inventário `6×4` em `CanvasLayer`: usar `get_viewport().get_mouse_position()` ou eventos locais (`_gui_input(event)`) dos controles dentro do `Control` ancorado ao viewport `640×360`.
- **Prevenção:** Nunca usar `DisplayServer.mouse_get_position()` nem hardcodar resolução da janela do SO em cálculos de mira ou grade.

---

### `ERR-007` — Colisão falsa ou perda de item ao rotacionar (`R`) no inventário `6×4`
- **Data:** `2026-12-08`
- **Categoria:** `Gameplay/UI`
- **Sintoma:** Ao tentar rotacionar um item `2×1` (ex.: Gravador ou Kit Médico `1×2`) pressionando `R`, o sistema acusa colisão consigo mesmo ou deixa o item sair fora dos limites `[0..5, 0..3]`.
- **Causa Raiz:** A função de validação `can_place(item, x, y, rotated)` consulta a matriz de ocupação enquanto as células antigas do próprio `item` ainda estão marcadas como ocupadas, ou gira sem verificar bordas/reverter estado.
- **Solução:**
  1. Passar `ignore_item_id = item.instance_id` para `can_place(...)`.
  2. Ao rotacionar um item já encaixado, testar `(x, y)` e deslocamentos de compensação de 1 célula (`(x-1, y)`, `(x, y-1)`) antes de recusar; se nenhuma posição couber, cancelar a rotação mantendo estado anterior íntegro.
- **Prevenção:** Escrever teste determinístico de borda e auto-colisão na lógica da grade antes de integrar à UI final.

---

### `ERR-008` — `Y-Sort` invertido em tiles isométricos e personagens atravessando paredes
- **Data:** `2026-12-08`
- **Categoria:** `Render/PixelArt`
- **Sintoma:** Miriam ou a Anomalia aparecem na frente de um balcão/parede mesmo estando atrás dele no plano isométrico, ou desaparecem atrás do piso.
- **Causa Raiz:** Piso foi colocado dentro do mesmo nó `y_sort_enabled` que os obstáculos verticais, ou o pivô dos sprites está no centro geométrico em vez da base de contato no chão.
- **Solução:** Separar em camadas: `GroundLayer` (sem Y-sort, sempre atrás) e `WorldYSort` (`y_sort_enabled = true`) contendo Miriam, Anomalia, balcão, luminária e paredes baixas com pivô na base.
- **Prevenção:** Conferir alinhamento de origem/pivô na base de todo sprite no plano isométrico `2:1`.

---

### `ERR-009` — Corrupção de estado no drag+rotação e *soft-lock* em contêiner com inventário cheio (`PG-01`)
- **Data:** `2026-12-08`
- **Categoria:** `Gameplay/UI`
- **Sintoma:** No Preview Gate `PG-01` (`preview/art_direction_preview.html`), fechar o inventário `6×4` durante um arraste combinado com rotação (`R`) deixava `item.rotated` alterado fora da célula original, causando sobreposição visual/lógica; além disso, coletar o contêiner `mesa_arquivo` (`chave_ala_oeste` + `municao_38`) com a grade quase cheia podia marcar `done = true` sem entregar a chave ou exceder `max_stack = 12`.
- **Causa Raiz:** `toggleInventory()` limpava `state.inv.drag = null` sem restaurar `origX`, `origY` e `origRot`; `addItemToInventory()` não particionava excesso acima de `max_stack = 12`, e `mesa_arquivo` usava uma única flag booleana `done` para dois itens distintos.
- **Solução:**
  1. Em `toggleInventory()`, restaurar `it.x = drag.origX`, `it.y = drag.origY` e `it.rotated = drag.origRot` antes de zerar `state.inv.drag`.
  2. Respeitar estritamente `max_stack = 12` em `tryAddItem()` distribuindo sobras em novos slots livres.
  3. Rastrear `keyRemaining` e `ammoRemaining` separadamente em `mesa_arquivo` para impedir *soft-lock* da Porta da Ala Oeste.
- **Prevenção:** Cobrir cancelamento de *drag* com rotação, limite `max_stack = 12` e coleta parcial de contêineres nos *smoke tests* de todo preview e na futura suíte GDScript em `src/`.

### `ERR-010` — Erro de tipo `Vector2` -> `float` e deriva axial no deslizamento isométrico `2:1`
- **Data:** `2026-12-08`
- **Categoria:** `Godot4.4/Resources`
- **Sintoma:** Na primeira importação headless (`Godot 4.4.1`), `anomaly_entity.gd:167` acusou `Parse Error: Value of type "Vector2" cannot be assigned to a variable of type "float"` (`gy = cand_y`); além disso, atualizar apenas `gx` ou `gy` após converter `iso_to_grid` em `player_controller.gd` e `anomaly_entity.gd` causaria deriva diagonal em movimentos horizontais/verticais na tela.
- **Causa Raiz:** Como `iso_x = (gx - gy) * 16` e `iso_y = (gx + gy) * 8`, variar apenas `iso_x` altera simultaneamente `gx` e `gy` no espaço de grade; descartar o outro componente do `Vector2` retornado por `IsoMath.iso_to_grid` distorce o vetor de deslocamento.
- **Solução:** Atualizar ambos `gx = cand.x` e `gy = cand.y` nos dois passos de colisão deslizante (`step_iso_x` e `step_iso_y`) tanto em `src/player/player_controller.gd` quanto em `src/world/anomaly_entity.gd`.
- **Prevenção:** Manter tipagem estática rigorosa (`cand_x: Vector2`) e rodar `godot --headless --path src --import --quit` após toda alteração em scripts de movimento.

### `ERR-011` — Atribuição de ternário `Array` em `Array[bool]` e warning de `size` com `PRESET_FULL_RECT`
- **Data:** `2026-12-08`
- **Categoria:** `Godot4.4/Resources`
- **Sintoma:** No primeiro *smoke test* headless (`task-55`), `game_state.gd:361` lançou `Trying to assign an array of type "Array" to a variable of type "Array[bool]"` ao executar `try_add_item()`, e `grid_inventory_ui.gd` / `hud.gd` emitiram warnings `Nodes with non-equal opposite anchors will have their size overridden after _ready()`.
- **Causa Raiz:** Expressões ternárias com arrays literais (`[false, true] if cond else [false]`) produzem `Array` não-tipado em GDScript 4.4.1; definir `size = Vector2(640, 360)` manualmente após `set_anchors_preset(Control.PRESET_FULL_RECT)` conflita com as âncoras esticadas.
- **Solução:** Declarar `var rots: Array[bool] = [false]` com `append(true)` condicional em `game_state.gd`, e remover atribuições diretas de `size` nos `Control` com `PRESET_FULL_RECT` (`grid_inventory_ui.gd` e `hud.gd`).
- **Prevenção:** Sempre executar *smoke test* completo em runtime `--headless` exercitando `try_add_item()` e instanciação da árvore `main.tscn` antes de declarar build limpo.

### `ERR-012` — Dupla transformação mundo→tela, ponto cego à queima-roupa e proximidade acoplada à lanterna (`RG-01`)
- **Data:** `2026-12-08`
- **Categoria:** `Gameplay/UI`
- **Sintoma:** Na auditoria do Release Gate `RG-01` (`8.9 / 10`), foram identificados 3 defeitos de runtime/lógica: (1) `get_interactable_screen_pos()` e `get_player_muzzle_screen_pos()` multiplicavam `get_viewport_transform() * get_canvas_transform()`, deslocando as linhas da mira e prompts `[E]`; (2) disparos à queima-roupa (`proj < 6.0`) ignoravam o Eco da Triagem em `reception_world.gd`; (3) o `elif dist_iso < 44.0` em `anomaly_entity.gd` ficava anulado quando `flashlight_on == true` e a lanterna apontava para o lado oposto. Além disso, `CRIT_THRESHOLD` foi alinhado de `0.92` para `0.95` conforme `vertical_slice_spec.md`.
- **Causa Raiz:** No Godot 4, `Node2D.get_canvas_transform()` já converte coordenadas do mundo para coordenadas do viewport `640×360` usadas pelo `CanvasLayer`; compor `get_viewport_transform()` aplicava o stretch/offset da janela em duplicidade. No combate, `proj >= 6.0` criava zona morta de `6 px`, e a cadeia `if/elif` unificava detecção por cone de luz e proximidade corporal.
- **Solução:**
  1. Usar apenas `get_canvas_transform() * world_pos` em `reception_world.gd`.
  2. Alterar `proj >= 6.0` para `proj >= 0.0` em `reception_world.gd`.
  3. Separar `if ai_state == AiState.PATRULHA and dist_iso < 44.0:` em bloco `if` independente em `anomaly_entity.gd`.
  4. Alinhar `AimCombat.CRIT_THRESHOLD = 0.95` e atualizar referências de `.github/workflows/deploy-web.yml` nos documentos.
- **Prevenção:** Cobrir projeção mundo→viewport, disparo à queima-roupa e detecção por proximidade de costas nos *smoke tests* headless.

### `ERR-013` — Normal Map 2D escuro (`PointLight2D.height == 0`), `.json` ausente no export Web e `fix_alpha_border` em pixel art
- **Data:** `2026-12-08`
- **Categoria:** `Render/PixelArt`
- **Sintoma:** Ao promover spritesheets `64×64` com `CanvasTexture` (`diffuse_texture` + `normal_texture`) e metadados `player_iso.json` para `src/`, (1) luzes `PointLight2D` com `height = 0.0` deixam o relevo 2.5D chapado ou escuro quando sobrepostas ao centro do sprite; (2) `export_presets.cfg` com `include_filter=""` pode omitir metadados `.json` se carregados via `FileAccess` no pacote Web `.pck`; (3) o import padrão do Godot 4.4 ativa `process/fix_alpha_border=true` e `detect_3d/compress_to=1` em `.png`, podendo alterar pixels transparentes do Normal Map.
- **Causa Raiz:** No Godot 4 (`GL Compatibility`), o cálculo `dot(normal, light_dir)` usa `PointLight2D.height` como componente `Z` da luz; sem altura positiva, luzes próximas ao pivô têm vetor `Z = 0`. Além disso, `all_resources` só garante inclusão automática de `.json` quando carregado como `Resource` (`JSON`) ou listado em `include_filter`.
- **Solução:**
  1. Definir `height > 0` em todas as `PointLight2D` da cena (`PersonalHalo = 34.0`, `FlashlightCone = 24.0`, `MuzzleLight = 24.0`, `LampTungstenLight = 46.0`).
  2. Carregar `player_iso.json` via `ResourceLoader.load()` (com fallback `FileAccess` e tabela `DEFAULT_ANIMS`) e configurar `include_filter="*.json"` em `src/export_presets.cfg`.
  3. Configurar `compress/mode=0` (Lossless), `mipmaps/generate=false`, `process/fix_alpha_border=false` e `detect_3d/compress_to=0` em `player_iso.png.import` e `player_iso_n.png.import`.
- **Prevenção:** Cobrir `has_normal_map()`, `PointLight2D.height > 0`, `include_filter="*.json"` e validação `tools/validate_assets.py` na suíte headless (`src/tests/test_protagonist_and_slice.gd`).

### `ERR-014` — `No artifacts named "github-pages" were found` no CI do GitHub Pages
- **Data:** `2026-12-08`
- **Categoria:** `CI/Pages`
- **Sintoma:** No workflow `.github/workflows/deploy-web.yml` (run `48034173809`), o export Web do Godot 4.4.1 e o `actions/upload-pages-artifact@v3` concluíram com sucesso (`9.78 MB`), mas o passo imediato `actions/deploy-pages@v4` (0.5 s depois no mesmo job) falhou com `Found 0 artifact(s)` / `No artifacts named "github-pages" were found`.
- **Causa Raiz:** Executar `upload-pages-artifact` e `deploy-pages` no mesmo job cria condição de corrida com a indexação eventual de artefatos da API do GitHub Actions.
- **Solução:** Separar `build` (export Godot + `upload-pages-artifact@v3`) e `deploy` (`needs: build` + `deploy-pages@v4`) em dois jobs distintos em `.github/workflows/deploy-web.yml`, seguindo o padrão oficial do GitHub Pages.
- **Prevenção:** Sempre manter `build` e `deploy` como jobs separados com `needs: build` em workflows de GitHub Pages.

### `ERR-015` — `Identifier "IsoMath" / "PixelArtFactory" / "AimCombat" not declared` ao rodar após clone limpo
- **Data:** `2026-12-08`
- **Categoria:** `Godot4.4/Resources`
- **Sintoma:** Após `git clone`, executar diretamente `Godot_v4.4.1 --path "$PWD\src"` sem abrir o editor ou importar antes exibe erros de parse `Identifier "IsoMath" not declared in the current scope`, `Could not find type "ReceptionWorld"` e `Identifier "PixelArtFactory" not declared`.
- **Causa Raiz:** `src/.godot/` é ignorado no Git (`.gitignore`); sem uma primeira importação, o cache `src/.godot/global_script_class_cache.cfg` (que mapeia todos os `class_name`) e os `.ctex` em `src/.godot/imported/` ainda não existem no disco.
- **Solução:** Rodar **uma única vez** após clonar o repositório:
  `Godot_v4.4.1-stable_win64.exe --headless --path "$PWD\src" --import --quit`
  antes de abrir o jogo com `--path "$PWD\src"`.
- **Prevenção:** Documentar o passo único `--import --quit` no `README.md` e em toda instrução de primeira execução local após clone.

### `ERR-016` — Tela cinza vazia ao colar `--import --quit` seguido do comando de abrir o jogo no PowerShell (Windows)
- **Data:** `2026-12-08`
- **Categoria:** `Windows/PowerShell`
- **Sintoma:** Ao colar em sequência no PowerShell o comando `& "...Godot_v4.4.1-stable_win64.exe" --headless --path ... --import --quit` e logo abaixo `& "...Godot_v4.4.1-stable_win64.exe" --path ...`, o jogo abre com janela totalmente cinza (`#4D4D4D`) enquanto o terminal ainda exibe `reimport: step 51` / `loading_editor_layout: end`.
- **Causa Raiz:** No Windows, `Godot_v4.4.1-stable_win64.exe` é um binário do subsistema GUI — o PowerShell **não aguarda** o término de executáveis GUI antes de iniciar a linha seguinte. Assim, a segunda instância abre o projeto antes de `--import` concluir `.godot/global_script_class_cache.cfg` e `.godot/imported/*.ctex`, falhando o parse da cena principal e renderizando apenas a cor de fundo padrão (`#4D4D4D`). Além disso, `preview/warehouse_test/project.godot` ainda não definia `environment/defaults/default_clear_color` escuro (`#06090f`).
- **Solução:**
  1. Usar `Start-Process -Wait -NoNewWindow -FilePath "...Godot_v4.4.1-stable_win64.exe" -ArgumentList '--headless','--path',"$PWD\preview\warehouse_test",'--import','--quit'` sempre que encadear `--import` com o lançamento do jogo no PowerShell (ou rodar o comando de abrir separadamente depois que o import terminar).
  2. Definir `environment/defaults/default_clear_color=Color(0.0235, 0.0353, 0.0588, 1)` (`#06090f`) em `preview/warehouse_test/project.godot`.
- **Prevenção:** Nunca colar duas chamadas consecutivas a `Godot_v4.4.1-stable_win64.exe` sem `-Wait` no PowerShell, e sempre validar renderização real via `xvfb-run` + `--write-movie` em Godot 4.4.1 OpenGL3 (`gl_compatibility`).

### `ERR-017` — Triângulos vazios `#070b14` nos cantos do viewport `16:9` no diorama *full-bleed* (`PG-V2-02`)
- **Data:** `2026-12-08`
- **Categoria:** `Render/PixelArt`
- **Sintoma:** Na primeira rodada do `PG-V2-02` (`7.7 / 10`), `preview/assets/diorama_fullbright.png` ainda exibia `17.86%` da tela (`73.7%` do canto inferior esquerdo, `33.6%` do inferior direito e `26.8%` do topo) em vazio `#070b14`, contradizendo o requisito de enquadramento *full-bleed*.
- **Causa Raiz:** Uma grade isométrica `8×8` de tiles `96×48` com origem em `(368, 26)` termina antes das coordenadas de grade correspondentes aos cantos `(0, 360)` (`gx≈3.5, gy≈11.1`) e `(640, 360)` (`gx≈10.1, gy≈4.5`), além de deixar o fundo cru acima do corte das paredes NW/NE.
- **Solução:**
  1. Expandir o piso para `13×13` (`MAP_COLS = 13, MAP_ROWS = 13`) e estender as paredes NW/NE para `10` módulos cada em `tools/build_warehouse_art_v2.py`.
  2. Preencher a laje arquitetônica de corte do teto acima do topo das paredes NW/NE com `PAL["OUT_INDIGO"]` (alinhado ao conceito visual `warehouse_mood_concept.jpg`).
  3. Adicionar checagem automática em `testes/rodar_testes.py` (`check_full_bleed_diorama`) garantindo `0` pixels vazios `#070b14` em `preview/assets/diorama_fullbright.png`.
- **Prevenção:** Sempre projetar os 4 cantos do viewport `640×360` de volta para `(gx, gy)` antes de escolher o tamanho do mapa e validar pixel a pixel via teste automatizado.

### `ERR-018` — Contaminação de materiais no downscale 1080p→`96×96` da protagonista (óculos/olho verdes, manchas azuis na jaqueta/mochila e botas azuis)
- **Data:** `2026-12-08`
- **Categoria:** `Render/PixelArt`
- **Sintoma:** Na inspeção em close-up `10×` da protagonista `96×96` (V2.1), os óculos vintage de latão na testa e o olho esquerdo caíram na rampa `JACKET_*` (verde-oliva), a jaqueta e a mochila apresentavam manchas azuis (`PANTS_*`) e granulação entre frames, as botas marrons ficaram azul-grafite iguais à calça, a orelha/mão de costas perderam o tom de pele e `aim_front`/`aim_back` eram cópias do `idle` sem arma nem lanterna.
- **Causa Raiz:** O `BOX` downscale 10× misturava o lineart preto interno do vídeo 1080p com o preenchimento, criando pixels escuros dessaturados que `cool_shift` empurrava para `PANTS_MID` azul; `is_brown` estava limitado a `y_norm < 0.72` (excluindo as botas em `y >= 0.78`), `is_back` bloqueava `SKIN` totalmente, e não havia refino facial/óculos ancorado nem desenho de braço/lanterna/pistola para `idle`/`aim`.
- **Solução:**
  1. Em `tools/extract_flow_walk.py` (V2.2 Artesanal), adicionar despill azul estendido + `inpaint_internal_lineart_1080p()` em 1080p antes do downscale para que costuras/dobras herdem a cromaticidade do próprio material.
  2. Travar quantização por material (botas marrons em `y_norm >= 0.78`, zero `PANTS_*` na mochila/sacos de dormir, pele liberada nas mãos e perfil das costas) e aplicar `cleanup_material_clusters()`.
  3. Refinar artesanalmente cabeça, óculos de latão dourados + lentes `GOGGLE_LENS` e olhos expressivos ancorados por frame (`refine_head_front` / `refine_head_back`), e criar poses dedicadas `idle_front` (lanterna tática acesa alinhada ao cone 2.5D do diorama) e `aim_front`/`aim_back` (pistola tática + lanterna).
  4. Adicionar `check_protagonist_v22_craft()` em `testes/rodar_testes.py` garantindo óculos de latão+lente, zero verde no rosto, botas marrons, zero azul na mochila e poses `aim` distintas.
- **Prevenção:** Sempre inspecionar close-ups `8×–10×` de cabeça, tronco, costas e botas antes de aprovar sprites extraídos de vídeo e manter `check_protagonist_v22_craft()` ativo no CI/testes.

### `ERR-019` — Esmagamento de sprite 1080p para `86 px` / `24` cores + rosto desenhado em código gera "pixelão blocadão" distante da referência-alvo
- **Data:** `2026-12-08`
- **Categoria:** `Render/PixelArt`
- **Sintoma:** Apesar da limpeza V2.2 (`96×96`, `24` cores), a protagonista comparada lado a lado com a referência-alvo (`~151 px` de altura) ainda parecia muito blocada e simplificada, perdendo expressão facial real, mechas finas, fivelas da mochila e textura do desenho 1080p.
- **Causa Raiz:** Em `86 px` de altura útil (`640×360`), a cabeça tem apenas ~`9×9 px` e uma paleta de 24 cores força blocos grossos; substituir o rosto por template desenhado por código também altera a identidade facial original dos vídeos 1080p.
- **Solução:**
  1. Subir o padrão do jogo para **V3 Hi-Bit HD (`960×540` nativo, tiles `144×72`, paredes `144×216`, protagonista `160×160` com `142 px` úteis)**.
  2. Em `tools/extract_flow_walk.py` (V3), preservar integralmente o rosto e o traço fino do vídeo 1080p usando dilatação `fg` de 3 px antes do `LANCZOS` (zero halo azul) + paleta híbrida global fixa de `64` cores (`16` âncoras curadas de pele rosada/cachecol mostarda/olhos/contorno + `48` adaptativas `MEDIANCUT`) + 2 passadas anti-órfãos (`0.03%`).
  3. Validar automaticamente via `check_protagonist_v3_hibit_hd()` em `testes/rodar_testes.py`.
- **Prevenção:** Nunca reduzir personagens principais abaixo da densidade necessária para preservar a identidade facial da arte original, nem sobrepor templates manuais de pixelão sobre arte 1080p de alta fidelidade.

### `ERR-020` — `SubViewportContainer(stretch=true)` bloqueia troca de resolução PS1 (`480×270`/`640×360`) e emite warning no Godot 4.4.1
- **Data:** `2026-12-08`
- **Categoria:** `Render/PixelArt`
- **Sintoma:** Ao tentar alterar `sub_viewport.size` para `480×270` ou `640×360` no preview 3D PS1, o Godot 4.4.1 emitia `WARNING: Can't change the size of a SubViewport with a SubViewportContainer parent that has stretch enabled` e mantinha a renderização em `1280×720` sem pixelização real.
- **Causa Raiz:** Quando `SubViewportContainer.stretch = true`, o contêiner força `SubViewport.size` ao retângulo da janela física, rejeitando alterações manuais de resolução interna.
- **Solução:** Substituir `SubViewportContainer` por um `SubViewport` independente (`UPDATE_ALWAYS`, `MSAA_DISABLED`) exibido por um `TextureRect` fullscreen (`PRESET_FULL_RECT`, `EXPAND_IGNORE_SIZE`, `STRETCH_SCALE`, `TEXTURE_FILTER_NEAREST`) usando `sub_viewport.get_texture()` e `ps1_post.gdshader` (`preview/ps1_3d_preview/scripts/main.gd`).
- **Prevenção:** Nunca usar `SubViewportContainer(stretch=true)` quando a cena precisar alternar resoluções internas retrô em runtime.

### `ERR-021` — Ossos Mixamo `:` → `_`, escala `0.01` em `BoneAttachment3D` e *candy-wrapper twist* no braço ao mirar (`PG-PS1-01`)
- **Data:** `2026-12-08`
- **Categoria:** `Godot4.4/Resources`
- **Sintoma:** No preview 3D PS1 (`protagonist.glb`), (1) inicialmente `find_bone("mixamorig:LeftArm")` retornava `-1` deixando a protagonista em T-pose e sem arma/lanterna; (2) anexos de mão herdavam a escala `0.01` do esqueleto Mixamo (ficando com `2 mm`); (3) na Rodada 1 do `PG-PS1-01` (`8.1/10`), torcer `_r_hand_idx` em `+0.62 rad` no eixo longitudinal e manter `PersonalSpill` fora de `model_root` criou torção/escurecimento no antebraço direito e desalinhou a pistola/lanterna em close-up.
- **Causa Raiz:** O importador glTF do Godot 4.4.1 sanitiza `:` para `_` nos nomes de ossos (`mixamorig_RightHand`), preserva a unidade em centímetros (`scale = 0.01`) na hierarquia da Armature, e malhas sem *twist bones* sofrem estreitamento (*candy-wrapper*) quando o osso da mão gira no eixo longitudinal em relação ao antebraço.
- **Solução:**
  1. Resolver nomes de ossos com fallback `mixamorig_` / `mixamorig:` e compensar `inv_scale = _compute_skeleton_inv_scale()` em todo `BoneAttachment3D` (`preview/ps1_3d_preview/scripts/player_ps1.gd`).
  2. Remover a torção longitudinal de `_r_hand_idx`, nivelando a pistola pela rotação local em `pistol_node.rotation_degrees = Vector3(0, 34, 0)`, alinhar o laser ao eixo real do cano (`pistol_node.global_basis.y`) e mover `PersonalSpill` para filho de `model_root`.
  3. Validar automaticamente `bones_resolved`, `aim_arm_separation_m >= 0.25`, `pistol_grip_offset_m <= 0.10` e `flashlight_grip_offset_m <= 0.10` no `--self-check` e em `testes/rodar_testes.py`.
- **Prevenção:** Sempre inspecionar poses procedurais de mira em **close-up real OpenGL3** e rodar asserções de separação de braços e encaixe de equipamento no `--self-check`.

### `ERR-022` — Mãos retas em `.glb` sem ossos de dedos, vazamento de FX/áudio ao sair e `volume_db` preso em `_play_sfx()` (`PG-PS1-02`)
- **Data:** `2026-12-08`
- **Categoria:** `Godot4.4/Resources`
- **Sintoma:** (1) Mãos do `.glb` gerado por IA vinham totalmente retas sem ossos individuais de dedos, deixando a mão aberta ao segurar pistola; (2) após implementar disparos com faíscas/estojos e `.wav`, sair logo após um tiro em `--capture-preview` emitiu `WARNING: ObjectDB instances leaked at exit` / `1 resources still in use`; (3) `_play_sfx()` só escrevia `volume_db` quando `vol_offset != 0.0`, deixando passos normais mais baixos depois de andar agachado.
- **Causa Raiz:** Rigs Mixamo simplificados de 24 ossos terminam em `LeftHand`/`RightHand`; nós FX filhos do pai e streams ativos no fechamento rápido ficam pendentes no `ObjectDB`; e `volume_db` mutável precisa de um volume base salvo.
- **Solução:**
  1. Em `tools/optimize_glb_ps1.py`, aplicar dobramento articulado de 3 falanges (`DIP → PIP → MCP`) + polegar na malha base (mão feminina relaxada) e embutir 2 Morph Targets glTF 2.0 (`GripRight` e `GripLeft`) acionados suavemente via `set_blend_shape_value()`.
  2. No `_exit_tree()` de `player_ps1.gd`, parar os `AudioStreamPlayer`, zerar `p.stream = null` e liberar os nós pendentes de `_fx_items`.
  3. Salvar `base_db` em metadata no `_make_audio_player()` e sempre aplicar `base_db + vol_offset` em `_play_sfx()`.
- **Prevenção:** Cobrir `blend_shape_count >= 2`, `has_grip_right_bs`, `has_grip_left_bs`, `shot_ok`, `reload_ok` e `crouch_hip_drop_m >= 0.25` no `--self-check` e em `testes/rodar_testes.py`.

### `ERR-023` — Cruzamento de pernas em `Walking`/`Running`, dedos tortos na malha IA e troca de índices de Shape Keys no Blender `bmesh` (`PG-PS1-03`)
- **Data:** `2026-12-08`
- **Categoria:** `Render/PixelArt`
- **Sintoma:** No teste jogado pelo criador (vídeo + screenshot): (1) as pernas da protagonista cruzavam em X ao andar/correr; (2) dobrar os triângulos irregulares das mãos do Meshy AI gerou dedos tortos/serrilhados e deixou a lanterna flutuando acima da mão esquerda; (3) na 1ª exportação de Shape Keys no Blender 5.3 após `bmesh.ops.delete()`, os índices de `r_verts`/`l_verts` ficaram deslocados (`delta = 1.45 m`), jogando a mão para trás do ombro.
- **Causa Raiz:** (1) `Walking`/`Running` do Mixamo já possuem folga estreita (`11 cm` / `5 cm`), e somar adução interna `±0.072 rad` reduziu a separação abaixo de `0 cm`, além de deslocamento cumulativo em `Hips.x`; (2) malha triangulada irregular sem *edge loops* rasga ao dobrar 200°; (3) `bm.to_mesh(mesh)` após `delete()` compacta vértices em ordem diferente de `n_body_verts + i`.
- **Solução:**
  1. Remover toda adução interna nas coxas, usar `_hips_rest_pos.x + hip_shift_x` absoluto sincronizado à fase real do pé de apoio e validar `walk_min_foot_sep_m >= 0.08` e `run_min_foot_sep_m >= 0.05` em 12 frames no `--self-check` e em `testes/rodar_testes.py`.
  2. Reconstruir as duas mãos com topologia **quad limpa** no Blender 5.3 (`tools/rebuild_hands_blender.py`), capturando `bm.verts.index_update()` + `[v.index]` exatos antes de `bm.to_mesh()` com assert `max_delta <= 0.14 m`, e posicionar pistola/lanterna nos `GRIP_CENTER` medidos no Blender.
- **Prevenção:** Sempre validar `min_foot_sep` em 12 frames no `--self-check` e nunca confiar em índices implícitos após `bmesh.ops.delete()`.

---

### `ERR-024` — Achatamento de dedos em dobras 90°, empunhadura fora do eixo Z da palma e mira apontando para o chão ao agachar (`PG-PS1-04`)
- **Data:** `2026-12-08`
- **Categoria:** `Modelagem/Animação 3D (Blender 5.3 + Godot 4.4)`
- **Sintoma:** Na reconstrução ao vivo das mãos e das 7 animações da protagonista no Blender 5.3 via MCP: (1) tubos de dedo sem anéis bissetores pinçavam em dobras de ~85°; (2) `shape_key_add()` no Blender 5.3 criava Shape Keys com `value=1.0`; (3) posicionar a lanterna ao longo do eixo Y do braço em vez do eixo anatômico Z da palma (polegar→mindinho) deixava a lanterna apontando para cima na mira; e (4) sobrepor as rotações de braço de `Aim_Idle` diretamente sobre o tronco inclinado de `Crouch_Idle` fazia a pistola apontar ~28° para baixo.
- **Causa Raiz:** Falta de anel intermediário/bissetor por falange, confusão entre eixo longitudinal do braço e eixo real da empunhadura fechada na palma, valor inicial `1.0` de Shape Keys no Blender 5.3 e ausência de compensação do pitch do tronco no espaço do esqueleto ao combinar mira com agachamento.
- **Solução:**
  1. Reconstruir dedos com **anéis bissetores de 8 lados + raiz embutida `-9 mm` na palma + base tenar fluida** (`tools/rebuild_hands_blender.py`) e zerar explicitamente `GripRight.value = 0.0` e `GripLeft.value = 0.0` antes de exportar o `.glb`.
  2. Gravar as **7 animações nativas em NLA** (`Idle_Female`, `Walk_Female`, `Run_Female`, `Crouch_Idle`, `Crouch_Walk`, `Aim_Idle` postura Harries com lanterna paralela à frente, e `Shoot_Recoil`) aterradas em `z = 0.000 m`.
  3. Montar `HandPistol` e `HandFlashlight` no Godot usando a `Basis` exata medida no osso do Blender, compensar `-28°` em `RightArm`/`LeftArm` no espaço do esqueleto quando `is_crouching`, usar `_recoil_just_fired` booleano para reset seguro de `Shoot_Recoil` em qualquer FPS e validar `aim_pistol_fwd_z`, `aim_flashlight_fwd_z` e `crouch_aim_pistol_y` no `--self-check` e em `testes/rodar_testes.py`.
- **Prevenção:** Sempre auditar close-ups no Blender MCP (`look`) e nos 5 prints reais do Godot antes de fechar a entrega, mantendo asserções diretas de direção de pistola/lanterna em pé e agachada no `--self-check`.

---

### `ERR-025` — `Control` raiz engolindo cliques de tiro/mira (`MOUSE_FILTER_STOP`), rotação fora de mira e saltos de pose em 1 frame (`PG-PS1-05`)
- **Data:** `2026-12-08`
- **Categoria:** `Input/UI + Animação 3D (Godot 4.4)`
- **Sintoma:** No jogo aberto no PC, clicar com o botão esquerdo não disparava e segurar o botão direito não acionava a mira; além disso, Miriam virava automaticamente para o cursor do mouse mesmo parada fora de mira, e alternar entre `Idle`, `Crouch`, `Walk` e `Aim` dava cortes rápidos ("gatilhos robóticos").
- **Causa Raiz:** Em Godot 4, o nó raiz `main.gd` (`extends Control` com `PRESET_FULL_RECT`) nasce com `mouse_filter = Control.MOUSE_FILTER_STOP`, consumindo todos os eventos `InputEventMouseButton` antes que cheguem em `_unhandled_input(event)`. Fora de mira, o código mirava `model_root` para `aim_world_point`, e o `AnimationPlayer` manual sobrescrevia ossos de uma pose para outra sem amortecimento contínuo.
- **Solução:**
  1. Configurar `mouse_filter = Control.MOUSE_FILTER_IGNORE` no `Control` raiz, no `TextureRect` e em todos os painéis HUD não interativos, tratando `MOUSE_BUTTON_RIGHT`, `MOUSE_BUTTON_LEFT` e `KEY_SPACE` em `_input(event)`.
  2. Implantar modelo **Project Zomboid**: fora de mira, `_facing_yaw` só muda com `WASD` (Miriam permanece virada exatamente para onde foi deixada e a câmera fica estável sem seguir o mouse); segurando Botão Direito (ou `Q`), gira suavemente para o cursor com retículo no chão (`ZomboidAimReticle`) e leve *look-ahead*.
  3. Adicionar `_smooth_skeleton_pose()` (slerp exponencial de caminho curto `dot >= 0` em todos os ossos + lerp em `Hips`) e `_aim_blend` com *smoothstep* cúbico (`0.24 s`), eliminando estalos entre estados.
  4. Validar `InputEventMouseButton` real (`mouse_shoot_ok`), persistência de direção (`zomboid_facing_ok`), proximidade *Harries* (`<= 0.22 m`) e sequência de **3 mordidas Zumbi ↔ Miriam** (`bite_3x_ok`) no `--headless --self-check` e em `testes/rodar_testes.py`.
- **Prevenção:** Nunca depender de `_unhandled_input()` para eventos de mouse quando a cena raiz é um `Control` full-rect; sempre incluir teste headless disparando `InputEventMouseButton` real pelo handler de input da cena.

### `ERR-026` — Zumbi tombando rígido sem morte esqueletal, `Death_Fall` reiniciando em pé, Euler XYZ flutuando ao deitar e `--no-sculpt-hands` no `.glb` (`PG-PS1-06`)
- **Data:** `2026-12-09`
- **Categoria:** `3D/Animation/UI`
- **Sintoma:** (1) Ao morrer, o zumbi caía inclinando `model_root.rotation.x` como boneco rígido com os braços presos para cima; (2) na 3ª mordida, `Death_Fall` de Miriam reiniciava em pé ao atingir o último frame (`LOOP_NONE`), e no Blender a rotação Euler XYZ em `Hips` deixava a cabeça suspensa a `0.54 m` (ou as pernas do zumbi a `0.89 m`); (3) rodar `optimize_glb_ps1.py` sem `--no-sculpt-hands` sobrescreveu os Shape Keys `GripRight`/`GripLeft` das mãos feitas no Blender; (4) na captura da Maleta RE4 (`shot_8`), abrir a maleta antes de `_sync_hud_now()` deixava o botão `USAR ITEM` desincronizado do HP.
- **Causa Raiz:** No Godot 4 (`callback_mode_process = MANUAL`), clipes `LOOP_NONE` mudam `is_playing()` para `false` no fim da linha do tempo, fazendo helpers genéricos de loop reiniciarem do `t = 0`. No Blender, aplicar rotação Z após X no `Hips` inclina o eixo longitudinal fora do plano `z = 0`.
- **Solução:**
  1. Autoria de `Zombie_Death` real em `zombie.glb` (`1871 KB`, `tools/add_zombie_death_blender.py`) e revisão de `Death_Fall` em `protagonist.glb` (`1430 KB` com `--no-sculpt-hands`, `tools/rebuild_hands_blender.py`) usando `Quaternion(X, +pitch) @ Quaternion(Y, roll_spine)` e braços soltos horizontalmente — ambos repousam rentes ao concreto (`miriam_dead_head_y = 0.26 m`, `zombie_dead_head_y = 0.22 m`).
  2. Controlar mortes em `player_ps1.gd` e `zombie_ps1.gd` via acumulador limitado `_death_anim_time = minf(_death_anim_time + delta, dlen)` + `anim_player.seek(_death_anim_time, true)`, mantendo o cadáver imóvel no último frame.
  3. Implementar cone de mira 3D focável (`ImmediateMesh`, `±24° → ±2°`, tiro aleatório dentro do cone + traçante 3D + crítico `2×`) e HUD/Maleta Tática `6×4` estilo Resident Evil 4 (`attache_hud.gd` com ECG vivo, pausa do mundo, sincronia automática em `sync_hud_state`, `ERR-007`/`ERR-009` e consumo real de reserva 9mm).
  4. Travar `aim_cone_ok`, `miriam_death_floor_ok`, `zombie_death_floor_ok`, `re4_case.all_ok`, `heal_via_case_ok` e as 8 capturas (`shot_1..shot_8`) no `--self-check` e em `testes/rodar_testes.py`.
- **Prevenção:** Sempre usar acumulador explícito + `seek()` para animações `LOOP_NONE` de morte, compor quedas no chão via `q_pitch(X) @ q_roll_spine(Y)`, passar `--no-sculpt-hands` ao otimizar `.glb` já modelado no Blender, e chamar `_refresh_inspector()` ao mudar HP/seleção na maleta.

### `ERR-027` — Ragdoll Mixamo `0.01×` catapultando (`head_y = 2.84 m`) por impulso incompatível e recorte de retratos invadindo vizinhos (`PG-PS1-07`)
- **Data:** `2026-12-09`
- **Categoria:** `3D/Physics/UI`
- **Sintoma:** (1) Na 1ª calibração do ragdoll físico do zumbi em `zombie_ps1.gd`, aplicar `apply_central_impulse` independentes em `Head` (`5 kg`) e `Chest` (`16 kg`) gerava velocidades incompatíveis na junta `ConeTwistJoint3D`, catapultando o cadáver (`head_y = 2.84 m`) ao encostar em caixas/mesa; (2) na 1ª extração de `portraits_health_sheet`, expandir `half_w` além do span `[x0, x1]` cortou pedaços do rosto vizinho na borda de cada retrato `128×128`; (3) ícones de armas/itens em fundo chroma-magenta exigiam despill de borda para zero franja rosa.
- **Causa Raiz:** No Godot 4 (`GodotPhysics3D`), `RigidBody3D` sob um `Armature` Mixamo escalado em `0.01` distorcem limites de juntas, e impulsos em `N·s` aplicados sem respeitar a razão de massa entre cabeça e tronco geram força restauradora explosiva nas juntas.
- **Solução:**
  1. Construir o ragdoll em `zombie_ps1.gd` com `11 RigidBody3D` em escala `1:1 m` (filhos de `get_parent()`, `collision_layer = 8`, `collision_mask = 1`) + `10 ConeTwistJoint3D`, definindo `linear_velocity` coerente por parte no instante da morte e atualizando apenas a posição em `Hips` + rotações locais relativas nos demais ossos (zero esticamento de malha, limpeza segura em `_clear_ragdoll()`/`_exit_tree()`).
  2. Testar o ragdoll fisicamente no `--headless --self-check` via `await get_tree().physics_frame` (`75` frames reais → `head_y = 0.10–0.12 m` no piso).
  3. Recortar cada retrato estritamente em `[x0, x1]` com preenchimento na cor do fundo (`tools/build_ps1_ui_assets.py`), alinhar os 3 `.glb` do Meshy (`glock.glb`, `rifle.glb`, `shotgun.glb`) em `tools/prepare_meshy_weapons_blender.py` (`+Z` cano, empunhadura em `(0,0,0)`) e travar verificação automática de `halo=0` nos 11 ícones em `testes/rodar_testes.py`.
- **Prevenção:** Nunca pendurar `RigidBody3D` de ragdoll dentro de `Armature` escalado em `0.01×`, inicializar ragdolls por velocidade linear coerente (não impulsos soltos por osso) e sempre inspecionar folhas de contato de retratos/ícones antes de integrar.

---

### `ERR-028` — Cone de mira tremendo no cano, arma longa atravessando lanterna e braços do zumbi abrindo em T-pose no agarrão (`PG-PS1-08`)
- **Data:** `2026-12-09`
- **Categoria:** `3D/Gameplay/UI`
- **Sintoma:** (1) Com o cone acoplado ao cano/mão (`pistol_muzzle`), o cone chacoalhava durante respiração e recuo, e bordas finas `< 0.01 m` quebravam por sub-pixel culling em `640×360`; (2) equipar Rifle M4 ou Escopeta Cano Duplo na postura Harries de pistola deixava a lanterna na mão esquerda atravessando o guarda-mão; (3) na 1ª captura do agarrão (`shot_6_zombie_bite.png`), somar `+grab_in` no eixo `UP` dos ombros do zumbi abria o braço direito para fora em vez de abraçar os ombros da Miriam, e o anel `[E] AFASTAR` em `+56 px` ficava sobre o rosto do zumbi.
- **Causa Raiz:** Origem do cone ligada ao nó da mão/arma herda transformações da animação; armas longas exigem apoio da mão esquerda sob o fuste/guarda-mão com `hand_flashlight_node` oculta; e o sinal do eixo `UP` na rotação `skeleton_space` dos braços do zumbi afastava os ombros quando `grab_in > 0`.
- **Solução:**
  1. Ancorar `aim_cone_rig` em `Vector3(global_position.x, 0.055, global_position.z)` orientado por `_cone_smooth_dir` (`body_fwd_xz`), desenhar leque truncado (`near_r = 0.55 m`, bordas `0.0145–0.017 m`, arco pontilhado 58%, linha central carmesim `>= 65%`), desacelerar fechamento (`focus_stand = 0.25–0.30/s`) e testar `slow_focus_ok` + `cone_stable_ok` no `--self-check`.
  2. Gravar 5 animações nativas no Blender 5.3 (`LongGun_Idle`, `LongGun_Aim`, `LongGun_Recoil`, `Grab_Struggle`, `Shove_Push` → `15` anims em `protagonist.glb` `1523 KB`) usando 2-bone IK + composição `R_des_gun_w @ R_gun_in_rh_inv`, ocultando `hand_flashlight_node` quando `is_using_long_gun()`.
  3. Inverter o sinal de `grab_in` em `zombie_ps1.gd` para envolver os ombros de Miriam (`GRAB_HOLD_DIST_M = 0.64 m`), sincronizar liberação bidirecional (`release_grab` / `release_grab_silently` em `take_hit`, `reset`, morte), mover o anel `[E] AFASTAR` para `+112 px` e adotar HUD ultra-clean (só rosto bottom-left, cápsula mínima bottom-right, ajuda oculta em `[H]`).
- **Prevenção:** Nunca ancorar indicadores de mira em ossos animados de mão/recuo, sempre testar visualmente os frames reais de agarrão/arma longa em OpenGL3 e manter asserções de estabilidade do cone, ocultação da lanterna e ciclo completo de agarrão/empurrão em `main.gd` + `testes/rodar_testes.py`.

---

### `ERR-029` — Mão esquerda pronada na arma longa, deslize dos pés ao girar mirando e balanço lateral `20.4°` do tronco andando (`PG-PS1-09`)
- **Data:** `2026-12-09`
- **Categoria:** `3D/Gameplay/Animation`
- **Sintoma:** (1) Segurando Rifle M4 ou Escopeta Cano Duplo, a coronha entrava `~5 cm` atrás do ombro e a mão esquerda ficava com a palma virada para baixo (ou dedos sobressaindo fora da telha da escopeta); (2) ao girar o mouse parado mirando, Miriam girava como estátua deslizando as botas no concreto; (3) caminhando em `Walk_Female`, o peito (`Spine2`) oscilava `20.4°` para a esquerda e direita a cada passo.
- **Causa Raiz:** `target_rh.y = sh_r.y - 0.220 m` não compensava o comprimento real da coronha (`0.265–0.284 m`), o 2-bone IK do braço esquerdo não supinava o antebraço (`l_palm_in_lf`) nem deslocava o punho para `+X` de modo a centralizar a palma sob o cano; `Aim_Idle`/`LongGun_Aim` tinham pernas estáticas sem estado *turn-in-place*; e `bake_mocap("Walking")` somava rotação yaw artificial sobre um mocap Mixamo que já tinha torção lateral.
- **Solução:**
  1. Medir o `bbox` real de `rifle.glb`/`shotgun.glb` e a normal real da palma de `mixamorig:LeftHand` (`Basis` vs `GripLeft`) no Blender 5.3; calibrar `LongGun_Aim` com postura bladed (`Hips = -32°`), soleira da coronha `+0.010 m` à frente da junta do ombro direito, supinação real via `align_left_hand_palm` (`lh_palm_up_y = +0.86`) e punho deslocado `+0.058 m` em `+X` para encaixar a palma exatamente embaixo do guarda-mão / telha de madeira.
  2. Gravar `Aim_Turn_Left` e `Aim_Turn_Right` (`17` animações NLA em `protagonist.glb`, `1562 KB`) e detectar giro parado em `player_ps1.gd` (`_turn_yaw_vel` + histerese `_turn_in_place_hold`, `aim_turn_speed = 6.8`), acionando passos reais em pé e `Crouch_Walk` proporcional ao giro agachada com overlay de mira + SFX de passos.
  3. Estabilizar o yaw mundial de `Hips`/`Spine`/`Spine1`/`Spine2`/`Neck`/`Head` em `Walk_Female` via `rotate_bone_world_z` (reduzindo o span de `Spine2` de `20.4°` para **`1.2°`**) e travar `longgun_palm_up_ok`, `turn_in_place_ok` (em pé + agachada) e `walk_torso_stable_ok` no `--self-check` e em `testes/rodar_testes.py`.
- **Prevenção:** Sempre medir vetores reais de palma/coronha no Blender antes de posicionar mãos em armas longas, jamais girar `model_root` parado mirando sem ciclo *turn-in-place* e manter o limite `walk_spine_yaw_span_deg <= 6.0°` no CI local.

---

### `ERR-030` — Armadilhas de retargeting Mixamo FBX (`turn 90` *In-Place*, eixo da lanterna `fl_beam_in_lh` e compensação `-36°` em agachamento mocap) (`PG-PS1-10`)
- **Data:** `2026-12-09`
- **Categoria:** `3D/Animation/Pipeline`
- **Sintoma:** Na 1ª execução do retargeting dos 3 Packs Mixamo (`Pro_Rifle_Pack`, `Pistol_Handgun_Locomotion_Pack`, `Female_Locomotion_Pack`) em `tools/apply_mixamo_mocap_blender.py`: (1) `Aim_Turn_Left`/`Right` reportavam `src_turn=+0.0deg` porque o loop fechava o último frame no frame `0` antes de descontar os `±90°`; (2) `aim_flashlight_fwd_z` caiu para `0.0` por usar vetor fixo em vez da projeção rest-pose de `(0, -1, 0)`; (3) `crouch_aim_pistol_y` subiu para `+0.26` porque a compensação `-36°` do antigo `Crouch_Idle` procedural era forte demais para o tronco mais ereto de `pro_rifle/idle crouching.fbx`.
- **Causa Raiz:** Diferenças de rest-pose entre `X Bot` e `Miriam`, fechamento prematuro de loop em clipes com *root rotation* (`±90°`) e compensação angular acoplada a uma pose procedural antiga.
- **Solução:**
  1. Em `tools/apply_mixamo_mocap_blender.py`, transferir todas as `16` animações de mocap via **World-Space Delta Retargeting** topológico (`R_delta_w = R_src_pose_w @ R_src_rest_w_inv`), amostrar os 4 clipes `turn 90` com `sample_loop=False` antes de descontar `-(hips_yaw - y_start)` para *In-Place* limpo, e calcular `fl_beam_in_lf`/`fl_beam_in_lh` dinamicamente a partir de `Vector((0, -1, 0))` em rest-pose (`aim_flashlight_fwd_z = 1.0`, `harries_fl_pistol_dist = 0.14 m`).
  2. Integrar `Crouch_LongGun_Aim`, `Crouch_Turn_Left`, `Crouch_Turn_Right`, `LongGun_Walk` e `Pistol_Walk` nativos em `player_ps1.gd` (`22` animações NLA em `protagonist.glb`, `1539 KB`) e recalibrar a compensação de mira agachada para `-14°` (`crouch_aim_pistol_y = -0.10`, `z = 0.98`).
- **Prevenção:** Nunca amostrar clipes *root-rotation* com `loop=True` antes do desconto de yaw, derivar vetores de acessório (`fl_beam_in_lh`, `l_palm_in_lf`) do rest-pose real do esqueleto destino e manter a validação automática de todas as `22` animações no `--self-check` e `testes/rodar_testes.py`.

---

### `ERR-031` — Braços desgovernados ao vivo após mocap Mixamo (`+pole` invertido, singularidade `180°`, flips de hemisfério, *double-blending* e overlay local sobre `Spine2` divergente) (`PG-PS1-11`)
- **Data:** `2026-12-09`
- **Categoria:** `3D/Animation/Runtime`
- **Sintoma:** Ao testar ao vivo o commit `486e906`, Miriam apresentava braços torcidos/desgovernados em múltiplos estados: `Crouch_Turn_Right` explodia `155.5°` (`maxRH=0.842 m`, `dot=-0.77`), `Idle/Walk_Female` torcia o braço esquerdo `180°` apontando a lanterna para dentro, `LongGun_Walk` torcia o rifle atrás do ombro esquerdo (`+0.87, -0.04, +0.50`), `Aim_Turn_Left`/`Crouch_Turn_Left` levantavam o rifle `35°` para o céu, `Crouch_Idle`/`Walk` seguravam um "rifle fantasma", e disparos/recargas davam um salto súbito de `40°` no quadril/tronco.
- **Causa Raiz:** (1) `solve_two_bone_ik_arm` em `tools/apply_mixamo_mocap_blender.py` passou `+p_vec` em vez de `-pole` (torcendo o úmero `180°`) e `aim_bone_y_and_roll` usou `y0.rotation_difference(y1)` com singularidade em `180°`; (2) não havia normalização de hemisfério de quaternions (`prev_q.dot(q) < 0`); (3) `_apply_upper_body_aim_overlay()` em `player_ps1.gd` copiava quaternions locais gravados em `Spine2 = -50°` sobre clipes base com `Spine2 = 0°..-24°` e empilhava `-14°` de pitch em clipes já agachados; (4) `anim_player.play(anim, 0.22)` disputava com `_smooth_skeleton_pose()` (*double-blending*); (5) `Shoot_Recoil`/`LongGun_Recoil`/`Reload_Pistol` ainda vinham da base procedural antiga (`hipsYaw = -14°` vs `-54°` do Mixamo); e (6) regravar `protagonist.glb` fora do editor sem `godot --headless --import` fazia o Godot ler o cache antigo em `.godot/imported/`.
- **Solução:**
  1. Reescrever o solver em `tools/apply_mixamo_mocap_blender.py` com base ortonormal direta sem singularidade + `-pole`, estabilização suave de `Spine2`/`Head`, continuidade de hemisfério em todos os ossos/frames e validador rígido em tempo de build (`--python-exit-code 1`).
  2. Exportar **33 animações NLA autocontidas** (`protagonist.glb`, `1725.7 KB <= 2 MB`) cobrindo todos os estados de Pistola e Rifle/Escopeta (parada, andando, correndo `LongGun_Run`, mirando, mirando andando, girando esquerda/direita em pé e agachada), braços relaxados limpos em `Crouch_Idle`/`Crouch_Walk` (zero rifle fantasma) e `Shoot_Recoil`/`LongGun_Recoil`/`Reload_Pistol` re-gravados sobre a postura Mixamo (`0°` snap).
  3. Em `player_ps1.gd`, usar `anim_player.play(anim_name, 0.0)` deixando `_smooth_skeleton_pose()` como único suavizador *shortest-path*, substituir o antigo overlay local cruzado por seleção direta das 33 animações nativas + coice aditivo leve no espaço do esqueleto e remover os caches mortos (`_cache_upper_body_aim_poses()`).
  4. Adicionar auditoria multiframe `arm_integrity_ok` em `main.gd --self-check` e `testes/rodar_testes.py` varrendo todas as 33 animações (`arm_hemisphere_flips == 0`, `arm_max_step_deg <= 42°`, `arm_max_transition_deg <= 25°` e cano nivelado + palma supinada ao vivo).
- **Prevenção:** Nunca aprovar retargeting só com poses estáticas; sempre executar `--import` após atualizar `.glb`, auditar varredura multiframe + transições em 60 FPS e inspecionar visualmente grade ao vivo de todos os estados (`Crouch`, `Walk`, `Run`, `Turn L/R`, `Rifle/Glock`).

---

### `ERR-032` — Singularidade IK em `ang_a = 90°`, mão atravessando coxa ao agachar, lanterna por baixo, banner tampando `Zombie_Eat` e oscilação `CHASE ↔ PATROL` (`PG-PS1-12`)
- **Data:** `2026-12-09`
- **Categoria:** `3D/Animation/Gameplay`
- **Sintoma:** Durante a entrega `PG-PS1-12`: (1) ao puxar a mão direita para perto do ombro e estender a esquerda até o guarda-mão/cano em `Crouch_LongGun_Turn_Left`, `RightForeArm@f11` deu um flip exato de `180.0°`; (2) em `Crouch_Idle`, a mão esquerda atravessava `-2.2 cm` para dentro da coxa esquerda; (3) a lanterna ficava segurada por baixo com punho invertido; (4) o `death_banner` no centro da tela tampava o zumbi ajoelhando sobre o corpo da Miriam; e (5) no `AiState.CHASE` em `zombie_ps1.gd`, estar a `dist <= 0.85 * bite_reach_m` durante cooldown de mordida caía no `else: ai_state = PATROL` e piscava entre `PATROL` e `CHASE`.
- **Causa Raiz:** (1) `d = max(0.06)` violava a desigualdade triangular `d >= |l2 - l1| = 0.070 m` e usar `-pole` como referência de roll do úmero colineava exatamente com `dir_upper` quando `ang_a = 90°` (`d == sqrt(l2^2 - l1^2)`); (2) o posicionamento da mão agachada não consultava os vértices reais deformados da coxa; (3) o alinhamento da lanterna travava só 1 eixo (facho) deixando o roll livre; (4) `death_banner` tinha `anchor_top=0.5`; (5) a condição `elif dist > bite_reach_m * 0.85 and dist < 14.0` jogava distâncias curtas no `else`.
- **Solução:**
  1. Em `tools/apply_mixamo_mocap_blender.py`: impor `d_min = abs(l1 - l2) + 0.032` e usar a derivada analítica ortogonal `upper_roll_in = (fwd * sin(ang_a) - pole * cos(ang_a)).normalized()` (`Crouch_LongGun_Turn_Left` caiu de `180.0°` para `17.5°`); implementar `align_left_hand_flashlight_side_grip()` com matriz 3-eixos `R_FL_IN_LH` (polegar no topo, pegada lateral); medir `get_lthigh_max_z()` via depsgraph garantindo folga `>= 0.06 m` (`+12.5 cm` real em `Crouch_Idle/Walk`); migrar locomoção de armas longas/pistola para `Female_Locomotion_Pack` + `feminize_posture()`; e salvar `raw_models/miriam_editable.blend`.
  2. Em `tools/add_zombie_death_blender.py` + `zombie_ps1.gd` + `player_ps1.gd`: adicionar animação `Zombie_Eat` em loop no `zombie.glb` (`1894 KB`), alinhar o zumbi ao torso real caído (`get_corpse_torso_world_pos()` + `is_corpse_on_floor()` + `spawn_corpse_eat_fx()`), corrigir `CHASE → PATROL` apenas quando `dist >= 14.0`, restaurar mecânica de barulho 3D (`emit_noise` + anéis no chão + `NoiseWaveMeter` 5 barras + IA `PATROL/INVESTIGATE/CHASE`) e mover `death_banner` para o topo (`offset_top = 22..104`).
- **Prevenção:** Manter no `--self-check` e `testes/rodar_testes.py` as 4 novas asserções (`longgun_barrel_grip_ok`, `crouch_hand_clear_ok`, `noise_stealth_ok` com estabilidade de `CHASE` em cooldown e `zombie_eat_corpse_ok`), além de checagem de vértices de coxa em build no Blender.

---

### `ERR-033` — Mão esquerda flutuando sob a telha da escopeta, coronha atravessando a manga do ombro e mão solta em *low-ready* (`PG-PS1-13`)
- **Data:** `2026-12-09`
- **Categoria:** `3D/Animation/WeaponFit`
- **Sintoma:** No close-up enviado pelo criador (`media_1796815811591_ce6f7b71.png`), (1) havia um vão preto de `~3 cm` entre a palma esquerda e a telha de madeira da escopeta; (2) a coronha afundava `10.2 cm` para dentro do ombro/manga branca; (3) o cabo da escopeta/pistol grip do rifle ficava ligeiramente desalinhado na palma direita; e (4) em `LongGun_Idle/Walk/Run` (*low-ready*), a mão esquerda ficava `8 cm` fora da arma.
- **Causa Raiz:** O solver mirava a origem do **pulso** (`LeftHand.head`) em offset aproximado de `RightHand`, ignorando o deslocamento real de `pistol_node` (`P_POS_IN_RH`) e o centro real do berço fechado da palma (`LH_GRIP_CENTER_IN_LH = (0.01914, 0.07395, 0.00990)`); além disso, `RightHand` estava muito recuada (`sh_r.y - 0.214`) e em `low_ready` o alvo na telha ficava a `0.64 m` do ombro esquerdo (além dos `0.455 m` do braço).
- **Solução:**
  1. Em `tools/apply_mixamo_mocap_blender.py`: implementar `get_pistol_world_matrix()` (exatamente igual a `pistol_node` em `player_ps1.gd`) e `compute_forend_lh_rot()` (palma `+0.96` para cima, 4 dedos subindo no lado direito da telha e polegar à frente no lado esquerdo), resolvendo o pulso de trás para frente (`target_wrist_lh = forend_center_w - R_des_lh_w @ LH_GRIP_CENTER_IN_LH`) em todas as 14 animações de arma longa (mira em pé/andando/girando/agachada/recuo + patrulha *low-ready* na cintura dentro dos `0.43 m` de alcance).
  2. Avançar o punho direito no bolso frontal do ombro (`sh_r.y - 0.268`) e calibrar `SHOTGUN_MODEL_OFFSET = (0.0, -0.022, 0.044)` e `RIFLE_MODEL_OFFSET = (0.0, 0.008, 0.006)` sincronizados com `muzzle_local` em `preview/ps1_3d_preview/scripts/player_ps1.gd`.
  3. Exportar `protagonist.glb` (`1725.6 KB`) **antes** de anexar a coleção `Weapon_Refs` (`Shotgun_Ref` e `Rifle_Ref` parenteados em `mixamorig:RightHand`) no `raw_models/miriam_editable.blend`.
- **Prevenção:** Adicionar medição em runtime `longgun_forend_palm_err_m <= 0.025 m` no `--self-check` de `main.gd` para `LongGun_Aim`, `Crouch_LongGun_Aim` e `LongGun_Idle`, impedindo qualquer regressão de "mão flutuando sob a telha".

---

### `ERR-034` — Efeito "garfo" e dedos invadindo a telha, pulso quebrado `90°` na lanterna e revisão condescendente em miniaturas (`PG-PS1-14`)
- **Data:** `2026-12-09`
- **Categoria:** `3D/Hands/Animation/QA`
- **Sintoma:** Recortes 1:1 reais do criador mostraram (1) 4 dedos separados fininhos ("garfo") atravessando a telha de madeira da escopeta com a pulseira colada no metal do receptor; (2) na lanterna em pé, o pulso esquerdo dobrava `90°` reto para o chão; e (3) na 1ª rodada do `PG-PS1-14` (`7.8/10`, reprovado), uma dobra de `132°` no bloco unido ainda fazia a ponta invadir a lateral da telha/trilho do M4.
- **Causa Raiz:** (1) Em rig de 1 osso por mão sem ossos individuais nos dedos, 4 tubos separados finos não se adaptam a múltiplos objetos e viram "garfo"; (2) alinhar `fl_basis.z` (perpendicular aos dedos) para frente enquanto o antebraço aponta horizontal força `90°` de quebra no pulso; (3) medir apenas distância do centro da palma não detecta penetração da ponta dos dedos na largura real da telha (`~5 cm`).
- **Solução:**
  1. Em `tools/rebuild_hands_blender.py`: substituir os dedos separados por **mãos estilizadas PS1/Signalis (`build_ps1_finger_block()` — bloco unido de 4 dedos na mão esquerda, indicador + bloco unido de 3 dedos na mão direita)** e adicionar o 3º Shape Key dedicado **`GripForend`** em berço em U aberto de `84°` (`22°/38°/24°`), conectado ao `player_ps1.gd` (`_bs_grip_forend`) para armas longas.
  2. Em `tools/apply_mixamo_mocap_blender.py`: implementar `follow_forearm=True` em `align_left_hand_flashlight_side_grip()` com braço relaxado ao lado do quadril/coxa (reduzindo dobra do pulso na lanterna para **`13.8°–21.4°`**, travado em build `<= 34°`), avançar a mão na telha para `gun_forend_local = (-0.006, 0.040, 0.342)` longe do receptor, sincronizar `SHOTGUN_MODEL_OFFSET`/`RIFLE_MODEL_OFFSET` com `player_ps1.gd` e adicionar a checagem geométrica real **`[FOREND FIT]`** exigindo `0` vértices da mão dentro da seção da telha da Escopeta e do guarda-mão do Rifle (`shotgun=0, rifle=0`).
- **Prevenção:** Exigir sempre recortes **1:1 crus** das regiões críticas (mãos, armas, pulsos) nas revisões independentes + manter as travas em build `wristBend <= 34°` e `[FOREND FIT] shotgun=0, rifle=0`.

---

### `ERR-035` — Aspecto "Playmobil" no bloco liso da mão e listras escuras artificiais na 1ª tentativa de sulcos (`PG-PS1-15`)
- **Data:** `2026-12-09`
- **Categoria:** `3D/Hands/UV/QA`
- **Sintoma:** (1) Embora o bloco unido PS1 de `PG-PS1-14` tivesse resolvido o "garfo" e as penetrações, a silhueta lisa sem divisão entre dedos parecia mão de "Playmobil"; (2) na 1ª iteração de marcação dos dedos, usar UV sombreado a `0.68×` da luminância da pele, bandas largas (`22%/78%`) e faces flat (`f.smooth = False`) gerou 3 listras marrom-escuras artificiais nos close-ups 1:1.
- **Causa Raiz:** Um bloco sem ondulação geométrica nem escadinha natural de comprimento dos dedos perde leitura anatômica de perto; por outro lado, vincos com contraste forte demais (`< 0.78×`) e normais quebradas (`smooth = False`) viram faixas pintadas na textura *nearest* PS1. Além disso, o eixo `r = f.cross(u)` inverte o sinal de `Z` entre mão esquerda (`+1`) e direita (`-1`), exigindo `z_sign` para alinhar indicador→mindinho corretamente em ambos os lados.
- **Solução:**
  1. Em `tools/rebuild_hands_blender.py`: evoluir `build_ps1_finger_block(..., n_fingers=4|3)` para esculpir um **perfil contínuo fechado com lóbulos arredondados individuais** (4 dedos na mão esquerda, 3 na mão direita ao lado do indicador no gatilho), sulcos geométricos de `~48–50%` com bandas estreitas (`11%/89%`, `f.smooth = True`), comprimentos naturais escalonados (`[+0.001, +0.0065, +0.0015, -0.0105]` esquerda; `[+0.005, +0.0005, -0.0095]` direita com `z_sign`) e pontas arredondadas individuais.
  2. Implementar `find_skin_and_crease_uvs(skin_uvs, mesh_obj)` buscando na própria textura da Miriam um pixel de pele pêssego levemente sombreado (`target = 0.86×`, faixa estrita `0.78..0.91×`) aplicado apenas no fundo estreito dos sulcos, mantendo `protagonist.glb` em `1750 KB <= 2 MB` (`9097` verts) e `[FOREND FIT] shotgun=0, rifle=0`.
- **Prevenção:** Manter a luminância de `crease_uv` sempre na faixa `0.78..0.92×` em relação ao `skin_uv` base, com `f.smooth = True` e inspeção visual em recortes 1:1 reais antes de qualquer revisão.

---

### `ERR-036` — Vão de `2 cm` sob o M4, pulso `110°` na lanterna mirando pistola, mão vazia com Glock equipada e `--import` assíncrono no Windows (`PG-PS1-16`)
- **Data:** `2026-12-09`
- **Categoria:** `3D/Animation/Pipeline`
- **Sintoma:** Prints reais do criador mostraram: (1) vão visível de `~2 cm` entre a palma esquerda e o guarda-mão do Rifle M4; (2) na mira de pistola, o pulso esquerdo ainda dobrava `90°–110°` para baixo segurando a lanterna; (3) parada com a Glock 19 equipada, Miriam ficava com a mão direita vazia e a lanterna colada na coxa; (4) na 1ª tentativa de captura, rodar `Godot --headless --import --quit` com `&` no PowerShell encerrou no `step 0/104` e renderizou o `.glb` antigo em cache.
- **Causa Raiz:** (1) `RIFLE_MODEL_OFFSET` deixava o M4 `+5.3 mm` à direita e `+3.6 mm` acima da Escopeta, e `gun_forend_local.y = 0.040` punha a superfície da palma `18–21 mm` abaixo; (2) `pose_pistol_harries()` chamava `align_left_hand_flashlight_side_grip()` sem `follow_forearm=True` e estava fora da trava `wristBend <= 34°`; (3) `pistol_node.visible` e `GripRight` só ligavam mirando ou com arma longa; (4) binário GUI Windows não bloqueia `&` no PowerShell (`ERR-016`).
- **Solução:**
  1. Em `tools/apply_mixamo_mocap_blender.py` + `player_ps1.gd` + `main.gd`: alinhar `RIFLE_MODEL_OFFSET = (-0.005, -0.014, 0.010)` e subir `gun_forend_local.y` para `0.053` (`[FOREND FIT] shotgun=0, rifle=0`, `longgun_forend_palm_err_m = 0.0`); reescrever `pose_pistol_harries()` com apoio diagonal e `follow_forearm=True`, estendendo a trava `wristBend <= 34°` a todos os **13 clipes com lanterna** (`19.2°–32.9°`); posicionar a lanterna parada/andando claramente fora da coxa (referência Foto 4) e adicionar `pose_right_arm_pistol_ready()` mantendo `pistol_node.visible = true` e `GripRight = 1.0` sempre que Miriam estiver viva/livre.
  2. Gerar preview artístico conceitual do novo **Inventário RPG (`Costas: 1 Arma Grande`, `Cinto: 1 Arma Curta + 1 Lanterna`, `6` Bolsos) + Baú de Suprimentos** antes de programar, conforme pedido do criador.
- **Prevenção:** Sempre usar `Start-Process -Wait -NoNewWindow` ao chamar `Godot_v4.4.1-stable_win64.exe --import --quit` no Windows PowerShell e manter a trava `wristBend <= 34°` ativa em **todas** as animações com lanterna (inclusive mira de pistola).

---

### `ERR-037` — Tubos 3D desnecessários nos dedos quando o criador queria o bloco liso PS1 com listras finas (`PG-PS1-17`)
- **Data:** `2026-12-09`
- **Categoria:** `3D/Hands/Style`
- **Sintoma:** O criador preferiu a silhueta limpa do bloco liso PS1/Signalis (`PG-PS1-14`) sem dedos 3D esculpidos/saltados, pedindo apenas listras finas marcando a divisão dos dedos.
- **Causa Raiz:** Modelar lóbulos cilíndricos profundos (`48%`) alterou a simplicidade retrô do bloco PS1; além disso, a marcação anterior com `crease_flags[k] or crease_flags[kn]` pintava 2 quads largos por divisória.
- **Solução:** Em `tools/rebuild_hands_blender.py`: restaurar o bloco oval liso contínuo (`oval_h()`, `8935` verts, `protagonist.glb = 1731 KB`) com pares estreitos de vértices (`stripe_hw = 0.026/0.032`, `~1.8 mm`) e pintar **apenas** a tira divisória interna com `crease_flags[k] and crease_flags[kn]` usando `crease_uv` quente (`0.72×` da pele), removendo também o aviso depreciado `mat.use_nodes`.
- **Prevenção:** Em malhas low-poly PS1, usar pares estreitos de vértices + `and` (nunca `or`) para faixas/listras pintadas por face UV sem inflar geometria 3D.

### `ERR-038` — Locomoção dura da cintura para cima + `ANIMATION_CALLBACK_MODE_PROCESS_MANUAL`, estado Desarmada e alinhamento 3D no Inventário RPG 360° (`PG-PS1-18`)
- **Data:** `2026-12-09`
- **Categoria:** `3D/Animation/UI`
- **Sintoma:** (1) No vídeo de teste do criador, Miriam andava e corria muito dura da cintura para cima (`Spine2` congelado em `0.66°` e braços quase estáticos); (2) ao implementar o Inventário RPG 3D com Miriam giratória em `SubViewport` isolado, `AnimationMixer.ANIMATION_CALLBACK_MODE_MANUAL` causou `Parse Error` no Godot `4.4.1`, a Escopeta nas costas tocava de leve o cabelo e a Glock no cinto flutuava `3 cm` fora do quadril na 1ª captura OpenGL3; (3) na revisão independente (`PG-PS1-18`), apontou-se que guardar todas as armas no Baú (`current_weapon_id == ""`) ainda caía em fallback `"glock"` dentro de `start_reload()`.
- **Causa Raiz:** `guide_torso_yaw(0.0, 0.96, 0.95)` anulava quase 100% da contra-rotação torácica do mocap; no Godot `4.4.1` o enum é `ANIMATION_CALLBACK_MODE_PROCESS_MANUAL`; e `get_current_weapon_data()` tinha fallback padrão para `WEAPONS["glock"]` herdado da época em que a pistola era fixa.
- **Solução:**
  1. Em `tools/apply_mixamo_mocap_blender.py`: medir `get_stride_signal()` diretamente de `LeftFoot.y` vs `RightFoot.y` para dirigir contra-rotação natural do tronco (`Spine2 = 4.7°` em `Walk`, `~9°` + `+10°` inclinação atlética em `Run`) e balanço oposto dos braços (`±7.5 cm` andando / `±13 cm` correndo), mantendo punho reto na lanterna via projeção perpendicular do feixe (`wristBend = 15.9°–27.8°`) e `0` flips (`protagonist.glb = 1752 KB`, `33` anims NLA).
  2. Em `preview/ps1_3d_preview/scripts/attache_hud.gd` + `player_ps1.gd` + `warehouse_builder.gd` + `main.gd`: criar `SupplyChest3D` no depósito (`[E] BAÚ DE SUPRIMENTOS`), coldres 3D reais nas costas/cinto (`-0.01, -0.02, -0.155` costas e `±0.142–0.145` cinto sem invadir cabelo ou flutuar), palco `SubViewport` `own_world_3d = true` com `ANIMATION_CALLBACK_MODE_PROCESS_MANUAL`, rotação 360°, arrastar-e-soltar com anéis pulsantes desobstruídos no corpo 3D + aviso de girar para as costas, Bolsos `6 -> 8 -> 10` (Pochete +2 ativa) e Baú `6×4`.
  3. Em `player_ps1.gd` + `main.gd`: bloquear `start_reload()`, `try_shoot()` e `set_aiming(true)` quando `current_weapon_id == ""` (retornando `{}` em `get_current_weapon_data()`), cobrindo o fluxo completo Desarmada + troca Baú ↔ Costas + Upgrade no `--self-check`.
- **Prevenção:** Sempre sincronizar balanço de tronco/braços ao sinal real dos pés do mocap, inspecionar coldres 3D e overlays ao vivo em OpenGL3, e cobrir o estado Desarmada no `--self-check`.

### `ERR-039` — Tiros atravessando caixotes quando Miriam fica encostada + mecânica completa de Faca de Combate 3D (`PG-PS1-19`)
- **Data:** `2026-12-09`
- **Categoria:** `3D/Physics/Combat`
- **Sintoma:** No vídeo enviado pelo criador (`media_1796823815875_cd55438a.mp4`), quando Miriam ficava colada na pilha de caixotes (`CrateBaseL`/`CrateTopL`) com o Rifle M4 e atirava, os tiros e traçantes atravessavam a caixa sólida e acertavam o zumbi atrás dela; além disso, o jogo ainda não possuía modelo 3D real nem mecânica jogável da Faca de Combate.
- **Causa Raiz:** (1) Com a cápsula da Miriam (`r = 0.27 m`) encostada no caixote, `pistol_muzzle` (`0.55 m` à frente no Rifle M4) penetrava o interior do `BoxShape3D`, e `PhysicsRayQueryParameters3D` tinha `hit_from_inside = false` por padrão (ignorando o caixote onde o raio nasceu); (2) caixotes únicos de `0.84–0.95 m` ficavam abaixo da linha de disparo em pé (`1.26 m`).
- **Solução:**
  1. Em `player_ps1.gd`: raycast anti-cobertura de 2 estágios (`chest_origin -> muzzle_level` + `chest_origin -> 18 m`, `y = 0.78 m` agachada / `1.02 m` em pé, ambos com **`hit_from_inside = true`**) + recorte em tempo real de cada fatia do cone de mira (`_rebuild_aim_cone_geometry`) contra `mask = 1`.
  2. Em `warehouse_builder.gd`: caixotes industriais com altura sólida de cobertura (`1.06–1.14 m`) e colisão do Baú cobrindo a tampa (`0.56 m`).
  3. Faca de Combate 3D gerada no Meshy (`meshy-t2` + `meshy-7` 2K, `knife.glb = 230 KB`), 2 WAVs foley (`knife_slash.wav`, `knife_hit.wav`), 3 novas animações NLA (`Knife_Idle`, `Knife_Slash_1`, `Knife_Slash_2` → `36` anims, `protagonist.glb = 1790 KB`), 4º slot corporal `BAINHA · FACA` com bainha horizontal 3D no cinto traseiro, saque `3` (`∞ LÂMINA`) e golpe rápido/contra-ataque `V`/`X`/botão lateral do mouse.
- **Prevenção:** Cobrir `bullet_crate_block_ok` e `knife_combat_ok` (incluindo bloqueio de tiro e faca atrás de `CrateBaseL`) em `main.gd --self-check` e `testes/rodar_testes.py`.

### `ERR-040` — Câmera Close-up atravessando caixotes + bug de tela ao abrir o Baú com zoom + braço esquerdo levantado ao agachar + auditoria completa da personagem (`PG-PS1-20`)
- **Data:** `2026-12-09`
- **Categoria:** `3D/Camera/Animation/UI`
- **Sintoma:** (1) A câmera próxima só existia escondida no `F4` e entrava dentro do caixote `CrateFrontL` perto do Baú de Suprimentos; (2) ao apertar zoom e abrir o Baú, a tela apresentava glitch visual (dois `SubViewport` ativos simultaneamente em `gl_compatibility`, `scale` overshoot no `case_shell`, resize de `preview_vp` sem debounce e toast/ajuda vazando atrás do modal); (3) ao agachar com a pistola na mão, o braço esquerdo com a lanterna ficava levantado acima do ombro ("asa de frango"); (4) auditoria completa revelou ainda 7 problemas menores (faca levantando Miriam ao agachar, bainha da faca com folga/sobra lateral, `"belt_knife"` ausente do `_hit_test_body_slot()`, cadáver mantendo arma/lanterna/`SpotLight3D` acesos, blend shapes fechando mão vazia/sem lanterna, retículo aparecendo com faca e ação rápida travando ao abrir o Baú).
- **Causa Raiz:** `pose_left_flashlight_side(..., crouch=True)` usava `pole_dir = (0.92, -0.06, +0.14)` com Z positivo (erguendo `L_el` `+5..+12 cm` acima de `L_sh`); `main.gd` não possuía Spring-Arm 3D contra `mask = 1` nem pausava `World3DViewport` ao abrir `Miriam3DPreviewVP`; `attache_hud.gd` animava `case_shell.scale` com `TRANS_BACK` sem limpar toasts/ajuda nem incluir `"belt_knife"` no hit-test 3D; e `player_ps1.gd` não possuía animações `Crouch_Knife_*` nem limpava equipamentos na morte.
- **Solução:**
  1. Em `tools/apply_mixamo_mocap_blender.py`: polo descendente `(0.68, 0.24, -0.69)` + `knuckles_cr = (-0.38, 0.0, -0.92)` + trava `el_dz <= -0.07` (`Crouch_Idle` `el_dz = -0.183 m`, `wristBend = 17.5°`; `Crouch_Walk` `el_dz = -0.174 m`, `wristBend = 17.1°`); braço esquerdo natural nas animações de faca + novas animações **`Crouch_Knife_Idle`** e **`Crouch_Knife_Slash`** (`36 → 38` anims NLA em `protagonist.glb = 1822.7 KB <= 2 MB`, `--no-sculpt-hands`).
  2. Em `preview/ps1_3d_preview/scripts/main.gd`: zoom suave em 3 níveis (`Scroll` / `Z` / `F4`), Spring-Arm 3D de 4 raios (`_resolve_camera_collision`, `mask = 1`, `hit_from_inside = true`), pausa de `sub_viewport` (`UPDATE_DISABLED`) enquanto o Inventário/Baú 3D está aberto, `cancel_transient_actions()`, fallback do prompt `[E] BAÚ DE SUPRIMENTOS` em Close-up, ocultação de `aim_reticle` com faca e 4 novos gates no `--self-check` (`crouch_elbow_ok`, `crouch_knife_ok`, `death_hides_gear_ok`, `camera_closeup_chest_ok` incl. verificação de zero vazamento de toast/help).
  3. Em `preview/ps1_3d_preview/scripts/attache_hud.gd` e `player_ps1.gd`: fade limpo sem `scale` overshoot + `_fit_case_shell_to_viewport()` + `clear_notice()` + debounce de `preview_vp.size`, `"belt_knife"` no `_hit_test_body_slot()` + giro 360° no scroll sobre Miriam, `BeltKnifeMount` rente à curva lombar (`(-0.084, 0.044, -0.104)`, `scale 0.88`), ocultação total de arma/lanterna/`SpotLight3D` na morte e blend shapes corretamente condicionados.
- **Prevenção:** Exigir `anim_count >= 38`, `crouch_elbow_ok`, `crouch_knife_ok`, `death_hides_gear_ok` e `camera_closeup_chest_ok` em `testes/rodar_testes.py` e pausar sempre o `SubViewport` do mundo ao exibir outro `SubViewport` modal em `gl_compatibility`.

### `ERR-041` — Deslize no gelo na troca de direção + cotovelos abertos em `Idle`/`Run` na câmera 3/4 + Editor Visual 3D da Personagem (`PG-PS1-21`)
- **Data:** `2026-12-09`
- **Categoria:** `3D/Locomotion/Tools`
- **Sintoma:** No vídeo real de gameplay (`media_1796834425225_93e2176f.mp4`), ao inverter direção correndo (`W↔S` / `A↔D`), Miriam deslizava no concreto como se estivesse no gelo; além disso, vistas da câmera 3/4 real do jogo, as animações `Idle_Female` e `Run_Female` ainda abriam os cotovelos para os lados ("asa de frango"), gerando desperdício de créditos tentando ajustar poses via código.
- **Causa Raiz:** `accel = 10.5`, `decel = 12.0` e `turn_speed = 9.0` levavam `0.42 s` (`~90 cm` de patinação) para inverter `4.35 m/s`, desacoplando a direção da velocidade da direção para onde os pés apontavam; e não existia uma ferramenta visual interativa para o criador ajustar poses, equipamentos e tração em tempo real sem depender de scripts Python.
- **Solução:**
  1. Em `preview/ps1_3d_preview/scripts/player_ps1.gd`: girar `model_root` antes de atualizar a velocidade, aplicar tração direcional anti-gelo (`turn_traction = 34.0`, `decel = 24.0`, `turn_speed = 16.5`, `accel = 15.0`) matando deriva lateral/contrária imediatamente e acoplando a arrancada ao vetor frontal real dos pés + velocidade de animação proporcional (`0.42..1.25`).
  2. Criado `preview/ps1_3d_preview/assets/data/character_overrides.json` (com cotovelos já recolhidos naturalmente em `Idle_Female`, `Walk_Female` e `Run_Female` + `F5` hot-reload em `main.gd`) e o **Editor Visual 3D da Personagem** (`EDITAR_PERSONAGEM.bat` + `scenes/character_editor.tscn` + `scripts/character_editor.gd`: 6 câmeras incl. `3/4 do Jogo`, órbita/zoom/pan, 3 abas pt-BR `Poses & Braços` / `Armas & Coldres` / `Movimento`, 10 ossos em espaço do corpo, cópia em 1 clique, modo `Testar WASD / Correr Aqui` no piso quadriculado `14×14 m` e botão `SALVAR NO JOGO`).
  3. Travados `no_ice_skating_ok` (`antiIce=OK`) e `character_editor_ok` (`editor3D=OK`) em `main.gd --self-check` e `testes/rodar_testes.py`.
- **Prevenção:** Sempre validar locomoção e poses pela câmera 3/4 real de gameplay, testar inversão 180° em alta velocidade no `--self-check`, e centralizar ajustes finos de pose/equipamento/movimento em `character_overrides.json` editável ao vivo pelo criador.

---

## Registro de Rodadas de Build, Testes e CI

> Preencher abaixo a cada rodada de implementação em `preview/` ou `src/`, mesmo quando houver apenas warnings relevantes.

| Rodada / Data | Etapa | Resultado | Erros Registrados |
| :--- | :--- | :--- | :--- |
| `R01 — 2026-12-08` | Fase 1 / Preview Gate `PG-01` | Reprovado (`8.6 / 10`) no Avaliador | `ERR-009` (drag+rotação, `max_stack`, *soft-lock* da chave, rota da Anomalia, `aspect-ratio`, guarda `R` e alinhamento numérico). |
| `R02 — 2026-12-08` | Correções pós-`PG-01` | Validado em `node --check` e *smoke tests* direcionados | `ERR-009` resolvido; aprovado no `PG-02` (`9.5 / 10`). |
| `R03 — 2026-12-08` | Promoção `src/` + Godot `4.4.1 --headless` | `--import --quit` OK (0 erros) | `ERR-010` detectado na 1ª importação e corrigido imediatamente. |
| `R04 — 2026-12-08` | *Smoke test* completo em runtime `--headless` | PASSOU (0 erros, 0 warnings); `RG-01` (`8.9 / 10`) | `ERR-011` resolvido; apontados 4 ajustes em `RG-01`. |
| `R05 — 2026-12-08` | Correções pós-`RG-01` + revalidação `--headless` | **PASSOU (0 erros, 0 warnings)**; `RG-02` (`9.5 / 10`) | `ERR-012` resolvido e coberto por novas asserções no *smoke test*. |
| `R06 — 2026-12-08` | Pipeline Protagonista Flow → `64×64` + Preview Gate `PG-03` | **APROVADO (`9.4 / 10`)** + polimento `HAIR_HI`/`JACKET_HI` (`0.81%` órfãos) | Zero regressões; 3 polimentos recomendados no `PG-03` aplicados antes da promoção. |
| `R07 — 2026-12-08` | Promoção Protagonista `src/` + Normal Map 2.5D + Testes Headless | **PASSOU (`45/45` headless, 0 erros, 0 warnings)**; `RG-03` (`9.5 / 10`) | `ERR-013` prevenido (`PointLight2D.height > 0`, `include_filter="*.json"`, import Lossless sem `fix_alpha_border`) e `AudioSynth.stop_all()`/`_exit_tree()` zerou warning de saída. |
| `R08 — 2026-12-08` | CI GitHub Pages (`deploy-web.yml`) | **VERDE (`run 48034698451`)** — publicado em `oliveira846.github.io/limiar2/` | `ERR-014` (`Found 0 artifact(s)` resolvido separando jobs `build` e `deploy`). |
| `R09 — 2026-12-08` | Execução local Windows após clone limpo | Diagnosticado e reproduzido | `ERR-015` (necessidade de `--headless --import --quit` 1× após `git clone`). |
| `R10 — 2026-12-08` | Versão de teste isolada `preview/warehouse_test/` (`PG-04: 9.3/10`) + renderização real OpenGL3 | **PASSOU (`33/33` headless + frame real OpenGL3 validado)** | `ERR-016` (corrida assíncrona no PowerShell sem `Start-Process -Wait` + `default_clear_color` ajustado para `#06090f` + toast/luz solar polidos). |
| `V2-R01 — 2026-12-08` | **Recomeço Limpo do Zero (`archive/legacy-v1`) — Fase 0: Bíblia de Arte (`preview/`)** | `54` PNGs depósito + `player_iso*` auditados (`0` semi-alfa, `0` `#000000`, `0.77%` órfãos) + `art_bible_preview.html` (`node --check` OK); `PG-V2-01` (`9.2 / 10`) | Zero erros. `src/` removido intencionalmente na `main` até aprovação da arte (`PG-V2-01 >= 9.0` + OK do criador); CI Web restrito a `paths: ['src/**']`. |
| `V2-R02 — 2026-12-08` | **Upgrade Hi-Bit V2.1 (`96×48` full-bleed + protagonista `96×96`)** | R1 `7.7` → R2 `8.9` → **R3 `PG-V2-02` APROVADO (`9.8 / 10`)**; `16/16` em `testes/rodar_testes.py` | `ERR-017` resolvido (`0` px vazio `#070b14`, zero corte superior na porta NE, `README.md` sincronizado e protegido por testes). |
| `V2-R03 — 2026-12-08` | **Refino Artesanal V2.2 da Protagonista (`96×96`, óculos/rosto/botas/lanterna/mira)** | **`PG-V2-03` APROVADO (`9.8 / 10`)**; `17/17` em `testes/rodar_testes.py` (`24/24` cores, `0.40%` órfãos) | `ERR-018` resolvido; criador decidiu subir resolução/paleta para Caminho 2 (V3 Hi-Bit HD). |
| `V3-R01 — 2026-12-08` | **Upgrade V3 Hi-Bit HD (`960×540`, `144×72`, protagonista `160×160` / `64` cores fixas)** | **`PG-V3-01` APROVADO (`9.8 / 10`)**; `18/18` em `testes/rodar_testes.py` (`62/64` cores, `0.03%` órfãos, `0` halo azul) | `ERR-019` resolvido e travado por `check_protagonist_v3_hibit_hd`; `DOM IDs` do preview HTML auditados automaticamente. |
| `PS1-R01 — 2026-12-08` | **Preview 3D PS1 / Signalis Jogável (`preview/ps1_3d_preview/`, `.glb` Mixamo otimizado + depósito 3D)** | R1 `8.1` → **R2 `PG-PS1-01` APROVADO (`9.5 / 10`)**; `20/20` em `testes/rodar_testes.py` (0 erros/warnings Godot `4.4.1`) | `ERR-020` (`SubViewport` independente + `TextureRect NEAREST`) e `ERR-021` (ossos `mixamorig_*`, `inv_scale`, zero *candy-wrapper* + laser colinear + asserções de rig no `--self-check`). |
| `PS1-R02 — 2026-12-08` | **Mãos Esculpidas + BlendShapes (`GripRight`/`GripLeft`) + Caminhada Feminina + Agachar/Mirar/Atirar/Recarregar + Foley WAV** | **`PG-PS1-02` APROVADO (`9.6 / 10`)**; `20/20` em `testes/rodar_testes.py` (0 erros/warnings/leaks Godot `4.4.1`) | `ERR-022` resolvido (dedos curvados + 2 Morph Targets glTF 2.0, limpeza de FX/áudio no `_exit_tree()`, reset `base_db` em `_play_sfx()`, recarga validada no `--self-check` e atalho 2 cliques `JOGAR_PREVIEW_3D.bat`). |
| `PS1-R03 — 2026-12-08` | **Mãos Quad no Blender 5.3 + Correção Pernas Cruzadas + Zumbi Mancando com Braços à Frente (`zombie.glb` + `zombie_ps1.gd`)** | **`PG-PS1-03` APROVADO (`9.7 / 10`)**; `20/20` em `testes/rodar_testes.py` (0 erros/warnings/leaks Godot `4.4.1`) | `ERR-023` resolvido (mãos quad limpas `1207 KB`, lanterna/pistola centradas no punho, `walk/run_min_foot_sep = 0.10/0.07 m`, zumbi `2369 KB` mancando com braços `+0.50 m` e combate completo). |
| `PS1-R04 — 2026-12-08` | **Protagonista Refinada ao Vivo no Blender 5.3 MCP (Mãos Bissetores Sem Emenda + 7 Animações NLA + Postura Harries + Compensação Agachada)** | **`PG-PS1-04` APROVADO (`9.6 / 10`)**; `20/20` em `testes/rodar_testes.py` (0 erros/warnings/leaks Godot `4.4.1`) | `ERR-024` resolvido (`protagonist.glb` `1362 KB`, 7 animações nativas, `aim(P/L)=1.00/1.00`, `walk/run_min_foot_sep=0.13/0.09 m`, compensação `-28°` agachada, `_recoil_just_fired` e slide gunmetal fosco). |
| `PS1-R05 — 2026-12-08` | **Controles Project Zomboid + Correção Disparo Mouse + Crouch Natural + Harries Duas Mãos + Transições Suaves + 3 Mordidas Zumbi ↔ Miriam (`10` Anims NLA, `6` WAVs)** | **`PG-PS1-05` APROVADO (`9.8 / 10`)**; `20/20` em `testes/rodar_testes.py` (0 erros/warnings/leaks Godot `4.4.1`) | `ERR-025` resolvido (`MOUSE_FILTER_IGNORE` + `_input()`, `mouse_shoot_ok=true`, `zomboid_facing_ok=true`, `Harries=0.18 m`, `crouch=-0.38 m` natural, `_smooth_skeleton_pose`, `bite_3x_ok=true`, `protag=1427 KB`, 6 renders OpenGL3). |
| `PS1-R06 — 2026-12-09` | **Mortes Esqueletais Reais (Zumbi `Zombie_Death` + Miriam `Death_Fall` no chão) + Cone de Mira 3D Focável com Tiro Aleatório + HUD & Maleta Tática `6×4` RE4 (`AttacheHUD`)** | **`PG-PS1-06` APROVADO (`9.8 / 10`)**; `20/20` em `testes/rodar_testes.py` (0 erros/warnings/leaks Godot `4.4.1`) | `ERR-026` resolvido (`miriam_dead_head_y=0.26 m`, `zombie_dead_head_y=0.22 m`, `aim_cone_ok=true`, `re4_case.all_ok=true`, `heal_via_case_ok=true`, `protag=1430 KB`, `zumbi=1871 KB`, 8 renders OpenGL3). |
| `PS1-R07 — 2026-12-09` | **Retrato de Vida com Sangue Progressivo (Referência) + 11 Ícones Ilustrados na Maleta RE4 `8×5` + 3 Armas 3D no Meshy (Glock, Rifle M4, Escopeta Cano Duplo) + Ragdoll Físico Real no Zumbi** | **`PG-PS1-07` APROVADO (`9.8 / 10`)**; `20/20` em `testes/rodar_testes.py` (0 erros/warnings/leaks Godot `4.4.1`) | `ERR-027` resolvido (`armas=3/3`, `retratos=4/4`, `icones=11/11` com `halo=0`, `ragdoll=11b(0.10–0.12 m)`, `Miriam=0.26 m`, `RE4(8×5)=OK`, 8 renders OpenGL3). |
| `PS1-R08 — 2026-12-09` | **6 Melhorias Aprovadas (Cone Lento/Fixo/Estilizado + HUD Minimalista Só Rosto + Poses Rifle/Escopeta no Blender 5.3 + Agarrão Zumbi com Anel `[E] AFASTAR`, `15` Anims NLA)** | **`PG-PS1-08` APROVADO (`9.9 / 10`)**; `20/20` em `testes/rodar_testes.py` (0 erros/warnings/leaks Godot `4.4.1`) | `ERR-028` resolvido (`anims=15`, `protag=1523 KB`, `slow_focus_ok`, `cone_stable_ok`, `longgun_poses_ok`, `grapple_struggle_ok`, `hud_clean_ok`, 8 renders OpenGL3). |
| `PS1-R09 — 2026-12-09` | **Coronha na Frente do Ombro + Palma Esquerda Supinada sob Guarda-Mão/Telha + Passos de Giro Mirando (`Aim_Turn_Left`/`Right` + Agachada) + Caminhada Estável (`1.2°` yaw, `17` Anims NLA)** | **`PG-PS1-09` APROVADO (`9.8 / 10`)**; `20/20` em `testes/rodar_testes.py` (0 erros/warnings/leaks Godot `4.4.1`) | `ERR-029` resolvido (`anims=17`, `protag=1562 KB`, `longgun_lh_palm_up_y=0.86`, `turn_in_place_ok=true`, `walk_spine_yaw_span_deg=1.2°`, 8 renders OpenGL3). |
| `PS1-R10 — 2026-12-09` | **Integração Completa de 3 Packs de Mocap Real do Mixamo (`Pro_Rifle`, `Pistol`, `Female` → `22` Anims NLA via World-Space Retargeting `tools/apply_mixamo_mocap_blender.py`)** | **`PG-PS1-10` APROVADO (`9.8 / 10`)**; `20/20` em `testes/rodar_testes.py` (0 erros/warnings/leaks Godot `4.4.1`) | `ERR-030` resolvido (`anims=22`, `protag=1539 KB`, `walkYaw=0.7°`, `walk/run_fsep=0.18/0.16 m`, `Harries=0.14 m`, `palm_up=0.86`, `Crouch_LongGun_Aim`, `Crouch_Turn_Left/Right`, `Death_Fall` mocap `0.26 m`, 8 renders OpenGL3). |
| `PS1-R11 — 2026-12-09` | **Correção Definitiva dos Braços da Miriam no Mocap Mixamo (Solver Ortonormal `-pole`, Hemisfério de Quaternions, 33 Anims NLA Autocontidas, Zero Double-Blending & Auditoria Multiframe)** | **`PG-PS1-11` APROVADO (`9.7 / 10`)**; `20/20` em `testes/rodar_testes.py` + stress 420f 60 FPS (0 flips, `maxTrans<=18.3°`) | `ERR-031` resolvido (`anims=33`, `protag=1725 KB`, `armIntegrity=OK(flips=0, max=28.7°)`, zero rifle fantasma agachada, `Crouch_Turn_Right` 155.5°→3.9°, 12 estados ao vivo + 8 renders OpenGL3). |
| `PS1-R12 — 2026-12-09` | **Pegada no Cano (Rifle/Escopeta) + Postura Feminina + Lanterna Lateral + Zero Clipping Agachada + `Zombie_Eat` no Torso Caído + Mecânica de Barulho 3D & Furtividade** | **`PG-PS1-12` APROVADO (`9.6 / 10`)**; `20/20` em `testes/rodar_testes.py` (`armIntegrity=OK(flips=0,max=28.7°)`, `barrelGrip=0.34m`, `crouchClear=OK`, `noiseStealth=OK`, `zombieEat=OK`) | `ERR-032` resolvido (IK analítico sem singularidade em `90°`, `R_FL_IN_LH` lateral, `+12.5 cm` folga na coxa, `Zombie_Eat` + `death_banner` no topo, `CHASE` estável em cooldown, `.blend` editável + 8 painéis close-up + 8 renders OpenGL3). |
| `PS1-R13 — 2026-12-09` | **Encaixe Geométrico Exato da Escopeta & Rifle (`T_pistol_w` + `LH_GRIP_CENTER_IN_LH`, Zero Vão na Telha, Zero Clipping no Ombro, Pistol Grip & `Weapon_Refs` no `.blend`)** | **`PG-PS1-13` APROVADO (`9.7 / 10`)**; `20/20` em `testes/rodar_testes.py` (`anims=33`, `protag=1725KB`, `barrelGrip=0.38m`, `forend_palm_err<=0.025m`, `palmZ=+0.96`) | `ERR-033` resolvido (palma esquerda colada na telha/guarda-mão nas 14 anims de arma longa incl. *low-ready*, coronha encostada sem rasgar a manga, `Shotgun_Ref`/`Rifle_Ref` no `miriam_editable.blend` + 8 close-ups + 8 renders OpenGL3). |
| `PS1-R14 — 2026-12-09` | **Mãos Estilizadas PS1/Signalis em Bloco Unido (`GripForend` U `84°`) + Pulso Reto na Lanterna (`13°–21°`) + Trava Geométrica `0` Vértices Penetrando Telha/Trilho** | R1 `7.8` (reprovado em recorte 1:1) → **R2 `PG-PS1-14` APROVADO (`9.6 / 10`)**; `20/20` em `testes/rodar_testes.py` (`protag=1707KB`, `[FOREND FIT] shotgun=0, rifle=0`, `wristBend<=21.4°`) | `ERR-034` resolvido (zero efeito garfo, zero dedo penetrando madeira/trilho, zero pulso quebrado na lanterna, 6 recortes 1:1 validados + 8 renders OpenGL3). |
| `PS1-R15 — 2026-12-09` | **Marcação Esculpida dos Dedinhos no Bloco PS1 (Lóbulos Contínuos, Escadinha Natural e Sulcos Pêssego Suaves `0.86×` Sem Efeito Playmobil)** | **`PG-PS1-15` APROVADO (`9.7 / 10`)**; `20/20` em `testes/rodar_testes.py` (`protag=1750KB`, `9097` verts, `[FOREND FIT] shotgun=0, rifle=0`, `wristBend<=21.4°`) | `ERR-035` resolvido (zero Playmobil, zero listras escuras artificiais, zero garfo, zero penetração em armas longas, 6 recortes 1:1 + 8 renders OpenGL3 validados). |
| `PS1-R16 — 2026-12-09` | **Mão Colada no M4/Escopeta (`0` Vão/`0` Penetração) + Pulso Reto na Lanterna Mirando & Parada (Foto 4) + Glock Pronta Sempre na Mão + Preview Artístico do Inventário RPG & Baú** | **`PG-PS1-16` APROVADO (`9.8 / 10`)**; `20/20` em `testes/rodar_testes.py` (`protag=1749KB`, `armIntegrity=OK(flips=0,max=22.5°)`, `wristBend=19.2°–32.9°`, `[FOREND FIT]=0/0`) | `ERR-036` resolvido (mão colada no M4/Escopeta, pulso reto nos 13 clipes de lanterna, Glock sempre pronta na mão, reimport com `Start-Process -Wait` e concept RPG+Baú pronto para aprovação). |
| `PS1-R17 — 2026-12-09` | **Bloco Liso PS1/Signalis com Listras Finas Nítidas (`3` Esquerda / `2` Direita) Sem Tubos 3D Saltados** | **`PG-PS1-17` APROVADO (`9.9 / 10`)**; `20/20` em `testes/rodar_testes.py` (`protag=1731KB`, `8935` verts, `[FOREND FIT]=0/0`, `armIntegrity=OK(flips=0,max=22.5°)`) | `ERR-037` resolvido (bloco oval liso PS1 limpo + listras finas via `and` em `0.72×`, zero tubos 3D, zero warning `use_nodes`, 4 recortes 1:1 + 8 renders OpenGL3 aprovados). |
| `PS1-R18 — 2026-12-09` | **Locomoção Fluida da Cintura para Cima (`get_stride_signal`) + Inventário RPG 3D Giratório 360° + Baú de Suprimentos 3D + Coldres 3D no Corpo + Upgrades (`6→10`)** | **`PG-PS1-18` APROVADO (`9.3 / 10` + 4 polimentos pós-revisão)**; `20/20` em `testes/rodar_testes.py` (`protag=1752KB`, `armIntegrity=OK(flips=0,max=29.2°)`, `inv3D+Holsters=OK`) | `ERR-038` resolvido (marcha/corrida fluida com tronco/braços soltos, Baú 3D `[E]`, coldres 3D nas costas e cinto, palco 3D 360° em `SubViewport` isolado com auto-giro e anel desobstruído, guarda Desarmada coberta no `--self-check` + 6 painéis OpenGL3 + 8 renders oficiais). |
| `PS1-R19 — 2026-12-09` | **Colisão Anti-Caixa nos Tiros + Cone Recortado + Faca de Combate 3D (Meshy `knife.glb`) + Golpe Rápido (`V`)/Saque (`3`) + 4º Slot Corporal `BAINHA` 3D (`36` Anims NLA, `8` WAVs)** | **`PG-PS1-19` APROVADO (`9.8 / 10` + 3 polimentos pós-revisão)**; `20/20` em `testes/rodar_testes.py` (`protag=1790KB`, `knife=230KB`, `anims=36`, `crateBlock=OK`, `knife=OK`, `inv3D+Holsters=OK`) | `ERR-039` resolvido (zero tiro/faca atravessando caixotes, cone recortado rente na caixa, faca 3D Meshy + bainha 3D no cinto traseiro + 3 animações de faca + 2 WAVs + contra-ataque no agarrão via `V`/botão lateral + 4 provas OpenGL3 + 8 renders oficiais). |
| `PS1-R20 — 2026-12-09` | **Auditoria Completa da Personagem + Câmera Zoom 3 Níveis (`Scroll`/`Z`/`F4`) com Spring-Arm 3D + Baú Sem Glitch (`UPDATE_DISABLED` FBO) + Braço Esquerdo Baixo Agachada + Faca Agachada (`38` Anims NLA)** | **`PG-PS1-20` APROVADO (`9.6 / 10`)**; `20/20` em `testes/rodar_testes.py` (`protag=1822KB`, `anims=38`, `armIntegrity=OK(flips=0,max=29.2°)`, `crouchElbow=OK`, `crouchKnife=OK`, `deathClean=OK`, `camChest=OK`) | `ERR-040` resolvido (zero braço levantado agachada, zero clipping da câmera Close-up em caixas, zero bug de tela ou vazamento de toast ao abrir o Baú com zoom, faca agachada sem levantar, bainha rente à lombar, `"belt_knife"` no hit-test 3D + scroll 360°, cadáver limpo e 5 pranchas de reauditoria + 8 renders oficiais OpenGL3). |
| `PS1-R21 — 2026-12-09` | **Editor Visual 3D da Personagem (`EDITAR_PERSONAGEM.bat`) + Correção do Deslize no Gelo (`turn_traction=34.0`) + Cotovelos Naturais em `Idle`/`Run` + Hot-Reload `F5`** | **`PG-PS1-21` APROVADO (`9.8 / 10`)**; `20/20` em `testes/rodar_testes.py` (`antiIce=OK`, `editor3D=OK`, `protag=1822KB`, `anims=38`, `src/` ausente) | `ERR-041` resolvido (tração direcional anti-gelo na troca de direção, `character_overrides.json` com cotovelos recolhidos em `Idle`/`Walk`/`Run`, Editor Visual 3D em pt-BR com 3 abas, 6 câmeras e teste `WASD` ao vivo no estúdio + 3 polimentos pós-revisão). |

*(Adicione novos blocos `ERR-042`... acima desta tabela sempre que surgir um defeito real durante o desenvolvimento ou CI.)*
