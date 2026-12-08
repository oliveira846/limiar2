# Contexto para a IA — regras do projeto

> **Regra de manutenção:** sempre que código, arte, som ou design mudar, atualize este arquivo (regra nova ou changelog) e `DOCUMENTOS/PASSAGEM.md`.

## Identidade
- **Nome do jogo:** Limiar 2 *(título provisório — foco em arte e mecânicas antes de fechar história)*
- **Gênero:** Survival Horror Isométrico 2D (escassez real, furtividade, mira cadenciada, inventário tático em grade `6×4` e puzzles em close-up)
- **Padrão visual:** Hi-Bit HD Pixel Art de alta nitidez (`960×540` nativo *full-bleed* próximo, divisor inteiro `2×` de 1080p, tiles isométricos `144×72` `2:1`, paredes `144×216`, protagonista `160×160` com `142 px` úteis e paleta híbrida global fixa de `64` cores preservando o traço/rosto real dos vídeos 1080p, filtro `Nearest`, pixel snap). Estilo **Eastward × Enigma do Medo × Resident Evil**: zero *mixels*, zero *pixel soup*, zero `#000000` chapado, zero halo Chroma Blue, alfa binário `0/255`, **escuridão densa índigo-ardósia nítida (`#070b14`) + cone marcado de lanterna quente (`#ffbe5c`) + pontos de luz raros** (luar frio pela janela gradeada, LED vermelho de emergência no disjuntor, luminária âmbar de baixo alcance). Todos os tiles, props e personagens possuem **Normal Maps 2.5D (`*_n.png`)**.
- **Tecnologia:** Godot `4.4.1-stable` (GDScript puro, renderer `gl_compatibility`), Web Single-Threaded (`variant/thread_support=false`, GitHub Pages sem COOP/COEP), PC (Teclado+Mouse/Gamepad) e Mobile (Touch UI opcional). Pipeline de assets em Python (`tools/` + `ffmpeg` + Pillow/NumPy).
- **Idioma com o usuário:** português do Brasil, simples e direto. Commits e textos do jogo em pt-BR.

## Regras numeradas
1. **Revisão obrigatória (nota 9 ou 10):** toda tarefa grande ou visual passa pela revisão (`.claude/agents/revisao.md`) com nota mínima `9/10` (máximo 3 rodadas antes de escalar ao usuário).
2. **Erro vira lição e teste:** todo erro novo é registrado em `DOCUMENTOS/LICOES_E_ERROS.md` (e `docs/erros.md`) e, sempre que possível, vira verificação automática em `testes/rodar_testes.py`.
3. **Dados separados do código:** números de balanceamento (vida, dano, munição, dispersão, velocidades, raios de luz) moram em arquivos de dados (`.json`/`.tres`/constantes centralizadas), nunca espalhados no código.
4. **Versionamento e cache limpo:** no Web/navegador, arquivos alterados recebem nova versão (`?v=` ou export limpo); em Godot Web, `include_filter="*.json"` e `.nojekyll` são obrigatórios.
5. **Regra `preview/` antes de `src/`:** nada entra em `src/` antes de ser especificado/prototipado em `preview/` e aprovado (`>= 9.0`). Na Fase 0 (Arte Primeiro), `src/` só nasce após OK explícito do criador na arte.
6. **Zero *AI slop*:** alfa estritamente binário (`0` ou `255`), zero preto puro `#000000` (usar *sel-out* colorido), taxa de pixels órfãos `< 1.5%`, paleta curada fixa, pivôs travados sem *jitter*, Normal Maps unitários (`nz >= 0.45`) com máscara alfa 100% idêntica ao difuso.
7. **Vídeos da protagonista em Chroma Blue (`#0044FF`):** nunca usar fundo verde para a protagonista por causa da jaqueta militar verde-oliva; manter câmera 100% travada em 30° isométrico, ação no lugar (*in place*), originais preservados em `raw_videos/`.
8. **Compatibilidade Web Single-Thread:** `gl_compatibility` obrigatório, `variant/thread_support=false`, proibido `AudioStreamGenerator` em tempo real no loop principal (usar foley real em `.ogg`/`.wav` curtos).
9. **Normal Maps 2.5D no Godot 4.4.1:** toda `PointLight2D` que ilumina `CanvasTexture` precisa de `height > 0`; importar pixel art em Lossless (`compress/mode=0`, `mipmaps/generate=false`, `process/fix_alpha_border=false`, `detect_3d/compress_to=0`).
10. **Movimentação, combate e navegação confiáveis:** compensação isométrica (`0.72` no Y), *corner nudging* (`±6 px`), passos sincronizados aos frames `[1, 5]`, *hitstop* verificado antes do buffer de disparo, faca de emergência sempre disponível (zero *soft-lock*), inimigos com `NavigationAgent2D` + fallback de *wall-sliding*, e reset de inputs em perda de foco.
11. **Áudio foley real:** mapear todos os eventos sonoros em `DOCUMENTOS/prompts/PROMPTS_SONS.md`, gerar em lotes pequenos para escolha do criador e mixar no mesmo nível do som substituído (sem bipe sintético definitivo).
12. **Execução Windows/PowerShell:** após clone limpo de projeto Godot, rodar `--headless --import --quit` 1× usando `Start-Process -Wait` antes de lançar o jogo (evita tela cinza por corrida assíncrona no PowerShell).

