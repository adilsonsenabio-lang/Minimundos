[CmdletBinding()]
param([switch]$Copiar, [switch]$ConfirmarOrigem70EJogosFechados)
$ErrorActionPreference = 'Stop'
if (!$ConfirmarOrigem70EJogosFechados) { throw 'Confirme a origem #70 e o fechamento dos jogos e Launchers.' }
. "$PSScriptRoot\SnapshotV1.ps1"
if ($env:LOCALAPPDATA -notmatch '^[A-Za-z]:\\' -or [IO.Path]::GetFullPath($env:LOCALAPPDATA) -cne $env:LOCALAPPDATA) {
    throw 'LOCALAPPDATA local absoluto obrigatorio.'
}
$sha = '990ca4a185f9d65a45c223f9f2d33daf78599a16'
$root = Join-Path $env:LOCALAPPDATA 'MiniMundos\TestLauncher'
$profiles = Join-Path $root 'saves\minimundos'
$source = Join-Path $profiles '913e07f72ea1f5411089ab39a8c581ff0110d58d\Godot\app_userdata\MiniMundos\minilife_ring_persistent_v1'
$target = Join-Path $profiles $sha
$relative = 'Godot\app_userdata\MiniMundos\minilife_multi_persistent_v1'
$archive = Join-Path $root 'backup-par-70-para-82'
$stage = Join-Path $archive 'perfil.stage'
$stageData = Join-Path $stage $relative
$files = @('memory.json','environmental_memory.json')
$sourceLocks = @('writer.lock','environmental_writer.lock')
$owned = [Collections.Generic.Stack[string]]::new()
$launcher = $null

function Read-Pair([string[]]$locks) {
    Check-Path $source $false
    $allowed = $files + @('memory.json.bak','environmental_memory.json.bak') + $locks
    if (@(Names $source | Where-Object { $_ -cnotin $allowed }).Count) { throw 'Origem pendente, travada ou ambigua.' }
    $pair = @{}
    foreach ($name in $files) {
        $path = Join-Path $source $name
        $environmental = $name -ceq 'environmental_memory.json'
        $snap = Read-Snapshot $path -Ambiental:$environmental
        if ((Names $source) -ccontains "$name.bak") {
            $bak = Read-Snapshot "$path.bak" -Ambiental:$environmental
            if ($bak.generation -ge $snap.generation -or (!$environmental -and $bak.seq -gt $snap.seq)) { throw 'Backup conflitante.' }
        }
        $pair[$name] = $snap.bytes
    }
    return $pair
}
function Require-Vacant {
    if ((Names $profiles) -contains $sha -or (Names $root) -contains 'backup-par-70-para-82') { throw 'Perfil ou backup de migracao ocupado.' }
}
function Compare-Bytes($bytes,$expected) {
    if ([Convert]::ToBase64String($bytes) -cne [Convert]::ToBase64String($expected) -or (Digest $bytes) -cne (Digest $expected)) { throw 'Bytes divergentes.' }
}
function Verify-File($dir,$name) {
    $copy = Read-Snapshot (Join-Path $dir $name) -Ambiental:($name -ceq 'environmental_memory.json')
    Compare-Bytes $copy.bytes $expected[$name]
}
function Own-Lock($dir,$name) {
    $path = Join-Path $dir $name
    Reserve $path
    $owned.Push($path)
}


try {
    Check-Path $source $false
    Check-Engine
    Require-Vacant
    $expected = Read-Pair @()
    if (!$Copiar) { 'Inspecao concluida. Dois principais V1 validados.'; return }
    $launcher = Open-LauncherLock
    Check-Engine
    Require-Vacant
    foreach ($name in $sourceLocks) { Own-Lock $source $name }
    $pair = Read-Pair $sourceLocks
    foreach ($name in $files) { Compare-Bytes $pair[$name] $expected[$name] }
    Reserve $archive
    Check-Path $stageData $true
    foreach ($name in ($sourceLocks + 'flower_writer.lock')) { Own-Lock $stageData $name }
    foreach ($name in $files) {
        Write-New (Join-Path $archive $name) $expected[$name]
        Verify-File $archive $name
        $receipt = Join-Path $archive "$name.sha256"
        $hash = Digest $expected[$name]
        Write-New $receipt ([Text.Encoding]::ASCII.GetBytes($hash))
        if ([IO.File]::ReadAllText($receipt) -cne $hash) { throw 'Recibo divergente.' }
        Write-New (Join-Path $stageData $name) $expected[$name]
        Verify-File $stageData $name
    }
    foreach ($name in $files) { Verify-File $source $name }
    # Solta somente as tres reservas privadas do staging, sob a trava global.
    while ($owned.Count -gt $sourceLocks.Count) { [IO.Directory]::Delete($owned.Pop(),$false) }
    [IO.Directory]::Move($stage,$target)
    foreach ($name in $files) { Verify-File (Join-Path $target $relative) $name }
    Write-New (Join-Path $archive 'concluida.txt') ([Text.Encoding]::ASCII.GetBytes($sha))
    'Copia concluida. Dois principais, backups e recibos verificados.'
} finally {
    try { while ($owned.Count) { [IO.Directory]::Delete($owned.Pop(),$false) } }
    finally { if ($launcher) { $launcher.Dispose() } }
}
