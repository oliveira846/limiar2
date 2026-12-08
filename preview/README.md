# `preview/` — Contrato Visual e Especificação Antes de `src/`

Esta pasta existe para garantir que **nenhuma linha de código ou cena em `src/` seja escrita no escuro**. Tudo o que define a estética `640×360`, o *game feel*, os mapas, as tabelas numéricas e a interface diegética nasce aqui e precisa ser aprovado antes da implementação na Godot 4.4.1.

---

## Fluxo Obrigatório (`preview/ -> Avaliador -> src/`)

```text
[1. Especificação & Protótipo em preview/]
        │
        ▼
[2. Preview Gate — Avaliador Independente (tier flash)]
        │
        ├── Nota < 9.0  ──▶  Refinar em preview/ e reavaliar
        │
        └── Nota >= 9.0 ──▶  [3. Promoção autorizada para src/]
                                     │
                                     ▼
                             [4. Validação Godot --headless + Release Gate >= 9.0]
```

### Regras de Entrada e Promoção
1. **Todo preview visual** deve operar na resolução nativa **`640×360`** com escala nítida (`pixelated` / `Nearest`), demonstrando paleta, iluminação, proporção isométrica `2:1` e legibilidade real da UI em pt-BR.
2. **Toda mecânica central** (mira cadenciada, inventário em grade `6×4`, comportamento da Anomalia, fluxo de pista/chave) deve possuir parâmetros numéricos explícitos em especificação (`vertical_slice_spec.md`) antes de virar GDScript.
3. **Promoção para `src/`** só ocorre após registro formal da nota **`>= 9.0`** na tabela de histórico abaixo.

---

## Artefatos da Fase 1 em `preview/`

