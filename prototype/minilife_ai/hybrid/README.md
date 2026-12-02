# MiniLife Hybrid AI

Demonstração independente sobre a base revisada do PR #24. Abra a cena `res://hybrid/demo.tscn` no Godot 4.7.2 e use F6, ou execute:

```sh
godot --path prototype/minilife_ai res://hybrid/demo.tscn
godot --headless --path prototype/minilife_ai --script res://hybrid/hybrid_test.gd
```

A simulação começa no modo **Nativa**, sem consulta. **Local simulado** e **Online simulado** usam fixtures determinísticas. Solicite uma reflexão para ver a validação, a origem, a latência simulada e o orçamento simulado. O botão de Flores é um convite nativo que testa aprendizagem. **Guardar prévia validada** grava somente o arquivo de reflexão `user://hybrid_reflection.json` com recuperação por cópia temporária ou backup. Antes de guardar, a demo reconfere a validade e a elegibilidade no contexto atual. Se falhar, mantém a última prévia guardada. A leitura é apenas informativa após reabrir. **Apagar memória de reflexão** remove esse arquivo e as duas cópias; nenhum save do jardim é aberto pela demonstração.

## Ollama local

Escolha **Ollama local · qwen3:1.7b** e clique em **Solicitar reflexão de teste**. A seleção por si só não consulta o serviço. O endereço é fixo em `127.0.0.1:11434`. Cada tentativa exige que a instância existente declare `cloud.disabled: true` em `GET /api/status` (rota observada no Ollama 0.40.19) e liste o modelo local em `GET /api/tags`. A instância deve estar restrita a loopback e pré-configurada em modo somente local pelo responsável, conforme a documentação do Ollama. A demo recusa status desconhecido, modelo ausente ou remoto e redirecionamentos. O único modelo selecionável nesta demo é `qwen3:1.7b`. Serviços online reais permanecem desabilitados. [Modo local do Ollama](https://docs.ollama.com/faq#how-do-i-disable-ollamas-cloud-features)

O `POST /api/generate` usa resposta única, `think=false`, temperatura 0, contexto de 2048 tokens, até 128 tokens gerados e retenção solicitada de 2 minutos. Os limites são 4096 bytes para a requisição, 32 KiB por corpo HTTP e 512 bytes para a proposta. O JSON Schema exige os cinco campos de `Routine` e restringe o alvo aos IDs elegíveis da captura. O prompt contém categorias, necessidades nativas, pesos e idade agregada das últimas conclusões por alvo elegível. A idade conta conclusões intermediárias. Sem registro recente, a proposta de variedade pode ser válida. Preferência exige peso acima do neutro. O roteador também confere término da geração, formato e significado, e reavalia prazo e fatos no clique para guardar. [Ollama Generate](https://docs.ollama.com/api/generate), [Structured Outputs](https://docs.ollama.com/capabilities/structured-outputs)

Uma consulta por vez abrange toda a sequência HTTP, com prazo de 15 s medido por relógio monotônico. O construtor do provedor permite ajustar o prazo entre 1 e 30 s para testes e integração. O intervalo mínimo é de 2 s. Depois de timeout ou falha de transporte, protocolo ou disponibilidade, a próxima tentativa real aguarda 10 s. A demo exibe latência real da última tentativa, fonte e motivo de fallback. Cancelamento libera a consulta e descarta respostas antigas. A simulação nativa continua avançando durante a espera. [Godot HTTPRequest](https://docs.godotengine.org/en/stable/classes/class_httprequest.html)

## Contratos reaproveitados

- `garden_model.step` é o tick nativo. Ele entrega um `world_snapshot` ao `utility_scorer` e o `action_executor` decide a execução e o término. A interface só projeta a simulação e recolhe convites.
- `action_candidate` e `world_snapshot` fornecem catálogo e elegibilidade. A proposta é validada contra o conjunto capturado e o contexto atual, inclusive rota, pausa e necessidade alta de descanso.
- `experience_memory` e `preference_store` continuam mantendo a experiência e os pesos nativos. A prévia compara resultados de duas instâncias separadas de `utility_scorer` sobre o mesmo estado, limitando o aumento a 0,05 numa cópia do peso de categoria. Como `garden_model.step` não expõe um ponto de extensão para influência externa, a prévia nunca é aplicada ao executor, à memória ou aos pesos reais.
- `save_session` permanece responsável pelo save do jardim original. A persistência da prévia usa arquivo próprio e só ocorre mediante ação explícita na demo.

## Provedores simulados

O contrato plano aceita cinco campos exatos (schema 1, alvo e motivo conhecidos, aumento até 0,05 e validade de 1 a 120 s), com até 512 bytes. O roteador admite uma consulta em voo, intervalo de 2 s, timeout de 4 s, descarte de respostas tardias, deduplicação de propostas ainda válidas e espera de 10 s após 429/5xx ou timeout online. Selecionar online simulado exige habilitação e autorização no controle da demo. Online falha para local simulado, depois nativo; a opção local vai direto ao nativo se falhar. O contador de três consultas online por dia é de simulação em memória da sessão, sem efeito financeiro ou garantia entre processos. Nenhuma chamada automática ocorre ao abrir.

O benchmark da Issue #32 encontrou respostas estruturadas com escolhas incompatíveis com o cenário. A saída do Qwen3 continua experimental e serve apenas para prévia. Integração online futura depende de gateway, política de dados e limite de custo aprovados.

## Testes no Windows

Na branch do PR, execute a partir da raiz do worktree. Use o executável de console do Godot 4.7.2 e redirecione os dados de teste para uma pasta temporária da sessão.

```powershell
git rev-parse HEAD
$godot = 'C:/caminho/Godot_v4.7.2-stable_win64_console.exe'
$env:APPDATA = Join-Path $env:TEMP "minimundos-hybrid-teste-$PID"
& $godot --headless --path prototype/minilife_ai --import
& $godot --headless --path prototype/minilife_ai --script res://hybrid/hybrid_test.gd
& $godot --headless --max-fps 60 --path prototype/minilife_ai --script res://hybrid/ollama_test.gd
& $godot --headless --path prototype/minilife_ai res://hybrid/demo.tscn --quit-after 30
```

A suíte Ollama usa um stub HTTP em porta efêmera de loopback e um save sintético de controle. Para reproduzir o fallback na instância instalada com a nuvem habilitada, reexecute o teste Ollama com `-- --verify-local-fallback` no fim da linha.

Para medir inferência quando o serviço existente indicar `cloud.disabled: true`, consulte `/api/ps` no loopback primeiro. Só classifique a primeira amostra como fria se o modelo estiver descarregado. Execute com janela para medir a demo renderizada. O roteiro registra FPS e frame time médio e máximo sem consulta e durante cada uma das duas tentativas. Registra também a latência, a proposta validada ou o fallback e a evolução do movimento e das ações nativas. O intervalo preserva o modelo em memória para a segunda tentativa. Para observar a cena manualmente, abra `res://hybrid/demo.tscn` e use os controles descritos acima.

```powershell
curl.exe --noproxy '*' http://127.0.0.1:11434/api/status
curl.exe --noproxy '*' http://127.0.0.1:11434/api/ps
& $godot --max-fps 60 --path prototype/minilife_ai --script res://hybrid/ollama_test.gd -- --real
```

Em outra janela, capture GPU antes e durante o teste, por exemplo com `nvidia-smi --query-gpu=timestamp,utilization.gpu,memory.used,temperature.gpu --format=csv -lms 250` quando disponível. Compare as métricas da mesma cena, resolução e limite de FPS. Amostras headless medem o laço de execução, e os valores de renderização se aplicam somente à demo híbrida.
