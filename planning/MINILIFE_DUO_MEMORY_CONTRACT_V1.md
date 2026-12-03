# MiniLife — contrato V1 de aprendizagem e memória persistente da dupla

Issue #49 · Proposta técnica para #55 · 02/12/2026
Autor: Head Coach, excepcionalmente em produção documental por autorização do proprietário.
Estado: **proposta para revisão independente, não implementação nem aceite**.

## 1. Escopo e fontes fixadas

Windows primeiro; Android em pausa (preservar semântica de lifecycle, não exportar); voz/LLM fora deste incremento. Acácia e Favo são coprotagonistas. O piloto aprende uma preferência social por personagem, conserva a memória e usa o aprendizado em escolhas reais. Não promete emoções reais, novas vontades espontâneas, personalidade completa ou homologação de marcos M2–M10. Nenhuma alteração de arte, modelos, física, câmera, objetos, Launcher ou saves anteriores.

| Fonte | SHA e conteúdo consultado |
|---|---|
| PR #50 / Issue #46, OWNER_TEST Windows 10/10 | 6771b21e0e815d40d93b84696d3f6fb424cfbd46; game/pilot/social/social.gd, social_actor.gd, social.tscn, status.gd, game/tests/social_smoke.gd |
| PR #45 / Issue #44, OWNER_TEST 7/7 | 8d6c746b6ac00562b7ea68e86a0e516d54ead85f; componentes preservados na base #50: game/pilot/lab/brain.gd, life_actor.gd, lifecycle.gd; game/ai/utility_scorer.gd, experience_memory.gd, world_snapshot.gd, action_candidate.gd |
| PR #24 / Issue #7 | 851a71da164dadca5222a61f8c05870c480614a6; prototype/minilife_ai/ai/preference_store.gd, save_file.gd, save_session.gd, garden_model.gd |
| PR #33 | 95eab610e87246dee1ba6c3279f01a626ea36c33; prototype/minilife_ai/demo/garden.gd: conclusão de gravações ao pausar e sair |
| Regras | AGENTS.md, GAME_DESIGN.md, ART_DIRECTION.md, ARCHITECTURE.md, PERFORMANCE.md, ROADMAP.md, TASKS.md, DECISIONS.md, communication/PROTOCOL.md, PROJECT_STATE.md, Issues #6/#7/#44/#46/#49/#55; direção Windows registrada no PR #52 e diário #27 |

A fonte histórica #24 confirma uma arquitetura reaproveitável, não equivalência dos formatos. O código do jardim aprende no aceite explícito de convite, usa categorias brincar/explorar/descansar e locais fixos; a dupla deve aprender apenas de experiência efetivamente concluída. Não copiar o formato jardim diretamente. Os testes anteriores são evidências das respectivas entregas, não testes deste documento.

## 2. Contratos existentes e ponto de integração

- `game/pilot/lab/brain.gd`: cada ator possui seu próprio Brain, cansaço, curiosidade, memória e scorer. choose() fornece pesos vazios e afinidades neutras para rest/explore. Não há persistência. Manter o scorer de ações individuais e a escolha de descanso aprovados.
- `game/ai/utility_scorer.gd::choose`: filtra elegibilidade, calcula adequação, novidade, acesso e peso (0,40/0,25/0,20/0,15), desempata por RNG. Não é necessário reescrever. A decisão social está fora dele.
- `game/ai/experience_memory.gd::completed/novelty`: idades em número de conclusões, horizonte 4, não em segundos. Reusar instâncias distintas; idade 0 equivale a novidade 0, ausente equivale a 1.
- `game/pilot/lab/life_actor.gd::start_walk/arrived`: registra rest/explore. Na futura cena de memória, distinguir repouso realmente concluído e chegada individual de timeout/obstáculo/cancelamento, não confundir chegada social (social_actor.gd::arrived) com exploração.
- `game/pilot/social/social.gd::invite/begin_approach/begin_stroll/finish`: origem jogador ou ator; convite aceito somente com disponibilidade, proximidade e company do parceiro; conclusão após aproximação/passeio/companhia. counts agrega por evento/autor, limitado a 9999, e não identifica toda a dupla nem deduplica eventos terminais. Não usar counts como fonte de aprendizagem.
- `game/pilot/social/social_actor.gd::available`: state != rest e fatigue < 0,67. Preservar essa trava, visão 5 m, cooldown social 6 s, company >= 0,22 do destinatário e cancelamentos/timeout existentes. O ganho aprendido nunca cria ação inválida nem obriga aceite.
- `game/pilot/lab/lifecycle.gd`: pausa/retoma árvore; social.gd elimina tap_pending ao pausar/perder foco. Preservar. No Windows foco em outro aplicativo não significa ausência/punição; modo companhia continua vivo quando a árvore estiver ativa.

