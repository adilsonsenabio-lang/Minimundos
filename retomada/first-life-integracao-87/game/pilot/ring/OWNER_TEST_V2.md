# Brincadeira com a argola · OWNER_TEST da Issue #65

Abra a cena `res://pilot/ring/ring_play.tscn` pelo PowerShell na raiz do worktree da #65. O roteiro cria um `APPDATA` temporário antes de iniciar o Godot. Use uma pasta nova a cada sessão.

```powershell
$godot = 'C:\caminho\Godot_v4.7.2-stable_win64_console.exe'
$profileDir = Join-Path $env:TEMP ('minimundos-ring-play-owner-' + [guid]::NewGuid())
New-Item -ItemType Directory -Path $profileDir | Out-Null
$previousAppData = $env:APPDATA
try {
    $env:APPDATA = $profileDir
    & $godot --headless --path game --import --log-file (Join-Path $profileDir 'import.log')
    if ($LASTEXITCODE -ne 0) { throw 'Falha ao importar o piloto.' }
    & $godot --path game --log-file (Join-Path $profileDir 'owner.log') res://pilot/ring/ring_play.tscn
    if ($LASTEXITCODE -ne 0) { throw 'Falha ao executar o piloto.' }
} finally {
    $env:APPDATA = $previousAppData
    Write-Output $profileDir
}
```

1. Localize a argola à frente da clareira. Aproxime a câmera com a roda do mouse para ver a borda e a caminhada dos personagens.
2. Observe sem clicar até ver Acácia e Favo iniciarem em momentos distintos. Confira a aproximação, a pausa de cerca de um segundo com `◉`, o deslizamento rente ao chão, os passos de acompanhamento e o retorno à rotina. O `◉` desaparece no fim ou no cancelamento.
3. Clique na borda colorida quando houver um personagem disponível. Repita durante a aproximação, a pausa e o deslizamento. A visita corrente mantém seu ritmo. Observe o intervalo após a conclusão para confirmar que nenhum clique ficou na fila.
4. Tente durante descanso, companhia ou intervalo. A solicitação pode ser recusada. Confira que a rotina prossegue e que a dupla ainda pode passear junta entre as visitas à argola.
5. Confira que a argola percorre somente um trecho curto por visita e fica no ponto em que parou. Se o outro personagem ocupar o caminho, observe se a brincadeira termina sem saltos, empurrões ou passagem através dele. Essa situação também é reproduzida no teste focal.
6. Ao fechar, o log fica em `owner.log` na pasta informada. A memória sintética V1 fica em `Godot/app_userdata/MiniMundos/minilife_ring_play_v2` dentro da mesma pasta.

O deslizamento padrão mede 0,65 m e o ajuste na cena aceita 0,4–0,8 m. A argola permanece em uma faixa de 0,8 m do ponto de partida e usa os percursos retos seguros disponíveis na clareira. A pausa e a caminhada usam os clipes existentes. O aceite visual humano e o toque em dispositivo físico ficam pendentes.

Para repetir as verificações automatizadas, use o mesmo isolamento por `APPDATA` com estes argumentos do Godot. Execute o primeiro comando com janela e acrescente `-- --capture=<caminho.png>` para gravar uma captura.

```text
--fixed-fps 60 --disable-vsync --path game --script res://tests/ring_play_smoke.gd
--headless --fixed-fps 60 --path game --script res://tests/memory_learning.gd
```

## Evidência Windows

- O teste focal passou no Godot 4.7.2 Compatibility/OpenGL. Acácia e Favo concluíram por iniciativa própria e por entrada voluntária. Nas quatro visitas, o deslocamento foi de 0,650 m, a pausa durou 66 ticks a 60 Hz e o acompanhamento mediu de 0,540 a 0,562 m. [Log focal](../../../planning/evidence/issue-65/ring-play-windows.txt).
- A suíte verificou os 12 segmentos no corpo animável, contato, posição da colisão durante o deslizamento, abertura central, margens, descanso, recusa e repetição. Um obstáculo antes do deslizamento manteve a argola no lugar. A entrada do outro personagem interrompeu a argola após 0,269 m. Na cena padrão, ambos concluíram visitas e a dupla concluiu um passeio social. [Captura do acompanhamento de Favo](../../../planning/evidence/issue-65/acompanhamento.png).
- O perfil sintético V2 gravou um documento válido no esquema V1. A regressão de memória passou em L01–L06. [Log da regressão](../../../planning/evidence/issue-65/memory-learning-windows.txt).
