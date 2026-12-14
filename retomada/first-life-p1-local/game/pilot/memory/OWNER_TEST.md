# OWNER_TEST Windows · Memória de Acácia e Favo

Abra o `game/project.godot` desta branch no Godot 4.7.2. Aguarde a importação dos modelos. Abra `res://pilot/memory/memory.tscn` e pressione **F6**. Use uma janela de jogo separada para testar o encerramento pelo **X**. Execute as duas sessões no mesmo perfil Windows.

| Passo | O que verificar |
|---|---|
| 1. Ler o painel | Na primeira sessão de um perfil novo, procure **novo** e peso **0,500** nos dois personagens. Em um perfil já utilizado, procure **principal** ou **recuperado**. Anote a sequência e os pesos. |
| 2. Observar a autonomia | Favo pode convidar enquanto Acácia precisa descansar. Observe o motivo e o resultado na linha da dupla. Confira que a recusa conta para ambos e mantém os pesos. |
| 3. Tocar e acompanhar | Clique em um personagem quando ambos estiverem próximos e disponíveis. A nota confirma a seleção. Acompanhe o aceite, a aproximação, o passeio e a companhia até a conclusão. Um toque durante o passeio deve produzir apenas o sinal visual. Um caminho interrompido deve devolver ambos às escolhas individuais. |
| 4. Conferir a aprendizagem | Com peso inicial neutro e espera zerada, um passeio iniciado pelo jogador leva ambos a **0,550**. Por iniciativa autônoma, quem convida chega a **0,600** e o parceiro a **0,550**. Compare motivo, novidade, contadores e espera. A próxima conclusão durante a espera pode aumentar o contador. |
| 5. Fechar e reabrir | Anote pesos, contadores, sequência e geração confirmada após **salvo**. Feche a janela pelo **X**, reabra com **F6** e confira **principal**. A sequência e os pesos devem corresponder ao último evento concluído. O saldo da espera só diminui durante a simulação. O painel atualiza a cada 0,2 s e a dupla retoma a atividade ao abrir. A fixture P01 compara o instante exato anterior ao primeiro tick. |
| 6. Ver a preferência decidir | Execute o roteiro automatizado abaixo. Nas duas linhas **L06**, Acácia tem companhia **0,70**. Com peso **0,50**, o painel de teste registra **livre**. Com peso **0,75**, registra **convite**. A fixture usa a seleção real da cena e mantém distância, disponibilidade e intervalo controlados. |
| 7. Conferir interação e estabilidade | Orbite com o botão direito e desloque a câmera com o botão do meio. Alterne para outro aplicativo e volte. Observe que a dupla segue ativa com a árvore em execução. O laboratório funciona localmente. |

Registre cada passo observado, o resultado e qualquer pendência. Uma recusa ou um cancelamento durante o teste são resultados válidos do comportamento social. Para conferir um percurso completo de cada iniciador sem esperar pelas condições da sessão, use as três linhas **L02** do roteiro.

## Reproduzir as 11 fixtures

Na raiz desta worktree, em PowerShell, substitua o caminho do executável pelo do Godot Console instalado.

```powershell
& '.\game\tests\memory_windows.cmd' 'C:\caminho\Godot_v4.7.2-stable_win64_console.exe'
$LASTEXITCODE
```

O roteiro cria um perfil temporário e exibe o diretório dos logs. O teste de persistência encerra um processo escritor, altera a data do arquivo em dois anos e abre outro processo leitor. Compara o snapshot completo, a decisão inicial, a próxima sequência e a rejeição da sequência anterior. Um terceiro processo tenta escrever enquanto o primeiro detém a trava. O resultado esperado é `L01-L06 / P01-P04 / R01 PASS` com saída 0.

## Estados de gravação e recuperação

O laboratório usa `user://minilife_duo_v1/memory.json`. **Pendente** indica um snapshot na fila. **Salvo** acompanha a geração confirmada por releitura. O fechamento normal também grava o saldo da espera. A decisão de desempate alterna a prioridade após cada iniciativa autônoma, começando por Acácia em uma sessão nova.

A versão 1 mantém um principal, um temporário `.pending` e um backup `.bak`. Na falta de um principal válido, a carga escolhe a cópia válida de maior geração, com prioridade ao temporário em caso de empate. A próxima gravação preserva a geração recuperada. Arquivos inválidos são guardados com sufixo `.rejected` antes de reutilizar seu nome. Se todas as cópias forem inválidas, ou se alguma estiver protegida, o painel indica **protegido** e a sessão fica temporária. A recuperação cobre interrupções lógicas entre gravações e renomeações. A durabilidade física em queda de energia depende do sistema de arquivos.

**Somente leitura (trava/acesso)** também pode indicar outra instância aberta. Feche as instâncias normalmente e tente abrir novamente. Se houve encerramento forçado, um adulto pode abrir a pasta de dados pelo menu do projeto no Godot, confirmar que todos os processos desse laboratório terminaram e remover **apenas o diretório vazio** `minilife_duo_v1/writer.lock`. Na dúvida sobre um escritor ativo, mantenha a trava. O laboratório nunca rompe uma trava abandonada automaticamente. O perfil usado pelo Launcher pode variar com o SHA.
