# Rubrica e Histórico de Avaliação — Limiar 2 (`docs/avaliacao.md`)

> **Regra de Corte:** Nota média **≥ 9.0 / 10.0** e **nenhum critério crítico abaixo de 8.5** para aprovar a promoção `preview/` → `src/`. Todas as avaliações são conduzidas pelo **Agente Avaliador (tier `flash`)**.

---

## Rubrica Oficial (Escala 1.0 – 10.0)

| # | Critério | Peso | Crítico? | O que define nota ≥ 9.0 |
|---|---|---|---|---|
| 1 | **Direção de Arte & Atmosfera (640×360)** | 20% | Sim | Pixel art nítido sem serrilhado borrado, paleta frio/quente estilo *Eastward* + *Signalis* + *Enigma do Medo*, iluminação 2D dinâmica com lanterna direcional, luzes piscantes, partículas/poeira e pós-processamento sutil que preserva legibilidade. |
| 2 | **Câmera Isométrica & Movimentação** | 20% | Sim | Projeção isométrica 2:1 coerente com Y-Sort limpo, câmera suave com *aim-lead* e *pixel snap*, movimentação 8 direções com peso tátil (*RE*/*TLOU*/*Eastward*), estamina de corrida e redução de passo ao mirar. |
| 3 | **Mira Cadenciada** | 20% | Sim | Retículo dinâmico com convergência gradual de foco, penalidade ao se mover, trava cadenciada (`focus >= 0.88`) com feedback visual/sonoro claro, crítico + stagger, recuo que quebra o foco exigindo ritmo real, recarga vinculada ao inventário. |
| 4 | **Inventário em Grade** | 15% | Sim | Grade tática `6×4` funcional com itens multi-célula (`2×1`, `1×2`, `1×1`), movimentação com preview de colisão válido/inválido, rotação (`R`), combinação/recarga, uso de cura, exame de lore e bloqueio ao coletar sem espaço. |
| 5 | **Arquitetura, Código & Docs** | 15% | Não | Código GDScript tipado, modular, desacoplado, zero erros/warnings no Godot 4.4.1 headless, respeito estrito a `preview/ → src/`, `docs/contexto.md` + `docs/erros.md` atualizados. |
| 6 | **Export Web Single-Threaded & CI/CD** | 10% | Sim | Exportação Godot 4.4.1 `gl_compatibility` com `variant/thread_support=false` limpa, rodando no navegador WebGL 2 sem erros de console/SharedArrayBuffer e workflow GitHub Pages funcional. |

---

## Histórico de Avaliações

### Avaliação #001 — Vertical Slice *Ala Leste — Hospital Santa Áurea* (`preview/`)
- **Data:** 2026-12-07
- **Avaliador:** Agente Avaliador Independente (`avaliador_limiar`, tier `flash`)
- **Build Avaliada:** Staging `preview/` (pós-correção de `ERR-004` a `ERR-010`, 14/14 testes headless, 0 erros/warnings, WebGL 2 single-threaded validado ao vivo no navegador)

| # | Critério | Peso | Crítico? | Nota | Contribuição |
|---|---|---|---|---|---|
| 1 | Direção de Arte & Atmosfera (640×360) | 20% | Sim | **9.2** | 1.840 |
| 2 | Câmera Isométrica & Movimentação | 20% | Sim | **9.2** | 1.840 |
| 3 | Mira Cadenciada | 20% | Sim | **9.5** | 1.900 |
| 4 | Inventário em Grade (6×4) | 15% | Sim | **9.5** | 1.425 |
| 5 | Arquitetura, Código & Docs | 15% | Não | **9.4** | 1.410 |
| 6 | Export Web Single-Threaded & CI/CD | 10% | Sim | **9.6** | 0.960 |
| — | **Média Ponderada Final** | **100%** | — | **9.38 / 10.0** | **9.375** |

- **Menor nota crítica:** `9.2` (corte mínimo: `≥ 8.5`)
- **Veredito:** **APROVADO** — Promoção `preview/ → src/` autorizada via `./tools/promote_preview.sh --approved`.
- **Backlog não bloqueante (próxima iteração em `preview/`):**
  1. Áudio ambiente contínuo (zumbido elétrico/corredor hospitalar).
  2. Tornar `aim_lead` independente de taxa de quadro (`delta`) em `iso_camera.gd`.
  3. Adicionar histerese (~0.6s) nos *whiskers* laterais do `Eco` em `enemy_eco.gd`.

