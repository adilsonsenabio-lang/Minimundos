# First Life Visual QA Kit V1
MiniMundos / Ninhobit Studio. Kit separado da Visual Preview V1 (P2.4). Não contém V1.3, Qwen, APK ou alteração da diária.

## Windows ANDRADE
1. Extraia este ZIP em pasta descartável. Deixe o ZIP interno `FirstLife_Visual_Preview_V1.zip` junto aos scripts, sem precisar extrair manualmente.
2. Use Godot 4.7.2 e um PowerShell limpo. Aponte para o executável existente (de preferência a versão console, se disponível):

   ```powershell
   .\Executar-Visual-QA.ps1 -Godot 'C:\CAMINHO\Godot_v4.7.2-stable_win64_console.exe'
   ```

3. O padrão `suite` mede tudo desligado, cada efeito sozinho e tudo ligado: águas, véu, pétalas, vento e luz. Para uma rodada independente, acrescente `-Config off`, `-Config all` ou o nome de um efeito (sem acentos). O lançador confere o SHA-256 do ZIP, extrai uma cópia com perfil exclusivo por rodada e grava evidências sob a pasta que imprime no começo. Não inicia nem altera Ollama, não lê saves reais e não exige instalação ou elevação.
4. Deixe a janela em foco a 960×540 e não mova a câmera, não mexa no tamanho nem interaja durante a medição. Cada configuração tem aquecimento e duas janelas de 6 s: câmera inicial fixa e a mesma órbita em todos os casos. Jogo em memória, GL Compatibility, teto de 60 FPS. Compare p50/p95, maior intervalo e quadros acima de 33,3 ms no `relatorio-final.json`; confira `import_exit`, `godot_exit` e adaptador. Invalide a rodada se houve mudança de foco/resolução, GPU diferente da esperada ou erro na janela/log. Não confundir intervalos entre quadros com tempo de GPU isolado.
5. Avalie visualmente o sumiço da água no véu externo, costuras/sobreposição na boca das quedas, pétalas na copa, raiz das plantas e legibilidade da dupla na sombra. Se precisar mexer na câmera ou aproximar mais, faça isso em sessão separada da medida (use o README da Preview). Feche normalmente para preservar os dados.

## Evidência entregue
`resultado-simulado.json` usa a cena real sem GPU, alterna as 7 configurações e exercita relatório e câmera com dados sintéticos. **Os números do arquivo simulado não são desempenho do Windows.** O executor Godot foi verificado no Linux; o envoltório PowerShell e a qualidade gráfica aguardam ANDRADE. A candidata congelada permanece byte a byte dentro deste kit.
