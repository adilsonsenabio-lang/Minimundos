# Piloto da argola · OWNER_TEST da Issue #63

A cena `res://pilot/ring/ring_lab.tscn` herda o laboratório da memória da dupla. Abra uma sessão com um perfil sintético novo a cada execução. O namespace da cena é `user://minilife_ring_v1`, com o esquema V1 e a trava do laboratório herdado.

## Abrir no Windows

Execute no PowerShell a partir da raiz da worktree `.worktrees/issue-63`. Ajuste o caminho do executável do Godot 4.7.2 estável.

```powershell
$godot = 'C:\caminho\Godot_v4.7.2-stable_win64_console.exe'
$profileDir = Join-Path $env:TEMP ('minimundos-ring-owner-' + [guid]::NewGuid())
New-Item -ItemType Directory -Path $profileDir | Out-Null
$previousAppData = $env:APPDATA
try {
    $env:APPDATA = $profileDir
    & $godot --headless --path game --import --log-file (Join-Path $profileDir 'import.log')
    if ($LASTEXITCODE -ne 0) { throw 'Falha ao importar o piloto.' }
    & $godot --path game --log-file (Join-Path $profileDir 'owner.log') res://pilot/ring/ring_lab.tscn
} finally {
    $env:APPDATA = $previousAppData
}
```

1. Localize a argola na frente da clareira. Use a roda para aproximar a câmera se precisar.
2. Observe a dupla sem clicar. Cada personagem pode se aproximar em ocasiões distintas. Confira a caminhada até a borda, a pausa de aproximadamente 3,5 segundos com o símbolo ◉ e a volta à rotina. Veja se o outro personagem continua com sua própria atividade.
3. Clique ou toque na borda colorida quando a dupla estiver disponível. Repita durante a aproximação e durante a observação. Confira que a visita em curso mantém o prazo e que os toques extras não geram uma fila.
4. Tente novamente durante descanso, companhia ou intervalo. A solicitação pode ser recusada. A argola permanece no chão e a rotina prossegue. Confira também que a dupla ainda pode passear junta e que a visita à argola não é contabilizada como companhia.
5. Feche a janela. O log fica na pasta de sessão impressa por `$profileDir`. As memórias sintéticas ficam sob `$profileDir\Godot\app_userdata\MiniMundos\minilife_ring_v1`.

## Evidências e limites

- [Captura do Godot Windows](../../../planning/evidence/issue-63/observacao.png). Favo iniciou a visita na cena padrão. A captura usa o zoom da câmera para mostrar a pausa diante da argola. Acácia está em descanso.
- `--headless --fixed-fps 60 --path game --script res://tests/ring_smoke.gd` e execução com janela via `--fixed-fps 60 --disable-vsync --path game --script res://tests/ring_smoke.gd -- "--capture=C:\caminho\observacao.png"`. A rodada final com janela registrou iniciativa de ambos na cena padrão, conclusão social, perfil V1 gravável e quatro visitas focais concluídas com 211 ticks de observação cada. Os cenários focais cobrem mouse, toque simulado, descanso, repetição, rota bloqueada antes e durante a caminhada, prazo e volta à rotina sem evento social indevido. Execute os comandos também sob um `APPDATA` sintético.
- `--headless --fixed-fps 60 --path game --script res://tests/memory_learning.gd` passou L01–L06 para memória individual e interação social. O ambiente restrito emitiu um erro de leitura do armazenamento de certificados do Windows durante as execuções headless iniciais. Os processos concluíram com código 0 e os testes passaram. A execução com janela passou sem esse erro.
- O piloto avalia distância de até 4 m, curiosidade, cansaço e disponibilidade. Usa um trajeto direto verificado pelo corpo do personagem dentro da clareira. Em caso de obstrução, aguarda outra oportunidade. Há espera global de 8 s após uma visita e 20 s para o mesmo ator. A caminhada tem teto de 8 s. O toque usa o proxy na borda da argola.
- Validação em Godot 4.7.2 Windows, Compatibility com OpenGL. O teste de toque injeta eventos no motor. O OWNER_TEST continua pendente.

## Proveniência

- Laboratório base do PR #59 em `64882b5e2a03587081c7a8dabd6dd0518912b2f2`. A integração adiciona uma cena e um controlador próprios, sem editar os scripts compartilhados.
- `ring_pilot.glb` é a cópia runtime de 95.884 bytes de `prototype/interaction_props/ring_pilot/ring_pilot.glb` no PR #51 em `441efa5ad68ae1ee34c0963743563a26331aa3c3`. Blob Git `9425387f8623accc2f26a749672d73de9ea2b965`. SHA-256 `59329216f40a584124c3f199e7b8ace0183c1e938d73d7ff3e9da0c8d167525d`.
- `ring_prop.tscn` usa os 12 convexos do sandbox da colisão estática do PR #58 em `77fa9e1aba184efcd588ec6e1b666c0c7d396a0a`. A adaptação troca o nome do nó raiz e o caminho do GLB dentro de `res://`. Os pontos dos convexos são idênticos aos do sandbox.
