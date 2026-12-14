# MiniMundos · MiniLife V1.3 experimental

Cópia candidata do jogo First Life. A versão diária #82 e o Launcher #83 não são substituídos por esta pasta.

A entrada `game/prototype/minilife_ai/hybrid/diary/play.gd` monta o diário de convites,
a reflexão individual e a influência temporária de +0,025 nas decisões próximas.
A lógica nativa mantém a decisão final. Não inclui saves reais, arquivos compilados,
modelo Qwen ou credenciais. O modelo local e o provedor online não são distribuídos aqui.

## Abrir com perfil exclusivo (Windows, Godot 4.7.2)

Abra o PowerShell na pasta deste README. Ajuste o caminho para o Godot já instalado
e execute o trecho abaixo. A entrada protegida usa a pasta temporária do usuário;
não reutilize a pasta da instalação diária. Sem a configuração do provedor local
verificado, o diário indica reflexão simulada.

```powershell
$godot = 'C:\caminho\Godot_v4.7.2-stable_win64.exe'
$game = (Resolve-Path -LiteralPath '.\game').Path
$env:TEMP = Join-Path $env:USERPROFILE 'AppData\Local\Temp'
$qa = Join-Path $env:TEMP ('MiniMundos-FirstLife-P0-' + [guid]::NewGuid().ToString('N'))
$env:APPDATA = Join-Path $qa 'roaming'
$env:LOCALAPPDATA = Join-Path $qa 'local'
$env:MINIMUNDOS_FIRST_LIFE_TEST_ROOT = $qa
$env:MM_V11_LOG = '1'
Remove-Item Env:MM_V11_OLLAMA -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Path $env:APPDATA,$env:LOCALAPPDATA | Out-Null
& $godot --headless --path $game --editor --import --quit
& $godot --path $game --max-fps 60 --script res://prototype/minilife_ai/hybrid/diary/play.gd
```

Feche essa sessão do PowerShell após o teste para descartar as variáveis temporárias.
A candidata ainda não está homologada para substituir a versão diária.
