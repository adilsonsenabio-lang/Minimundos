# MiniMundos · First Life — matriz de regressão da #82

Referência: PR #82, SHA 990ca4a185f9d65a45c223f9f2d33daf78599a16. Comparação futura: SHA exato da entrega da Issue #87, após revisão e liberação do Head. Alvo: Godot 4.7.2 Windows. Este é um roteiro; **nenhum ensaio novo foi executado nesta entrega**.

## Preparação
1. Usar duas cópias isoladas, sem links para a instalação diária, e dois perfis descartáveis com a mesma entrada sintética inicial. Registrar SHA, versão do Godot, modo de janela, resolução e entrada. Testes comparativos usam as mesmas condições.
2. Na #82, o projeto padrão abre res://world/island.tscn, que serve só para a referência da ilha/câmera. Para testar personagens e memórias juntos, usar o fluxo admitido que seleciona res://pilot/multi_persistent/multi_persistent.tscn na candidata, conforme o Core.cs do Launcher #83, **em ambiente de teste**. Não abrir o Launcher diário nem substituir a admissão por F5. Na #87, verificar também a entrada de desenvolvimento indicada pelo Work; se ela não puder rodar com perfil sintético admitido, marcar BLOCKED e pedir o caminho suportado.
3. Verificar onde o Godot resolve user:// antes de alimentar fixtures. Se apontar para perfil real, interromper sem abrir/mudar dados. Capturar logs/telas só dos testes, com hashes das fixtures quando relevante.

## Ensaios obrigatórios

| ID | O que fazer | O que precisa aparecer / evidência |
|---|---|---|
| Q01 | Conferir os dois SHAs; abrir cada entrada de teste; salvar log de inicialização. | Cena correta, sem erro de importação/execução ou uso de save real. Uma cena sem personagens não comprova os testes da dupla. |
| Q02 | Câmera: arrastar com botão direito (órbita), botão do meio (pan), rolar nos dois sentidos, reset por R e por Recentralizar onde presente. | Controles coerentes; sem perda de enquadramento após reset. Registrar plano geral, órbita e zoom. Na #87, a paisagem muda; a leitura do mundo não deve piorar. |
| Q03 | Observar rotas existentes pela clareira, argola, flores e descanso. Na #87, conferir se a nova composição invade caminhos e o acesso ao mirante seco. | Não atravessar decoração sólida, afundar no terreno ou travar onde a #82 circulava. Na #87, testar margem e borda somente em rotas alcançáveis; separar falhas da cena de navegação avançada ainda fora do escopo do Work. |
| Q04 | Registrar Acácia e Favo parados, andando e descansando, nos mesmos ângulos. | Identidade, proporção e animações preservadas; sem sumiço, encaixe quebrado ou deslizamento visual novo. Guardar capturas das duas versões. |
| Q05 | Observar sem clique por janela fixa: 90 s inicialmente, repetir com a mesma entrada se necessário. Comparar exploração e descanso. | Ambos continuam escolhendo ações nativas sem comando do jogador. Em descanso a fadiga diminui; em movimento aumenta. Não exigir sequência idêntica em sessões manuais. |
| Q06 | Em cenário comparável, observar convites, aceitação/recusa e a retomada do comportamento após a interação; conferir tendências individuais. | A dupla preserva identidades: Acácia tem viés de companhia; Favo tem viés de argola. Tendência não determina toda jogada. Se não houver ocorrência, usar fixture/roteiro já aprovado ou marcar BLOCKED, não PASS. |
| Q07 | Observar ida à argola e flores, registrando ator, resultado e motivo quando o jogo expuser. Nas flores, capturar uma observação elegível completa e a espera para reforço. | Visita e aprendizagem existentes preservadas, sem atribuir evento ao ator errado. O log histórico comprova um reforço floral em condições sintéticas; não transforma o valor observado em regra universal. |
| Q08 | Com fixture diferente por ator, salvar os valores das memórias social, ambiental/argola e floral; encerrar normalmente e reabrir o mesmo perfil. Comparar antes do primeiro tick pelo mecanismo suportado. | As três memórias V1 restauram os valores certos para cada ator, sem misturar perfis. Registrar snapshot/hash de entradas e saídas e log pré-tick. Sem prova pré-tick, marcar BLOCKED. Não confundir com memória episódica de 32 eventos do #85. |
| Q09 | Se a versão de desenvolvimento expuser Companhia pelo fluxo de teste, executar Normal → Companhia → Normal, sempre no mesmo perfil sintético. | Preservação de estado e janela de Companhia 480×270 no topo, conforme a referência. Se a #87 não incluir essa entrada, registrar BLOCKED e a dependência; não alterar Launcher. |
| N01 | Só na #87: conferir em execução árvore florida, lago, duas cachoeiras, vegetação/rochas, mirante, poça, bola e descanso, com argola/flores reaproveitadas. | Presença e leitura visual no jogo principal, não só em render. Objeto presente mas ainda não interativo deve ser marcado como tal; não atribuir ao Work a futura etapa do Codex. |

## Registro e passagem
Para cada ID: versão/SHA, pré-condição, passos efetivamente executados, esperado, observado, evidência (arquivo/horário), PASS/FAIL/BLOCKED e responsável pela correção. Só marcar PASS com evidência nova da versão avaliada. Falha reproduzível em inicialização, circulação existente, autonomia ou persistência impede recomendação de repasse ao Codex. Se um teste obrigatório não puder rodar, apontar exatamente o bloqueio. O parecer é de QA, não aprovação artística, promoção ou publicação.

## Fontes conferidas
- [PR #82](https://github.com/adilsonsenabio-lang/Minimundos/pull/82), [PR #83](https://github.com/adilsonsenabio-lang/Minimundos/pull/83) e [escopo #87](https://github.com/adilsonsenabio-lang/Minimundos/issues/87).
- [Configuração e entradas da #82](https://github.com/adilsonsenabio-lang/Minimundos/blob/990ca4a185f9d65a45c223f9f2d33daf78599a16/game/project.godot), [comportamento de necessidades](https://github.com/adilsonsenabio-lang/Minimundos/blob/990ca4a185f9d65a45c223f9f2d33daf78599a16/game/pilot/lab/brain.gd) e [perfil/floral](https://github.com/adilsonsenabio-lang/Minimundos/blob/990ca4a185f9d65a45c223f9f2d33daf78599a16/game/pilot/multi_persistent/multi_persistent.gd).
- [Core.cs #83](https://github.com/adilsonsenabio-lang/Minimundos/blob/1289d6cd033a085e5dcc483f3e850d61afa61a58/tools/test-launcher/Core.cs) e [log sintético anterior](https://github.com/adilsonsenabio-lang/Minimundos/blob/1289d6cd033a085e5dcc483f3e850d61afa61a58/planning/evidence/issue-81/windows.log): Normal → Companhia → Normal, pré-tick e exemplo floral; não substituem o reteste.

