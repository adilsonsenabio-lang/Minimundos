# Mundo vivo — contrato de acontecimentos ambientais v0.1
30/11/2026 — proposta do Head Coach, não implementação. Complementa GAME_DESIGN.md §5–6, ROADMAP.md, planning/MINILIFE_AI_SPEC.md, FIRST_LIFE_INTERACTION_CONTRACT.md e MINILIFE_MEMORY_CONTRACT.md. Não substitui composição/pipeline (#5) nem matriz M1 (#4). M0 aguarda aceite no PR #3.

## Princípio
O mundo oferece oportunidades reais, não uma sequência de cenas programadas para capturar atenção. Princesa e cachorro podem notar, ignorar ou reagir independentemente. Acontecimentos não geram prêmios aleatórios, urgência, punição por ausência ou obrigação de permanecer conectado.

## Camadas e marcos
- M1: reservar zonas e pontos semânticos (gramado, flores, sombra, margem segura); nenhuma simulação ambiental nova autorizada.
- M4–M5 / First Life: borboleta em trajetória local, bola deslocada por contato, respingo decorrente de entrada na poça. Vento leve apenas como apresentação opcional, sem alterar navegação. Não depender de clima dinâmico para demonstrar vida.
- M8: candidato a expansão com chuva, crescimento, visitantes e ciclo de luz; avaliar individualmente depois de First Life. Não antecipar esses sistemas na M1.

## Contrato de evento
WorldEvent: event_id, kind, source_id, zone_id, simulation_tick, phase, expires_at, perceptible_radius, causal_action_id opcional. Fases offered → active → resolved/cancelled. Eventos físicos exigem contato confirmado; eventos ambientais não reservam atores. Percepção usa snapshot local e cria affordances temporárias com alvo estável. Utility AI decide se reage; executor valida alcance e disponibilidade novamente. Eventos não alteram preferências diretamente: somente resultado confirmado de ação segue contrato de memória. Efeitos cosméticos não geram novos eventos comportamentais.

## Catálogo mínimo
| Evento | Condição causal | Oferta | Encerramento |
|---|---|---|---|
| Borboleta cruza canteiro | Trajetória dentro de zona permitida, em tempo ativo | Observar ou seguir a distância | Sai da zona, perde visibilidade ou expira |
| Bola rola | Contato real de ator, deslocamento confirmado | Observar, aproximar ou convidar parceiro | Bola para ou fica inacessível |
| Respingo | Contato real com poça acessível | Reação breve de ator próximo | Efeito termina; não cria outro respingo |
| Brisa visual | Estado ambiente opcional | Movimento suave de folhagem, sem intenção obrigatória | Retorna ao repouso |

Exemplo: cachorro percebe borboleta e segue; ao cruzar poça, contato gera respingo; princesa próxima pode observar ou continuar descansando. Se não houver contato, não há respingo. Se princesa estiver longe, não há reação remota. Nenhum desfecho obrigatório.

## Orçamento inicial de simulação (hipóteses)
Relógio ativo, seed reproduzível, máximo de duas ofertas ambientais simultâneas na cena e uma por fonte. Janela de 8–15 s e intervalo de 20–40 s para nova oportunidade autônoma por fonte, sujeitos a calibração; eventos causais de contato não esperam esse intervalo, mas são deduplicados por ação/fonte. Se limite atingido, descartar oferta cosmética ou autônoma, nunca bloquear conclusão física. Não acumular fila durante pausa; revalidar ofertas ao retomar. Se não houver candidato elegível, silêncio é válido. Limitar encadeamento social a uma reação por ator por evento; não gerar ciclos evento→reação→mesmo evento.

## Legibilidade e segurança visual
Movimento legível na câmera ortográfica; silhueta facetada, paleta harmônica e brilho suave sem flashes. Borboleta e folhagem com geometria triangular útil; efeitos não ocultam personagem nem exigem anatomia definida. Margens estruturais protegidas, sem perseguição para fora da navegação. Em dispositivo limitado, reduzir partículas e frequência visual antes de sacrificar clareza da ação. Não fixar orçamento de polígonos arbitrário.

## Aceite futuro (não executado)
| Caso | Evidência esperada |
|---|---|
| Mesmo seed e entradas | Sequência de eventos semânticos reproduzível |
| Borboleta fora de alcance | Nenhuma intenção de perseguição inválida |
| Poça removida antes de contato | Zero respingo e zero efeito de memória |
| Contato duplicado | Um evento por causal_action_id |
| Dois atores ocupados | Evento expira sem interromper ações seguras |
| Pausa prolongada | Sem rajada de eventos na retomada |
| Dez minutos de observação | Diversidade observável, sem ciclos recursivos nem crescimento ilimitado de fila |
| Efeito visual desativado | Estado físico e decisões continuam coerentes |

Registrar em debug event_id, fonte, fase, tick, causa e resultado; sem dados pessoais. Testes de desempenho físico e legibilidade permanecem pendentes. Não criar código, assets, PR de implementação ou nova Issue nesta rodada.