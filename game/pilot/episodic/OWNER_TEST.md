# OWNER_TEST Windows — Memória episódica individual V1

Use a worktree da Issue #84 e um executável local do Godot 4.7.2. O roteiro cria pastas temporárias exclusivas e abre duas sessões no mesmo perfil sintético. Use somente o comando abaixo para este aceite.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File game/tests/episodic_windows.ps1 -Godot 'C:\caminho\Godot_v4.7.2-stable_win64_console.exe' -Mode OwnerTest
```

1. Na primeira abertura, localize as linhas **Episódios (RAM)** de Acácia e Favo no painel da janela 480 × 270. O roteiro automatizado verifica o estado vazio antes do primeiro tick. Observe que os contadores passam a acompanhar as atividades de cada personagem.
2. Toque nas flores quando uma visita estiver disponível. Após começar a aproximação, pressione **Esc**. Confira o resultado **interrompido** na linha do visitante e o peso floral na linha de preferências.
3. Em outro momento, deixe uma visita às flores ou à argola terminar. Observe **concluído** no visitante e o valor contextual correspondente entre −0,020 e 0. Os valores na linha episódica mostram o desconto máximo para o contexto daquele momento, antes do piso de elegibilidade. Depois de quatro episódios mais recentes daquele personagem, a visita antiga sai da janela de influência.
4. Para provocar uma recusa, aguarde o modo livre e toque em Favo enquanto Acácia descansa. Se houver um intervalo de convites ou uma visita em andamento, aguarde e tente no próximo período livre. Uma recusa efetiva aparece para os dois participantes. Compare o peso de Companhia antes e depois da recusa.
5. Aguarde ao menos uma conclusão de Companhia, argola e flores. Anote os pesos V1 e feche a janela normalmente. Na segunda abertura, procure a origem **principal** para as três memórias e confira os pesos. Os contadores episódicos recomeçam; se a autonomia já tiver registrado uma atividade, confira o reset pré-tick com a fixture `reader`.
6. Confirme que as duas linhas episódicas ficam dentro da janela e que a cena permanece responsiva enquanto a dupla se movimenta.

## Verificações automatizadas

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File game/tests/episodic_windows.ps1 -Godot 'C:\caminho\Godot_v4.7.2-stable_win64_console.exe'
powershell -NoProfile -ExecutionPolicy Bypass -File game/tests/episodic_windows.ps1 -Godot 'C:\caminho\Godot_v4.7.2-stable_win64_console.exe' -Mode Benchmark
```

O modo padrão cobre admissão e recusas de perfil, transições de episódios, descarte FIFO, escolha controlada e restauração entre dois processos. O benchmark alterna a cena da #82 e a cena episódica no mesmo checkout. Cada execução recebe um perfil novo. Os logs ficam nos diretórios temporários indicados pelo roteiro.