Proposta de arquitetura: nova cena de laboratório herdada da social, com extensão pequena do coordenador e dos atores/diagnóstico. Um serviço local de memória da dupla (duas instâncias de estado, um escritor de snapshot), inicializado antes do primeiro tick; nenhuma alteração das cenas pilot.tscn, lab.tscn, social.tscn aprovadas. Se hook compartilhado inevitável, mudança mínima e regressão das três cenas; sem novos assets. IDs atuais confirmados pelas fixtures: `princess` = Acácia e `pet` = Favo. Não usar nome de nó, nome de exibição, modelo, posição, índice de array ou hash de objeto como identidade persistente.

## 3. Evento terminal de experiência

Envelope interno proposto (não API externa; sem dados de jogador):

| Campo | Contrato |
|---|---|
| version | inteiro 1 |
| seq | inteiro positivo monotônico no escopo do save da dupla |
| activity | company (social), explore ou rest (individual) |
| origin | autonomous ou player; nunca nome/identificador pessoal |
| initiator_id | princess ou pet; em convite do jogador, é o personagem selecionado, não o jogador |
| participant_ids | para company, exatamente os dois IDs distintos; para individual, somente o ator |
| outcome | completed, refused ou cancelled |
| reason | enum fechado: completed, fatigue, preference_context, distance, blocked, timeout, other_context |
| stage | terminal, com prova de execução obtida do coordenador confiável |

O coordenador cria uma identidade por atividade admitida, não por clique ou quadro. Capture participantes/origem e estado de execução antes de finish() liberar atores (release_partner() pode iniciar nova ação); finalize uma única vez, em ordem monotônica de entrega dos eventos. Simples: alocar seq no emissor terminal único na finalização, não no convite, usando marcador terminal por atividade ativa para impedir nova emissão da mesma atividade. Se o evento for retransmitido, reutilizar a mesma seq. Não aceitar seq fornecido pelo jogador, pelo diagnóstico ou por arquivos externos. Não enviar evento se invite() rejeitou por cooldown/fase, se houve só feedback visual, duplicação mouse/toque ou atividade ainda não finalizada. Uma ação individual só é completed após repouso integral ou chegada individual verificada. Pausa mantém ação ativa em memória de sessão; encerramento descarta atividade incompleta sem punição.

Validar enum, IDs, tipo, cardinalidade, seq (1..2147483647), associação aos atores e transição terminal antes de aplicar; evento inválido ou repetido é no-op sem gravação. last_seq global da dupla monotônico; snapshot contém last_seq e estados dos dois, para não gravar preferência sem marca de deduplicação. Atribuição e aplicação em thread principal; nenhuma emissão fora de ordem. Ao carregar, contador começa em last_seq + 1; ao atingir limite, congelar novas atualizações e informar, não dar wrap. Não armazenar lista bruta, coordenadas, nomes reais, timestamps, cliques ou áudio. Eventos em trânsito não sobrevivem ao encerramento; recuperação restaura snapshot consistente, não reexecuta eventos antigos.

## 4. Aprendizagem V1: regra determinística e limitada

Parâmetros iniciais propostos (ajustáveis por evidência, não métricas medidas). Cada ator tem `company_weight` inicial 0,50 e limite [0,25; 0,85], `learning_wait_s` inicial 0, memória de novidade separada por ator, contadores saturados e quantidade de conclusões individuais desde a última mudança. Rest/explore ficam com peso 0,50 nesta versão: necessidades continuam dominantes; não inventar preferências por objetos que ainda não existem.

