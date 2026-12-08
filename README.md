# Limiar 2 (V2)

*Survival horror* isométrico 2D em **Hi-Bit Pixel Art Nítido** (`640×360` *full-bleed* próximo, tiles `96×48`, protagonista `96×96`, Godot `4.4.1-stable`, `gl_compatibility`, Web Single-Threaded + PC + Mobile), estruturado com o **Kit de Workflow Multi-IA** (`AGENTS.md`, `CLAUDE.md`, `.agents/`, `.claude/`, `DOCUMENTOS/`, `testes/`).

> **Estado Atual:** **Fase 0 — Bíblia de Arte V2.2 Artesanal Hi-Bit Nítido & Preview Interativo (`preview/`)** aprovado no `PG-V2-03` (**`9.8/10`**, `17/17` testes).  
> Nenhum código de jogo em `src/` será criado até a aprovação visual do criador.  
> *(O estado anterior do repositório está arquivado na tag `archive/legacy-v1`.)*

---

## Como Testar Agora (Sem Precisar do Godot!)

1. Atualize o repositório local e rode os testes automáticos:
   ```powershell
   cd C:\Users\deoli\limiar2
   git pull origin main
   python3 testes/rodar_testes.py
   ```
2. Abra o **Estúdio Interativo de Direção de Arte (`640×360` *full-bleed* com lanterna 2.5D ao vivo)** direto no navegador:
   ```powershell
   Start-Process "$PWD\preview\art_bible_preview.html"
   ```

---

## Estrutura do Repositório

- [`AGENTS.md`](AGENTS.md) e [`CLAUDE.md`](CLAUDE.md) — Entrada automática para Antigravity (Gemini), Claude, Codex/ChatGPT e Cursor.
- [`.agents/skills/workflow-jogo/SKILL.md`](.agents/skills/workflow-jogo/SKILL.md) — Workflow oficial do projeto.
- [`.claude/agents/`](.claude/agents/) e [`.claude/skills/designer/`](.claude/skills/designer/SKILL.md) — Papéis da equipe (`arte`, `programacao`, `balanceamento`, `revisao`) e modo `/designer`.
- [`DOCUMENTOS/`](DOCUMENTOS/PASSAGEM.md) — Memória viva anti-amnésia entre conversas e IAs:
  - [`PASSAGEM.md`](DOCUMENTOS/PASSAGEM.md) (estado atual, pronto e próximos passos — **leia primeiro**),
  - [`CONTEXTO_IA.md`](DOCUMENTOS/CONTEXTO_IA.md) (identidade, regras numeradas e changelog),
  - [`DOCUMENTO_DO_JOGO.md`](DOCUMENTOS/DOCUMENTO_DO_JOGO.md) (aprovado vs. em discussão),
  - [`LICOES_E_ERROS.md`](DOCUMENTOS/LICOES_E_ERROS.md) (18 lições que não podem voltar),
  - [`prompts/`](DOCUMENTOS/prompts/) (`PROMPTS_ARTE.md` e `PROMPTS_SONS.md`).
- [`preview/`](preview/README.md) — Bíblia de Arte (`art_bible_spec.md`), estúdio interativo (`art_bible_preview.html`) e `62` PNGs auditados (`assets/`: `50` do depósito `96×48`/`96×144` + protagonista `96×96` + folhas/renders).
- [`raw_videos/`](raw_videos/) — Vídeos 1080p Chroma Blue originais da protagonista (Google Flow).
- [`tools/`](tools/) — Extrator Flow, gerador V2.1 do depósito 2.5D, validador anti-*AI slop* e compilador do estúdio HTML.
- [`testes/`](testes/rodar_testes.py) — Suíte automática `testes/rodar_testes.py`.
