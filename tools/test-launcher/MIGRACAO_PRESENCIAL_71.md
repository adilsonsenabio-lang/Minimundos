# Migração presencial da memória social #59 para #70

**Uso futuro, uma vez, após revisão e autorização específica do proprietário, antes da primeira abertura real da #70.** O OWNER_TEST tem roteiro próprio e usa dados descartáveis.

1. Feche normalmente os Launchers, o Godot, o editor e qualquer jogo pertinente. Verifique no Gerenciador de Tarefas, inclusive sessões de outros usuários que tenham acesso ao perfil. Mantenha-os fechados até o término. Use o PowerShell do proprietário, na pasta de ferramentas revisada e no perfil Windows habitual.
2. Confirme localmente que LOCALAPPDATA corresponde à pasta de dados local do proprietário e que o histórico de uso identifica o Launcher #60 e a candidata #59 abaixo. O JSON social V1 não registra SHA de origem. Somente o proprietário pode confirmar a proveniência. Havendo dúvida, uso anterior real da #70 ou uma trava residual, interrompa para decisão presencial. Preserve os históricos separados.
3. A raiz é `%LOCALAPPDATA%\MiniMundos\TestLauncher`. A origem fixa é `saves\minimundos\64882b5e2a03587081c7a8dabd6dd0518912b2f2\Godot\app_userdata\MiniMundos\minilife_duo_v1\memory.json`. O destino é `saves\minimundos\913e07f72ea1f5411089ab39a8c581ff0110d58d\Godot\app_userdata\MiniMundos\minilife_ring_persistent_v1\memory.json`. A ferramenta não aceita caminhos alternativos. Faça primeiro a inspeção de leitura.

```powershell
.\Migrar-Social59Para70.ps1 -ConfirmarOrigem59EJogosFechados
```

4. Após a inspeção aprovada e a confirmação presencial, execute uma única vez.

```powershell
.\Migrar-Social59Para70.ps1 -Copiar -ConfirmarOrigem59EJogosFechados
```

5. A ferramenta reserva a trava do Launcher, a social da origem e as duas do destino. Ela valida novamente o snapshot, cria `backup-social-59-para-70\memory.json` e `SHA256.txt` na raiz do Launcher, verifica o backup, o staging exclusivo e o arquivo promovido. O recibo é local. Mantenha o backup e as memórias privados. O perfil #70 recebe apenas o principal social. Na primeira carga, ambos os pesos ambientais começam em 0,50 e podem mudar já na primeira visita.
6. Em caso de falha, mantenha os aplicativos fechados e preserve as pastas, o backup, qualquer staging e trava residual para revisão. A ferramenta recusa ocupação ou registros conflitantes e não substitui arquivos. Um backup parcial ou uma trava deixada por interrupção exige decisão humana. A durabilidade física depende do volume de armazenamento e as travas pressupõem processos cooperativos.
7. Para rollback, depois de fechar a #70, selecione **MiniMundos → Memória da dupla (PR #59)**. Ela reabre sua própria memória original. Mantenha o perfil #70 arquivado localmente para avaliação, sem transferir de volta o progresso. A recuperação a partir do backup após dano físico é uma operação distinta e requer decisão do proprietário.
