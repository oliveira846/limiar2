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

---

## Histórico de Avaliações (`Preview Gate` & `Release Gate`)

| Ciclo | Data | Alvo Avaliado | Avaliador (Tier) | Nota (1–10) | Decisão | Observações |
| :---: | :--- | :--- | :--- | :---: | :--- | :--- |
| `PG-01` | `2026-12-08` | `vertical_slice_spec.md` + `art_direction_preview.html` | Avaliador Independente (`flash`) | `8.6` | `REPROVADO (< 9.0)` | Apontados 6 ajustes: `max_stack=12` e *soft-lock* da chave, restauração de drag+rotação ao fechar inventário, rota livre da Anomalia e Fita #01 sobre `'B'`, proporção 16:9 no CSS, guarda de recarga `[R]` e alinhamento numérico/documental. |
| `PG-02` | `2026-12-08` | `vertical_slice_spec.md` + `art_direction_preview.html` + `docs/` | Avaliador Independente (`flash`) | `9.5` | `APROVADO (promoção liberada para src/)` | Todos os 6 ajustes aplicados e verificados; promoção do Vertical Slice autorizada para `src/` e pipeline Web single-threaded. |
| `RG-01` | `2026-12-08` | `src/` + `.github/workflows/deploy-web.yml` + `docs/` | Avaliador Independente (`flash`) | `8.9` | `REPROVADO (< 9.0)` | Apontados 4 ajustes (`ERR-012`): dupla transformação `get_viewport_transform() * get_canvas_transform()`, ponto cego à queima-roupa (`proj >= 6.0`), `elif` da proximidade da Anomalia com lanterna acesa e alinhamento `CRIT_THRESHOLD = 0.95` / `deploy-web.yml`. |
| `RG-02` | `2026-12-08` | `src/` + `.github/workflows/deploy-web.yml` + `docs/` | Avaliador Independente (`flash`) | `9.5` | `APROVADO (pronto para deploy)` | Todas as correções verificadas em código e via 58/58 asserções no Godot `4.4.1-stable --headless` (0 erros, 0 warnings). |
