# Inspecao por padrao. A confirmacao presencial e obrigatoria para copiar.
[CmdletBinding()]
param([switch]$Copiar, [switch]$ConfirmarOrigem59EJogosFechados)
$ErrorActionPreference = 'Stop'
if (!$ConfirmarOrigem59EJogosFechados) { throw 'Confirme proveniencia #59 e fechamento dos jogos e Launchers.' }
. "$PSScriptRoot\SnapshotV1.ps1"

if ($env:LOCALAPPDATA -notmatch '^[A-Za-z]:\\' -or
    [IO.Path]::GetFullPath($env:LOCALAPPDATA) -cne $env:LOCALAPPDATA) { throw 'LOCALAPPDATA local absoluto obrigatorio.' }
$root = Join-Path $env:LOCALAPPDATA 'MiniMundos\TestLauncher'
$profiles = Join-Path $root 'saves\minimundos'
$source = Join-Path $profiles '64882b5e2a03587081c7a8dabd6dd0518912b2f2\Godot\app_userdata\MiniMundos\minilife_duo_v1'
$profile = Join-Path $profiles '913e07f72ea1f5411089ab39a8c581ff0110d58d'
$relative = 'Godot\app_userdata\MiniMundos\minilife_ring_persistent_v1'
$destination = Join-Path $profile $relative
$archive = Join-Path $root 'backup-social-59-para-70'
$main = Join-Path $source 'memory.json'
$locks = @()
$launcher = $null

