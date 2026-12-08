# Limiar 2 (V2)

*Survival horror* isométrico 2D em **Hi-Bit Pixel Art** (`640×360`, tiles `64×32`, Godot `4.4.1-stable`, `gl_compatibility`, Web Single-Threaded + PC + Mobile), construído passo a passo com foco absoluto em **Direção de Arte Primeiro**.

> **Estado Atual:** **Fase 0 — Bíblia de Arte & Preview Interativo (`preview/`)**.  
> Nenhum código de jogo em `src/` será criado antes de fechar e aprovar 100% o visual (protagonista + tileset + iluminação 2.5D).  
> *(O estado anterior do repositório está arquivado na tag `archive/legacy-v1`.)*

---

## Como Abrir o Preview de Arte Agora (Sem Precisar do Godot!)

1. Atualize o repositório local:
   ```powershell
   git pull origin main
   ```
2. Abra o **Estúdio Interativo de Direção de Arte (`640×360` com lanterna 2.5D ao vivo)** direto no navegador:
   ```powershell
   Start-Process "$PWD\preview\art_bible_preview.html"
   ```

---

## Estrutura Limpa (V2)

- [`AGENTS.md`](AGENTS.md) — Contrato vinculante do projeto (`preview/` antes de `src/`, Godot `4.4.1`, Web single-threaded, gates `>= 9.0`).
- [`docs/contexto.md`](docs/contexto.md) — Documento mestre de visão, pilares (*Eastward × Enigma do Medo × Resident Evil × TLOU × Signalis*) e roadmap por fases.
- [`docs/erros.md`](docs/erros.md) — Diário técnico de lições aprendidas (`ERR-001`..`ERR-016`) preservado para evitar regressões.
- [`raw_videos/`](raw_videos/) — Vídeos 1080p Chroma Blue da protagonista ruiva (Google Flow).
- [`preview/`](preview/README.md) — Bíblia de Arte ([`art_bible_spec.md`](preview/art_bible_spec.md)), estúdio interativo ([`art_bible_preview.html`](preview/art_bible_preview.html)) e assets auditados (`assets/`).
- [`tools/`](tools/) — Scripts determinísticos de extração (`extract_flow_walk.py`), geração do depósito 2.5D (`build_warehouse_art_v2.py`), validação anti-*IA slop* (`validate_assets.py`) e compilação do estúdio HTML (`build_art_preview_html.py`).
