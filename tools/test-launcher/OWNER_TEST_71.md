# OWNER_TEST Windows da #71

Use a worktree da #71, com os commits aprovados #59 e #70 disponíveis no Git local, Git no PATH, .NET Framework e Godot 4.7.2 para Windows. Abra um PowerShell nesta pasta. A opção interativa prepara clones descartáveis e abre o Launcher apontado para esses clones. O atalho comum abre a instalação de uso habitual e deve ficar fechado durante este teste.

```powershell
$godot = 'C:\Pasta do Godot\Godot_v4.7.2-stable_win64.exe'
.\Testar-Migracao71.ps1
.\Testar-Sessoes71.ps1 -Godot $godot -Interativo
```

1. Aguarde os testes automáticos. O script cria APPDATA e LOCALAPPDATA sob uma pasta temporária exclusiva, prepara uma #59 fictícia, copia a memória social e compara a restauração integral antes do primeiro tick. Duas visitas efetivas devem produzir reforços, confirmados na sessão seguinte. As janelas automáticas fecham sozinhas.
2. Na interface que permanece aberta, selecione **MiniMundos → Memória social e ambiental (PR #70)**. Confira o SHA `913e07f72ea1f5411089ab39a8c581ff0110d58d`. Use **Atualizar e jogar**, confira as origens social e ambiental no painel, anote uma geração e feche pelo X. Os valores evoluem durante a sessão.
3. Abra **Abrir como companhia**. Confira a janela compacta sobre outra janela, as origens principais e a continuidade dos contadores. Feche e reabra normalmente. O comando inclui o limite de 30 FPS. A automação mede o tamanho cliente e a flag topmost pelo Windows.
4. Escolha **Memória da dupla (PR #59)** diretamente no seletor. Confira o SHA `64882b5e2a03587081c7a8dabd6dd0518912b2f2` e a cena social antiga. Alterne para #70 em modo normal e use **Voltar à última versão** para reabrir #59. M0 permanece em **Jogar aprovada** e o sandbox #24 no seletor de jogo. O histórico existente de #50 resolve a cena social dessa versão.
5. Registre o SHA, os modos observados e o resultado. Use **Salvar localmente** para o relatório. O log sintético fica na pasta indicada pela suíte. As fixtures são mantidas para inspeção local.

A janela automática usa clones locais dos commits fixos. A validação de ponta Git e de catálogo divergentes roda na suíte do Launcher. O teste “denied” simula falha real de acesso com um handle exclusivo do Windows. O staging interrompido é reproduzido pelo estado de disco. O teste não mede FPS sustentado, queda de energia física ou usabilidade prolongada.
