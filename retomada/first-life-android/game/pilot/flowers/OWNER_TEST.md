# Canteiro de flores V1 · OWNER_TEST Windows

Abra o PowerShell na raiz da worktree `.worktrees/issue-75`. Use o executável *console* do Godot 4.7.2. Cada chamada cria um perfil temporário com `APPDATA` e `LOCALAPPDATA` sintéticos. O modo visual abre duas janelas em sequência, com o mesmo perfil entre elas. Fechar a primeira pelo X abre a segunda.

```powershell
$godot = 'C:\caminho\Godot_v4.7.2-stable_win64_console.exe'
powershell -NoProfile -ExecutionPolicy Bypass -File game/tests/flowers_windows.ps1 $godot -OwnerTest
```

1. Confira o canteiro baixo com três flores coloridas, separado da argola e acessível pela clareira. Use os controles de câmera existentes para aproximar e orbitar.
2. Observe a dupla por cerca de 90 segundos. Quando um deles escolher flores, acompanhe a caminhada até a margem, a pausa voltada para o canteiro e a volta à rotina. Registre quem tomou a iniciativa, o objeto e o que o outro personagem fez. As oportunidades variam conforme a posição, o descanso e a curiosidade.
3. Clique no canteiro quando houver um personagem disponível por perto. Confira **pedido do jogador**. Clique novamente durante a visita e logo após seu término para conferir **pedido indisponível** e **intervalo ativo**. Em outra visita, pressione Esc durante a aproximação ou a observação e confira **cancelada pelo jogador**.
4. Clique na argola e em um personagem quando estiverem livres. Confira o deslocamento da argola e as reações do convite de companhia. Observe que os pesos exibidos podem mudar por essas atividades e pela rotina aprovada, enquanto uma visita às flores por si só mantém os pesos.
5. Após uma argola e um passeio social concluídos, anote os pesos e feche a janela pelo X. Confira **principal** para as duas memórias e compare os pesos na segunda abertura. Registre separadamente os passos que observar e os que ficarem pendentes.

## Parâmetros do piloto

O canteiro está em `(-2,6; 0; 1,0)` no sistema de coordenadas da cena e tem 1,30 m de diâmetro de colisão. A rota direta termina na margem, com uma folga de 0,30 m além do raio do personagem. O alcance é de 4 m. O controlador prevê a fadiga do trajeto, consulta a colisão e reutiliza o prazo de deslocamento de 8 s. A observação em `idle` dura 5 s. A espera após uma visita é de 8 s para o canteiro e de 20 s para o mesmo visitante, compartilhada com a argola. Uma busca sem rota ou visitante elegível espera 2 s. O outro personagem continua sua atividade individual.

As flores competem por curiosidade menos distância dividida por duas vezes o alcance. A argola mantém seus termos de memória e de personalidade. Em empate de pontuação entre objetos, o piloto usa sorteio pseudoaleatório com semente fixa para reprodução. Pedidos de flores usam a ordenação base mesmo abaixo do limiar autônomo de 0,30. O painel mostra objeto, personagem, motivo, score e fase ou resultado.

## Validação automatizada

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File game/tests/flowers_windows.ps1 $godot
```

O Windows headless passou em `choices`, `visits`, `writer` e `reader`. As quatro visitas focais duraram entre 5,80 s e 6,82 s, com cerca de 5 s de observação. Os dois processos de persistência confirmaram os pesos, saldos de espera e esquema V1. Os logs completos do comando ficam no diretório temporário exibido pelo roteiro. O [registro de execução](../../../planning/evidence/issue-75/windows.log) inclui o aviso do repositório de certificados raiz do Windows, que ocorreu com saída 0. A validação visual da janela, da legibilidade e da composição cabe ao proprietário. A amostra controlada confirma os caminhos testados e pode ter frequências diferentes em uso livre.
