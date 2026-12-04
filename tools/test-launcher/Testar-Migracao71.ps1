[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$base = Join-Path $env:TEMP ('mm71-' + [guid]::NewGuid().ToString('N').Substring(0,12))
$original = @($env:APPDATA,$env:LOCALAPPDATA)
$actor = '{"company_weight":0.55,"learning_wait_s":17.25,"alternatives":2,"ages":{"rest":3},"social_counts":{"completed":5,"refused":2,"cancelled":1}}'
$json = '{"minilife_duo":{"version":1,"generation":8,"last_seq":7,"actors":{"princess":'+$actor+',"pet":'+$actor.Replace('0.55','0.63')+'}}}'
$tool = Join-Path $PSScriptRoot 'Migrar-Social59Para70.ps1'
function Invoke-Migration { & $tool -Copiar -ConfirmarOrigem59EJogosFechados }
try {
    foreach ($case in 'valid','occupied','environment','other-profile-data','pending','backup','future','invalid','duplicate','oversize','hardlink','junction','residual','env-lock','engine','launcher','denied','interrupted','old-archive') {
        $env:APPDATA = [IO.Directory]::CreateDirectory((Join-Path $base "$case\r")).FullName
        $env:LOCALAPPDATA = [IO.Directory]::CreateDirectory((Join-Path $base "$case\l")).FullName
        $root = Join-Path $env:LOCALAPPDATA 'MiniMundos\TestLauncher'
        $common = Join-Path $root 'saves\minimundos'
        $src = Join-Path $common '64882b5e2a03587081c7a8dabd6dd0518912b2f2\Godot\app_userdata\MiniMundos\minilife_duo_v1'
        $profile = Join-Path $common '913e07f72ea1f5411089ab39a8c581ff0110d58d'
        $dst = Join-Path $profile 'Godot\app_userdata\MiniMundos\minilife_ring_persistent_v1'
        $archive = Join-Path $root 'backup-social-59-para-70'
        [void][IO.Directory]::CreateDirectory($src)
        [void][IO.Directory]::CreateDirectory($dst)
        $main = Join-Path $src 'memory.json'
        $target = Join-Path $dst 'memory.json'
        $payload = $json
        $marker = $null
        $handle = $null
        switch ($case) {
            'valid' { [IO.File]::WriteAllText((Join-Path $src 'memory.json.bak'),$json.Replace('"generation":8','"generation":7')) }
            'occupied' { $marker = $target }
            'environment' { $marker = Join-Path $dst 'environmental_memory.json' }
            'other-profile-data' { $marker = Join-Path $profile 'prior-session' }
            'pending' { $marker = "$main.pending" }
            'backup' { [IO.File]::WriteAllText("$main.bak",$json) }
            'future' { $payload = $json.Replace('"version":1','"version":2') }
            'invalid' { $payload = $json.Replace('17.25','31') }
            'duplicate' { $payload = $json.Replace('"version":1','"version":1,"version":1') }
            'oversize' { $payload = ' ' * 65537 }
            'residual' { [void][IO.Directory]::CreateDirectory((Join-Path $src 'writer.lock')) }
            'env-lock' { [void][IO.Directory]::CreateDirectory((Join-Path $dst 'environmental_writer.lock')) }
            'engine' { [IO.File]::WriteAllText((Join-Path $root 'engine.txt'),("$PID" + ':' + [Diagnostics.Process]::GetCurrentProcess().StartTime.ToUniversalTime().Ticks)) }
            'launcher' { $handle = [IO.File]::Open((Join-Path $root 'launcher.lock'),'CreateNew','Write','None') }
            'interrupted' { $marker = Join-Path $dst 'social-interrupted.stage' }
            'old-archive' { [void][IO.Directory]::CreateDirectory($archive) }
        }
        [IO.File]::WriteAllText($main,$payload)
        $before = (Get-FileHash -LiteralPath $main).Hash
        if ($marker) { [IO.File]::WriteAllText($marker,'preserve') }
        if ($case -eq 'hardlink') { New-Item -ItemType HardLink -Path (Join-Path $base 'alias') -Target $main | Out-Null }
        if ($case -eq 'junction') {
            [IO.Directory]::Delete($dst)
            New-Item -ItemType Junction -Path $dst -Target $src | Out-Null
        }
        if ($case -eq 'denied') { $handle = [IO.File]::Open($main,'Open','Read','None') }
        $failed = $false
        try {
            if ($case -eq 'valid') {
                & $tool -ConfirmarOrigem59EJogosFechados
                if ((Test-Path $archive) -or (Test-Path $target)) { throw 'Inspecao gravou dados' }
            }
            Invoke-Migration
        } catch { $failed = $true; if ($case -eq 'valid') { throw } }
        finally { if ($handle) { $handle.Dispose() } }
        if ($case -eq 'valid') {
            if ((Get-FileHash $target).Hash -ne $before -or (Get-FileHash (Join-Path $archive 'memory.json')).Hash -ne $before -or
                [IO.File]::ReadAllText((Join-Path $archive 'SHA256.txt')) -cne $before -or @(Get-ChildItem -Force $dst).Count -ne 1) { throw 'Falha de integridade' }
            try { Invoke-Migration } catch { $failed = $true }
        } elseif ($case -notin 'occupied','junction' -and (Test-Path $target)) { throw "Destino alterado em $case" }
        if (!$failed -or (Get-FileHash $main).Hash -ne $before) { throw "Falha em $case" }
        if ($marker -and [IO.File]::ReadAllText($marker) -cne 'preserve') { throw "Marcador alterado em $case" }
        if ($case -eq 'residual' -and !(Test-Path (Join-Path $src 'writer.lock'))) { throw 'Trava removida' }
        "PASS $case"
    }
} finally { $env:APPDATA,$env:LOCALAPPDATA = $original }
