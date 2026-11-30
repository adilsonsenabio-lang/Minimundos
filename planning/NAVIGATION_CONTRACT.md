# First Life — contrato de navegação e recuperação v0.1
30/11/2026. Proposta documental, não implementação. Complementa MINILIFE_AI_SPEC.md, FIRST_LIFE_INTERACTION_CONTRACT.md e WORLD_EVENT_CONTRACT.md. ROADMAP.md é a ordem técnica oficial: M1 prepara espaço e câmera; M2 define corpos e locomoção; M3 implementa navegação e autonomia; M4–M5 acrescentam interações. Não libera marcos nem substitui #4/#5.

## Separação de responsabilidades
A Utility AI escolhe intenção e alvo semântico, nunca coordenadas aleatórias por frame. Navegação resolve rota até ponto válido; locomoção executa velocidade, orientação e parada; executor de interação valida contato e resultado. Câmera não altera a rota. O personagem não deve deslizar, andar de costas por erro de orientação ou atravessar objetos. A aparência modular não define o agente de navegação: raio, altura, velocidade e tolerâncias serão calibrados depois dos moldes e rigs aprovados.

## Contrato espacial
M1: centro amplo, margem protegida, zonas transitáveis conectadas, lago e estruturas excluídos; poça rasa somente em zona explicitamente transitável. Pontos de interação externos à geometria sólida e acessíveis a partir do centro. M3: avaliar NavigationRegion3D e NavigationAgent3D do Godot; malha navegável representa espaço seguro para o corpo, não apenas superfície visual. Não confiar em avoidance como substituto de colisão física. Evitar rebake por frame; alterações futuras de decoração invalidam rotas por revisão de topologia. Não implementar decoração dinâmica em M1.

## Contrato de movimento
Pedido: actor_id, action_id, target_id, slot_id opcional, destination, world_revision, tolerance. Resposta: reached, unreachable, invalidated, cancelled, blocked. Estados idle → plan → follow → align → reached; falhas → recover → idle/replan. Reached exige distância dentro da tolerância e orientação quando necessária; caminho parcial não equivale a sucesso. Contato físico é validado pelo executor, não pela chegada. Reservas de pontos liberadas em falha/cancelamento; dois atores não ocupam o mesmo slot exclusivo. Ações conjuntas usam slots distintos com orientação compatível. Alvos móveis: seguir ponto projetado seguro a distância, nunca perseguir para fora da ilha.

## Recuperação limitada
Hipóteses para calibração M3: amostrar progresso a cada 0,5 s; considerar bloqueio se avanço inferior a 10% do raio do agente durante 2 s enquanto existe intenção de andar. Pausar brevemente e ceder passagem; replanejar até duas vezes por intenção, com intervalo mínimo de 1 s; se falhar, liberar slot e escolher atividade alternativa, com cooldown de 5 s para o mesmo alvo. Não contar pausa, descanso ou alinhamento deliberado como bloqueio. Desempate determinístico alternando prioridade de passagem entre atores; não empurrar parceiro. Teleporte não é recuperação normal; posição inválida de save futuro exige procedimento explícito e registro. Limites são propostas, não resultados medidos.

## Casos de aceite futuros
| ID | Cenário | Resultado verificável |
|---|---|---|
| NAV01 | Centro até sombra | Chegada em slot válido, sem cruzar sólidos |
| NAV02 | Alvo atrás do lago | Contorno seguro ou unreachable; zero entrada em água proibida |
| NAV03 | Dois atores em corredor | Ambos progridem ou um escolhe alternativa; sem impasse permanente |
| NAV04 | Mesmo slot exclusivo | Um reserva; outro escolhe slot livre ou atividade alternativa |
| NAV05 | Alvo removido em movimento | Invalidated; reserva liberada; nenhum efeito de contato |
| NAV06 | Borboleta sai da área | Perseguição encerra dentro da zona segura |
| NAV07 | Bloqueio persistente | No máximo dois replanejamentos por intenção; fallback sem teleporte |
| NAV08 | Pausa e retomada | Relógio ativo preservado; sem falso bloqueio |
| NAV09 | Troca de aparência compatível | Parâmetros de navegação e identidade preservados |
| NAV10 | Sessão de 10 min, três seeds | Nenhuma saída da ilha, reserva órfã ou bloqueio sem recuperação; registrar diversidade e falhas |

Evidência futura: seed, tick, action_id, actor_id, revisão espacial, motivo de replanejamento, duração, resultado e contador de reservas. Medir custo de consultas e tempo de quadro em hardware real; sem teto arbitrário de polígonos. Testes headless verificam invariantes; vídeo e teste físico verificam deslizamento, orientação, suavidade e legibilidade Chibi TriPoly 3D. Nenhum teste executado agora.

## Pendências e limites
Validar mapa de zonas com entrega #5 e critérios #4; parâmetros corporais após moldes; confirmar abordagem Godot no marco autorizado. M0 permanece sujeito ao aceite do proprietário. Nenhum código, asset, anatomia, merge ou nova Issue nesta rodada.
