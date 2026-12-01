param([Parameter(Mandatory=$true)][string]$Godot)
$ErrorActionPreference = 'Stop'
$project = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$fixture = Join-Path ([IO.Path]::GetTempPath()) ('minilife-' + [guid]::NewGuid().ToString('N') + '.json')
try {
    & $Godot --headless --path $project --script res://tests/restart_probe.gd -- write $fixture
    if ($LASTEXITCODE -ne 0) { throw 'Falha na gravação sintética.' }
    $before = (Get-FileHash -LiteralPath $fixture).Hash
    [IO.File]::SetLastWriteTimeUtc($fixture, [DateTime]::UtcNow.AddDays(-30))
    & $Godot --headless --path $project --script res://tests/restart_probe.gd -- read $fixture
    if ($LASTEXITCODE -ne 0) { throw 'Falha na restauração após ausência simulada.' }
    if ($before -ne (Get-FileHash -LiteralPath $fixture).Hash) { throw 'A reabertura modificou o save.' }
    Write-Output 'RETENCAO_OK 30 dias simulados, processos distintos, SHA256 identico.'
} finally {
    if (Test-Path -LiteralPath $fixture) { Remove-Item -LiteralPath $fixture }
}
