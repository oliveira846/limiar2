# Limiar 2 (V2)

*Survival horror* isométrico 2D em **Hi-Bit HD Pixel Art** (`960×540` *full-bleed* próximo, tiles `144×72`, protagonista `160×160` com `150 px` úteis e paleta fixa de `64` cores, Godot `4.4.1-stable`, `gl_compatibility`, Web Single-Threaded + PC + Mobile), estruturado com o **Kit de Workflow Multi-IA** (`AGENTS.md`, `CLAUDE.md`, `.agents/`, `.claude/`, `DOCUMENTOS/`, `testes/`).

> **Estado Atual:** **Fase 0 — Bíblia de Arte V3 Hi-Bit HD (`960×540`) & Preview Interativo (`preview/`)** aprovado no `PG-V3-01` (**`9.8/10`**, `18/18` testes).  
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
2. Abra o **Estúdio Interativo de Direção de Arte (`960×540` *full-bleed* com lanterna 2.5D ao vivo)** direto no navegador:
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
  - [`LICOES_E_ERROS.md`](DOCUMENTOS/LICOES_E_ERROS.md) (19 lições que não podem voltar),
  - [`prompts/`](DOCUMENTOS/prompts/) (`PROMPTS_ARTE.md` e `PROMPTS_SONS.md`).
- [`preview/`](preview/README.md) — Bíblia de Arte (`art_bible_spec.md`), estúdio interativo (`art_bible_preview.html`) e `62` PNGs auditados (`assets/`: `50` do depósito `144×72`/`144×216` + protagonista `160×160` + folhas/renders `960×540`).
- [`raw_videos/`](raw_videos/) — Vídeos 1080p Chroma Blue originais da protagonista (Google Flow).
- [`tools/`](tools/) — Extrator Flow V3 (`160×160`, `64` cores), gerador V3 do depósito 2.5D (`960×540`), validador anti-*AI slop* e compilador do estúdio HTML.
- [`testes/`](testes/rodar_testes.py) — Suíte automática `testes/rodar_testes.py`.