1. Conclusão social real (aproximação + passeio + fase companhia concluída, ambos participantes): contar uma experiência para cada ator; registrar novidade company para ambos; se learning_wait_s = 0, atualizar individualmente: w' = min(0,85, w + alpha*(1-w)), alpha = 0,20 para iniciador autônomo e 0,10 para parceiro; convite humano concluído usa 0,10 para ambos, não recompensa clique. Em 0,50, a primeira conclusão autônoma dá 0,60 ao iniciador e 0,55 ao parceiro. A diferença decorre do papel desempenhado, não da espécie, e ambos podem iniciar. Resetar espera daquele ator para 30 segundos de simulação ativa após mudança elegível, mesmo se já no teto. Repetição durante espera pode contar conclusão e atualizar novidade, mas não reforçar peso.
2. Recusa/cancelamento: contar resultado nos participantes identificados (diagnóstico agregado, sem preferência negativa). Não aplicar reforço, decaimento, mudança de novidade ou penalidade por cansaço/ausência. Não induzir insistência.
3. Cada quatro conclusões individuais autênticas (rest/explore) do mesmo ator após a última mudança de preferência, aplicar w' = 0,50 + 0,90*(w-0,50), resetar contador individual (0..3). Atualizar novidade da ação concluída apenas uma vez. Não contar conclusão social como alternativa; não aplicar decaimento com relógio real, ausência, loop de quadros ou pausa. Se w=0,50 permanece neutro.
4. Espera cai apenas por delta da simulação ativa; ao pausar/fechar salvar saldo restante, nunca compensar horas offline. A memória de novidade usa as mesmas regras de horizonte 4 por conclusões da instância de experience_memory.gd. Evitar duplicação dos hooks já existentes: em cada conclusão verdadeira chamar completed() uma vez, não registrar adicionalmente ao contador.
5. Não aprender novas categorias, interpretar intenção infantil, recompensar tempo conectado ou forçar interações. Reforço e decaimento são heurísticas de simulação, não prova de inteligência geral.

A aprendizagem precisa alterar comportamento verificável. Na fase livre de social.gd, para cada ator elegível e com parceiro próximo, calcular:

`social_score = clamp(company + 0.20*(company_weight-0.50) - 0.04*(1-novelty("company")), 0, 1)`

Na fase livre, com cooldown=0 e nearby() verdadeiro, a disponibilidade do ator iniciador (available(), incluindo descanso e fadiga < 0,67) é filtro prévio de elegibilidade. **Substituir**, não acumular, o filtro bruto antigo `actor.company >= 0.72` pelo filtro `social_score >= 0.72`: calcular social_score para cada iniciador disponível, então escolher o maior score entre os que atingem o limiar. Não descartar previamente um iniciador por company < 0,72. Desempate determinístico alternado/seed existente, documentar. Na fase de aceite do convite, manter separadamente as travas originais: ambos disponíveis, proximidade e company bruto do parceiro >= 0,22; se não satisfeitas, recusar como no #50. O peso aprendido não altera essas travas, cooldown, cancelamento, separação ou necessidade de descanso. Convite do jogador segue o fluxo existente, sem reforço até conclusão. Pesos neutros sem memória reproduzem o limiar antigo. Exemplo controlado: company=0,70, novelty=1; w=0,50 -> 0,70 (não convida), w=0,75 -> 0,75 (pode convidar); se fatigue=0,70, ambos inelegíveis. Após conclusão recente, penalidade 0,04 promove variedade; a necessidade company cai 0,60 no código atual. Não somar peso novamente ao scorer de rest/explore. Diagnóstico deve exibir por ator company, peso, novidade, social_score, elegibilidade e motivo; diferenciar aceitação de feedback visual. O painel é para adulto, não leitura obrigatória da criança.

## 5. Memória e persistência

**Separação:** necessidade company/fatigue/curiosity, atividade ativa, alvo, temporizadores físicos e RNG são estado de sessão e não precisam sobreviver V1. Aprendizagem persistida: peso social, cooldown de aprendizagem, contador de alternativas, idades de novidade e contadores agregados por resultado. Contadores limitados 0..9999, chaves fixas; nenhuma lista crescente. Preferência e snapshot não são compartilhados com sandbox jardim.

Arquivo proposto: `user://minilife_duo_v1/memory.json`, criado somente pelo laboratório novo; arquivos anteriores e jardim.json intocados. O Launcher atualmente isola APPDATA por SHA; #55 não altera isso, e uma futura mudança de versão/Launcher não garante migração; teste de reabertura no mesmo perfil e namespace. Caminho injetável para testes, não aceitar caminho de jogador. Uma instância escritora por namespace; antes de abrir para escrita, obter trava exclusiva de processo/arquivo ou diretório criado exclusivamente, verificar atomicidade no ambiente Windows. Segunda instância deve abrir somente leitura/sem salvar, com diagnóstico; não romper trava desconhecida automaticamente. Após queda, recuperação de trava obsoleta somente com verificação segura de ausência de escritor ou ação explícita adulta; se não houver mecanismo comprovável, manter modo protegido e informar. Não alterar outros saves nem remover arquivos desconhecidos.

Exemplo ilustrativo de snapshot completo após uma conclusão autônoma de Acácia (não arquivo real):

```json
{
  "minilife_duo": {
    "version": 1,
    "generation": 1,
    "last_seq": 1,
    "actors": {
      "princess": {"company_weight": 0.60, "learning_wait_s": 30, "alternatives": 0, "ages": {"company": 0}, "social_counts": {"completed": 1, "refused": 0, "cancelled": 0}},
      "pet": {"company_weight": 0.55, "learning_wait_s": 30, "alternatives": 0, "ages": {"company": 0}, "social_counts": {"completed": 1, "refused": 0, "cancelled": 0}}
    }
  }
}
```

