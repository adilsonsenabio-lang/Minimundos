# MiniLife AI — contrato de comportamento First Life (proposta v0.1)
30/11/2026 — Head Coach. Planejamento, não implementação nem aceite de marco. Base: GAME_DESIGN.md, ROADMAP.md (M3–M5), ARCHITECTURE.md. M0 permanece em revisão no PR #3. Independente da composição da ilha (#5) e matriz de validação M1 (#4).

## Experiência
Em uma sessão curta, a criança deve perceber que princesa e cachorro têm intenções próprias. Cada ação tem causa observável, antecipação, execução e reação. O cachorro pode iniciar uma brincadeira, recusar gentilmente ou descansar; não é um seguidor permanente. Toques são convites, não ordens irresistíveis. Sem punição por ausência, cronômetros de obrigação ou recompensas compulsivas.

## Contratos propostos
- ActorState: id estável, espécie, personalidade, energia, curiosidade, sociabilidade, conforto (0–1), ação corrente, cooldowns. Aparência e rig são externos; nenhuma anatomia fixa.
- Affordance: id de objeto e ação, posição de aproximação, capacidade, pré-condições, custo, duração estimada, efeitos, disponibilidade. A árvore oferece sombra; bola oferece brincar; poça oferece explorar. O mundo fornece oportunidades, não scripts de personalidade.
- PerceptionSnapshot: oportunidades alcançáveis, parceiro visível, eventos recentes, convite pendente. Não consultar toda a cena a cada frame.
- Intent: actor_id, action_id, target_id, motivo, prioridade, prazo. Executor retorna sucesso, falha, cancelamento ou timeout; só sucesso aplica efeitos de conclusão.
- SocialInvite: emissor, receptor, atividade, alvo, expiração. Aceitação depende de disponibilidade e interesse do receptor; reserva de ambos somente após aceitação.
- Event: tipo, origem, alvo, resultado, tick de simulação. Memória curta limitada por ator; persistência e preferências duradouras ampliadas em M8. Não salvar ponteiros de nós.

## Seleção e execução
Proposta inicial: avaliação escalonada a cada 0,5–1 s por ator, além de eventos relevantes, sem avaliação por frame. Movimento/animação atualizam independentemente. Filtrar candidatos por alcance, reserva, estado e navegação. Pontuação normalizada sugerida: 0,35 necessidade + 0,25 interesse + 0,20 contexto social + 0,20 novidade − penalidade de distância − penalidade de repetição. Pesos são hipótese ajustável, não requisitos aprovados. Personalidade modifica interesse; usar aleatoriedade pequena com seed reproduzível em testes. Manter ação atual se alternativa não superar margem inicial de 0,15; permitir interrupção segura por obstáculo, convite relevante ou toque. Evitar trocar de alvo a cada tick.
Estados: escolher → reservar → aproximar → executar → reagir → liberar. Toda saída libera reserva. Timeout de aproximação e falha de caminho acionam alternativa segura, nunca teleporte visível. Se nada elegível, observar ou descansar. Limitar tentativas de caminho por alvo; cooldown por falha. Reserva atômica por recurso evita disputa. Não exigir Behavior Tree completo em M3; executor simples pode evoluir para árvore em ações compostas.

## Três histórias emergentes de referência
1. Cachorro percebe bola, aproxima-se, brinca, convida princesa; ela aceita se disponível, ambos brincam; energia cai, um busca sombra e outro pode acompanhar. Se convite recusado, cachorro brinca sozinho.
2. Princesa observa borboleta; cachorro curioso aproxima-se, percebe poça e pula; princesa reage ao evento de respingo, podendo brincar ou observar. A sequência não é cutscene fixa; se poça indisponível, não ocorre respingo.
3. Princesa cansada procura árvore; cachorro percebe descanso e escolhe aproximar-se ou explorar sozinho. Ao toque na bola, registrar convite; personagem ocupado conclui trecho seguro ou recusa gentilmente. Não interromper descanso indefinidamente.

## Divisão incremental
M3: percepção, seleção, caminhada, observar, descansar, recuperação de falha; dois atores independentes. M4: affordances reais para bola, borboleta, árvore, flores, poça; eventos ambientais. M5: convites, respostas, reações, vínculo e brincadeiras conjuntas; memória curta suficiente para evitar repetição. M8: necessidades e memória persistente ampliadas. M1 apenas prepara pontos de interação e navegação conforme escopo aprovado; não implementar IA antecipadamente.

## Evidência futura
Cenários determinísticos com seed e relógio simulado: alvo inacessível; dois atores disputando bola; convite aceito/recusado/expirado; remoção de alvo durante aproximação; toque durante ação; sessão sem toque; pausa/retomada sem punição. Invariantes: nenhuma reserva órfã, nenhuma ação sem pré-condição, nenhum efeito de sucesso após falha, nenhum ator permanentemente preso, nenhum convite repetido imediatamente. Registrar tick, ator, ação, motivo, resultado e duração; logs de debug desligáveis. Proposta de teste de sessão: 5 min sem intervenção em 3 seeds, ambos iniciam ações próprias e pelo menos uma interação social em condições favoráveis; comparar diversidade e repetição, não exigir roteiro idêntico. Medir custo de decisão em hardware real posteriormente; não afirmar desempenho ou testes executados agora.

## Pendências
Ajustar pesos, tempos e feedback visual após M2 e testes de observação. Definir contratos finais de navegação com M1/M3. Nenhum modelo, rig, código, API externa ou alteração de save foi produzido. A implementação exige aceite e autorização de cada marco.
