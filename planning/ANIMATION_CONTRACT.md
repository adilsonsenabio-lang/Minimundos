# First Life — contrato de animação contextual v0.1
30/11/2026. Proposta documental para M2–M5, complementar aos contratos modular, interação, navegação e MiniLife AI. ROADMAP.md prevalece. Não libera M1, não define anatomia, não altera código nem substitui auditoria #6 ou protótipo bloqueado #7.

## Objetivo visual
Chibi TriPoly 3D cristalizado: silhueta legível na câmera real, facetas intencionais, poses claras, transições suaves, sem deslizamento evidente ou deformações que destruam a leitura triangular. Princesa e mascote são coprotagonistas; cada família de rig terá clipes próprios. Nenhum osso, proporção, quantidade de quadros ou modelo definitivo antes dos moldes autorizados.

## Interface semântica
O executor comportamental solicita intent_id, actor_id, action_tag, target_id, phase, facing e interruption_policy. Adaptador visual resolve tag para clipe compatível com família de rig e devolve started, contact, finished, unavailable ou cancelled com intent_id e phase. Eventos antigos ou duplicados são descartados; contato exige validação espacial e de disponibilidade pelo executor. A animação nunca aplica diretamente efeitos de jogo. Ausência de clipe não simula contato: ação indisponível ou alternativa explicitamente não interativa. Estado lógico não depende do nome de arquivo nem de duração fixa.

## Catálogo incremental
| Marco | Tags candidatas | Leitura visual |
|---|---|---|
| M2 | idle, walk, turn, stop, look, rest | Respiração discreta, apoio coerente, orientação para destino |
| M3 | observe, recover, resume | Atenção ao alvo e retomada sem salto de pose |
| M4 | ball_contact, flower_observe, puddle_contact, butterfly_watch | Antecipação, contato validado, reação ao resultado |
| M5 | invite, accept, decline, shared_play, affection | Gestos distintos, respostas independentes e acolhedoras |

## Transições e sincronização
Locomoção controlada pelo agente físico; clipes in-place como hipótese inicial, calibrar velocidade de passada após rig. Não misturar root motion e deslocamento do agente sem contrato explícito. Rotação acompanha direção válida, sem giro instantâneo desnecessário. Blend inicial candidato 0,12–0,25 s para idle/walk; ajustar por espécie e captura, não requisito aprovado. Fase de contato é protegida contra interrupções cosméticas; obstáculo, remoção de alvo ou cancelamento de segurança têm precedência. Retomar somente após revalidar intenção. Olhar e expressão podem sobrepor locomoção se rig permitir, sem substituir pose de contato. Em ações conjuntas, ambos reservam slots distintos; cada um confirma prontidão, contato e término próprios. Se um falhar, outro encerra ou usa alternativa solo; nenhum ator espera indefinidamente. Timeout configurável por ação e relógio ativo; pausa congela progresso e não repete marcador de contato.

## Pipeline e validação
Avaliar AnimationPlayer/AnimationTree no Godot em M2, sem impor arquitetura antes do protótipo. Exportar GLB/glTF com clipes nomeados e manifesto de tags, família, loop, marcadores e versão; conferir importação e escala. Marcadores podem ser configurados no adaptador se exportador não os preservar; não pressupor suporte automático. Testar roupa/cabelo/acessórios nas poses extremas após moldes. Capturar frontal, lateral e câmera real; medir custo de animação junto à renderização em hardware real. Sem orçamento arbitrário de polígonos.

| ID | Cenário futuro | Aceite |
|---|---|---|
| ANI01 | Idle → walk → stop | Sem salto de pose, orientação coerente, apoio visual |
| ANI02 | Velocidades distintas | Passada calibrada; registrar deslizamento em vídeo |
| ANI03 | Alvo removido antes do contato | Zero efeito; cancelamento e liberação |
| ANI04 | Marcador duplicado ou atrasado | No máximo um efeito por intent_id e contato lógico |
| ANI05 | Clipe ausente | Unavailable ou alternativa sem contato fictício |
| ANI06 | Convite durante contato | Não reinicia contato; resposta em fase segura |
| ANI07 | Parceiro cancela ação conjunta | Ambos liberam slots; sem espera infinita |
| ANI08 | Pausa durante contato | Retomada sem duplicação de efeito |
| ANI09 | Troca de peça compatível | Identidade preservada, sem interpenetração visível |
| ANI10 | Dois atores em sessão autônoma | Variação contextual, sem pose congelada; medir frame time |

Evidência futura: seed, tick, intent_id, tag, clipe resolvido, fase, marcador, resultado e captura de vídeo. Testes headless verificam eventos e invariantes, não qualidade de movimento. Nenhum teste ou asset produzido nesta rodada. PR #3 permanece aberto conforme consulta; #6 sem relatório de auditoria e #7 bloqueada. Não abrir tarefa adicional enquanto preparações existentes não forem entregues.
