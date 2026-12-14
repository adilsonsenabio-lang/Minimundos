# OWNER_TEST — First Life P0

No checkout local, use PowerShell e o executável **console** do Godot 4.7.2 estável. Cada execução cria novos perfis em `TEMP`, e a primeira e segunda aberturas do OWNER_TEST compartilham só o seu perfil sintético. O script exibe os caminhos dos logs.

```powershell
$godot = 'C:\caminho\Godot_v4.7.2-stable_win64_console.exe'
& .\game\tests\first_life_windows.ps1 -Godot $godot
& .\game\tests\first_life_windows.ps1 -Godot $godot -Capture
& .\game\tests\first_life_windows.ps1 -Godot $godot -OwnerTest
```

## Primeira abertura

1. Aguarde Acácia e Favo explorarem, descansarem e retomarem a rotina por iniciativa própria. Observe o contorno do lago, da poça e dos objetos. Os dois devem manter espaço físico ao se cruzarem.
2. Use o botão direito para orbitar, o botão do meio para deslocar, a roda para zoom e **Recentralizar** ou **R** para restaurar a vista. Arraste e pinça continuam reservados à câmera em uma tela de toque.
3. Clique em Acácia ou Favo quando estiverem próximos e disponíveis. Quando aceitarem Companhia, observe a aproximação, a caminhada breve e o retorno às decisões individuais. Clique de novo quando estiverem ocupados ou cansados e observe a recusa.
4. Clique na Argola e observe aproximação, pausa, deslocamento curto e saída. Clique no canteiro de Flores e observe a visita até o fim. Repita depois de algum tempo e pressione **Esc** durante a aproximação ou observação para verificar a interrupção e o retorno à rotina.
5. Sugira descanso clicando no tapete, ou exploração clicando no mirante. A sugestão depende das necessidades do personagem e de um trajeto livre. Se um personagem estiver à frente do objeto, gire a câmera para selecioná-lo.
6. Feche a janela pelo botão do Windows. A segunda sessão abrirá com os mesmos arquivos sintéticos.

## Segunda abertura

Observe os dois voltarem à rotina. As preferências e os intervalos aprendidos são próprios de cada personagem. Os três arquivos V1 deste perfil ficam em `roaming\Godot\app_userdata\MiniMundos\minilife_first_life_v1`. O teste headless `writer` seguido de `reader` verifica os pesos, esperas, gerações e a sequência social antes do primeiro ciclo da segunda execução.

## Limites desta entrega

- A rota usa a clareira seca, com um desvio curto e uma tentativa de replanejamento. Se a passagem continuar fechada, o personagem pode cancelar e decidir novamente. O par usa uma reserva compartilhada para Companhia, Argola ou Flores; o segundo personagem conserva a própria rotina individual durante uma visita.
- Poça e bola são cenário, e o mirante e o tapete usam posições de aproximação na clareira. A sessão normal sem o perfil sintético usa memória em execução.
- A janela Companhia Q09 segue **BLOCKED**. O aceite de jogabilidade continua a cargo do proprietário.