function Names($path) {
    foreach ($entry in [IO.Directory]::GetFileSystemEntries($path)) { [IO.Path]::GetFileName($entry) }
}
function Check-Destination([string[]]$allowed) {
    $parent = $profiles
    foreach ($segment in @([IO.Path]::GetFileName($profile)) + $relative.Split('\')) {
        if ((Names $parent) -notcontains $segment) { return }
        if ($parent -ne $profiles -and @(Names $parent).Count -ne 1) { throw 'Perfil #70 ocupado.' }
        $parent = Join-Path $parent $segment
        Check-Path $parent $false
        if ($parent -ne $destination -and @(Names $parent).Count -gt 0) {
            $next = $destination.Substring($parent.Length + 1).Split('\')[0]
            if (@(Names $parent | Where-Object { $_ -cne $next }).Count) { throw 'Perfil #70 ocupado.' }
        }
    }
    if (@(Names $destination | Where-Object { $_ -cnotin $allowed }).Count) { throw 'Destino ocupado.' }
}
function Read-Source([string[]]$allowed) {
    if (@(Names $source | Where-Object { $_ -cnotin $allowed }).Count) { throw 'Origem ambigua, pendente ou travada.' }
    $snapshot = Read-Snapshot $main
    if ((Names $source) -contains 'memory.json.bak') {
        $previous = Read-Snapshot (Join-Path $source 'memory.json.bak')
        if ($previous.generation -ge $snapshot.generation -or $previous.seq -gt $snapshot.seq) { throw 'Backup conflitante.' }
    }
    return $snapshot
}
function Check-Engine {
    $marker = Join-Path $root 'engine.txt'
    if ((Names $root) -notcontains 'engine.txt') { return }
    if ([IO.File]::GetAttributes($marker) -band [IO.FileAttributes]::ReparsePoint) { throw 'Marcador de processo redirecionado.' }
    $file = [IO.File]::OpenRead($marker)
    try {
        if ($file.Length -gt 64 -or ![MemoryV1Lock]::SingleLink($file.SafeFileHandle)) { throw 'Marcador de processo invalido.' }
        $reader = [IO.StreamReader]::new($file)
        $value = $reader.ReadToEnd()
    } finally { $file.Dispose() }
    if ($value -notmatch '^([0-9]+):([0-9]+)$') { throw 'Marcador de processo ambiguo.' }
    try { $process = [Diagnostics.Process]::GetProcessById([int]$Matches[1]) }
    catch [ArgumentException] { return }
    try {
        if ($process.StartTime.ToUniversalTime().Ticks -eq [long]$Matches[2]) { throw 'Processo do Launcher em execucao.' }
    } finally { $process.Dispose() }
}
function Reserve($path) {
    if (![MemoryV1Lock]::CreateDirectory($path,[IntPtr]::Zero)) { throw 'Reserva exclusiva recusada.' }
}
function Write-New($path, [byte[]]$bytes) {
    $file = [IO.File]::Open($path,'CreateNew','Write','None')
    try { $file.Write($bytes,0,$bytes.Length); $file.Flush($true) } finally { $file.Dispose() }
}
function Digest([byte[]]$bytes) {
    $hash = [Security.Cryptography.SHA256]::Create()
    try { return [BitConverter]::ToString($hash.ComputeHash($bytes)).Replace('-','') } finally { $hash.Dispose() }
}
function Confirm-Copy($path) {
    $copy = Read-Snapshot $path
    if ((Digest $copy.bytes) -cne $expected -or
        [Convert]::ToBase64String($copy.bytes) -cne [Convert]::ToBase64String($snapshot.bytes)) { throw 'Copia divergente.' }
}
try {
    Check-Path $source $false
    Check-Engine
    $ordinary = @('memory.json','memory.json.bak')
    $snapshot = Read-Source $ordinary
    Check-Destination @()
    if ((Names $root) -contains 'backup-social-59-para-70') { throw 'Backup de migracao existente.' }
    $expected = Digest $snapshot.bytes
    if (!$Copiar) { 'Inspecao concluida. Nenhuma copia realizada.'; return }

    $launcherPath = Join-Path $root 'launcher.lock'
    if ((Names $root) -contains 'launcher.lock') {
        if ([IO.File]::GetAttributes($launcherPath) -band [IO.FileAttributes]::ReparsePoint) { throw 'Trava redirecionada.' }
        $launcher = [IO.File]::Open($launcherPath,'Open','ReadWrite','None')
    } else { $launcher = [IO.File]::Open($launcherPath,'CreateNew','ReadWrite','None') }
    if (![MemoryV1Lock]::SingleLink($launcher.SafeFileHandle)) { throw 'Trava do Launcher vinculada.' }
    Check-Engine
    $srcLock = Join-Path $source 'writer.lock'
    Reserve $srcLock
    $locks += $srcLock
    $snapshot = Read-Source ($ordinary + 'writer.lock')
    if ((Digest $snapshot.bytes) -cne $expected) { throw 'Origem mudou desde a inspecao.' }
    Check-Destination @()
    Check-Path $destination $true
    $destLocks = @('writer.lock','environmental_writer.lock')
    foreach ($name in $destLocks) {
        $path = Join-Path $destination $name
        Reserve $path
        $locks += $path
    }
    Check-Destination $destLocks
    Reserve $archive
    $backup = Join-Path $archive 'memory.json'
    Write-New $backup $snapshot.bytes
    Confirm-Copy $backup
    $receipt = Join-Path $archive 'SHA256.txt'
    Write-New $receipt ([Text.Encoding]::ASCII.GetBytes($expected))
    if ([IO.File]::ReadAllText($receipt) -cne $expected) { throw 'Recibo divergente.' }

    $stageName = 'social-' + [guid]::NewGuid().ToString('N') + '.stage'
    $stage = Join-Path $destination $stageName
    Write-New $stage $snapshot.bytes
    Confirm-Copy $stage
    Confirm-Copy $main
    Check-Destination ($destLocks + $stageName)
    $target = Join-Path $destination 'memory.json'
    [IO.File]::Move($stage,$target)
    Confirm-Copy $target
    'Snapshot social e backup local verificados por esquema, bytes e SHA-256.'
} finally {
    try { foreach ($lock in $locks) { [IO.Directory]::Delete($lock,$false) } }
    finally { if ($launcher) { $launcher.Dispose() } }
}
