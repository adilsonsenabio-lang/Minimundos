# MiniLife Hybrid AI · primeira etapa

Demonstração independente sobre a base revisada do PR #24. Abra a cena `res://hybrid/demo.tscn` no Godot 4.7.2 e use F6, ou execute:

```sh
godot --path prototype/minilife_ai res://hybrid/demo.tscn
godot --headless --path prototype/minilife_ai --script res://hybrid/hybrid_test.gd
```

A simulação começa no modo **Nativa**, sem consulta. **Local simulado** e **Online simulado** usam fixtures determinísticas. Solicite uma reflexão para ver a validação, a origem, a latência simulada e o orçamento simulado. O botão de Flores é um convite nativo que testa aprendizagem. **Guardar prévia validada** grava somente o arquivo de reflexão `user://hybrid_reflection.json` com recuperação por cópia temporária ou backup. Antes de guardar, a demo reconfere a validade e a elegibilidade no contexto atual. Se falhar, mantém a última prévia guardada. A leitura é apenas informativa após reabrir. **Apagar memória de reflexão** remove esse arquivo e as duas cópias; nenhum save do jardim é aberto pela demonstração.

## Contratos reaproveitados

- `garden_model.step` é o tick nativo. Ele entrega um `world_snapshot` ao `utility_scorer` e o `action_executor` decide a execução e o término. A interface só projeta a simulação e recolhe convites.
- `action_candidate` e `world_snapshot` fornecem catálogo e elegibilidade. A proposta é validada contra o conjunto capturado e o contexto atual, inclusive rota, pausa e necessidade alta de descanso.
- `experience_memory` e `preference_store` continuam mantendo a experiência e os pesos nativos. A prévia compara resultados de duas instâncias separadas de `utility_scorer` sobre o mesmo estado, limitando o aumento a 0,05 numa cópia do peso de categoria. Como `garden_model.step` não expõe um ponto de extensão para influência externa, a prévia nunca é aplicada ao executor, à memória ou aos pesos reais.
- `save_session` permanece responsável pelo save do jardim original. A persistência da prévia usa arquivo próprio e só ocorre mediante ação explícita na demo.

## Limites e próximos incrementos autorizáveis

O contrato plano aceita cinco campos exatos (schema 1, alvo e motivo conhecidos, aumento até 0,05 e validade de 1 a 120 s), com até 512 bytes. O roteador admite uma consulta em voo, intervalo de 2 s, timeout de 4 s, descarte de respostas tardias, deduplicação de propostas ainda válidas e espera de 10 s após 429/5xx ou timeout online. Selecionar online simulado exige habilitação e autorização no controle da demo. Online falha para local simulado, depois nativo; a opção local vai direto ao nativo se falhar. O contador de três consultas online por dia é de simulação em memória da sessão, sem efeito financeiro ou garantia entre processos. Nenhuma chamada automática ocorre ao abrir.

Esta etapa implementa o núcleo e as fixtures. Não há adaptador HTTP habilitado, serviço ou modelo local autorizado disponível neste ambiente, nem execução de inferência nesta rodada. A futura ligação local deverá usar o endpoint loopback fixo e modelo previamente instalado, sem fallback cloud. A futura ligação online depende de gateway, política de dados e limite de custo formalmente aprovados. Ambas devem desabilitar redirecionamentos e limitar resposta, contexto e tokens. Nenhuma credencial, texto do jogador ou dado privado pertence ao contrato. O benchmark local reportado na Issue #32 registrou respostas bem formatadas e semanticamente divergentes. Qwen3 1.7B é hipótese experimental, sujeita a medição de memória, licença e latência concorrente com o Godot no hardware autorizado. A latência exibida nesta demo vem do relógio simulado. O teste headless imprime custo aproximado de validação local, sem alegar FPS ou latência de rede.

Referências de contratos futuros: [Godot HTTPRequest](https://docs.godotengine.org/en/stable/classes/class_httprequest.html), [Ollama Generate API](https://docs.ollama.com/api/generate), [Ollama Structured Outputs](https://docs.ollama.com/capabilities/structured-outputs), [OpenAI Responses API](https://platform.openai.com/docs/api-reference/responses).
