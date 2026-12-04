[CmdletBinding()]
param([Parameter(Mandatory)][string]$Godot, [switch]$Interativo)
$ErrorActionPreference = 'Stop'
$Godot = (Resolve-Path -LiteralPath $Godot).Path
$fixture = Join-Path $env:TEMP ('mm71-' + [guid]::NewGuid().ToString('N').Substring(0,12))
$prior = @($env:APPDATA,$env:LOCALAPPDATA,$env:RING_TEST_ROOT)
function Run($program,[string[]]$arguments) {
    & $program @arguments | Out-Host
    if ($LASTEXITCODE -ne 0) { throw "Falha no processo ($LASTEXITCODE)." }
}
try {
    $env:APPDATA = [IO.Directory]::CreateDirectory((Join-Path $fixture 'r')).FullName
    $local = [IO.Directory]::CreateDirectory((Join-Path $fixture 'l')).FullName
    $env:LOCALAPPDATA = $local
    [IO.File]::WriteAllText((Join-Path $local 'fixture-71'),'')
    $root = Join-Path $local 'MiniMundos\TestLauncher'
    $old = '64882b5e2a03587081c7a8dabd6dd0518912b2f2'
    $new = '913e07f72ea1f5411089ab39a8c581ff0110d58d'
    $repo = (Resolve-Path "$PSScriptRoot\..\..").Path
    foreach ($sha in $old,$new) {
        $checkout = Join-Path $root "versions\minimundos\$sha"
        Run git @('clone','--quiet','--no-checkout','--no-hardlinks',$repo,$checkout)
        Run git @('-C',$checkout,'-c','core.autocrlf=false','checkout','--quiet','--detach',$sha)
    }
    $exe = Join-Path $fixture 'Session71.exe'
    $compiler = Join-Path $env:SystemRoot 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
    Run $compiler @('/nologo','/codepage:65001','/target:exe',"/out:$exe",'/reference:System.Web.Extensions.dll',
        "/resource:$PSScriptRoot\manifest.json,LauncherManifest","$PSScriptRoot\Core.cs","$PSScriptRoot\Reports.cs","$PSScriptRoot\tests\Session71.cs")
    Copy-Item -LiteralPath "$PSScriptRoot\Launcher.config" -Destination "$exe.config"
    $src = Join-Path $root "saves\minimundos\$old\Godot\app_userdata\MiniMundos\minilife_duo_v1\memory.json"
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($src))
    $actor = '{"company_weight":0.625,"learning_wait_s":18,"alternatives":2,"ages":{"rest":1},"social_counts":{"completed":4,"refused":2,"cancelled":1}}'
    [IO.File]::WriteAllText($src,('{"minilife_duo":{"version":1,"generation":8,"last_seq":7,"actors":{"princess":'+$actor+',"pet":'+$actor+'}}}'))
    Run $exe @($Godot,'59')
    $before = (Get-FileHash $src).Hash
    & "$PSScriptRoot\Migrar-Social59Para70.ps1" -Copiar -ConfirmarOrigem59EJogosFechados
    $roaming = $env:APPDATA
    $env:APPDATA = Join-Path $root "saves\minimundos\$new"
    $env:LOCALAPPDATA = [IO.Directory]::CreateDirectory((Join-Path $root "cache\minimundos\$new")).FullName
    $env:RING_TEST_ROOT = $env:APPDATA
    Copy-Item -LiteralPath $src -Destination (Join-Path $env:APPDATA 'expected-social.json')
    # A fixture de pré-tick importa o próprio projeto. O Launcher fará sua importação independente.
    $probe = Join-Path $fixture 'probe'
    Run git @('clone','--quiet','--no-checkout','--no-hardlinks',$repo,$probe)
    Run git @('-C',$probe,'-c','core.autocrlf=false','checkout','--quiet','--detach',$new)
    $game = Join-Path $probe 'game'
    Run $Godot @('--headless','--path',$game,'--import')
    Run $Godot @('--headless','--path',$game,'--script',"$PSScriptRoot\tests\Importacao71.gd")
    foreach ($step in 'writer','reader') {
        Run $Godot @('--headless','--path',$game,'--script','res://tests/ring_persistent.gd','--',$step)
    }
    $env:APPDATA = $roaming
    $env:LOCALAPPDATA = $local
    $namespace = Join-Path $root "saves\minimundos\$new\Godot\app_userdata\MiniMundos\minilife_ring_persistent_v1"
    $social = Join-Path $namespace 'memory.json'
    $environmental = Join-Path $namespace 'environmental_memory.json'
    foreach ($mode in 'normal','companion','normal') {
        $earlier = ([IO.File]::ReadAllText($social) | ConvertFrom-Json).minilife_duo
        $ring = ([IO.File]::ReadAllText($environmental) | ConvertFrom-Json).environmental_memory
        Run $exe @($Godot,$mode)
        $later = ([IO.File]::ReadAllText($social) | ConvertFrom-Json).minilife_duo
        $restored = ([IO.File]::ReadAllText($environmental) | ConvertFrom-Json).environmental_memory
        if ($later.generation -lt $earlier.generation -or $later.last_seq -lt $earlier.last_seq -or
            $restored.generation -lt $ring.generation -or $restored.ring.pet.weight -lt $ring.ring.pet.weight -or
            $restored.ring.princess.weight -lt $ring.ring.princess.weight) { throw 'Continuidade entre modos interrompida.' }
    }
    if ((Get-FileHash $src).Hash -cne $before) { throw 'Perfil #59 alterado pela #70.' }
    Run $exe @($Godot,'rollback')
    if ($Interativo) { Run "$PSScriptRoot\Abrir Launcher.cmd" @('--owner-test') }
    'PASS isolamento e rollback #59; log sintetico em ' + (Join-Path $root 'logs\launcher.log')
} finally { $env:APPDATA,$env:LOCALAPPDATA,$env:RING_TEST_ROOT = $prior }
