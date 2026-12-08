# `preview/` — Fase 0: Direção de Arte Primeiro (Antes de `src/`)

> **Regra Inegociável (`AGENTS.md` §2):** Nenhuma cena ou script é criado em `src/` antes de a arte e o design serem validados em `preview/`, aprovados pelo **Avaliador Independente (`>= 9.0`)** e autorizados pelo criador.  
> *(O histórico completo da tentativa anterior foi preservado na tag Git `archive/legacy-v1`.)*

---

## Artefatos Atuais da Fase 0 (V2 — Recomeço Limpo)

| Arquivo | Função | Status |
| :--- | :--- | :--- |
| [`art_bible_spec.md`](art_bible_spec.md) | Bíblia de Arte numérica: paleta mestre curada (47 cores cenário + 22 protagonista), inventário de tiles `64×32`, paredes, props 3D, Normal Maps 2.5D e tabela de iluminação. | **Aprovado (`PG-V2-01: 9.2/10`)** — Aguardando OK do criador |
| [`art_bible_preview.html`](art_bible_preview.html) | Estúdio interativo autocontido (`640×360`) com **lanterna 2.5D em tempo real sobre Normal Maps**, protagonista animada em `Y-sort` (todas as 6 animações), alternador de luzes raras, inspetor `3×`, atlas e paleta clicável. | **Aprovado (`PG-V2-01: 9.2/10`)** — Aguardando OK do criador |
| [`assets/`](assets/warehouse_palette.json) | `54` PNGs do depósito (`25` pares Difuso+Normal + `4` emissivos) + `player_iso*` extraída de `raw_videos/` + folhas de inspeção (`tileset_atlas_sheet.png`, `protagonist_showcase_sheet.png`) + renders `640×360`. | Auditado (`0` semi-alfa, `0` `#000000`, `0.77%` órfãos) |

---

## Histórico de Avaliações V2 (`Preview Gate` & `Release Gate`)

| Ciclo | Data | Alvo Avaliado | Avaliador (Tier) | Nota (1–10) | Decisão | Observações |
| :---: | :--- | :--- | :--- | :---: | :--- | :--- |
| `PG-V2-01` | `2026-12-08` | `art_bible_spec.md` + `art_bible_preview.html` + `preview/assets/` + `tools/` | Avaliador Independente (`flash`) | **`9.2`** | **APROVADO (`>= 9.0`)** — `src/` bloqueado até OK do criador | 66 PNGs com `0` semi-alfa e `0` `#000000`; `player_iso*` `0.77%` órfãos e `norma=1.000`; aplicados ainda os 5 polimentos pós-auditoria (`47` cores, `idle_back`/`aim_back` no HTML, `touchstart`, toggle do LED da porta, default de `validate_assets.py` e docstring do extrator). |
