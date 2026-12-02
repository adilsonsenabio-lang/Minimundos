# Auditoria técnica e científica do MiniLife AI — Pestinha

**Issue:** [#6 — MiniLife AI — auditoria técnica e científica](https://github.com/adilsonsenabio-lang/Minimundos/issues/6)  
**Base do MiniMundos consultada:** `main` em `aacba7daf685e6d260bb4943a99a84929bb23b39` (30/11/2026).  
**Fonte examinada:** [mille-okws/pestinha](https://github.com/mille-okws/pestinha), `main` em `0bb768a2be024221ee1da62cc335362279d912d6` (30/11/2026).  
**Natureza:** leitura estática de documentação e código público. Não executei Pestinha, APK, scripts de terceiros nem testes do MiniMundos. Este relatório não transfere código, arte ou dados.

## Resumo executivo

O Pestinha combina uma rede LIF pulsada desenhada à mão, canais sensoriais, habituação, uma regra de plasticidade modulada por recompensa, condicionamento de Rescorla–Wagner, homeostase, memória episódica e controladores explícitos. Sua documentação é útil como catálogo de mecanismos, mas não demonstra que uma rede pulsada seja necessária para um pet infantil, nem que o comportamento reproduza cognição animal. O próprio código declara que a topologia é pequena e manual.

Para a M3 do MiniMundos, recomendo começar com a **Utility AI local e determinística**, separando elegibilidade/segurança, pontuação de ações e execução. Acrescentar memória de preferências explícitas, pequena e versionada, só depois de validar a seleção básica. Usar planejamento GOAP apenas para sequências com pré-condições reais. Não adotar a rede LIF, condicionamento por castigo, detecção de emoção ou bandit baseado em “ser ignorado”. LLM não é necessário para o escopo atual: traz serviço/rede, latência, custos, privacidade e respostas não determinísticas sem resolver uma necessidade demonstrada.

A brincadeira deve continuar sem a criança presente: sem decaimento que cobre retorno, solidão ou culpa, tristeza punitiva, morte, perda de progresso, anúncios ou pressão por sessão. Estado de descanso do mascote é estética/variedade, não uma dívida da criança.

## Estado e proveniência da fonte

O repositório público declara código sob GPL-3.0-or-later, mas o README informa que imagens e textos em `assets/` não estão sob essa licença. A Issue #6 proíbe cópia GPL incompatível e execução do APK. Portanto, esta auditoria utiliza apenas conceitos e observações descritivas; não copiar código, dados, pesos, nomes de personagens, texto ou assets. A licença do código não concede direitos sobre o conteúdo visual/textual.

Arquivos públicos inspecionados no commit indicado:

- [README.md](https://github.com/mille-okws/pestinha/blob/0bb768a2be024221ee1da62cc335362279d912d6/README.md), [LICENSE](https://github.com/mille-okws/pestinha/blob/0bb768a2be024221ee1da62cc335362279d912d6/LICENSE), [PRIVACIDADE.md](https://github.com/mille-okws/pestinha/blob/0bb768a2be024221ee1da62cc335362279d912d6/PRIVACIDADE.md)
- [docs/ARQUITETURA.md](https://github.com/mille-okws/pestinha/blob/0bb768a2be024221ee1da62cc335362279d912d6/docs/ARQUITETURA.md), [docs/REDE_NEURAL.md](https://github.com/mille-okws/pestinha/blob/0bb768a2be024221ee1da62cc335362279d912d6/docs/REDE_NEURAL.md)
- [nervous_system.py](https://github.com/mille-okws/pestinha/blob/0bb768a2be024221ee1da62cc335362279d912d6/pestinha/core/nervous_system.py), [conditioning.py](https://github.com/mille-okws/pestinha/blob/0bb768a2be024221ee1da62cc335362279d912d6/pestinha/core/conditioning.py), [episodic.py](https://github.com/mille-okws/pestinha/blob/0bb768a2be024221ee1da62cc335362279d912d6/pestinha/core/episodic.py), [homeostasis.py](https://github.com/mille-okws/pestinha/blob/0bb768a2be024221ee1da62cc335362279d912d6/pestinha/core/homeostasis.py), [castigo_ctl.py](https://github.com/mille-okws/pestinha/blob/0bb768a2be024221ee1da62cc335362279d912d6/pestinha/mind/castigo_ctl.py)

### Observações verificáveis da implementação

- A documentação descreve 470 neurônios LIF, 15.939 sinapses, 30 canais sensoriais, 10 populações internas e 15 populações motoras. A topologia/conexões são especificadas manualmente; entradas contínuas são convertidas em disparos Poisson. A rede gera tendências/motores, enquanto regras e controladores fazem a execução.
- Habituação é depressão de eficácia sináptica por disparos, com recuperação temporal. Isso é uma simplificação implementada, não validação de um modelo cognitivo completo.
- A plasticidade altera conexões de canais sensoriais para quatro populações emocionais usando traço de elegibilidade (4 s) e recompensa positiva/negativa, com pesos limitados. O código liga carinho a reforço e dispensa/castigo a sinais negativos.
- Condicionamento mantém valores por pistas (pressionar, aproximação, placa) e atualiza `V += taxa × (resultado − V)` após uma janela de consequência. É um modelo explícito de associação estímulo–resultado, não reconhecimento de intenção.
- A memória episódica escolhe ações permitidas com estimativa por contexto, exploração `epsilon` e médias limitadas; consolida episódios com maior peso para os recentes. O desfecho de um item que permanece na tela pode ser classificado como aceitação; fechar rápido tem valência negativa e carinho posterior adiciona bônus. Isso produz sinais de preferência ruidosos: ausência de ação não é consentimento, rejeição infantil, nem avaliação confiável.
- Homeostase usa energia, estimulação e contato; a implementação transforma pouca estimulação em tédio e contato acumulado em carência. Há regras temporais de sono. O controlador de castigo tem frustração, receio e rancor. Esses elementos são inadequados para transferir literalmente a um brinquedo infantil com política de não punir ausência.
- O app declara observar o nome do processo ativo, tempo ocioso, posição do cursor e geometria de janelas (sem títulos/conteúdo, segundo a documentação). MiniMundos não deve herdar esse tipo de telemetria: a simulação pode observar somente eventos e estado interno do próprio mundo.

## O que a literatura sustenta — e o que não sustenta

1. **Habituação:** Groves & Thompson (1970) descrevem a hipótese de processos de habituação e sensibilização que interagem. Isso dá contexto para um mecanismo de resposta a repetição, mas não valida coeficientes, canais ou comportamento infantil específicos do Pestinha. [Registro bibliográfico PubMed](https://pubmed.ncbi.nlm.nih.gov/4319167/).
2. **Condicionamento:** Rescorla–Wagner formaliza atualização associativa por discrepância entre resultado e expectativa. É uma referência para o algoritmo, não uma razão para ensinar um personagem infantil por medo, rejeição, punição ou culpa. [Texto original de 1972](https://bpb-us-w2.wpmucdn.com/about.illinoisstate.edu/dist/6/45/files/2021/01/RescorlaWagner.1972.pdf).
3. **Plasticidade em redes pulsadas:** Neftci, Mostafa & Zenke (2019) revisam aprendizado por gradientes substitutos para SNNs, em geral como método de treinamento de redes. O mecanismo online, manual e pequeno examinado aqui não é equivalente a esse método e não deve ser anunciado como aprendizagem cerebral validada. [Artigo/arXiv](https://arxiv.org/abs/1901.09948).
4. **Bandits contextuais:** Li et al. (2010) mostram uma formulação de seleção contextual com feedback para recomendação. Isso exige definição de recompensa e dados; a evidência de clique em recomendação de notícias não se transfere diretamente à brincadeira infantil. Feedback implícito deve ser tratado com cautela e avaliado offline. [Artigo WWW 2010](https://doi.org/10.1145/1772690.1772758).
5. **Planejamento GOAP:** Orkin (2003) apresenta planejamento regressivo em tempo real para NPCs, adequado quando ações têm pré-condições e efeitos encadeados. É uma ferramenta de planejamento de jogo, não aprendizagem afetiva. [Artigo AIIDE](https://static.hlt.bme.hu/semantics/external/pages/GOAP/alumni.media.mit.edu/_jorkin/WS404OrkinJ.pdf).
6. **Direitos de crianças:** UNICEF recomenda proteger dados e privacidade e desenhar sistemas alinhados a direitos e bem-estar infantis. Para este jogo, isso favorece autonomia, transparência apropriada à idade, coleta mínima e controle do responsável. [Guidance on AI and children, v3](https://www.unicef.org/innocenti/reports/policy-guidance-ai-children).

Nenhuma dessas fontes comprova que “cérebro artificial” seja a melhor solução para MiniMundos. A adequação precisa vir de comportamento observável, testes e aparelho-alvo.

## Comparação para a M3

| Abordagem | Vantagem | Custo/risco | Recomendação |
|---|---|---|---|
| Utility AI | Scores locais e explícitos; fácil de limitar, depurar e testar; combina com a arquitetura aprovada | Requer calibrar scores e resolver repetição/empates | **Começar aqui**, com lista curta de ações e regras duras de elegibilidade |
| GOAP | Encadeia ações para metas com pré-condições/efeitos (ex.: ir até bola, alcançar, brincar) | Mais estados e planejamento; pode ser excesso para ações simples | Introduzir apenas para tarefas realmente multi-etapa, sem substituir guardrails |
| Preferências aprendidas | Pode personalizar escolhas com dados locais | Feedback observacional é enviesado; risco de repetir/estreitar conteúdo; migração e saves | Fase posterior, opcional e reversível; aprender apenas de escolhas explícitas ou sinais de jogo de baixo risco |
| SNN/LIF | Demonstração interessante de dinâmica e ruído | Topologia manual/limiares difíceis de explicar e calibrar; persistência e teste mais complexos; evidência de benefício ausente para este produto | Não usar como requisito nem como núcleo da M3 |
| LLM | Linguagem flexível e geração aberta | Rede/serviço, latência/custo, privacidade infantil, respostas imprevisíveis e necessidade de moderação | Não incluir na arquitetura base; reconsiderar só diante de objetivo novo e autorização própria |

## Proposta técnica original para MiniMundos

Contrato conceitual, não implementação nesta Issue:

1. `WorldSnapshot` contém apenas fatos do jogo atual: posição do personagem, zonas alcançáveis, objetos disponíveis, interação recente dentro do jogo e estados simples (descansando/brincando/explorando). Não ler programas, arquivos ou atividade fora do jogo.
2. `ActionCandidate` fornece identificador, pré-condições, duração estimada, efeitos, interruptibilidade e categoria. Um filtro **determinístico** remove ações fisicamente impossíveis, bloqueadas ou inseguras antes da pontuação. Criança pode sempre interromper ou convidar outra ação.
3. `UtilityScorer` retorna score limitado e fatores explicáveis (p. ex. novidade, distância curta, compatibilidade com objeto). Somente fatores positivos/neutros; não usar “solidão”, “abandono”, “desobediência”, dano ou castigo. Tédio pode sugerir uma opção, nunca depreciar a criança.
4. `ActionExecutor` realiza uma ação por vez, com começo/fim, eventos e cancelamento. Sem teleporte ou tomada do controle; alcance e rota limitados ao mundo. A seleção deve poder ser reproduzida com seed fixa em teste.
5. `PreferenceStore` é fase posterior: poucas contagens/seleções explícitas por categoria, versionadas, guardadas no save existente e com opção de reset do responsável. Sem nome, voz, localização, IDs de dispositivo, histórico de sessão, imagem ou telemetria remota. Não persistir eventos brutos se uma soma pequena resolver.
6. Rotinas e necessidades devem tolerar interrupção e ausência indefinida. Nada “piora” quando o app fecha; no retorno, retomar de modo neutro, sem mensagem de cobrança.

**Integração recomendada:** especificar interfaces e simular seleção na M3; manter o controlador separado da cena e do render. Eventos devem ligar-se ao barramento existente sem acoplar save, UI e decisão. Persistência não deve bloquear a thread de interação. Evitar qualquer dependência nova até necessidade demonstrada.

## Riscos e controles

| Risco | Controle verificável |
|---|---|
| NPC escolhe ações impossíveis ou atravessa o mundo | filtro de elegibilidade + testes de invariantes geométricos e rota |
| Laço repetitivo ou alternância rápida | cooldown neutro, histerese, duração mínima interruptível; métricas de repetição/oscilações em traces sintéticos |
| Ausência da criança vira recompensa ou punição | ausência não gera recompensa, penalidade, decay ou conteúdo de culpa; testar fechamento/reabertura após períodos simulados |
| Personalização aprende acidentalmente dado sensível | entradas explícitas e categóricas; inspecionar schema do save e teste de exportação/serialização |
| Adaptação é difícil de explicar/resetar | fator/versão visível a desenvolvimento, migração testada e reset do responsável |
| “IA” consome desempenho sem benefício | baseline no aparelho autorizado; medir frame time, memória e duração da decisão antes/depois, sem meta inventada |
| Comportamento parece afeto real ou autoridade | respostas previsíveis e transparentes; personagem não pede segredo, exclusividade ou retorno |

## Plano de validação reproduzível (proposta, ainda não executado)

Com seed fixa e apenas estado sintético de jogo:

- **Elegibilidade:** caminho bloqueado, objeto removido, interrupção durante animação, jogo pausado e personagem fora da zona.
- **Autonomia:** várias decisões com mesmo contexto, objeto novo, repetição de objeto e período sem input; confirmar variedade sem movimentos sem propósito.
- **Determinismo:** mesma seed e trace sintético produzem a mesma seleção; seeds diferentes preservam elegibilidade e segurança.
- **Restrições infantis:** app fechado por minutos/dias simulados não reduz progresso, muda humor para culpa ou cria urgência; nenhuma ação depende de retorno diário.
- **Save:** serializar/ler estado com campos ausentes, desconhecidos e versão antiga; reset não apaga outros dados.
- **Desempenho:** medir custo CPU/frame time/memória em hardware disponível e comparar baseline; não inventar FPS/triângulos antes de medir.
- **Observabilidade:** registrar decisões de teste sem guardar dados infantis; cada score pode ser explicado por fatores do mundo.

Quando existir protótipo, diferenciar teste automatizado/headless, visual em desktop e teste físico. Nenhuma execução ou medição foi realizada por esta auditoria.

## Limitações e dependências

- Inspeção apenas estática da fonte pública no commit informado; não verifiquei APK, arquitetura do executável, comportamento em execução, nem os resultados dos testes existentes.
- A licença GPL-3.0-or-later do código fonte foi confirmada pela metadata pública do repositório. O README exclui explicitamente assets visuais/textuais da licença; não usar conteúdo deles.
- Metas de performance ficam em aberto até baseline M3/Mobile. M1 tem validação visual/física pendente; esta preparação não libera nem modifica M1.
- Recomendações são proposta para revisão do Head Coach; não alteram o roadmap nem autorizam protótipo dependente.

## Proposta [WORK→CODEX]

Na futura M3 autorizada, implementar primeiro uma seleção Utility AI pequena e determinística com filtro de elegibilidade separado, traces sintéticos e testes de repetição/interrupção/rota. Manter aprendizado persistente desativado no primeiro incremento. Não introduzir SNN, GOAP genérico, LLM, telemetria, dados externos ou mudança de save sem Issue/autorização específica. Acrescentar GOAP apenas se um caso multi-etapa da M4/M5 demonstrar necessidade. Toda mudança mantém a política infantil, seedabilidade dos testes, modo offline e um caminho de retorno previsível.

---

[WORK→CHATGPT] Revisão solicitada. Esta Issue contém o relatório e as evidências com links; a entrega documental não executou nem alterou o jogo. Aguardo revisão independente.

## Complemento de revisão — contratos tipados e validação de aprendizagem

Especificação original para implementação futura, não código integrado nem executado. A primeira entrega de Utility AI não depende de persistência de aprendizagem; o armazenamento adaptativo é incremento posterior no sandbox expressamente autorizado, nunca antecipação de M2/M3 do jogo principal. Os trechos abaixo são assinaturas conceituais em GDScript 4.x, a validar pelo compilador quando implementados. Cada classe pertence a um arquivo próprio; nenhuma herda do projeto externo.

| Tipo | Campos e assinatura proposta | Invariantes |
|---|---|---|
| `WorldSnapshot extends RefCounted` | `var tick: int`, `var actor_position: Vector3`, `var reachable_ids: Array[StringName]`, `var available_ids: Array[StringName]`, `var activity: StringName`, `var paused: bool` | Cópia efêmera por decisão, somente fatos internos; sem persistir posição de cursor, atividade externa ou dados pessoais. |
| `ActionCandidate extends RefCounted` | `var id: StringName`, `var target_id: StringName`, `var category: StringName`, `var estimated_seconds: float`, `var interruptible: bool`; `func is_eligible(snapshot: WorldSnapshot) -> bool` | Valida alvo, alcance, pausa, segurança e disponibilidade antes de score; convite/toque explícito tem caminho de interrupção seguro. |
| `UtilityScorer extends RefCounted` | `func score(snapshot: WorldSnapshot, candidate: ActionCandidate, preference: float, recent_count: int) -> float`; `func choose(snapshot: WorldSnapshot, candidates: Array[ActionCandidate], seed: int) -> ActionCandidate` | Score finito limitado a 0–1; sem ação elegível retorna null e executor fica neutro; ordenação estável por ID, seed e desempate determinístico; jamais contorna filtro de segurança. |
| `ActionExecutor extends Node` | `signal action_finished(action_id: StringName, completed: bool)`; `func start(candidate: ActionCandidate, snapshot: WorldSnapshot) -> bool`; `func cancel(reason: StringName) -> void`; `func step(delta: float, snapshot: WorldSnapshot) -> void` | Uma ação ativa; revalidar alvo em cada transição; cancelar quando removido ou interrompido; não tratar cancelamento como rejeição da criança. |
| `PreferenceStore extends RefCounted` | `func get_weight(category: StringName) -> float`; `func record_explicit_choice(category: StringName, event_id: StringName) -> bool`; `func advance_valid_choice_epoch() -> void`; `func serialize() -> Dictionary`; `func restore(data: Dictionary) -> bool`; `func reset() -> void` | Allowlist de categorias, 0–1, sem eventos brutos em save; dedupe efêmera em memória com ID da interação confirmada; dados inválidos retornam a estado neutro, sem apagar save original. Nenhuma atividade observada ou ausência gera crédito. |

### Modelo adaptativo candidato, apenas para testar

Categorias sintéticas: brincar, explorar, descansar. Começar pesos em 0.5; para escolha explícita válida, atualizar peso da categoria selecionada por `w = clampf(w + 0.25 * (1.0 - w), 0.0, 1.0)`. Antes de cada nova escolha válida, aplicar retenção `w = 0.5 + (w - 0.5) * 0.9` somente às categorias não selecionadas, uma vez por evento aceito. Não aplicar decadência por relógio, fechamento, inatividade, silêncio ou ausência. Peso influencia somente preferência relativa entre ações elegíveis; proposta de score: 0.40 adequação + 0.25 novidade + 0.20 acessibilidade + 0.15 peso, fatores normalizados 0–1. Cooldown/histerese e possibilidade de interrupção são controles separados. Os coeficientes são hipóteses iniciais de teste, não parâmetros artísticos ou científicos aprovados. Sem aprendizagem em modo básico; peso neutro fixo. Save de preferência candidato: `{"version":1,"weights":{"brincar":0.5,"explorar":0.5,"descansar":0.5}}`; preservar dados externos a esse subobjeto, validar chaves/tipos/valores finitos, manter cópia recuperável e reset apenas da preferência.

### Fixtures de teste sintético propostas

- **Aprendizagem:** iniciar todos os pesos em 0.5, quatro escolhas explícitas distintas de brincar (IDs b1–b4). Esperar peso brincar 0.841796875 e demais 0.5, tolerância 1e-6. Repetir b4 não altera estado; evento inválido ou categoria desconhecida não altera nada.
- **Retenção/ausência:** serializar após b4, simular fechamento por 30 dias, restaurar; esperar pesos idênticos e nenhuma mensagem de cobrança. Nenhuma atualização por frame ou por relógio.
- **Adaptação:** após b4, oito escolhas válidas de explorar com IDs novos. Brincar decai para aproximadamente 0.6471, explorar cresce para 0.94994354; explorar supera brincar, sem tornar descanso inelegível. Comparar com baseline neutro no mesmo snapshot e seed.
- **Esquecimento gradual/reset:** após b4, 30 escolhas válidas de outra categoria deixam brincar a aproximadamente 0.51449 (distância da neutralidade inferior a 0.02); reset explícito devolve todos os pesos a 0.5, preservando demais campos de save. Não confundir esquecimento por experiências novas com punição por ausência.
- **Persistência:** roundtrip versão 1 reproduz todos os pesos com tolerância 1e-6; rejeitar NaN, infinito, tipos inválidos e versão desconhecida sem destruir arquivo original; testar campo ausente com default neutro, e recuperação após gravação interrompida. Nenhuma chave de identidade, evento bruto ou telemetria.
- **Segurança/variedade:** 100 decisões com três ações elegíveis e seeds fixas; repetir trace com mesma seed gera resultado idêntico. Em cenário com objeto removido, rota bloqueada, pausa e interrupção, zero execução inválida; caso sem elegíveis, estado neutro. Convite explícito continua disponível independentemente dos pesos. Incluir sessão com somente uma ação elegível, sem penalizar repetição inevitável.

### Métricas e critérios de revisão

| Métrica | Método e critério inicial |
|---|---|
| Elegibilidade e determinismo | Contagem de ações inválidas = 0; igualdade de trace para mesma seed e fixture. |
| Diversidade | Número de categorias distintas, entropia normalizada e maior sequência de repetição em 100 decisões; registrar distribuição e comparar com baseline. Em fixture simétrica com pelo menos três alternativas, meta proposta de três categorias observadas e nenhuma sequência superior a três sem causa de elegibilidade; calibrar sem forçar variedade artificial. |
| Adaptação | Diferença de peso e ordenação após oito escolhas explícitas; cruzamento esperado na fixture. Reportar decisões até cruzamento; sem inferir afeto real. |
| Esquecimento | Distância absoluta até 0.5 após 30 escolhas alternativas inferior a 0.02 na fixture; reset exato; inatividade isolada provoca mudança zero. |
| Persistência | Erro numérico máximo 1e-6 no roundtrip; zero perda de outros campos; zero aceitação de entrada não permitida. |
| Execução | Contar cancelamentos seguros e ações simultâneas; máximo uma ação ativa por ator, zero transição insegura. |
| Desempenho | Medir p50/p95/p99 de tempo de decisão, frame time e memória no mesmo cenário com e sem adaptação; registrar hardware/renderizador e número de atores. Limites físicos dependem de baseline aprovado; nenhuma medição efetuada nesta auditoria. |

O próximo executor deverá materializar fixtures em testes headless, registrar comandos e resultados reais, confrontar os valores calculados e revisar interfaces antes de integração. Nada deste complemento libera #7 ou marco M2–M10; permanece sujeito à revisão independente do Head Coach.
