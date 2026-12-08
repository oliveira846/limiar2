# AGENTS.md — Instruções Vinculantes do Repositório `limiar2`

Lido automaticamente por Antigravity (Gemini), Codex/ChatGPT, Cursor e outros agentes. O Claude lê `CLAUDE.md`, que aponta para a mesma skill.

---

## 1. Workflow Principal (Obrigatório Antes de Agir)
Antes de propor planos, editar arquivos ou escrever código:
1. Siga integralmente a skill **[`.agents/skills/workflow-jogo/SKILL.md`](.agents/skills/workflow-jogo/SKILL.md)**.
2. Leia na ordem:
   - [`DOCUMENTOS/PASSAGEM.md`](DOCUMENTOS/PASSAGEM.md) (estado atual, pronto, pendente e próximos passos).
   - [`DOCUMENTOS/CONTEXTO_IA.md`](DOCUMENTOS/CONTEXTO_IA.md) (identidade, padrão visual e regras numeradas).
   - [`DOCUMENTOS/LICOES_E_ERROS.md`](DOCUMENTOS/LICOES_E_ERROS.md) (erros que não podem voltar).
   - [`DOCUMENTOS/DOCUMENTO_DO_JOGO.md`](DOCUMENTOS/DOCUMENTO_DO_JOGO.md) (o que o criador já aprovou vs. em discussão).
   - Confira também [`docs/contexto.md`](docs/contexto.md), [`docs/erros.md`](docs/erros.md) e [`preview/README.md`](preview/README.md).
3. Fale com o usuário em **português brasileiro (pt-BR), simples e direto**. Commits em português.

---

## 2. Regra Estrita: `preview/` Antes de `src/` & Nota `>= 9.0`
- **PROIBIDO** criar ou alterar cenas, scripts, shaders ou assets em `src/` antes de passar por `preview/` e ser aprovado pela **revisão independente (`tier flash`) com nota `9` ou `10` (`>= 9.0 / 10.0`)**.
- Na **Fase 0 (Arte Primeiro)** atual, `src/` permanece ausente até aprovação explícita do criador sobre a Direção de Arte.
- Divida tarefas complexas usando os papéis em `.claude/agents/` (`arte`, `programacao`, `balanceamento`, `revisao`) e `.claude/skills/designer/`.

---

## 3. Restrições Técnicas Inegociáveis
- **Engine:** Godot `4.4.1-stable`.
- **Renderer:** `gl_compatibility` (obrigatório para WebGL2).
- **Export Web:** **single-threaded** (`variant/thread_support=false`) no GitHub Pages (`https://oliveira846.github.io/limiar2/`), sem COOP/COEP, com `.nojekyll` e `include_filter="*.json"`.
- **Resolução e Pixel Art:** `960×540` nativa (Hi-Bit HD *full-bleed* próximo, divisor `2×` de 1080p), `stretch/mode="viewport"`, `stretch/aspect="keep"`, tiles isométricos Hi-Bit HD `144×72` (`2:1`), paredes `144×216`, protagonista `160×160` (`142 px` úteis, paleta global fixa `64` cores), filtro `Nearest`, `snap_2d_transforms_to_pixel=true`, alfa binário `0/255`, zero `#000000` chapado, zero *AI slop*.
- **Protagonista (Google Flow):** Vídeos 1080p em `raw_videos/` sempre com fundo **Chroma Blue (`#0044FF`)** (nunca verde por causa da jaqueta verde-oliva) e câmera travada 30° isométrico.
- **Áudio:** Proibido `AudioStreamGenerator` em runtime no Web single-thread; usar foley real em `.ogg`/`.wav` curtos (mapa em `DOCUMENTOS/prompts/PROMPTS_SONS.md`).
- **Testes:** Toda entrega deve passar em `python3 testes/rodar_testes.py` (e Godot `4.4.1 --headless` sempre que `src/` existir).
- **Registro:** Todo erro novo vira lição em `DOCUMENTOS/LICOES_E_ERROS.md` (e `docs/erros.md`), e toda entrega atualiza `DOCUMENTOS/PASSAGEM.md` e `DOCUMENTOS/CONTEXTO_IA.md`.

---

## 4. Regra Obrigatória de Walkthrough
Ao final de **todo walkthrough** apresentado ao usuário, inclua **sempre** o comando PowerShell de 1 linha abaixo usando exatamente este caminho de executável:

```powershell
& "C:\Users\deoli\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.4.1-stable_win64.exe" --path "$PWD\src"
```
