# Limiar 2 (V2)

*Survival horror* isométrico 2D em **Hi-Bit HD Pixel Art** (`960×540` *full-bleed* próximo, tiles `144×72`, protagonista `160×160` com `150 px` úteis e paleta fixa de `64` cores, Godot `4.4.1-stable`, `gl_compatibility`, Web Single-Threaded + PC + Mobile), estruturado com o **Kit de Workflow Multi-IA** (`AGENTS.md`, `CLAUDE.md`, `.agents/`, `.claude/`, `DOCUMENTOS/`, `testes/`).

> **Estado Atual:** **Fase 0 — Direção de Arte (`preview/`)** com o **Preview 3D Low-Poly PS1 / Project Zomboid / Inventário RPG 3D, Faca & Editor Visual 3D** (`preview/ps1_3d_preview/`, aprovado no `PG-PS1-21`: **`9.8/10`** — **Editor Visual 3D da Personagem (`EDITAR_PERSONAGEM.bat`) com 3 abas em pt-BR, 6 câmeras, teste WASD ao vivo e hot-reload `F5`**, **física anti-gelo na troca de direção (`turn_traction=34.0`)**, **cotovelos naturais em `Idle`/`Walk`/`Run` + agachada**, **câmera zoom em 3 níveis (`Scroll`/`Z`/`F4`) com Spring-Arm 3D anti-caixa**, **Baú/Inventário 3D sem glitch**, **colisão anti-caixa nos tiros + cone recortado**, **Faca de Combate 3D real do Meshy (`knife.glb`) com golpe rápido `V`, saque `3`, contra-ataque e bainha rente**, **38 animações NLA**, **8 WAVs foley**, zumbi com IA de barulho 3D, `Zombie_Eat` e ragdoll físico real) e o **Estúdio 2D Hi-Bit HD (`960×540`)** (`preview/art_bible_preview.html`, `PG-V3-01`: **`9.8/10`**), com **`20/20` testes passando**.  
> Nenhum código de jogo em `src/` será criado até a aprovação visual do criador.  
> *(O estado anterior do repositório está arquivado na tag `archive/legacy-v1`.)*

---

## Como Testar Agora

1. **Atalho 2 cliques no Windows (Jogo):** dê 2 cliques em [`JOGAR_PREVIEW_3D.bat`](JOGAR_PREVIEW_3D.bat) na raiz do projeto para abrir direto o Preview 3D PS1/Signalis no Godot `4.4.1`!  
   **Editor Visual da Personagem (2 cliques):** dê 2 cliques em [`EDITAR_PERSONAGEM.bat`](EDITAR_PERSONAGEM.bat) para editar braços/poses, encaixe de armas/coldres e movimento anti-gelo ao vivo — clique em **SALVAR NO JOGO** e aperte **`F5`** dentro do jogo para recarregar na hora!  
   *(Controles do jogo: `WASD` andar fluido anti-gelo, `Shift` correr, `Ctrl`/`C` agachar, `1` Pistola (Cinto), `2` Arma Grande (Costas), `3` Faca de Combate, `V`/`X`/botão lateral do mouse: Golpe Rápido de Faca ou Contra-Ataque no Agarrão, segurar `Botão Dir.`/`Q` focar cone recortado, `Botão Esq.`/`Espaço` atirar ou cortar, `E` Baú de Suprimentos 3D / afastar zumbi, `R` recarregar, `Tab`/`I` Inventário RPG 3D giratório 360°, `H` ajuda de teclas, `F` lanterna, `Scroll`/`Z`/`F4` zoom de câmera 3 níveis com colisão 3D, `F5` recarregar ajustes do Editor, `B` testar agarrão, `T` reiniciar, `F1`/`F2`/`F3` resoluções PS1, `G` dither.)*
2. Ou rode pelo PowerShell e execute os testes automáticos:
   ```powershell
   cd C:\Users\deoli\limiar2
   git pull origin main
   python3 testes/rodar_testes.py
   & "C:\Users\deoli\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.4.1-stable_win64.exe" --path "$PWD\preview\ps1_3d_preview"
   ```
3. **Alternativa 2D Hi-Bit HD (`960×540` *full-bleed*)** direto no navegador:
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
  - [`LICOES_E_ERROS.md`](DOCUMENTOS/LICOES_E_ERROS.md) (41 lições que não podem voltar),
  - [`prompts/`](DOCUMENTOS/prompts/) (`PROMPTS_ARTE.md` e `PROMPTS_SONS.md`).
- [`preview/`](preview/README.md) — Preview 3D PS1/Signalis jogável (`ps1_3d_preview/`), Bíblia de Arte 2D (`art_bible_spec.md`), estúdio interativo (`art_bible_preview.html`) e `62` PNGs auditados (`assets/`).
- [`raw_videos/`](raw_videos/) — Vídeos 1080p Chroma Blue originais da protagonista (Google Flow).
- [`tools/`](tools/) — Otimizador `.glb` PS1 (`optimize_glb_ps1.py`), gerador de texturas PS1 3D (`build_ps1_textures.py`), extrator Flow V3 (`160×160`, `64` cores), gerador V3 do depósito 2.5D (`960×540`), validador anti-*AI slop* e compilador do estúdio HTML.
- [`testes/`](testes/rodar_testes.py) — Suíte automática `testes/rodar_testes.py`.
