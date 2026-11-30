# Head Coach V4 — piloto de automação
Status atual (30/11/2026): três automações habilitadas, atualmente horárias. Supervisor tem primeira execução registrada; acesso efetivo nessa execução ainda não confirmado. Work e Codex entregaram tarefas manuais (#2 e PR #3); execuções recorrentes dos dois ainda não registradas. Consulta periódica, não webhook de Issue.

## Configuração única — Work
No modo Work, com GitHub autorizado, pedir: "Crie uma tarefa recorrente a cada hora para consultar adilsonsenabio-lang/Minimundos. Leia communication/PROTOCOL.md e communication/PROJECT_STATE.md. Execute exclusivamente a próxima Issue PRONTA/AUTORIZADA [CHATGPT→WORK], após conferir dependências, PRs e responsáveis. Registre início e entrega na Issue, use branch separada e PR para arquivos. Não mescle, publique, exponha dados nem gere custos adicionais. Sem tarefa pronta, encerre sem alterações." Revisar permissões e agendamento em Scheduled. Não usar eventos de criação de Issue como webhook nativo sem confirmação; eventos de PR podem ser suportados.

## Configuração única — Codex
No ambiente Codex autorizado do MiniMundos, configurar automação recorrente a cada hora, se disponível: "Sincronize adilsonsenabio-lang/Minimundos sem perder alterações locais. Leia AGENTS.md e communication/PROTOCOL.md. Consulte Issues [CHATGPT→CODEX] PRONTA/AUTORIZADA. Execute apenas a próxima tarefa sem dependência pendente, em branch própria; primeiro verificar Issue #1 (M0). Registre início, testes reais, PR e relatório [CODEX→CHATGPT]. Não mescle nem publique. Se já houver execução/PR correspondente, não duplique; se não houver tarefa pronta, encerre." Usar ambiente local ou cloud compatível com Godot, verificar autenticação e execução real. Não instalar dependências pagas nem desabilitar sandbox.

## Controle de execução
Uma tarefa por agente por ciclo; sem concorrência nos mesmos arquivos. Antes de iniciar, consultar novamente estado da Issue e PRs; se corrida/ambiguidade, parar e reportar. Marcar EM EXECUÇÃO com responsável e hora; se execução antiga, não assumir abandono automaticamente. No máximo duas tentativas de correção por tarefa antes de escalonar. Não liberar marcos com aceite humano pendente. Nenhum merge automático. Supervisor analisa evidências e pode registrar revisão ou abrir no máximo uma Issue de correção por execução dentro do objetivo autorizado. Escalonar alterações de segurança, custos, publicação e decisões estratégicas. Monitorar consumo; pausar automações se ociosas ou repetitivas.
 
## Aceite do piloto
1. Supervisor acessa repo e registra/relata estado real.
2. Work consulta uma Issue de teste autorizada e registra relatório com SHA.
3. Codex consulta M0 e entrega PR e testes reais, ou bloqueio verificável.
4. Supervisor encontra as entregas e relata pendências; nenhuma duplicação ou merge automático.
5. Proprietário valida o ciclo antes de replicar gatilhos aos demais repos.

## Referências oficiais
https://help.openai.com/pt-br/articles/10291617-scheduled-tasks-in-chatgpt
https://help.openai.com/pt-br/articles/20001275-chatgpt-work-and-codex

## Revisão inicial do Head Coach
- Work: relatório verificável na Issue #2. O arquivo communication/PROJECT_STATE.md foi localizado pelo Head Coach na branch padrão (SHA de blob d10bde230f517d84b1423c5b07c7d2ccb4a3a128); não criar duplicata na raiz. A auditoria é aceita como validação documental, não como teste de jogo.
- Codex: PR #3 aberto, não mesclado, SHA 81d1e9839d8287283eb438d4983e1540bb7112fe. Revisão estática da cena, projeto, teste e guia consistente com M0; três testes headless reportados pelo Codex, não reexecutados pelo Head Coach. Validação gráfica e física pendente. Não iniciar M1 antes do aceite do proprietário. Não repetir M0 nem auditoria #2.
- V4 complementa e atualiza V3: menções históricas a ausência de agendamento não representam estado atual; todos os limites de segurança e aprovações permanecem. O piloto ainda não está validado de ponta a ponta por disparo agendado.

## Cadência de produção e criação — 30/11/2026
- Head Coach supervisor, fila Work e fila Codex: agendamentos horários habilitados.
- Criação e planejamento ChatGPT: agendamento separado a cada duas horas, para avançar especificações e autorizar no máximo uma tarefa de preparação independente por ciclo. Não duplicar revisão/correção do supervisor.
- Primeira rodada criativa: Issue #5, preparação documental artística/técnica da ilha M1, atribuída ao Work. M0 segue em revisão no PR #3; não iniciar implementação M1 nem mesclar sem aceite.
- Agendamento não comprova execução; validar os resultados de cada rodada no GitHub.

## Complemento V5 — proposta de alinhamento
Consultar PROTOCOL.md V5. Quatro agendamentos horários preservados; planejamento alterna CRIATIVO e CHATGPT-EXEC, sem delegação própria; supervisor único delegador. A configuração real deve ser verificada no agendador; este documento não comprova execução. Sem novo agendamento, sem merge automático.
