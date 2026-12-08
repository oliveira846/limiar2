# `preview/` — Fase 0: Direção de Arte Primeiro (Antes de `src/`)

> **Regra Inegociável (`AGENTS.md` §2):** Nenhuma cena ou script é criado em `src/` antes de a arte e o design serem validados em `preview/`, aprovados pelo **Avaliador Independente (`>= 9.0`)** e autorizados pelo criador.  
> *(O histórico completo da tentativa anterior foi preservado na tag Git `archive/legacy-v1`.)*

---

## Artefatos Atuais da Fase 0 (V2 — Recomeço Limpo)

| Arquivo | Função | Status |
| :--- | :--- | :--- |
| [`art_bible_spec.md`](art_bible_spec.md) | Bíblia de Arte V2.2 Hi-Bit Nítido: paleta mestre (47 cores cenário + 24/24 protagonista), tiles `96×48`, paredes `96×144`, props 3D, protagonista `96×96` (`86 px`, óculos de latão, botas marrons, lanterna/mira tática), Normal Maps 2.5D e iluminação limpa. | Aprovado (`PG-V2-03`: `9.8/10`) |
| [`art_bible_preview.html`](art_bible_preview.html) | Estúdio interativo autocontido (`640×360` *full-bleed*) com **lanterna 2.5D nítida saindo da lente na mão**, protagonista `96×96` animada em `Y-sort` (6 animações com lanterna e mira), alternador de luzes raras, inspetor `2×`, atlas e paleta clicável. | Aprovado (`PG-V2-03`: `9.8/10`) |
| [`assets/`](assets/warehouse_palette.json) | `50` PNGs Hi-Bit do depósito (`23` pares Difuso+Normal + `4` emissivos) + `player_iso*` `96×96` V2.2 Artesanal extraída de `raw_videos/` + folhas de inspeção (`tileset_atlas_sheet.png`, `protagonist_showcase_sheet.png`) + renders `640×360`. | Auditado (`17/17` em `testes/rodar_testes.py`) |

---

## Histórico de Avaliações V2 (`Preview Gate` & `Release Gate`)

| Ciclo | Data | Alvo Avaliado | Avaliador (Tier) | Nota (1–10) | Decisão | Observações |
| :---: | :--- | :--- | :--- | :---: | :--- | :--- |
| `PG-V2-01` | `2026-12-08` | `art_bible_spec.md` + `art_bible_preview.html` + `preview/assets/` (V2 `64×32`/`64×64`) | Avaliador Independente (`flash`) | `9.2` | APROVADO (`>= 9.0`) | Criador pediu upgrade de nitidez na protagonista e enquadramento mais próximo. |
| `PG-V2-02` | `2026-12-08` | **Upgrade V2.1 Hi-Bit Nítido** (`96×48`, `96×96`, *full-bleed* `0` vazio, lanterna limpa) | Revisor Independente (`flash`) | `9.8` | APROVADO (`>= 9.0`) | R1 `7.7` → R2 `8.9` → **R3 `9.8`**: `16/16` testes, `0` px vazio `#070b14`, zero corte na porta NE, protagonista `96×96` cristalina. |
| `PG-V2-03` | `2026-12-08` | **Protagonista V2.2 Artesanal** (`24/24` cores, óculos de latão + lentes, rosto 3/4, botas marrons, jaqueta/mochila limpas, lanterna + mira tática) | Revisor Independente (`flash`) | `9.8` | APROVADO (`>= 9.0`) | `17/17` testes (`0.40%` órfãos, `ERR-018` protegido), feixe 2.5D ancorado diretamente à lente na mão da protagonista. |
