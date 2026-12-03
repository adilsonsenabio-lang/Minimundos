# First Life — três interações ambientais V1

**Issue #48 · WORK · proposta documental · 03/12/2026**  
**Base consultada:** `main` em `c1ae505c59a4dbfabf1fc306533793aba48b3db9`.

Esta é uma proposta curta para revisão, não especificação aprovada nem implementação. Descreve três experiências ambientais breves com flores, poça e bola, objetos citados no Game Design e na pré-produção da ilha. Não pressupõe que esses objetos, personagens ou interações já estejam disponíveis no runtime de `main`.

## Princípios comuns

- **Acácia e Favo são coprotagonistas.** Qualquer um pode perceber uma oportunidade e iniciar a experiência; a iniciativa alterna entre eles sem fixar um papel. O outro personagem segue sua própria atividade e só se aproxima se a própria lógica futura escolher isso. Nenhuma proposta implementa convite social, aceitação entre personagens, vínculo ou métrica relacional da #46.
- **Autonomia e participação são caminhos opcionais.** A experiência pode começar por iniciativa do personagem ou por um toque voluntário da criança no objeto. Ignorar o objeto, tocar em “sair” ou interromper a cena não causa perda, aviso insistente ou obrigação de terminar.
- **Recusa tranquila.** Se o personagem estiver ocupado, descansando, em transição ou sem caminho seguro, ele mantém a atividade atual. Um retorno visual discreto pode indicar que o toque foi percebido; não repetir o pedido nem mostrar mensagem que exija leitura.
- **Sessões curtas, sem relógio.** As faixas de duração abaixo são estimativas de design para uma interação completa e ajustáveis em teste. Não são contagem regressiva, meta ou limite. Não há pontuação, prêmio, XP, consumo, alteração de necessidade ou save.
- **A resposta deve ser legível sem som e sem depender só de cor.** Movimento até o objeto, pausa e retorno à atividade tornam o início e o fim observáveis. Destaque visual é uma sugestão futura, sem definir layout ou arte final. Preservar saída voluntária e opção de observar sem tocar.
- As experiências usam apenas uma oportunidade por vez; não exigem presença simultânea dos dois personagens, leitura, precisão de toque ou sequência rápida.

## 1. Flores — “Parada no canteiro”

**Início.** Acácia ou Favo, durante sua exploração, percebe um canteiro e escolhe parar em um ponto acessível ao lado dele. A criança também pode tocar no canteiro para pedir uma aproximação, se o personagem estiver livre.

**Sequência e variação.** O personagem caminha até a margem segura, para por alguns segundos e observa o canteiro; depois retoma seu caminho. Em outra ocasião, pode escolher outro canteiro ou o outro personagem pode iniciar. A pausa não bloqueia a rota nem exige que a criança interaja.

**Resposta/recusa.** Um toque pode ser atendido com uma aproximação curta. Se o personagem estiver ocupado ou descansando, permanece na atividade atual e o toque não fica em fila. A criança pode sair a qualquer momento.

**Duração indicativa.** Cerca de 6–15 segundos, ajustável e sem espera obrigatória.

**Conclusão observável.** O personagem chega a um ponto seguro, faz uma pausa legível e retorna à exploração; não colhe nem altera o inventário.

**Clipes e recursos.** Caminhar e parar podem ser representados pelos clipes genéricos `walk` e `idle`/ `rest` da candidata PR #43, se ela for aceita e integrada. Esses clipes **não estão em `main`** e não demonstram cheirar, tocar pétalas ou expressar curiosidade específica. Cheirar/inspecionar com gesto próprio e qualquer reação animada das flores exigiriam animação ou efeito novo, em tarefa futura.

## 2. Poça — “Olhar a água”

**Início.** Qualquer personagem pode notar a poça em sua rota e escolher um ponto seco para observá-la. Um toque voluntário na poça pode pedir a mesma aproximação quando o personagem estiver disponível.

**Sequência e variação.** O personagem caminha até um ponto seguro ao lado da água, faz uma pausa breve e volta à rota. A posição de observação ou o personagem que inicia pode variar entre sessões. A proposta inicial é observar sem entrar na água; a criança pode simplesmente continuar olhando o jardim.

**Resposta/recusa.** Se o toque chegar durante descanso, movimento já iniciado ou outra atividade, o personagem continua normalmente. Não há “erro”, tentativa perdida ou necessidade de repetir o toque.

