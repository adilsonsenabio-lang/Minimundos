$ErrorActionPreference = 'Stop'
$root = Join-Path $env:TEMP ('mm60-fixture-' + [guid]::NewGuid().ToString('N'))
$oldData = $env:APPDATA
$oldLocal = $env:LOCALAPPDATA
$sha = '64882b5e2a03587081c7a8dabd6dd0518912b2f2'
$ns = 'Godot\app_userdata\MiniMundos\minilife_duo_v1'
$actor = '{"company_weight":0.55,"learning_wait_s":1,"alternatives":2,"ages":{},"social_counts":{"completed":1,"refused":0,"cancelled":0}}'
$json = '{"minilife_duo":{"version":1,"generation":8,"last_seq":7,"actors":{"princess":' + $actor + ',"pet":' + $actor.Replace('0.55','0.60') + '}}}'
try {
    foreach ($case in 'valid','occupied','invalid','lock','future','pending','backup','reparse') {
        $env:APPDATA = Join-Path $root "$case\data"
        $env:LOCALAPPDATA = Join-Path $root "$case\cache"
        $src = Join-Path $env:APPDATA $ns
        $dst = Join-Path $env:LOCALAPPDATA "MiniMundos\TestLauncher\saves\minimundos\$sha\$ns"
        [void][IO.Directory]::CreateDirectory($src)
        $main = Join-Path $src 'memory.json'
        $payload = $json
        $expectedError = $null
        switch ($case) {
            'occupied' { [void][IO.Directory]::CreateDirectory($dst); [IO.File]::WriteAllText((Join-Path $dst 'memory.json'),'existing'); $expectedError='Destino ocupado' }
            'invalid' { $payload=$json.Replace('0.55','2'); $expectedError='Valor fora' }
            'future' { $payload=$json.Replace('"version":1','"version":2'); $expectedError='Valor fora' }
            'lock' { [void][IO.Directory]::CreateDirectory((Join-Path $src 'writer.lock')); $expectedError='Trava' }
            'pending' { [IO.File]::WriteAllText((Join-Path $src 'memory.json.pending'),$json); $expectedError='revisão' }
            'backup' { [IO.File]::WriteAllText((Join-Path $src 'memory.json.bak'),$json); $expectedError='conflitante' }
            'valid' { [IO.File]::WriteAllText((Join-Path $src 'memory.json.bak'),$json.Replace('"generation":8','"generation":7')) }
            'reparse' {
                [void][IO.Directory]::CreateDirectory($env:LOCALAPPDATA)
                New-Item -ItemType Junction -Path (Join-Path $env:LOCALAPPDATA 'MiniMundos') -Target $env:APPDATA | Out-Null
                $expectedError='Diretório protegido'
            }
        }
        [IO.File]::WriteAllText($main,$payload)
        $before = (Get-FileHash -LiteralPath $main).Hash
        $errorText = ''
        try { & "$PSScriptRoot\Importar-MemoriaV1.ps1" -ConfirmarOrigem59ELaboratoriosFechados }
        catch { $errorText = $_.Exception.Message }
        if ($expectedError) {
            if (!$errorText.Contains($expectedError)) { throw "Falha em $case ($errorText)" }
        } elseif ($errorText) { throw $errorText }
        $destFile = Join-Path $dst 'memory.json'
        if ($case -eq 'valid' -and (Get-FileHash -LiteralPath $destFile).Hash -ne $before) { throw 'Cópia divergente' }
        if ($case -eq 'occupied' -and [IO.File]::ReadAllText($destFile) -ne 'existing') { throw 'Destino alterado' }
        if ($case -notin @('occupied','valid') -and [IO.File]::Exists($destFile)) { throw 'Destino indevido' }
        if ((Get-FileHash -LiteralPath $main).Hash -ne $before) { throw 'Origem alterada' }
        "OK memória V1 $case"
    }
} finally {
    $env:APPDATA = $oldData
    $env:LOCALAPPDATA = $oldLocal
}