Validação estrita antes de restaurar: versão conhecida, envelope/chaves exatas, exatamente os dois IDs, tipos e finitude (rejeitar bool como número), limites acima, generation/last_seq inteiros 0..2147483647, learning_wait_s em 0..30, idades somente rest/explore/company inteiras 0..3, contadores exatos; sem dados adicionais, tamanho máximo 64 KiB (reusar limite anterior). Não restaurar parcialmente, não substituir ator ausente por default silencioso em arquivo inválido. Arquivo ausente e sem cópias: inicialização neutra declarada. Versão desconhecida, arquivo protegido ou falha de acesso: preservar bytes e bloquear escrita; modo temporário neutro somente com diagnóstico inequívoco, não dizer que carregou. Se só corrupção conhecida e nenhuma geração válida: preservar/quarentenar sem sobrescrever, informar, não iniciar novo save automaticamente até decisão adulta.

Reaproveitamento concreto do #24: `prototype/minilife_ai/ai/preference_store.gd::record_explicit_choice/valid_weights/restore` como padrão de atualização limitada e validação; adaptar categorias, ganhos, evento terminal e marca persistida, não chamar record_explicit_choice no convite. `save_file.gd::whole/inspect_file/load_local/write_local` como padrão de schema/limite/temporário/backup, **não copiar validação Model.PLACES, versão do jardim, nem rotação sem proteção de todas as cópias**. `save_session.gd::queue_state/poll/_collect/finish/write_status` como padrão de fila coalescida, Thread, cópia profunda e drenagem, sem depender de GardenModel. `demo/garden.gd` do #33: queue ligada a mudança, poll no process, finish na pausa e saída. Manter arquivos originais intactos.

Transação lógica: um único escritor; snapshot dos dois atores + last_seq + generation em conjunto; validar memória, serializar com precisão, gravar .pending no mesmo diretório, flush/close, reler e validar completamente; antes de qualquer mutação verificar todas as cópias relevantes, versão desconhecida/acesso negado bloqueiam escrita e preservam originais; preservar última geração válida em .bak (não destruir única cópia válida), promover temporário com rename/replace seguro para Windows, verificar resultado e reler final. Se rotação exige dois renames, tratar lacuna com recuperação; não alegar atomicidade física contra corte de energia, documentar garantias lógicas e limitações do filesystem. Arquivo principal válido prevalece; se principal ausente/inválido, recuperar .pending válido ou .bak válido (maior generation válida, empate determinístico); preservar arquivo inválido e cópias protegidas, sem perda silenciosa. Nunca escolher temporário inválido ou substituir save de versão futura. Se falha de escrita, manter última geração válida, diagnóstico pendente/erro e parar novas escritas até recuperação segura.

Fila: salvar quando houver evento terminal aceito/mudança persistível, não por tick; coalescer snapshots em ordem de geração, máximo um worker e um pending; copiar profundamente antes de thread; contador e estados não lidos mutavelmente pelo worker. Em repouso/foco em outro app Windows, não suspender simulação artificialmente. Em pause real, drenagem e flush com tempo medido; em retomada, só delta normal; em fechamento normal, drenar última gravação e salvar saldo atual da espera, sem perder o snapshot. Se abrupto, somente última geração confirmada é garantida. Não gravar por frame, não usar rede; sem coleta de dados, LLM ou serviços pagos. Status adulto: novo/principal/recuperado/protegido; pendente/salvo/erro com geração e peso; exibir somente dados sintéticos do jogo, sem caminhos privados.

## 6. Critérios de aceite e fixtures para #55

Os itens abaixo são testes propostos, **não executados nesta entrega documental**. Windows/Godot 4.7.2; dados sintéticos em diretório temporário isolado. Não repetir auditoria #6 ou modelagem. Reportar comandos, versão, SHA, código de saída e falhas reais.

