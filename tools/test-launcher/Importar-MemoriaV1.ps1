# Windows PowerShell. Executar somente após confirmar a origem direta do PR 59.
[CmdletBinding()]
param([switch]$ConfirmarOrigem59ELaboratoriosFechados)
$ErrorActionPreference = 'Stop'
if (!$ConfirmarOrigem59ELaboratoriosFechados) { throw 'Confirme a origem #59 e o fechamento dos dois laboratórios.' }

. "$PSScriptRoot\SnapshotV1.ps1"

$sha = '64882b5e2a03587081c7a8dabd6dd0518912b2f2'
$namespace = 'Godot\app_userdata\MiniMundos\minilife_duo_v1'
$source = Join-Path $env:APPDATA $namespace
$destination = Join-Path $env:LOCALAPPDATA "MiniMundos\TestLauncher\saves\minimundos\$sha\$namespace"
$locks = @()
try {
    foreach ($folder in @($source,$destination)) {
        Check-Path $folder ($folder -eq $destination)
        $lock = Join-Path $folder 'writer.lock'
        if (![MemoryV1Lock]::CreateDirectory($lock,[IntPtr]::Zero)) { throw 'Trava ou acesso negado.' }
        $locks += $lock
    }
    foreach ($entry in [IO.Directory]::GetFileSystemEntries($destination)) {
        if ($entry -ne $locks[1]) { throw 'Destino ocupado.' }
    }
    foreach ($entry in [IO.Directory]::GetFileSystemEntries($source)) {
        if ([IO.Path]::GetFileName($entry) -cnotin @('writer.lock','memory.json','memory.json.bak')) { throw 'Origem requer revisão pelo fluxo #55.' }
    }
    $snapshot = Read-Snapshot (Join-Path $source 'memory.json')
    $backup = Join-Path $source 'memory.json.bak'
    if ([IO.Directory]::GetFileSystemEntries($source) -contains $backup) {
        $previous = Read-Snapshot $backup
        if ($previous.generation -ge $snapshot.generation -or $previous.seq -gt $snapshot.seq) { throw 'Backup conflitante.' }
    }
    $stage = Join-Path $destination ('import-' + [guid]::NewGuid().ToString('N'))
    $output = [IO.File]::Open($stage,'CreateNew','Write','None')
    try { $output.Write($snapshot.bytes,0,$snapshot.bytes.Length); $output.Flush($true) } finally { $output.Dispose() }
    $target = Join-Path $destination 'memory.json'
    foreach ($file in @($stage,$target)) {
        if ($file -eq $target) { [IO.File]::Move($stage,$target) }
        $copy = Read-Snapshot $file
        if ([Convert]::ToBase64String($copy.bytes) -cne [Convert]::ToBase64String($snapshot.bytes)) { throw 'Releitura divergente.' }
    }
    'Memória V1 copiada e verificada.'
} finally {
    foreach ($lock in $locks) { [IO.Directory]::Delete($lock,$false) }
}