[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$base = Join-Path $env:TEMP ('mm81-casos-'+[guid]::NewGuid())
$prior = @($env:APPDATA,$env:LOCALAPPDATA)
try {
foreach ($case in 'occupied','residual','launcher','missing','future','invalid','backup','pending','stage','repeat') {
    $env:APPDATA = [IO.Directory]::CreateDirectory("$base\$case\r").FullName
    $env:LOCALAPPDATA = [IO.Directory]::CreateDirectory("$base\$case\l").FullName
    $root = Join-Path $env:LOCALAPPDATA 'MiniMundos\TestLauncher'
    $common = Join-Path $root 'saves\minimundos'
    $src = Join-Path $common '913e07f72ea1f5411089ab39a8c581ff0110d58d\Godot\app_userdata\MiniMundos\minilife_ring_persistent_v1'
    $dst = Join-Path $common '990ca4a185f9d65a45c223f9f2d33daf78599a16'
    $archive = Join-Path $root 'backup-par-70-para-82'
    [void][IO.Directory]::CreateDirectory($src)
    $actor = '{"company_weight":0.625,"learning_wait_s":18,"alternatives":2,"ages":{"rest":1},"social_counts":{"completed":4,"refused":2,"cancelled":1}}'
    $social = '{"minilife_duo":{"version":1,"generation":8,"last_seq":7,"actors":{"princess":'+$actor+',"pet":'+$actor+'}}}'
    $ring = '{"environmental_memory":{"version":1,"generation":3,"ring":{"princess":{"weight":0.65,"wait_s":13},"pet":{"weight":0.55,"wait_s":21}}}}'
    [IO.File]::WriteAllText("$src\memory.json",$social)
    [IO.File]::WriteAllText("$src\environmental_memory.json",$ring)
    $tool = Join-Path $PSScriptRoot 'Migrar-Par70Para82.ps1'
    $handle = $null
    switch ($case) {
        occupied { [void][IO.Directory]::CreateDirectory($dst) }
        residual { [void][IO.Directory]::CreateDirectory("$src\environmental_writer.lock") }
        launcher { $handle = [IO.File]::Open("$root\launcher.lock",'CreateNew','ReadWrite','None') }
        missing { [IO.File]::Delete("$src\environmental_memory.json") }
        future { [IO.File]::WriteAllText("$src\environmental_memory.json",$ring.Replace('"version":1','"version":2')) }
        invalid { [IO.File]::WriteAllText("$src\environmental_memory.json",$ring.Replace('0.65','1.65')) }
        backup { [IO.File]::WriteAllText("$src\environmental_memory.json.bak",$ring) }
        pending { [IO.File]::WriteAllText("$src\memory.json.pending",$social) }
        stage {
            # Injeta a falha exclusivamente em uma copia descartavel da fixture.
            $tool = Join-Path $env:LOCALAPPDATA 'Migrar-Par70Para82.ps1'
            Copy-Item "$PSScriptRoot\SnapshotV1.ps1" $env:LOCALAPPDATA
            $code = [IO.File]::ReadAllText("$PSScriptRoot\Migrar-Par70Para82.ps1")
            $needle = 'Write-New (Join-Path $stageData $name)'
            if (!$code.Contains($needle)) { throw 'Ponto de injecao ausente.' }
            [IO.File]::WriteAllText($tool,$code.Replace($needle,('if ($name -eq "environmental_memory.json") { throw "falha injetada" }; '+$needle)))
        }
        repeat { & $tool -ConfirmarOrigem70EJogosFechados -Copiar }
    }
    $before = @(Get-ChildItem -LiteralPath $src -File | Get-FileHash | ForEach-Object Hash)
    $failed = $false
    try { & $tool -ConfirmarOrigem70EJogosFechados -Copiar } catch { $failed = $true }
    finally { if ($handle) { $handle.Dispose() } }
    $after = @(Get-ChildItem -LiteralPath $src -File | Get-FileHash | ForEach-Object Hash)
    if (!$failed -or ($before -join ',') -cne ($after -join ',')) { throw "Falha em $case" }
    if ($case -notin 'occupied','repeat' -and (Test-Path -LiteralPath $dst)) { throw "Destino visivel em $case" }
    if ($case -eq 'residual' -and !(Test-Path "$src\environmental_writer.lock")) { throw 'Trava alheia removida.' }
    if ($case -eq 'stage') {
        foreach ($name in 'memory.json','environmental_memory.json') {
            if ((Get-FileHash "$src\$name").Hash -cne (Get-FileHash "$archive\$name").Hash) { throw 'Backup divergente.' }
        }
        if (Test-Path "$archive\concluida.txt") { throw 'Recibo de conclusao prematuro.' }
    }
    "PASS $case"
}
} finally { $env:APPDATA,$env:LOCALAPPDATA = $prior }