| Arquivo | Função | Status Atual |
| :--- | :--- | :--- |
| [`vertical_slice_spec.md`](vertical_slice_spec.md) | Especificação completa do vertical slice (mapa `14×14`, entidades, Fita #01, balanceamento da mira cadenciada, matriz de itens `6×4`, paleta Hex e critérios de aceite). | Aprovado (`PG-02: 9.5/10`) — Promovido para `src/` |
| [`art_direction_preview.html`](art_direction_preview.html) | Contrato visual interativo autocontido em HTML5 Canvas (`640×360`) com mapa isométrico `2:1`, lanterna, movimentação com peso, mira cadenciada, Anomalia, Fita #01 e inventário `6×4` jogável. | Aprovado (`PG-02: 9.5/10`) — Promovido para `src/` |
| [`protagonist_sprite_spec.md`](protagonist_sprite_spec.md) | Especificação da protagonista ruiva (Google Flow → spritesheet `64×64`, paleta curada 22 cores estilo Aseprite, contraste escuro, proporção *Eastward* `1.12×`, ciclos sem giro `[1,5]` e Normal Map 2.5D). | Aprovado (`PG-03: 9.4/10`) — Promovido para `src/` |
| [`protagonist_preview.html`](protagonist_preview.html) | Preview interativo `640×360` autocontido da protagonista: cena escura de Santa Áurea com Normal Map em tempo real, Antes × Depois, passos `[1, 5]` e inspetor frame-a-frame/paleta. | Aprovado (`PG-03: 9.4/10`) — Promovido para `src/` |
| [`warehouse_spec.md`](warehouse_spec.md) + [`warehouse_test/`](warehouse_test/project.godot) | **Versão de teste isolada** do Depósito `64×32` fiel ao print (paredes verde-sálvia com tijolos/canos/disjuntor, janela NW com feixe solar, trilha de sangue, estantes/pilar/caixas com oclusão, Zumbi Stalker com `NavigationAgent2D`, protagonista ruiva `54px`, faca, furtividade, minimapa e inventário `6×4`). | Aprovado (`PG-04: 9.3/10`) — **Aguardando autorização do criador para promover a `src/`** |

---

## Histórico de Avaliações (`Preview Gate` & `Release Gate`)

| Ciclo | Data | Alvo Avaliado | Avaliador (Tier) | Nota (1–10) | Decisão | Observações |
| :---: | :--- | :--- | :--- | :---: | :--- | :--- |
| `PG-01` | `2026-12-08` | `vertical_slice_spec.md` + `art_direction_preview.html` | Avaliador Independente (`flash`) | `8.6` | `REPROVADO (< 9.0)` | Apontados 6 ajustes: `max_stack=12` e *soft-lock* da chave, restauração de drag+rotação ao fechar inventário, rota livre da Anomalia e Fita #01 sobre `'B'`, proporção 16:9 no CSS, guarda de recarga `[R]` e alinhamento numérico/documental. |
| `PG-02` | `2026-12-08` | `vertical_slice_spec.md` + `art_direction_preview.html` + `docs/` | Avaliador Independente (`flash`) | `9.5` | `APROVADO (promoção liberada para src/)` | Todos os 6 ajustes aplicados e verificados; promoção do Vertical Slice autorizada para `src/` e pipeline Web single-threaded. |
| `RG-01` | `2026-12-08` | `src/` + `.github/workflows/deploy-web.yml` + `docs/` | Avaliador Independente (`flash`) | `8.9` | `REPROVADO (< 9.0)` | Apontados 4 ajustes (`ERR-012`): dupla transformação `get_viewport_transform() * get_canvas_transform()`, ponto cego à queima-roupa (`proj >= 6.0`), `elif` da proximidade da Anomalia com lanterna acesa e alinhamento `CRIT_THRESHOLD = 0.95` / `deploy-web.yml`. |
| `RG-02` | `2026-12-08` | `src/` + `.github/workflows/deploy-web.yml` + `docs/` | Avaliador Independente (`flash`) | `9.5` | `APROVADO (pronto para deploy)` | Todas as correções verificadas em código e via 58/58 asserções no Godot `4.4.1-stable --headless` (0 erros, 0 warnings). |
| `PG-03` | `2026-12-08` | `protagonist_sprite_spec.md` + `protagonist_preview.html` + `tools/extract_flow_walk.py` + `preview/assets/` | Avaliador Independente (`flash`) | `9.4` | `APROVADO (promoção liberada para src/)` | Zero *pixel soup* (`0.87%` órfãos), alfa `0/255`, *sel-out* sem `#000000`, `walk_front` travado em 3/4 sem giro em `#6-#7`, Normal Map 2.5D válido e escala `1:1` em `640×360`. Aplicados ainda 3 polimentos recomendados (`HAIR_HI`/`SCARF_HI`/`JACKET_HI`, métricas da spec e margem do card no inspetor). |
| `RG-03` | `2026-12-08` | `src/` (protagonista `64×64` + Normal Map + `hit_flash.gdshader` + `tests/`) + `docs/` | Avaliador Independente (`flash`) | `9.5` | `APROVADO (pronto para entrega/deploy)` | Validação completa: `tools/validate_assets.py` OK (`0.81%` órfãos, 20/22 cores, alfa `0/255`), Godot `4.4.1 --headless --import --quit` (0 erros, 0 warnings), `45/45` testes headless (`test_runner.tscn`), Web single-threaded (`variant/thread_support=false`, `include_filter="*.json"`). |
| `PG-04` | `2026-12-08` | `preview/warehouse_spec.md` + `preview/warehouse_test/` + `tools/generate_warehouse_assets.py` | Avaliador Independente (`flash`) | `9.3` | `APROVADO (versão de teste isolada — src/ intocado)` | Depósito `64×32` fiel ao print + Zumbi Stalker (`NavigationAgent2D`) + protagonista `54 px` (`0.77%` órfãos) + porta inspecionada em pé + 51 PNGs alfa `0/255`. Aplicados ainda os 4 polimentos (`aspect="keep"`, estantes bloqueando projétil, leak zero no `--quit` e asserções de inventário). |
