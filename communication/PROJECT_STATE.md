# Estado compartilhado
2026-11-29: repositório Minimundos criado pelo proprietário e documentação inicial registrada. V0.4 preservada no pacote local; ainda não importada ao GitHub. Não há jogo jogável nem deploy confirmado no repositório. Não houve auditoria nova nem teste físico. Próximo passo: importar protótipo e referência e acionar Codex para M0. Registrar Issue/PR, SHA, resultados e pendências.

## Atualização — importação parcial
O HTML e LEIA-ME da V0.4 foram importados em prototype/v04 e seus hashes Git conferidos com o ZIP original. Criado index.html na raiz para encaminhar ao protótipo no Pages. A imagem references/base.png ainda não foi transferida; deploy não verificado. Issue #1 ainda aguarda referência e autorização de execução. Nenhuma mudança no código original do editor nem teste físico nesta etapa.

## Atualização — First Life
Godot 4.x e roadmap técnico First Life aprovados. Issue #1 passa a M0 Fundação Godot, autorizada para execução quando Codex for acionado. V0.4 intacta; referência PNG ainda pendente, sem bloquear M0; Pages não validado. Nenhum código Godot ou teste novo produzido nesta atualização documental. M1–M10 aguardam aceite e autorização. Consultar ROADMAP.md, TASKS.md e Issue #1 como estado atual.

## Colaboração v2
Protocolo ampliado para ChatGPT, Work e Codex. Nenhuma tarefa de jogo foi executada por esta configuração. Autorizações já existentes permanecem válidas; novas tarefas Work exigem Issue própria autorizada. Sem gatilho automático configurado.

## Colaboração V3 — Head Coach
Mandato operacional registrado: ChatGPT coordena e delega tarefas; Work e Codex podem modificar código e demais arquivos dentro do escopo autorizado, com testes e PR. Autorizações estratégicas e aprovação de merge/publicação permanecem com o proprietário. Nenhuma tarefa funcional foi iniciada por esta atualização documental. Gatilho automático ainda não configurado; consultar Issues e protocolo V3 para o próximo trabalho.

## M0 — Fundação Godot em revisão

Issue #1. A branch `codex/issue-1` entrega o projeto 3D em `game/`, a auditoria do protótipo e as instruções de execução e validação. Importação, cena principal e smoke test headless passaram no Godot 4.7.2. Comparação gráfica, exportações e testes físicos seguem pendentes. V0.4 e entrada do Pages preservadas. Aguardar revisão e aceite do proprietário antes de autorizar M1. O PR e o relatório com SHA ficam vinculados na Issue #1.

## Estado vigente — aceite M0 e autorização M1 (30/11/2026)
Proprietário confirmou 7/7 testes desktop (importação, F5, renderização, iluminação/sombras, redimensionamento, 2 minutos de estabilidade e ausência de erros); captura mostrou Godot 4.7.2 com cena Foundation e zero erros/avisos. PR #3 mesclado no SHA 8c7372e948f4945fef9c3c011e421dbcd6cf9fec. M1 autorizada explicitamente; iniciar infraestrutura de ilha e câmera sem antecipar arte final. #4/#5 continuam preparações Work independentes; #6 auditoria MiniLife autorizada, #7 bloqueada até revisão e liberação. PNG, exportação, testes mobile e comparação de renderizadores pendentes. M2–M10 não autorizadas. Esta atualização prevalece sobre estados históricos.

## Issue #44 — laboratório da dupla em revisão

Branch codex/issue-44 sobre codex/issue-42. Cena F6 em game/pilot/lab/lab.tscn. Testes lab_smoke e pilot_smoke passaram no Windows com Godot 4.7.2 headless. Pausa simulada no desktop; validação física pendente. Instruções OWNER_TEST em game/pilot/lab/README.md.

## Issue #46 — Interação Social V1 em revisão

Cena independente em game/pilot/social/social.tscn. Roteiro F6 em game/pilot/social/README.md. social_smoke, lab_smoke e pilot_smoke passaram no Godot 4.7.2 headless no Windows. Toques e ciclo de pausa simulados no desktop. Android físico pendente.

## Issue #55 — memória individual da dupla

Cena F6 em `game/pilot/memory/memory.tscn` sobre a base #50. As 11 fixtures do contrato #56 passaram no Windows com Godot 4.7.2 headless. O escritor confirmou a geração 74 ao sair. Outro processo restaurou a sequência 72, os dois perfis e a espera de 21,233333 s, rejeitou a sequência anterior e avançou para 73. O roteiro humano está em [OWNER_TEST](../game/pilot/memory/OWNER_TEST.md). Aceite pelo proprietário pendente.
