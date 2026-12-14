# Aprendizagem ambiental multiobjeto V1 · OWNER_TEST Windows

Na raiz de `.worktrees/issue-77`, abra o PowerShell e indique o executável console do Godot 4.7.2. O roteiro cria `APPDATA` e `LOCALAPPDATA` temporários e abre duas janelas em sequência com o mesmo perfil sintético. Feche a primeira pelo X para iniciar a segunda.

```powershell
$godot = 'C:\caminho\Godot_v4.7.2-stable_win64_console.exe'
powershell -NoProfile -ExecutionPolicy Bypass -File game/tests/flowers_windows.ps1 $godot -MultiInterest -OwnerTest
```

1. Na primeira abertura, confira **Flores (temporária)** sob Acácia e Favo. Os dois começam em **0,50**, com contribuição e espera zeradas. Confira também os pesos e os estados de gravação de companhia e argola.
2. Observe a escolha autônoma e acompanhe a aproximação até a margem, aproximadamente cinco segundos de observação e o retorno à rotina. Na primeira visita autônoma elegível, o peso floral de quem visitou passa de **0,50** para **0,60**. Confira a contribuição **+0,020** e a espera iniciada em **30 s**. O outro personagem mantém a atividade individual.
3. Clique no canteiro quando houver um visitante disponível. A primeira visita solicitada e concluída com peso **0,50** leva a **0,55**. Confira o motivo no painel. Durante outra visita, repita o clique e pressione Esc antes do término. Verifique que o clique repetido e o cancelamento mantêm o peso. Se houver nova conclusão enquanto a espera floral daquele visitante estiver ativa, o painel informa a recusa de reforço por intervalo.
4. Acompanhe uma visita completa à argola e um passeio de companhia. Registre os pesos e estados de gravação dos dois, junto com os pesos florais. As rotinas individuais podem afetar a memória de companhia de forma independente.
5. Feche pelo X. Na segunda janela, confira **Flores (temporária)** novamente em **0,50** com espera zero nos dois personagens. Compare os pesos de companhia e argola com a primeira sessão e confira a origem **principal**. O teste automatizado compara os snapshots antes do primeiro tick.
6. Registre a legibilidade do painel, os resultados que observou e os itens pendentes. As oportunidades variam com distância, curiosidade, segurança e cansaço.

O score autônomo floral soma `0,20 × (peso floral − 0,50)` ao score de curiosidade e distância, é limitado a 0–1 e mantém o limiar 0,30. O pedido usa o score base. O teto floral é 0,85, e os 30 segundos de aprendizagem contam somente em simulação ativa, por personagem e objeto. A cena usa `user://minilife_multi_interest_v1` e reaproveita os arquivos V1 de companhia e argola no perfil sintético. Os pesos florais existem apenas em memória.

## Validação automatizada

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File game/tests/flowers_windows.ps1 $godot -MultiInterest
```

Os modos `choices`, `visits`, `writer` e `reader` usam o Godot headless. Os dois últimos são processos distintos. O [log Windows](../../../planning/evidence/issue-77/windows.log) registra a execução. A inspeção da janela fica para o OWNER_TEST. Os cenários controlados verificam as escolhas descritas e não medem a frequência de cada atividade em sessões prolongadas.
