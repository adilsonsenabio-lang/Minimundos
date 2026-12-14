# MiniMundos · MiniLife V1.2 — Personalidade perceptível
Ninhobit Studio | Windows ANDRADE | cópia experimental; V1.1 aprovada preservada.

Abrir Jogar-V12.cmd no diretório isolado. Em Caderno da Ilha, convide
Acácia e Favo para brincar em momentos separados, espere concluir, abra
o caderno de cada um e toque em Refletir. O jogo diferencia fato,
reflexão e convite. A reflexão não cria intenções nem executa ações.
Sem modelo isolado, o modo simulado é indicado.

O Caderno lê, sem gravar, os traços nativos, preferência relativa à
atividade, cansaço e curiosidade na consulta, emoção vinculada ao episódio
quando disponível e evidência de lembrança anterior pertinente. O Ollama
isolado gera apenas dois campos validados, olhar e foco. Só o jogo monta a
frase com os fatos confirmados. Saída inválida, foco sem suporte, extras,
duplicatas ou texto livre são recusados. Sem mudanças no motor, escolhas
dos personagens, persistência, camada online, créditos, diária ou GitHub.

Teste com a mesma brincadeira concluída por contato nas duas rodadas do
personagem, Windows/Godot 4.7.2:
- Favo: “Brinquei com a bola. Agora fiquei curioso!”
- Acácia: “Fiquei pensando no que reparei quando brinquei com a bola.
  Agora estou com muita curiosidade.”
- Preferência alta/menor versus estado de cansaço foram contrastados com
  valores controlados no teste (não são fatos sobre a partida do Adilson).
- Simulado PASS; Ollama isolado headless PASS, saída 0. Favo: 5.509 ms
  e 267 ciclos físicos durante a espera. Acácia: 2.585 ms e 126 ciclos.
- Convites sem regressão: recusa por descanso; contatos efetivos com
  Favo e Acácia. Fora do raio antigo da argola, rota válida a 6,36 m.
- Ensaio gráfico OpenGL/GTX 1650: 383 e 178 quadros desenhados durante as
  gerações; maior intervalo de 30,890 ms e 25,342 ms, respectivamente.
  O motor produziu os dois resultados, mas a execução original encerrou
  com 0xc0000005. Isso NÃO certifica estabilidade gráfica. Uma tentativa
  com o teste de desmontagem parou na compilação do próprio script, então
  foi feita a correção e o teste final headless limpo; não se repetiu a
  janela gráfica. A causa do erro de encerramento não foi confirmada.
- Avaliação humana da personalidade e encerramento gráfico normal ainda
  pendentes. Nenhuma promoção. Não reabrir as certificações antigas.
