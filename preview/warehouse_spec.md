# Especificação — Versão de Teste Isolada do Depósito (`preview/warehouse_test/`)

> **Regra de Governança:** Esta pasta é uma **versão de teste isolada** (`PREV-005` / `AGENTS.md`). **Nenhuma linha em `src/` (versão principal) é alterada** até aprovação do Preview Gate (`PG-04 >= 9.0`) e **autorização explícita do criador** após testar localmente no Godot `4.4.1-stable`.

---

## 1. Fidelidade Visual ao Print do Depósito (`640×360`, tiles `64×32`)
- **Paredes:** Verde-sálvia institucional descascada revelando tijolos em rasgos orgânicos, canos verticais enferrujados, caixas de disjuntor, **janela gradeada NW com brilho *unshaded* + feixe solar volumétrico + poeira dourada**, **porta metálica pesada NE com degrau de concreto** e muretas frontais baixas (*cutaway*).
- **Piso `64×32`:** Placas de concreto gasto com juntas escuras, rachaduras, poças de óleo/água e **trilha de sangue arrastado** saindo do entulho quebrado até a porta metálica.
- **Props Industriais (`CanvasTexture` + `*_n.png` + `wall_occlusion_fade.gdshader`):** Estantes metálicas altas com topo enferrujado e latas coloridas (`[E] VASCULHAR`), armário metálico alto (*locker*), pilar central rachado com vergalhões, caixotes de madeira, tambor enferrujado tombado e entulho com poça de sangue.
- **Personagens (`64×64`, pivô fixo `(32, 60)`, escala `1:1` zero mixels):**
  - **Protagonista Ruiva (`54 px` úteis):** Extraída dos vídeos Google Flow com as 5 melhorias (22 cores curadas estilo Aseprite, `0.77%` órfãos, alfa `0/255`, contraste quente/frio, proporção *Eastward* `1.10×`, zero giro nos frames 7–8, passos em `[1, 5]`, Normal Map 2.5D).
  - **Zumbi Stalker (`~52 px` úteis):** 16 cores curadas estilo Aseprite, silhueta corcunda com braços estendidos, `walk_front`/`walk_back` (6f), `idle` (2f), `attack` (3f), `stagger`, `down` + Normal Map 2.5D.

## 2. Mecânicas e Anti-Regressões
- **Movimentação *Eastward*:** Aceleração/frenagem suaves, compensação isométrica (`0.72` no eixo Y), corrida (`Shift`), furtividade (`C`/`Ctrl` reduzindo raio de ruído), *corner nudging* (`±6 px`) e passos `[1, 5]` com poeira e ruído.
- **Combate:** Munição escassa (`4/6` + `2`), recarga `1.2 s`, mira cadenciada (`0.85 s` → Foco Crítico `2×`), faca de emergência (`V`, zero softlock `PREV-004`) e guarda de *hitstop* antes do input buffer (`ERR-002`).
- **Zumbi Stalker (`ERR-004`):** `NavigationAgent2D` sobre `NavigationRegion2D` + fallback tangencial de *wall-sliding*.
- **Oclusão Suave (`PREV-002`):** Raio de fade proporcional à altura de cada caixa/estante/armário/pilar.
- **Porta Metálica Trancada:** Inspeção **em pé** (corrigido — nunca dispara pose de agachar de scavenge).
- **HUD & Inventário:** Minimapa + `[TOUCH UI]` `[SOM: ON]` `[REINICIAR]`, HP/100, munição + `[Q] CURA`, grade `6×4` (`Tab` / `I`), reset seguro de inputs em perda de foco (`PREV-003`) e 100% `AudioStreamWAV`.
