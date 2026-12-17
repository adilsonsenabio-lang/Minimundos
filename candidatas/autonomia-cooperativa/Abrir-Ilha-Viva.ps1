param(
    [string]$Godot = $env:MINIMUNDOS_ILHA_VIVA_GODOT,
    [switch]$Limpo,
    [ValidateSet('gramado','autonomia','sugestoes','cooperativa','trilha','petalas','livre','argola','movimento','abertura','agencia','mirante','companhia','convites','vontades','manha','retomada','smoke','terreno','exploracao','descobertas','interacoes','memorias','rever','invalida')][string]$QA,
    [ValidatePattern('^[a-f0-9]{32}$')][string]$PerfilQA,
    [switch]$Qwen,
    [switch]$Groq,
    [ValidateSet('Qwen','Groq','Ambos')][string]$Simular,
    [switch]$Headless
)

$ErrorActionPreference = 'Stop'
if ($Simular -and ($QA -or $Qwen -or $Groq)) { throw 'Use -Simular sozinho, sem QA nem rede.' }
if ($QA -and ($Qwen -or $Groq)) { throw 'QA sempre offline.' }
if (($PerfilQA -or $Headless) -and !$QA) {
    throw 'PerfilQA e Headless requerem um modo QA.'
}
if ($QA -in @('retomada','rever') -and !$PerfilQA) {
    throw 'A retomada requer o identificador de um perfil QA existente.'
}

function Assert-LocalPath([string]$Path) {
    $cursor = [IO.Path]::GetFullPath($Path)
    while ($cursor) {
        $item = Get-Item -LiteralPath $cursor -Force -ErrorAction SilentlyContinue
        if ($item -and ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "O caminho da Ilha Viva contém um redirecionamento. $cursor"
        }
        $cursor = [IO.Path]::GetDirectoryName($cursor)
    }
}

if (!$Godot) {
    $exe = 'Godot_v4.7.2-stable_win64.exe'
    $Godot = @(
        (Join-Path $PSScriptRoot $exe)
        (Get-Command $exe -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source)
        (Join-Path $env:USERPROFILE "Desktop\GAMES\$exe")
    ) | Where-Object { $_ -and (Test-Path -LiteralPath $_ -PathType Leaf) } | Select-Object -First 1
}
if (!$Godot -or !(Test-Path -LiteralPath $Godot -PathType Leaf)) {
    throw 'Informe o executável do Godot 4.7.2 com -Godot ou coloque-o junto ao arquivo CMD.'
}
$Godot = (Resolve-Path -LiteralPath $Godot).ProviderPath
$consoleName = [IO.Path]::GetFileNameWithoutExtension($Godot) + '_console.exe'
$consoleExe = Join-Path (Split-Path -Parent $Godot) $consoleName
if ($QA -and (Test-Path -LiteralPath $consoleExe -PathType Leaf)) { $Godot = $consoleExe }

$game = Join-Path $PSScriptRoot 'game'
$mode = if ($QA) { 'teste' } else { 'jogo' }
$profileParent = Join-Path $PSScriptRoot "perfis-p51\$mode"
$defaultProfile = '494c48415649564150354a4f474f3031'
$profileId = if ($PerfilQA) { $PerfilQA } elseif ($QA -or $Limpo) {
    [guid]::NewGuid().ToString('N')
} else { $defaultProfile }
$profile = Join-Path $profileParent "Ilha-Viva-P51-$profileId"
$roaming = Join-Path $profile 'roaming'
$local = Join-Path $profile 'local'
$userdata = Join-Path $roaming 'Godot\app_userdata\MiniMundos'
$store = Join-Path $userdata 'ilha_viva_experiencias_v1'
$company = Join-Path $userdata 'companhia_p6_v1'
$log = Join-Path $profile ('execucao-' + [guid]::NewGuid().ToString('N'))
foreach ($path in @($game, (Join-Path $game '.godot'), $roaming, $local, $store, $company, $log)) {
    Assert-LocalPath $path
}
foreach ($name in @('memory.json','memory.json.pending','memory.json.bak','writer.lock')) {
    Assert-LocalPath (Join-Path $store $name)
    Assert-LocalPath (Join-Path $company $name)
}
if ($PerfilQA -and !(Test-Path -LiteralPath $profile -PathType Container)) {
    throw 'O perfil de teste informado não existe nesta cópia.'
}
New-Item -ItemType Directory -Path $roaming,$local,$log -Force | Out-Null

