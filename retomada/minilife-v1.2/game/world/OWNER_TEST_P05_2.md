# P05.2 · Roteiro para o Pingo

Abra a ilha do First Life pelo roteiro de perfil sintético no Windows, com Godot 4.7.2. O roteiro cria uma pasta nova em `TEMP`, mostra os caminhos dos logs e abre a ilha duas vezes.

```powershell
$godot = 'C:\caminho\Godot_v4.7.2-stable_win64_console.exe'
& .\game\tests\first_life_windows.ps1 -Godot $godot -OwnerTest
```

## O que observar

1. Espere Acácia ou Favo descansar. Clique no personagem e procure a **lua** perto dele. O personagem pode continuar descansando.
2. Clique em um personagem ou objeto durante uma brincadeira. Procure a **bolinha em movimento**. A atividade em andamento deve continuar.
3. Depois de uma visita às Flores, tente o canteiro de novo. A **ampulheta** indica que aquela oportunidade precisa de um tempo. Também pode aparecer quando a preferência ou o trajeto não permite uma atividade naquele momento. Outra tentativa pode ser feita depois.
4. Clique em Acácia, Favo ou Flores em momentos diferentes. O **visto** acompanha o alvo atingido quando um pedido é aceito. Em Companhia, observe qual personagem recebeu o clique e quando a aproximação começa. Experimente dizer o que cada sinal parece significar antes de ler a frase da tela.
5. Se Acácia e Favo estiverem sobrepostos, gire a ilha com o botão direito. Faça o mesmo quando um personagem estiver à frente de um objeto. Repare se o sinal acompanha o alvo que foi atingido.
6. Em Argola ou Flores, experimente **Esc** durante a atividade. Observe a interrupção e a rotina retomada. Feche a janela normalmente. Na segunda abertura, os personagens voltam a decidir com as memórias do mesmo perfil sintético de teste.

Registre, por exemplo, `alvo atingido, sinal, o que entendi, o que o personagem fez`. Uma recusa coerente, uma aceitação e uma conclusão têm significados diferentes. A leitura dos sinais com o Pingo ainda precisa ser observada. A janela Companhia Q09 permanece **BLOCKED**.

## Instrumentação automatizada

O modo `protocol` repete as 60 tentativas da P05.1 pela entrada e pelo raycast da cena. `early` e `late` têm 30 tentativas cada e mudam o momento e a ordem dos cliques. `windows` amostra as decisões da MiniLife sem clicar. `capture` usa posições e estados sintéticos para produzir as quatro capturas renderizadas. Cada modo deve usar uma pasta de perfil recém-criada.

```powershell
$perfil = Join-Path $env:TEMP ('MiniMundos-FirstLife-P0-' + [guid]::NewGuid().ToString('N'))
$anterior = @($env:APPDATA, $env:LOCALAPPDATA, $env:MINIMUNDOS_FIRST_LIFE_TEST_ROOT)
try {
    $env:MINIMUNDOS_FIRST_LIFE_TEST_ROOT = $perfil
    $env:APPDATA = Join-Path $perfil 'roaming'
    $env:LOCALAPPDATA = Join-Path $perfil 'local'
    New-Item -ItemType Directory -Path $env:APPDATA,$env:LOCALAPPDATA | Out-Null
    & $godot --headless --path game --fixed-fps 60 --script res://tests/p05_receptivity.gd -- protocol
} finally {
    $env:APPDATA, $env:LOCALAPPDATA, $env:MINIMUNDOS_FIRST_LIFE_TEST_ROOT = $anterior
}
```

Troque `protocol` pelo modo desejado em cada execução. Para `capture`, use uma janela de 960×540 e retire `--headless`. O JSONL e os PNGs ficam no perfil impresso ou na variável `$perfil`.