| ID | Fixture e condição verificável |
|---|---|
| L01 | Inicialização neutra, IDs estáveis, duas instâncias sem referências mutáveis compartilhadas; conclusão individual de princess não modifica estado de pet. |
| L02 | Conclusão social autônoma de princess após trajetória válida, com pesos 0,50 e espera zero: 0,60/0,55 (tolerância 1e-6), ages company=0 nos dois, contador +1, uma seq; inverter iniciativa com fixture neutra demonstra simetria. |
| L03 | Reentregar mesma seq, repetir finish do mesmo evento, clique múltiplo/cooldown, convite recusado, timeout e cancelamento; nenhum reforço, nenhum efeito de novo registro em duplicata. Recusa/cancelamento válidos só contam uma vez. Evento inválido não modifica dados. |
| L04 | Repetição com espera de 30 s ativa; antes de vencer sem reforço, depois nova conclusão elegível; 100 eventos válidos com espera vencida não excedem 0,85, contadores limitados e tamanho estável. Sem aprendizagem por ticks. |
| L05 | Quatro conclusões individuais reais do mesmo ator com peso 0,70 -> 0,68; outro peso inalterado; novidade expira por quatro outras conclusões, não por relógio. Obstáculo/timeout não conta chegada. |
| L06 | Com company bruto=0,70, novelty=1, distância válida, cooldown=0 e iniciador disponível: peso 0,50 produz score 0,70 e não convida; 0,75 produz 0,75 e convida, comprovando que o filtro bruto antigo não é aplicado antes do score. Neutralidade inicial preserva o limiar original. Fadiga do iniciador 0,70, descanso, cooldown ativo ou dupla fora de visão bloqueiam iniciativa mesmo com peso alto. Separadamente, se o destinatário estiver indisponível ou company bruto < 0,22, um convite admitido deve ser recusado, sem aprendizagem; company bruto=0,22 permite aceite se as demais condições forem satisfeitas. Dois iniciadores aptos: maior score vence; teste de empate e iniciativa de ambos. |
| P01 | Salvar um snapshot com pesos diferentes e last_seq, encerrar processo Godot real, abrir segundo processo no mesmo namespace e comparar valores, ages, agregados, seq e saldo da espera. Nova experiência gera seq maior; antiga seq rejeitada; primeira decisão usa dados carregados. Sem reabrir usando apenas novo objeto no mesmo processo como prova. |
| P02 | Fixtures de principal válido, falta do principal com pending/bak válido, principal corrompido, pending parcial, versão futura em qualquer cópia, tamanho excessivo e falha de acesso. Validar recuperação prevista, hash/bytes dos arquivos protegidos preservados, gravação bloqueada quando exigido. Testar interrupção entre etapas de promoção sem destruir última cópia válida. |
| P03 | Simular fila rápida de mudanças, snapshot imutável, uma gravação ativa e último pending, fechar/pausar; último estado confirmado em processo novo, geração crescente. Segunda instância não sobrescreve; falha de trava/escrita explicitada. |
| P04 | Pausar por ticks e simular reabertura após longa ausência: nenhuma mudança por tempo offline, saldo de aprendizagem preservado, retoma um delta normal; sem punição. Windows perder foco não provoca reset/penalidade. Android físico e APK não são requisitos atuais. |
| R01 | social_smoke, lab_smoke, pilot_smoke essenciais conforme impacto; preservar aproximação, recusa, descanso, limites, câmera, toque, cancelamento e retorno à autonomia, sem reexecutar testes de outras frentes. Nenhum asset alterado. |

OWNER_TEST Windows após testes automatizados: abrir nova cena de memória em F6; observar Acácia/Favo, pesos iniciais, uma experiência efetivamente concluída e mudança de peso; diferenciar recusa/cancelamento; comparar estado antes/depois de fechar pelo X e reabrir no mesmo perfil; aguardar decisão influenciada pelo peso em cenário diagnóstico controlado (não exigir do jogador tempo prolongado nem forçar eventos). Confirmar câmera, estabilidade e ausência de necessidade de internet; coletar status salvo/carregado, sem dados pessoais. Se algum critério não observado, marcar pendente, não aprovar por inferência. Launcher futuro separado, métricas de recursos apenas se medição real, sem prometer desempenho.

## 7. Entrega, dependências e limites

#55 deve fixar base #50, consultar este contrato após revisão independente, usar branch/worktree separada e PR empilhado sobre codex/issue-46. Implementar somente piloto de memória local; preservar cena social original e arte, não tocar #47/#48/#54 nem a main. A #47 argola e #48 design não são dependências do piloto social. Ajuste de Launcher, memória de objetos, personalidade ampla, voz e IA híbrida são posteriores. Sem merge, publicação, custo, alteração de permissões ou Android agora.

Esta entrega consiste exclusivamente neste documento. Parâmetros, schema, score, estratégia de trava e fixtures são decisões propostas para avaliação; não são testes realizados ou comportamento já disponível. A revisão independente deve conferir bases, deduplicação terminal, aprendizagem não punitiva, integração real no score, isolamento e segurança da recuperação, reabertura real e escopo. Somente depois de aceite técnico e autorização vigente a #55 poderá ser liberada. Não autoaprovar.