$env:TEMP = $profileParent
$env:TMP = $profileParent
$env:APPDATA = $roaming
$env:LOCALAPPDATA = $local
Get-ChildItem Env: | Where-Object {
    $_.Name -match '^(MM_|MINILIFE_|MINIMUNDOS_|OLLAMA_|QWEN_|GROQ_|GODOT_)'
} | ForEach-Object { Remove-Item -LiteralPath "Env:$($_.Name)" }
$env:MINIMUNDOS_ILHA_VIVA_PROFILE = $profile
$env:MINIMUNDOS_ILHA_VIVA_MODE = $mode
if ($QA) {
    $env:MINIMUNDOS_ILHA_VIVA_QA = $QA
    $env:MINIMUNDOS_ILHA_VIVA_QA_OUT = $log
}

function Start-Godot([string[]]$Options, [string]$LogName, [switch]$Visible) {
    $logfile = Join-Path $log $LogName
    $arguments = @('--path', "`"$game`"", '--log-file', "`"$logfile`"") + $Options
    $style = if ($Visible) { 'Normal' } else { 'Hidden' }
    Start-Process -FilePath $Godot -WorkingDirectory $game -ArgumentList $arguments -WindowStyle $style -PassThru
}

if (!(Test-Path -LiteralPath (Join-Path $game '.godot\global_script_class_cache.cfg'))) {
    $import = Start-Godot -Options @('--headless','--editor','--import','--quit') -LogName 'importacao.log'
    if (!$import.WaitForExit(180000)) {
        Stop-Process -Id $import.Id
        throw "Tempo limite de importação. $log"
    }
    $importLog = Join-Path $log 'importacao.log'
    $importErrors = if (Test-Path -LiteralPath $importLog) {
        Select-String -LiteralPath $importLog -Pattern 'SCRIPT ERROR|SHADER ERROR|Parse Error|^ERROR:' |
            Where-Object { $_.Line -ne 'ERROR: Failed to read the root certificate store.' }
    }
    if ($import.ExitCode -ne 0 -or !(Test-Path -LiteralPath $importLog) -or $importErrors) {
        throw "Falha na importação. $importLog"
    }
}

$options = @('--resolution','960x540')
if ($QA) {
    $qaScript = switch ($QA) {
        { $_ -in @('memorias','rever','invalida') } { 'memorias_qa.gd' }
        { $_ -in @('abertura','agencia','mirante','companhia') } { 'primeiros_minutos_qa.gd' }
        'movimento' { 'movimento_qa.gd' }
        { $_ -in @('petalas','livre') } { 'petalas_qa.gd' }
        'gramado' { 'gramado_qa.gd' }
        'autonomia' { 'autonomia_qa.gd' }
        'cooperativa' { 'cooperativa_qa.gd' }
        'sugestoes' { 'sugestoes_qa.gd' }
        'trilha' { 'trilha_qa.gd' }
        'argola' { 'argola_qa.gd' }
        'convites' { 'convites_qa.gd' }
        'vontades' { 'vontades_qa.gd' }
        'interacoes' { 'interacoes_qa.gd' }
        'descobertas' { 'descobertas_qa.gd' }
        'terreno' { 'ilha_expandida_qa.gd' }
        'exploracao' { 'exploracao_viva_qa.gd' }
        default { 'ilha_viva_qa.gd' }
    }
    $options += @('--script',"res://tests/$qaScript")
}
if ($Headless) { $options += '--headless' }
# P6 QA draws explicitly at capture points, even in a hidden window.
if (!$Headless -and $QA -in @('gramado','autonomia','sugestoes','cooperativa','trilha','petalas','livre','argola','movimento','memorias','rever','vontades','convites','abertura','agencia','mirante','companhia')) { $options += '--disable-render-loop' }
if ($QA -in @('gramado','autonomia','sugestoes','cooperativa','trilha','petalas','livre','argola','movimento') -or ($Headless -and $QA -in @('manha','terreno','exploracao','descobertas')) -or $QA -in @('abertura','agencia','mirante','companhia','convites','vontades','interacoes','memorias','rever','invalida')) { $options += @('--fixed-fps', '60') }
if ($Simular) { $env:MINIMUNDOS_ILHA_VIVA_SIMULAR = $Simular.ToLowerInvariant() }
if ($Qwen) { $env:MINIMUNDOS_ILHA_VIVA_QWEN = '1' }
if ($Groq) {
    if ($env:ILHA_GROQ_FREE_GATEWAY -ne '1') { throw 'Groq requer gateway local gratuito previamente confirmado. Consulte README.md.' }
    $env:MINIMUNDOS_ILHA_VIVA_GROQ = '1'
}
$process = Start-Godot -Options $options -LogName 'jogo.log' -Visible:(!$QA)
Write-Output "Perfil $mode $profileId"
Write-Output "Registro $log"
if ($QA) {
    $timeout = if ($QA -in @('exploracao','descobertas')) { 420000 } else { 280000 }
    if (!$process.WaitForExit($timeout)) {
        Stop-Process -Id $process.Id
        throw "Tempo limite do ensaio. $log"
    }
    $gameLog = Join-Path $log 'jogo.log'
    Get-Content -LiteralPath $gameLog -Tail 30 -Encoding UTF8
    if (Select-String -LiteralPath $gameLog -Pattern 'SCRIPT ERROR|SHADER ERROR|Parse Error|^ERROR: (?!Failed to read the root certificate store\.$)' -Quiet) {
        throw "Erro do Godot durante o ensaio. $gameLog"
    }
    if ($QA -in @('petalas','livre') -and !(Select-String -LiteralPath $gameLog -Pattern "^CORRENTE $QA fim falhas=0$" -Quiet)) {
        throw "Ensaio incompleto. $gameLog"
    }
    if ($QA -eq 'gramado' -and !(Select-String -LiteralPath $gameLog -Pattern '^QA GRAMADO failures=0$' -Quiet)) {
        throw "Ensaio de gramado incompleto. $gameLog"
    }
    if ($QA -in @('autonomia','sugestoes','cooperativa') -and !(Select-String -LiteralPath $gameLog -Pattern "^QA_$QA fim falhas=0$" -Quiet)) {
        throw "Ensaio incompleto. $gameLog"
    }
    if ($QA -eq 'trilha' -and !(Select-String -LiteralPath $gameLog -Pattern '^TRILHA fim falhas=0$' -Quiet)) {
        throw "Ensaio de trilha incompleto. $gameLog"
    }
    if ($QA -eq 'argola' -and !(Select-String -LiteralPath $gameLog -Pattern '^ARGOLA fim falhas=0$' -Quiet)) {
        throw "Ensaio de argola incompleto. $gameLog"
    }
    if ($QA -eq 'movimento' -and !(Select-String -LiteralPath $gameLog -Pattern '^P3 fim falhas=0$' -Quiet)) {
        throw "Ensaio P3 incompleto. $gameLog"
    }
    if ($QA -eq 'interacoes' -and $process.ExitCode -eq 0 -and
        !(Select-String -LiteralPath $gameLog -Pattern '^QA_P5 fim falhas=0$' -Quiet)) {
        throw "Ensaio P5 interrompido antes do resultado final. $gameLog"
    }
    if ($QA -in @('memorias','rever','invalida') -and
        !(Select-String -LiteralPath $gameLog -Pattern "^QA_P6 $QA fim falhas=0$" -Quiet)) {
        throw "Ensaio P6 sem resultado de sucesso. $gameLog"
    }
    if ($QA -eq 'descobertas' -and !(Select-String -LiteralPath $gameLog -Pattern '^QA_P4 fim falhas=0$' -Quiet)) {
        throw "Ensaio de descobertas sem resultado de sucesso. $gameLog"
    }
    if ($QA -eq 'smoke' -and !(Select-String -LiteralPath $gameLog -Pattern '^QA_P1 modo=smoke falhas=0 geração=0 ' -Quiet)) {
        throw "Smoke sem resultado de sucesso. $gameLog"
    }
    if ($QA -eq 'vontades' -and !(Select-String -LiteralPath $gameLog -Pattern '^QA_P7 fim falhas=0$' -Quiet)) {
        throw "Ensaio P7 sem resultado de sucesso. $gameLog"
    }
    if ($QA -eq 'convites' -and !(Select-String -LiteralPath $gameLog -Pattern '^QA_P71 fim falhas=0$' -Quiet)) {
        throw "Ensaio P7.1 sem resultado de sucesso. $gameLog"
    }
    if ($QA -in @('abertura','agencia','mirante','companhia') -and
        !(Select-String -LiteralPath $gameLog -Pattern "^MINUTOS $QA fim falhas=0$" -Quiet)) {
        throw "Ensaio P1 sem resultado de sucesso. $gameLog"
    }
    exit $process.ExitCode
}
