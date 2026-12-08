# `preview/` — Área Obrigatória de Staging e Validação

Toda nova feature, cena, sistema, shader ou melhoria de **Limiar 2** deve ser construída e validada **primeiro aqui** antes de entrar em `src/`.

## Fluxo Obrigatório
1. Implementar a funcionalidade/slice dentro de `preview/`.
2. Validar carregamento headless no Godot 4.4.1 e testar build Web single-threaded no navegador.
3. Submeter ao **Agente Avaliador 1–10 (tier `flash`)** usando a rubrica em [`docs/avaliacao.md`](../docs/avaliacao.md).
4. **Se nota < 9.0:** registrar problemas em [`docs/erros.md`](../docs/erros.md), iterar em `preview/` e reavaliar.
5. **Se nota ≥ 9.0:** promover atomicamente para `src/` com `./tools/promote_preview.sh`, atualizando `docs/contexto.md` e mantendo `preview/` limpo (evitando colisões globais de `class_name` no Godot 4).
