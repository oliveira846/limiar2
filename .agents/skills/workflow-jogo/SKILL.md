---
name: workflow-jogo
description: Use em qualquer tarefa de um jogo feito com IA neste repositório — código, arte, sons, fases, balanceamento ou documentação. Define a ordem de leitura, os papéis da equipe, a nota mínima da revisão, os testes, o registro e o commit.
---

# Workflow de desenvolvimento do jogo

Fale com o usuário em **português do Brasil, simples e direto**. Commits em português. O nome, o estilo e as regras deste jogo estão em `DOCUMENTOS/`.
Vale para qualquer agente (Claude, Antigravity/Gemini, ChatGPT/Codex). Passos marcados **(se disponível)** dependem de uma ferramenta que nem todos têm.

## 1. Antes de qualquer coisa
1. `git pull` (outros agentes também trabalham aqui).
2. Leia nesta ordem: `DOCUMENTOS/PASSAGEM.md` (estado atual, pronto e pendente), `DOCUMENTOS/CONTEXTO_IA.md` (regras numeradas, obrigatórias), `DOCUMENTOS/LICOES_E_ERROS.md` (erros que não podem voltar).
3. Design, história e decisões: `DOCUMENTOS/DOCUMENTO_DO_JOGO.md`. Prompts de arte e som: `DOCUMENTOS/prompts/`.
4. Se algum desses arquivos ainda está vazio (jogo novo), preencha com o usuário antes de programar: nome, gênero, estilo visual, plataforma e tecnologia.

## 2. Os papéis da equipe
Quem conversa com o usuário é a **coordenadora**: recebe o pedido, decide o tamanho, divide o trabalho, registra a documentação, faz commit e push.

| Papel | Faz | Instruções |
|---|---|---|
| arte | Prompts de imagem/vídeo, referências, aviso de AI slop, montar assets | `.claude/agents/arte.md` |
| programação | Mecânicas, fases, interface, qualquer código | `.claude/agents/programacao.md` |
| balanceamento | Vida, dano, economia, progressão, dificuldade | `.claude/agents/balanceamento.md` |
| revisão | Roda os testes, joga e dá **nota de 1 a 10** | `.claude/agents/revisao.md` |
| designer | Conversa ideias com o usuário (não é agente) | `.claude/skills/designer/SKILL.md` |

- Com subagentes: crie um por papel, usando o arquivo da tabela como instrução, e passe no pedido o contexto exato (arquivos, valores, decisões) para ele não reler o projeto inteiro. Sem subagentes: faça os papéis **em sequência**, você mesmo, e a revisão por último, com olho de quem não fez o trabalho.
- **Tarefa pequena** (um número, um texto, um bug simples): faça direto, rode os testes, registre e faça commit.
- **Tarefa grande ou visual**: divida, faça as partes (em paralelo quando não dependem uma da outra), depois a revisão.
- **Portão de qualidade**: só passa com **9 ou 10**. Com 8 ou menos, refazer com a lista do que falta. Depois de **3 rodadas** sem chegar a 9, parar e mostrar ao usuário o que travou.
- **O usuário não precisa aprovar para aplicar**: quem aprova é a revisão. Os previews vão para ele junto com o resultado.

## 3. Testes e cuidados técnicos
- Toda entrega passa em `testes/` (comece com um `testes/rodar_testes.py` que confere sintaxe e abre o jogo sem erro no console; cresça a partir daí).
- **Cada erro novo vira lição** em `LICOES_E_ERROS.md` e, quando der, **teste novo**.
- Jogo no navegador: arquivo mudado ganha versão nova (`?v=`) para o navegador não usar o antigo; abrir por servidor local, não por `file://`.
- Números do jogo (vida, dano, preços) ficam em arquivos de dados, não espalhados no código.
- Ter uma **arena de teste** (trocar personagem, mapa e inimigos) assim que der: ela testa todo o resto.
- Texto de interface conferido em tela grande e em janela pequena.
- Sprites: nada encostando na borda da célula, pé no mesmo ponto em todos os quadros, corpo caído encostando no chão, sem cortes retos.

## 4. Arte
- O padrão visual do jogo fica escrito no `CONTEXTO_IA.md` (ex.: "pixel art média"). Sempre avisar sobre AI slop (repetição, estilo que não casa, fileiras iguais).
- Entregar ao usuário o prompt **e** quais imagens de referência anexar, em que ordem.
- Personagem/monstro animado: um vídeo por animação (parado, andar, ataque) com fundo chapado uniforme (usar **Chroma Blue `#0044FF`** para a protagonista de jaqueta verde-oliva; verde só se não conflitar com a roupa) e câmera fixa, depois montado em folha. Conferir cada vídeo por imagem antes de usar.
- O que aparece em mais de uma imagem tem que ser igual (fidelidade).

## 5. Sons
- Manter um mapa de sons em `DOCUMENTOS/prompts/PROMPTS_SONS.md`: cada evento, o som atual, prioridade e o prompt (inglês, curto, concreto, um som por geração, "close-mic, dry").
- Gerar em lotes pequenos para o usuário ouvir e escolher antes de gastar créditos.
- Som novo entra no nível de volume do som que substitui (normalizar não é mixar). Áudio é foley real, não bipe sintético.

## 6. Fechar cada entrega
1. A revisão aprovou (9 ou 10).
2. Registrar: regra nova no `CONTEXTO_IA.md` (e linha no changelog), lição se houve erro, e atualizar `PASSAGEM.md` (o que foi feito, o que falta, números das últimas regra e lição).
3. Rodar os testes de novo, commit em português e push.
4. **(se disponível)** publicar uma versão jogável para o usuário testar com um clique.
5. Contar ao usuário o resultado em poucas linhas, com o preview, o que ficou pendente e o próximo passo.

## 7. Jeito de falar com o usuário
- Curto, em português simples, sem jargão de código.
- Mostrar imagens, GIFs e antes × depois em vez de descrever.
- Dizer claramente o que não ficou bom.
- Perguntar só o que muda o trabalho; o resto, decidir e registrar.
