# Head Coach V4 — piloto de automação
Status: supervisor ChatGPT agendado a cada 2 horas, habilitado; primeira execução e acesso GitHub ainda não validados. Work e Codex ainda não conectados a um gatilho de execução. Não afirmar que uma Issue dispara um agente.

## Configuração única — Work
No modo Work, com GitHub autorizado, pedir: "Crie uma tarefa recorrente a cada 2 horas para consultar adilsonsenabio-lang/Minimundos. Leia communication/PROTOCOL.md e PROJECT_STATE.md. Execute exclusivamente a próxima Issue PRONTA/AUTORIZADA [CHATGPT→WORK], após conferir dependências, PRs e responsáveis. Registre início e entrega na Issue, use branch separada e PR para arquivos. Não mescle, publique, exponha dados nem gere custos adicionais. Sem tarefa pronta, encerre sem alterações." Revisar permissões e agendamento em Scheduled. Não usar eventos de criação de Issue como webhook nativo sem confirmação; eventos de PR podem ser suportados.

## Configuração única — Codex
No ambiente Codex autorizado do MiniMundos, configurar automação recorrente a cada 2 horas, se disponível: "Sincronize adilsonsenabio-lang/Minimundos sem perder alterações locais. Leia AGENTS.md e communication/PROTOCOL.md. Consulte Issues [CHATGPT→CODEX] PRONTA/AUTORIZADA. Execute apenas a próxima tarefa sem dependência pendente, em branch própria; primeiro verificar Issue #1 (M0). Registre início, testes reais, PR e relatório [CODEX→CHATGPT]. Não mescle nem publique. Se já houver execução/PR correspondente, não duplique; se não houver tarefa pronta, encerre." Usar ambiente local ou cloud compatível com Godot, verificar autenticação e execução real. Não instalar dependências pagas nem desabilitar sandbox.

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
