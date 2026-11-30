# MiniLife — memória, personalidade e preferências (proposta v0.1)
30/11/2026. Complementa MINILIFE_AI_SPEC.md e FIRST_LIFE_INTERACTION_CONTRACT.md. M0 em revisão no PR #3. Planejamento para M3–M5 e M8; não autoriza implementação. Não interfere nas Issues #4/#5.

## Três camadas distintas
- Personalidade escolhida: traços estáveis (curiosidade, sociabilidade, tranquilidade, iniciativa lúdica), independentes da aparência e espécie. Rótulos do criador mapeiam combinações a validar, não estereótipos nem restrições absolutas.
- Memória episódica curta: últimos resultados de ações e convites, por ator, com tick simulado, categoria, alvo, resultado e contexto. Proposta de anel de 32 eventos; descartar antigos. M3–M5 usam memória curta para diversidade e reação contextual.
- Preferência aprendida: interesse por categoria de atividade, objeto ou lugar, limitado e reversível. Persistência ampliada somente M8; vínculo social não equivale a obediência nem substitui escolha individual.

## Modelo inicial para calibrar
Valores ilustrativos, não aprovados nem medidos. Interesse = clamp(base da personalidade + preferência aprendida, 0, 1); alimentar apenas o termo interesse da Utility AI, mantendo necessidades, segurança e disponibilidade como filtros. Preferência inicia em 0 e fica entre -0,20 e +0,20. Uma experiência concluída e agradável pode atualizar p = clamp(p + 0,04*(1-p), -0,20, 0,20); uma experiência voluntariamente encerrada por desinteresse pode atualizar p = clamp(p - 0,02*(1+p), -0,20, 0,20). Falha de navegação, objeto removido, recusa de convite, pausa ou toque repetido não contam como experiência negativa. Aplicar no máximo uma atualização por action_instance_id, após resultado confirmado. Repetição imediata continua penalizada separadamente; preferência não deve anular descanso ou novidade. Decaimento suave em tempo ativo, hipótese de meia-vida de 60 minutos de simulação; nenhuma passagem de tempo offline. Não inferir preferências reais da criança, apenas estado fictício dos personagens.

## Exemplo de sessão
Cachorro curioso brinca com bola duas vezes em ocasiões separadas: preferência sobe de 0 a 0,04 e 0,0784. A princesa pode preferir flores por sua personalidade e experiências próprias. Quando o cachorro convida a princesa e ela recusa, ambos preservam vínculo e escolhem alternativas. Uma bola inacessível gera cooldown técnico, não aversão. Após pausa, ambos retomam sem perda de vínculo. O resultado não é roteiro fixo: oportunidade e contexto determinam ação.

## Vínculo e persistência
M5: eventos sociais positivos de conclusão podem aumentar afinidade fictícia limitada; recusa, ausência e descanso não reduzem vínculo. Sem medidor punitivo, notificações de culpa ou recompensa por frequência. Afinidade modifica probabilidade de convite, não garante aceite. M8: salvar versão, character_id, categorias estáveis, preferências limitadas e afinidade; sem dados pessoais, logs de toques brutos ou referências a nós. Catálogo ausente: ignorar entrada desconhecida na avaliação, preservar dado original se possível. Não fixar schema definitivo nem migrar saves nesta fase. Relógio de simulação, seed e desempate estável para testes.

## Casos de aceite futuros
| Caso | Resultado esperado |
|---|---|
| Duas experiências agradáveis independentes | Atualização numérica reproduzível; atores não compartilham memória |
| Evento de conclusão duplicado | Preferência atualizada uma única vez |
| Falha de caminho ou remoção | Nenhuma aprendizagem negativa; cooldown técnico separado |
| Preferência máxima e necessidade de descanso | Descanso elegível continua competitivo; segurança sempre prevalece |
| Convite recusado | Sem perda de vínculo; iniciador pode brincar sozinho |
| 100 eventos | Anel mantém limite; nenhuma referência órfã |
| Pausa de 24h fora do jogo | Sem decaimento offline, punição ou fila acumulada |
| Troca cosmética | Identidade, memória e preferências preservadas |
| Seed igual e entradas iguais | Mesma sequência de decisões em relógio simulado |
| Categoria retirada do catálogo (M8) | Carregamento seguro sem apagar identidade |

## Gate
M3: diversidade e cooldown sem aprendizagem persistente. M4: resultados de atividades reais. M5: memória curta e vínculo contextual, teste de duas personalidades com mesmas oportunidades. M8: preferência duradoura e persistência versionada após validação de First Life. Nenhum código, asset, anatomia, teste executado ou alteração de PR nesta rodada. Não abrir nova Issue enquanto as preparações existentes estiverem na fila; supervisor trata correções e aceite M0.
