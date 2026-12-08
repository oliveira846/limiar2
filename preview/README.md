# `preview/` — Fase 0: Direção de Arte Primeiro (Antes de `src/`)

> **Regra Inegociável (`AGENTS.md` §2):** Nenhuma cena ou script é criado em `src/` antes de a arte e o design serem validados em `preview/`, aprovados pelo **Avaliador Independente (`>= 9.0`)** e autorizados pelo criador.  
> *(O histórico completo da tentativa anterior foi preservado na tag Git `archive/legacy-v1`.)*

---

## Artefatos Atuais da Fase 0 (V2 — Recomeço Limpo)

| Arquivo | Função | Status |
| :--- | :--- | :--- |
| [`art_bible_spec.md`](art_bible_spec.md) | Bíblia de Arte V3 Hi-Bit HD (`960×540`): paleta mestre (`47` cores cenário + `64` cores fixas protagonista), tiles `144×72`, paredes `144×216`, props 3D nativos `1.5×`, protagonista `160×160` (`142 px` úteis, fidelidade total ao vídeo 1080p), Normal Maps 2.5D e iluminação limpa. | Aprovado (`PG-V3-01`: `9.8/10`) |
| [`art_bible_preview.html`](art_bible_preview.html) | Estúdio interativo autocontido (`960×540` *full-bleed*) com **lanterna 2.5D nítida ao vivo**, protagonista `160×160` (`64` cores fixas) animada em `Y-sort` (6 animações), alternador de luzes raras, inspetor `1.5×`, atlas e paleta clicável. | Aprovado (`PG-V3-01`: `9.8/10`) |
| [`assets/`](assets/warehouse_palette.json) | `50` PNGs Hi-Bit HD do depósito (`23` pares Difuso+Normal + `4` emissivos) + `player_iso*` `160×160` V3 extraída de `raw_videos/` (`0.03%` órfãos, `0` halo azul) + folhas de inspeção + renders `960×540`. | Auditado (`18/18` em `testes/rodar_testes.py`) |

---

## Histórico de Avaliações V2 / V3 (`Preview Gate` & `Release Gate`)

| Ciclo | Data | Alvo Avaliado | Avaliador (Tier) | Nota (1–10) | Decisão | Observações |
| :---: | :--- | :--- | :--- | :---: | :--- | :--- |
| `PG-V2-01` | `2026-12-08` | `art_bible_spec.md` + `art_bible_preview.html` + `preview/assets/` (V2 `64×32`/`64×64`) | Avaliador Independente (`flash`) | `9.2` | APROVADO (`>= 9.0`) | Criador pediu upgrade de nitidez na protagonista e enquadramento mais próximo. |
| `PG-V2-02` | `2026-12-08` | **Upgrade V2.1 Hi-Bit Nítido** (`96×48`, `96×96`, *full-bleed* `0` vazio, lanterna limpa) | Revisor Independente (`flash`) | `9.8` | APROVADO (`>= 9.0`) | R1 `7.7` → R2 `8.9` → **R3 `9.8`**: `16/16` testes, `0` px vazio `#070b14`, zero corte na porta NE. |
| `PG-V2-03` | `2026-12-08` | **Protagonista V2.2 Artesanal** (`96×96`, `24/24` cores, óculos/botas/lanterna/mira) | Revisor Independente (`flash`) | `9.8` | APROVADO (`>= 9.0`) | Criador optou pelo Caminho 2 (subir resolução/paleta para fidelidade total ao objetivo `~150 px`). |
| `PG-V3-01` | `2026-12-08` | **Upgrade V3 Hi-Bit HD** (`960×540`, `144×72`, `160×160` / `64` cores fixas, `0` halo azul) | Revisor Independente (`flash`) | `9.8` | APROVADO (`>= 9.0`) | `18/18` testes (`62/64` cores, `0.03%` órfãos, `0` vazio `#070b14`), fidelidade total ao vídeo 1080p. |
