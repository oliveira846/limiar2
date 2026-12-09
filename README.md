# Limiar 2 (V2)

*Survival horror* isométrico 2D em **Hi-Bit HD Pixel Art** (`960×540` *full-bleed* próximo, tiles `144×72`, protagonista `160×160` com `150 px` úteis e paleta fixa de `64` cores, Godot `4.4.1-stable`, `gl_compatibility`, Web Single-Threaded + PC + Mobile), estruturado com o **Kit de Workflow Multi-IA** (`AGENTS.md`, `CLAUDE.md`, `.agents/`, `.claude/`, `DOCUMENTOS/`, `testes/`).

> **Estado Atual:** **Fase 0 — Direção de Arte (`preview/`)** com o **Preview 3D Low-Poly PS1 / Project Zomboid / RE4 jogável** (`preview/ps1_3d_preview/`, aprovado no `PG-PS1-16`: **`9.8/10`** em recortes 1:1 — **33 animações NLA autocontidas com mocap real dos 3 Packs do Mixamo**, **mãos PS1/PS2 com dedinhos esculpidos colados no guarda-mão do M4 e telha da Escopeta (`[FOREND FIT] = 0`, zero efeito Playmobil/garfo)**, **pulso reto na lanterna em todos os 13 clipes mirando e fora de mira (`19°–32°`)**, **Glock 19 sempre pronta na mão direita quando equipada**, **zumbi caminhando e devorando o corpo da Miriam quando ela cai (`Zombie_Eat`)**, **mecânica de barulho 3D e furtividade (`PATRULHA → INVESTIGAR → CAÇANDO` + ondas no piso + medidor 5 barras)**, HUD minimalista só rosto de vida, **cone de mira lento/fixo/estilizado**, **agarrão `[E] AFASTAR`**, **ragdoll físico real no zumbi** e **preview artístico do novo Inventário RPG + Baú** em aprovação) e o **Estúdio 2D Hi-Bit HD (`960×540`)** (`preview/art_bible_preview.html`, `PG-V3-01`: **`9.8/10`**), com **`20/20` testes passando**.  
> Nenhum código de jogo em `src/` será criado até a aprovação visual do criador.  
> *(O estado anterior do repositório está arquivado na tag `archive/legacy-v1`.)*

---

## Como Testar Agora

1. **Atalho 2 cliques no Windows:** dê 2 cliques em [`JOGAR_PREVIEW_3D.bat`](JOGAR_PREVIEW_3D.bat) na raiz do projeto para abrir direto o Preview 3D PS1/Signalis no Godot `4.4.1`!  
   *(Controles: `WASD` andar feminino, `Shift` correr, `Ctrl`/`C` agachar, `1`/`2`/`3` trocar entre Glock 19 / Rifle M4 / Escopeta Cano Duplo, segurar `Botão Dir.`/`Q` focar cone lento, `Botão Esq.`/`Espaço` atirar dentro do cone, `E`/`Espaço` afastar zumbi durante agarrão, `R` recarregar ou girar item na maleta, `Tab`/`I` abrir Maleta RE4 `8×5`, `H` mostrar/ocultar ajuda de teclas, `F` lanterna, `B` testar agarrão do zumbi, `T` reiniciar, `V` câmera 3/4 ↔ close-up, `F1`/`F2`/`F3` resoluções PS1, `G` dither.)*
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
  - [`LICOES_E_ERROS.md`](DOCUMENTOS/LICOES_E_ERROS.md) (36 lições que não podem voltar),
  - [`prompts/`](DOCUMENTOS/prompts/) (`PROMPTS_ARTE.md` e `PROMPTS_SONS.md`).
- [`preview/`](preview/README.md) — Preview 3D PS1/Signalis jogável (`ps1_3d_preview/`), Bíblia de Arte 2D (`art_bible_spec.md`), estúdio interativo (`art_bible_preview.html`) e `62` PNGs auditados (`assets/`).
- [`raw_videos/`](raw_videos/) — Vídeos 1080p Chroma Blue originais da protagonista (Google Flow).
- [`tools/`](tools/) — Otimizador `.glb` PS1 (`optimize_glb_ps1.py`), gerador de texturas PS1 3D (`build_ps1_textures.py`), extrator Flow V3 (`160×160`, `64` cores), gerador V3 do depósito 2.5D (`960×540`), validador anti-*AI slop* e compilador do estúdio HTML.
- [`testes/`](testes/rodar_testes.py) — Suíte automática `testes/rodar_testes.py`.
