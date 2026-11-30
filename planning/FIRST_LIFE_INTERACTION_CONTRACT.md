# First Life — contrato de participação e coreografia (proposta v0.1)
30/11/2026. Complemento a planning/MINILIFE_AI_SPEC.md, GAME_DESIGN.md e ROADMAP.md. Não substitui a composição/pipeline da ilha (#5) nem a matriz M1 (#4). M0 em revisão no PR #3; nenhuma implementação autorizada por este documento.

## Objetivo
Uma criança não alfabetizada consegue participar sem interromper a vida autônoma dos dois personagens. A resposta visual deve distinguir claramente intenção, deslocamento, interação e resultado. O toque convida, não obriga. Sem contagem regressiva, punição, streak ou prêmio aleatório compulsivo.

## Gramática de entrada proposta
- Toque curto em objeto: destacar brevemente o objeto e emitir convite contextual aos atores elegíveis. Um convite por gesto, não por frame.
- Toque em ator: reação breve se disponível; durante atividade, reconhecer sem reiniciar animação nem cancelar trecho inseguro.
- Arrasto em área vazia: câmera; pinça: zoom; gesto de câmera cancela seleção pendente. Mouse deve preservar a mesma semântica. Limiares de gesto em unidades relativas à tela, calibrados posteriormente.
- Em First Life não mover objetos por arrasto; edição pertence a etapa posterior. Não confundir toque com arrasto de decoração.
- Sem alvo elegível: feedback suave, sem erro textual obrigatório. Nunca mostrar confirmação de ação concluída antes do resultado.

## Catálogo de coreografia (M4–M5)
| Objeto | Início autônomo ou toque | Execução e reação | Alternativa |
|---|---|---|---|
| Bola | Olhar e orientar corpo; convite opcional | Aproximar, empurrar/rolar, acompanhar; parceiro reage ao movimento real | Brincar sozinho; se bola inacessível, observar e liberar |
| Borboleta | Perceber movimento e olhar | Seguir a distância segura, parar para observar; borboleta continua trajetória | Perder interesse sem perseguir indefinidamente |
| Árvore | Buscar conforto/sombra | Aproximar de ponto livre, descansar; parceiro pode ocupar outro ponto | Escolher outro descanso se ocupado |
| Flores | Curiosidade ou convite | Aproximar, observar/cheirar; reação facial ou corporal compatível com rig futuro | Observar à distância sem atravessar canteiro |
| Poça | Perceber superfície e escolher brincar | Entrar apenas em zona permitida, emitir respingo no contato real; parceiro pode reagir | Contornar ou observar; nunca forçar entrada |

Cada ação deve expor fases semânticas anticipate, approach, contact, recover e resultado. São nomes conceituais, não clipes já existentes. O executor usa eventos de contato e conclusão, não duração fixa de animação. Animação ausente em protótipo futuro deve ter fallback explícito, sem fingir contato. Nenhum osso, proporção ou anatomia definitiva é fixado.

## Arbitragem de convites
Um convite do jogador por alvo/atividade pode ficar pendente por janela curta configurável; toques repetidos renovam feedback, não acumulam fila. Se ambos elegíveis, escolher por interesse, alcance e disponibilidade; o outro pode receber convite social posteriormente. Não reservar dois atores antes de aceitação. Se ocupado, reconhecer e reavaliar em ponto seguro; se expirar, liberar sem penalidade. Ação autônoma não precisa esperar jogador. Retirar objeto cancela convite e reserva. Pausa suspende relógio de simulação; retomada não reproduz fila antiga de toques.

## Evidência futura, específica de interação (não executada)
| Caso | Resultado observável esperado |
|---|---|
| Dez toques rápidos na bola | Uma intenção pendente por alvo/atividade; sem multiplicação de efeitos |
| Arrastar começando sobre objeto | Câmera move, nenhum convite acidental |
| Pinça após primeiro dedo tocar objeto | Seleção cancelada; nenhum convite |
| Toque durante contato de ação | Reconhecimento sem reiniciar contato; efeito aplicado no máximo uma vez |
| Parceiro recusa convite | Ator iniciador segue alternativa; ambos livres de reserva órfã |
| Poça removida antes do contato | Sem respingo nem efeito de conclusão |
| Sessão sem toque | Ambos continuam escolhendo atividades independentes |
| Pausa durante aproximação | Sem penalidade nem execução de convites expirados na retomada |

Registrar gesture_id, invite_id, actor_id, target_id, fase, resultado e motivo em debug; não coletar dados pessoais da criança. Propor teste de observação com adulto simulando interação infantil primeiro; legibilidade e tempos precisam de avaliação visual futura. Nenhum teste executado nesta rodada.

## Limites por marco
M1: câmera e distinção de gestos conforme escopo autorizado, sem IA. M2: clipes básicos e pontos de contato independentes da aparência modular. M3: intenções e navegação. M4: objetos e contato real. M5: convites sociais e participação contextual. M6/M7: peças e rigs compatíveis com contratos após aprovação dos moldes. Não alterar código, assets, saves ou PR #3 nesta preparação.