## Changelog
| Data | Commit | O que mudou |
|---|---|---|
| `2026-12-08` | `archive/legacy-v1` | Tag de backup preservando integralmente o protótipo anterior antes do reset limpo. |
| `2026-12-08` | `0f5d55c` | Reset limpo V2 (Fase 0 — Arte Primeiro): `raw_videos/` organizado, `src/` removido até aprovação da arte, Bíblia de Arte do Depósito Sombrio (`66` PNGs + `preview/art_bible_preview.html`) aprovada no `PG-V2-01` (`9.2/10`). |
| `2026-12-08` | `a6da720` | Instalação completa do `kit-workflow-jogo` (`AGENTS.md`, `CLAUDE.md`, `.agents/skills/workflow-jogo/`, `.claude/`, `DOCUMENTOS/`, `testes/rodar_testes.py`) preenchido com os dados reais do Limiar 2 V2 e aprovado na revisão (`9.5/10`). |
| `2026-12-08` | `v2.1-hibit` | Upgrade de nitidez Hi-Bit atendendo feedback do criador (**aprovado no `PG-V2-02`: `9.8/10`**, `16/16` testes): enquadramento *full-bleed* `640×360` (`0` px vazio `#070b14`, `13×13` + `10` paredes + laje), tiles `96×48`, paredes `96×144` (sem corte superior na porta NE), protagonista `96×96` (`86 px`, `23/24` cores com olhos/óculos nítidos), sombras ancoradas e cone de lanterna 2.5D nítido (`ERR-017` / Lição `#17`). |
| `2026-12-08` | `v2.2-craft` | Refino artesanal V2.2 da protagonista `96×96` (**aprovado no `PG-V2-03`: `9.8/10`**, `17/17` testes): *inpainting* de lineart em 1080p eliminando manchas azuis na jaqueta/mochila e sacos de dormir, óculos de latão dourados + lentes azul-gelo e olhos 3/4 expressivos, botas de combate marrons, poses reais `idle_front` (lanterna tática acesa alinhada ao feixe 2.5D) e `aim_front`/`aim_back` (pistola + lanterna), `24/24` cores e `0.40%` órfãos (`ERR-018` / Lição `#18`). |
| `2026-12-08` | `v3.0-hibit-hd` | Upgrade para **V3 Hi-Bit HD (`960×540`)** pelo Caminho 2 escolhido pelo criador (**aprovado no `PG-V3-01`: `9.8/10`**, `18/18` testes): protagonista `160×160` (`142 px` úteis, `62/64` cores fixas com 16 âncoras + 48 `MEDIANCUT`, dilatação `fg` pré-`LANCZOS` = `0` halo azul, `0.03%` órfãos, fidelidade total ao rosto/traço 1080p), cenário nativo `144×72` / paredes `144×216` / props `1.5×` sem mixels, estúdio HTML `960×540` (`ERR-019` / Lição `#19`). |
