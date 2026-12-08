# AGENTS.md — Regras Vinculantes do Projeto `limiar2`

Este arquivo define o contrato operacional obrigatório para qualquer agente ou sessão que trabalhe neste repositório.

---

## 1. Leitura Obrigatória Antes de Agir
Antes de propor planos, editar arquivos ou escrever código:
1. Leia [`docs/contexto.md`](docs/contexto.md) integralmente.
2. Leia [`docs/erros.md`](docs/erros.md) para não repetir armadilhas já diagnosticadas.
3. Confira o status dos previews em [`preview/README.md`](preview/README.md).

---

## 2. Regra Estrita: `preview/` Antes de `src/`
- **PROIBIDO** criar ou alterar cenas, scripts, shaders ou assets diretamente em `src/` antes que a funcionalidade, UI ou direção de arte passe por `preview/` (especificação + preview visual/protótipo).
- Toda promoção de `preview/` para `src/` exige aprovação no **Preview Gate** com nota **`>= 9.0 / 10.0`**.

---

## 3. Fluxo Multi-Agentes (`tier flash`) & Avaliador (`>= 9.0`)
- Execute tarefas complexas usando divisão de papéis em **tier `flash`** (Arquiteto, Designer/Preview, Implementador, QA/Verifier e **Avaliador Independente**).
- Todo **Preview Gate** (antes de `src/`) e todo **Release Gate** (antes de concluir ou publicar) exige avaliação objetiva de `1` a `10` usando a rubrica de `docs/contexto.md`:
  - **Nota `< 9.0`:** Bloqueado. Corrija e reavalie.
  - **Nota `>= 9.0`:** Aprovado para promoção ou entrega.

---

## 4. Restrições Técnicas Inegociáveis
- **Engine:** Godot `4.4.1-stable`.
- **Renderer:** `gl_compatibility` (obrigatório para WebGL2).
- **Export Web:** **single-threaded** (`variant/thread_support=false`) com deploy no GitHub Pages (`https://oliveira846.github.io/limiar2/`), sem depender de COOP/COEP, com `.nojekyll` no artefato final.
- **Resolução e Pixel Art:** `640×360` nativa, `stretch/mode="viewport"`, `stretch/aspect="keep"`, filtro `Nearest`, `snap_2d_transforms_to_pixel=true`.
- **Projeção e Câmera:** Isométrica `2:1` (`32×16`), `Y-sort` na camada de mundo, lanterna direcional seguindo cursor, suavização exponencial + *look-ahead* na mira + micro screen shake.
- **Pilares:** Eastward + Resident Evil + The Last of Us + Signalis + Enigma do Medo.
- **Mecânicas Centrais:** Mira cadenciada (*aim focus* convergente com penalidade em movimento/tiro apressado e bônus crítico no foco máximo) e inventário em grade `6×4` (multi-célula `W×H`, rotação `R`, arrastar/soltar, usar/combinar/examinar).
- **Áudio:** Proibido `AudioStreamGenerator` em runtime no Web single-thread; usar `AudioStreamWAV` pré-sintetizado ou `.ogg` curtos.
- **Idioma:** Todo texto voltado ao jogador e toda documentação em **português brasileiro (pt-BR)**.

---

## 5. Validação e Diário de Erros
- Sempre que encontrar um bug, erro de exportação, warning recorrente de UID/Godot ou falha de CI, **registre em `docs/erros.md`** no formato padronizado (`ERR-XXX`).
- Sempre que `src/` existir, valide alterações com o Godot `4.4.1` em modo `--headless` (importação, checagem de scripts/cenas e export Web se aplicável) antes de declarar conclusão.

---

## 6. Regra Obrigatória de Walkthrough
Ao final de **todo walkthrough** apresentado ao usuário, inclua **sempre** o comando PowerShell de 1 linha abaixo usando exatamente este caminho de executável:

```powershell
& "C:\Users\deoli\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.4.1-stable_win64.exe" --path "$PWD\src"
```