**Duração indicativa.** Cerca de 6–15 segundos, ajustável; sem cronômetro ou obrigação de esperar.

**Conclusão observável.** A aproximação, pausa e saída pelo caminho seco são visíveis; o personagem não fica preso à poça nem altera higiene, saúde ou outras necessidades.

**Clipes e recursos.** `walk` e `idle`/`rest` da candidata #43 poderiam cobrir somente deslocamento e pausa. Não há clipe atual identificado para pular, pisar ou espirrar na água. Splash, ondulação de resposta ou entrada na poça exigiriam animação/efeito novo e decisão separada; não fazem parte desta proposta mínima.

## 3. Bola — “A bola passeia”

**Início.** Acácia ou Favo percebe a bola em uma área seca e se aproxima por iniciativa própria. Alternativamente, a criança pode tocar na bola para solicitar uma interação curta.

**Sequência e variação.** Em uma versão futura, um toque suave do personagem faz a bola rolar uma distância pequena e previsível; o personagem acompanha caminhando, para quando ela para e retoma sua exploração. O lado escolhido pode variar. A atividade não exige chutar de volta, acertar alvo ou manter a bola em movimento.

**Resposta/recusa.** Se o personagem estiver indisponível, a bola permanece parada e a exploração segue. A criança pode abandonar a atividade; não há bola “perdida”, falha ou penalidade.

**Duração indicativa.** Cerca de 8–20 segundos, ajustável e sem relógio.

**Conclusão observável.** A bola para em local acessível, o personagem também para e a atividade autônoma continua. A bola não cruza água, margem ou rota bloqueada.

**Clipes e recursos.** A candidata #43 fornece apenas os estados genéricos `idle`, `walk` e `rest`; eles não incluem tocar, empurrar, chutar ou acompanhar visualmente a bola. A proposta de bola na PR #22 é pré-produção, não recurso runtime. Prop, movimento da bola e reação específica exigem implementação e, para gestos expressivos, animações futuras; nenhuma geometria ou forma de brinquedo é definida aqui.

## Estado real dos clipes e limites

Na consulta de `main` no SHA informado, `game/pilot/visual.gd` não existe. A PR #43 está aberta e não mesclada; seu adaptador mapeia `idle`, `walk` e `rest` para Acácia e Favo. Portanto, esses nomes são referência de uma candidata isolada, não prova de clipes disponíveis em `main`. A PR #22 também segue aberta e não mesclada; seu documento apresenta flores, poça e bola como proposta de composição e pontos de interação. Não verifiquei os anexos artísticos privados nem tratei propostas de #22 como aceite do proprietário.

| Ação futura | Referência disponível na candidata #43 | Conteúdo adicional necessário |
| --- | --- | --- |
| Aproximar-se, parar e retomar a rota | `walk`, `idle`, `rest` (candidata não integrada) | Integração e comportamento ambiental próprios |
| Cheirar/tocar flores | Nenhum clipe específico | Gesto de inspeção; reação visual das flores, se escolhida |
| Pular/pisar/espirrar na poça | Nenhum clipe específico | Animação e efeito de água, caso a interação seja aprovada |
| Tocar/empurrar/seguir a bola | Nenhum clipe específico | Interação e movimento do prop, mais gesto específico se desejado |

## Verificações futuras propostas

Quando cada experiência receber autorização de implementação, verificar separadamente: início autônomo e por toque; indisponibilidade/recusa sem repetição; saída voluntária; rota e retorno seguros; possibilidade de Acácia e Favo iniciarem em sessões distintas; experiência compreensível sem áudio e em movimento reduzido; ausência de alteração em necessidades, saúde, inventário, save ou recompensa. Homologação visual, arte, animações, implementação e testes de dispositivo continuam fora desta Issue.

**Evidência desta entrega:** leitura estática de GAME_DESIGN.md, ROADMAP.md, ART_DIRECTION.md, ARCHITECTURE.md, PERFORMANCE.md, TASKS.md, DECISIONS.md e communication/PROTOCOL.md na `main`; leitura documental da proposta #5/PR #22 e do adaptador de clipes em PR #43. Não executei Godot, navegador ou teste físico nesta tarefa documental. Composição, ações, duração, efeitos e clipes adicionais permanecem propostas sujeitas à revisão; M4/M5 e qualquer arte ou integração exigem liberação própria.
