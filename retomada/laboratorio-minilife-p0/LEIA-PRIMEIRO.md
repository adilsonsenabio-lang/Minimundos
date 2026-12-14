# MiniLife Intelligence Lab P0 — Ninhobit Studio

Laboratório offline, isolado, somente com dados e saídas simulados. Nenhum modelo foi carregado.
O código não altera estado, decisão, persistência ou rede do jogo.

## Reprodução

Python 3, sem dependências:
- python -m unittest -v test_lab
- python compare.py

## Contrato proposto para o adaptador nativo

O jogo continua decidindo ações. A reflexão descreve um episódio, sem executar nada.
O adaptador nativo deve montar o contexto a partir de fatos atestados, nunca texto do LLM ou
do jogador. Actor, activity, event, preference e energy pertencem ao episódio em análise.
A emoção representa apenas uma leitura do resultado informado, não um fato adicional.
Preferência, necessidade e intenção são dimensões diferentes: gostar de bola não implica
estar disposto a brincar agora. A conclusão de uma atividade não implica satisfação.

O adaptador fornecerá até quatro referências da mesma sessão, na ordem de relevância da
fonte nativa. O laboratório só oferece lembranças da mesma atividade e do mesmo personagem
com desfecho válido; IDs duplicados, inválidos ou fora do contexto não são aceitos.
Antes de integrar no Godot, entregar junto com ID de episódio/sessão e vincular a resposta ao
contexto que a disparou. Rejeitar snapshots vencidos ou trocados, origens simuladas e repetições.
Este P0 não implementa esse transporte, registro temporal ou identidade de sessão reais.

A resposta é um objeto JSON de até 512 bytes, sem campos extras: emotion, preference,
need, intent e memory (nulo ou ID permitido). A validação confronta o conjunto com as
combinações sustentadas pelo contexto. A única margem de interpretação atual é escolher
uma lembrança elegível ou nenhuma; não há autonomia generativa sobre fatos, decisão ou texto.
Resposta inválida usa fallback nativo determinístico, sem memória sugerida.
Se o contexto nativo for inválido, o fallback retorna valores desconhecidos, não um evento inventado.

## Comparação e próximos passos

O comparador usa uma aproximação didática de tom único no estilo V1.2, não executa seu código
de produção nem reivindica paridade. Os cenários são fixos e as respostas são escritas à mão:
validam o contrato e o comportamento ao rejeitar saídas, não qualidade, latência ou inteligência
real do Qwen3:0.6b. Os perfis Acácia e Favo são sintéticos, não novas personalidades oficiais.

Próximo teste recomendado: entregar os mesmos casos ao Qwen3:0.6b numa cópia isolada e medir
respostas válidas de primeira, consistência, omissões e tempo; só então avaliar integração.
A diária #82, Launcher #83, GitHub e saves reais não foram tocados.

