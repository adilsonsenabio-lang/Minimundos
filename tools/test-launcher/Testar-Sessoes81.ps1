[CmdletBinding()]
param([Parameter(Mandatory)][string]$Godot, [switch]$Interativo)
$ErrorActionPreference = 'Stop'
$Godot = (Resolve-Path -LiteralPath $Godot).Path
if ($Godot -match '_console\.exe$') { throw 'Use Godot_v4.7.2-stable_win64.exe para monitorar a janela do processo correto.' }
$fixture = Join-Path $env:TEMP ('mm81-' + [guid]::NewGuid().ToString('N').Substring(0,12))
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
    [IO.File]::WriteAllText((Join-Path $local 'fixture-81'),'')
    $root = Join-Path $local 'MiniMundos\TestLauncher'
    $old = '64882b5e2a03587081c7a8dabd6dd0518912b2f2'
    $new = '913e07f72ea1f5411089ab39a8c581ff0110d58d'
    $repo = (Resolve-Path "$PSScriptRoot\..\..").Path
    $multi = '990ca4a185f9d65a45c223f9f2d33daf78599a16'
    foreach ($sha in $old,$new,$multi) {
        $checkout = Join-Path $root "versions\minimundos\$sha"
        Run git @('clone','--quiet','--no-checkout','--no-hardlinks',$repo,$checkout)
        Run git @('-C',$checkout,'-c','core.autocrlf=false','checkout','--quiet','--detach',$sha)
    }
    $exe = Join-Path $fixture 'Session71.exe'
    $compiler = Join-Path $env:SystemRoot 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
    Run $compiler @('/nologo','/codepage:65001','/target:exe',"/out:$exe",'/reference:System.Web.Extensions.dll',
        "/resource:$PSScriptRoot\manifest.json,LauncherManifest","$PSScriptRoot\Core.cs","$PSScriptRoot\Reports.cs","$PSScriptRoot\tests\Session71.cs")
    Copy-Item -LiteralPath "$PSScriptRoot\Launcher.config" -Destination "$exe.config"
    $common = Join-Path $root 'saves\minimundos'
    $src = Join-Path $common "$new\Godot\app_userdata\MiniMundos\minilife_ring_persistent_v1"
    $dst = Join-Path $common "$multi\Godot\app_userdata\MiniMundos\minilife_multi_persistent_v1"
    $archive = Join-Path $root 'backup-par-70-para-82'
    [void][IO.Directory]::CreateDirectory($src)
    $actor = '{"company_weight":0.625,"learning_wait_s":18,"alternatives":2,"ages":{"rest":1},"social_counts":{"completed":4,"refused":2,"cancelled":1}}'
    $social = '{"minilife_duo":{"version":1,"generation":8,"last_seq":7,"actors":{"princess":'+$actor+',"pet":'+$actor+'}}}'
    $ring = '{"environmental_memory":{"version":1,"generation":3,"ring":{"princess":{"weight":0.65,"wait_s":13},"pet":{"weight":0.55,"wait_s":21}}}}'
    [IO.File]::WriteAllText("$src\memory.json",$social)
    [IO.File]::WriteAllText("$src\environmental_memory.json",$ring)
    $tool = "$PSScriptRoot\Migrar-Par70Para82.ps1"
    & $tool -ConfirmarOrigem70EJogosFechados
    & $tool -ConfirmarOrigem70EJogosFechados -Copiar
    foreach ($name in 'memory.json','environmental_memory.json') {
        $hash = (Get-FileHash "$src\$name").Hash
        if ($hash -cne (Get-FileHash "$dst\$name").Hash -or $hash -cne (Get-FileHash "$archive\$name").Hash -or
            $hash -cne [IO.File]::ReadAllText("$archive\$name.sha256")) { throw 'Integridade antes da abertura.' }
    }
    $roaming = $env:APPDATA
    function Probe($mode) {
        try {
            $env:MM81_FIXTURE = $local
            $env:MINIMUNDOS_LAUNCHER_ROOT = $root
            $env:MINIMUNDOS_LAUNCHER_SHA = $multi
            $env:APPDATA = Join-Path $common $multi
            $env:LOCALAPPDATA = [IO.Directory]::CreateDirectory("$root\cache\minimundos\$multi").FullName
            $game = Join-Path $root "versions\minimundos\$multi\game"
            if ($mode -eq 'writer') { Run $Godot @('--headless','--path',$game,'--import') }
            Run $Godot @('--headless','--fixed-fps','60','--path',$game,'--script',"$PSScriptRoot\tests\Importacao81.gd",'--',$mode)
        } finally {
            $env:APPDATA = $roaming
            $env:LOCALAPPDATA = $local
            $env:MINIMUNDOS_LAUNCHER_ROOT = $null
            $env:MINIMUNDOS_LAUNCHER_SHA = $null
            $env:MM81_FIXTURE = $null
        }
    }
    Probe writer
    foreach ($mode in 'normal','companion','normal') { Run $exe @($Godot,$mode) }
    Probe reader
    foreach ($name in 'memory.json','environmental_memory.json') {
        if ((Get-FileHash "$src\$name").Hash -cne (Get-FileHash "$archive\$name").Hash) { throw 'Origem alterada pela candidata.' }
    }
    Run $exe @($Godot,'70')
    Run $exe @($Godot,'59')
    if ($Interativo) { Run "$PSScriptRoot\Abrir Launcher.cmd" @('--owner-test') }
    "PASS sessoes #81, retorno #70 e #59. Evidencia em $root\logs\launcher.log"
} finally { $env:APPDATA,$env:LOCALAPPDATA,$env:RING_TEST_ROOT = $prior }
