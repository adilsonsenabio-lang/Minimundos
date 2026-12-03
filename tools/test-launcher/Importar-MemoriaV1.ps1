# Windows PowerShell. Executar somente após confirmar a origem direta do PR 59.
[CmdletBinding()]
param([switch]$ConfirmarOrigem59ELaboratoriosFechados)
$ErrorActionPreference = 'Stop'
if (!$ConfirmarOrigem59ELaboratoriosFechados) { throw 'Confirme a origem #59 e o fechamento dos dois laboratórios.' }

Add-Type -AssemblyName System.Runtime.Serialization
if (!('MemoryV1Lock' -as [type])) {
    Add-Type 'using System.Runtime.InteropServices;
    public static class MemoryV1Lock {
        [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
        public static extern bool CreateDirectory(string path, System.IntPtr security);
    }'
}
function Check-Path([string]$path, [bool]$create) {
    $parent = [IO.Path]::GetDirectoryName($path)
    if ($parent) { Check-Path $parent $create }
    try { $attributes = [IO.File]::GetAttributes($path) }
    catch [IO.FileNotFoundException] {
        if (!$create) { throw }
        [void][IO.Directory]::CreateDirectory($path)
        $attributes = [IO.File]::GetAttributes($path)
    }
    if (($attributes -band [IO.FileAttributes]::ReparsePoint) -or !($attributes -band [IO.FileAttributes]::Directory)) {
        throw 'Diretório protegido.'
    }
}
function Check-Keys($node, [string[]]$keys) {
    if ($node.GetAttribute('type') -cne 'object' -or $node.ChildNodes.Count -ne $keys.Count) { throw 'Campos inválidos.' }
    foreach ($key in $keys) { if ($node.SelectNodes($key).Count -ne 1) { throw 'Campos inválidos.' } }
}
function Check-Number($node, $low, $high, [bool]$integer) {
    if ($node.GetAttribute('type') -cne 'number') { throw 'Tipo numérico inválido.' }
    $v = [double]::Parse($node.InnerText, [Globalization.CultureInfo]::InvariantCulture)
    if ([double]::IsNaN($v) -or $v -lt $low -or $v -gt $high -or ($integer -and $v -ne [Math]::Floor($v))) { throw 'Valor fora do contrato.' }
}
function Read-Snapshot($path) {
    $a = [IO.File]::GetAttributes($path)
    if ($a -band ([IO.FileAttributes]::Directory -bor [IO.FileAttributes]::ReadOnly -bor [IO.FileAttributes]::ReparsePoint)) { throw 'Arquivo protegido.' }
    $stream = [IO.File]::OpenRead($path)
    try {
        if ($stream.Length -gt 65536) { throw 'Tamanho inválido.' }
        $bytes = [IO.BinaryReader]::new($stream).ReadBytes([int]$stream.Length)
    } finally { $stream.Dispose() }
    $reader = [Runtime.Serialization.Json.JsonReaderWriterFactory]::CreateJsonReader($bytes, 0, $bytes.Length, [Text.UTF8Encoding]::new($false,$true), [Xml.XmlDictionaryReaderQuotas]::new(), $null)
    $xml = [xml]::new()
    try { $xml.Load($reader) } finally { $reader.Dispose() }
    $root = $xml.DocumentElement
    Check-Keys $root @('minilife_duo')
    $s = $root.minilife_duo
    Check-Keys $s @('version','generation','last_seq','actors')
    Check-Number $s.version 1 1 $true
    Check-Number $s.generation 0 2147483647 $true
    Check-Number $s.last_seq 0 2147483647 $true
    Check-Keys $s.actors @('princess','pet')
    foreach ($actor in $s.actors.ChildNodes) {
        Check-Keys $actor @('company_weight','learning_wait_s','alternatives','ages','social_counts')
        Check-Number $actor.company_weight 0.25 0.85 $false
        Check-Number $actor.learning_wait_s 0 30 $false
        Check-Number $actor.alternatives 0 3 $true
        $keys = @($actor.ages.ChildNodes | ForEach-Object { $_.LocalName })
        Check-Keys $actor.ages $keys
        foreach ($k in $keys) {
            if ($k -cnotin @('company','rest','explore')) { throw 'Atividade inválida.' }
            Check-Number $actor.ages.$k 0 3 $true
        }
        Check-Keys $actor.social_counts @('completed','refused','cancelled')
        foreach ($n in $actor.social_counts.ChildNodes) { Check-Number $n 0 9999 $true }
    }
    return @{ bytes=$bytes; generation=[double]$s.generation.InnerText; seq=[double]$s.last_seq.InnerText }
}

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