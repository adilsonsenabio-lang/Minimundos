Add-Type -AssemblyName System.Runtime.Serialization
if (!('MemoryV1Lock' -as [type])) {
    Add-Type 'using System.Runtime.InteropServices;
    public static class MemoryV1Lock {
        [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
        public static extern bool CreateDirectory(string path, System.IntPtr security);
        [StructLayout(LayoutKind.Sequential)]
        private struct Info {
            public uint attributes;
            public System.Runtime.InteropServices.ComTypes.FILETIME created, accessed, written;
            public uint volume, sizeHigh, sizeLow, links, indexHigh, indexLow;
        }
        [DllImport("kernel32.dll", SetLastError=true)]
        private static extern bool GetFileInformationByHandle(Microsoft.Win32.SafeHandles.SafeFileHandle handle, out Info info);
        public static bool SingleLink(Microsoft.Win32.SafeHandles.SafeFileHandle handle) {
            Info info;
            return GetFileInformationByHandle(handle, out info) && info.links == 1;
        }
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
function Read-Snapshot($path, [switch]$Ambiental) {
    $a = [IO.File]::GetAttributes($path)
    if ($a -band ([IO.FileAttributes]::Directory -bor [IO.FileAttributes]::ReadOnly -bor [IO.FileAttributes]::ReparsePoint)) { throw 'Arquivo protegido.' }
    $stream = [IO.File]::OpenRead($path)
    try {
        if (![MemoryV1Lock]::SingleLink($stream.SafeFileHandle)) { throw 'Arquivo vinculado ou inacessivel.' }
        if ($stream.Length -gt 65536) { throw 'Tamanho inválido.' }
        $bytes = [IO.BinaryReader]::new($stream).ReadBytes([int]$stream.Length)
    } finally { $stream.Dispose() }
    $json = [Text.UTF8Encoding]::new($false,$true).GetString($bytes)
    # O contrato aceita apenas objetos, chaves ASCII conhecidas e numeros JSON.
    # O leitor XML verifica tambem o aninhamento e conserva chaves duplicadas.
    $ws = '[ \t\r\n]*'
    $key = '"[a-z_]+"'
    $number = '-?(?:0|[1-9][0-9]*)(?:\.[0-9]+)?(?:[eE][+-]?[0-9]+)?'
    $token = "(?:\{(?=$ws(?:$key|\}))|$key(?=$ws\x3a)|\x3a(?=$ws(?:\{|-?[0-9]))|$number(?=$ws[,}])|,(?=$ws$key)|\}(?=$ws(?:[,}]|\z)))"
    if (![regex]::IsMatch($json,"\A$ws(?=\{)(?:(?>$token)$ws)+\z")) { throw 'JSON invalido.' }
    $reader = [Runtime.Serialization.Json.JsonReaderWriterFactory]::CreateJsonReader($bytes, 0, $bytes.Length, [Text.UTF8Encoding]::new($false,$true), [Xml.XmlDictionaryReaderQuotas]::new(), $null)
    $xml = [xml]::new()
    try { $xml.Load($reader) } finally { $reader.Dispose() }
    $root = $xml.DocumentElement
    if ($Ambiental) {
        Check-Keys $root @('environmental_memory')
        $s = $root.environmental_memory
        Check-Keys $s @('version','generation','ring')
        Check-Number $s.version 1 1 $true
        Check-Number $s.generation 0 2147483647 $true
        Check-Keys $s.ring @('princess','pet')
        foreach ($actor in $s.ring.ChildNodes) {
            Check-Keys $actor @('weight','wait_s')
            Check-Number $actor.weight 0.50 0.85 $false
            Check-Number $actor.wait_s 0 30 $false
        }
        return @{bytes=$bytes; generation=[double]$s.generation.InnerText}
    }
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
function Open-LauncherLock {
    $launcherPath = Join-Path $root 'launcher.lock'
    if ((Names $root) -contains 'launcher.lock') {
        if ([IO.File]::GetAttributes($launcherPath) -band [IO.FileAttributes]::ReparsePoint) { throw 'Trava redirecionada.' }
        $launcher = [IO.File]::Open($launcherPath,'Open','ReadWrite','None')
    } else { $launcher = [IO.File]::Open($launcherPath,'CreateNew','ReadWrite','None') }
    if (![MemoryV1Lock]::SingleLink($launcher.SafeFileHandle)) { $launcher.Dispose(); throw 'Trava do Launcher vinculada.' }
    return $launcher
}

function Names($path) {
    foreach ($entry in [IO.Directory]::GetFileSystemEntries($path)) { [IO.Path]::GetFileName($entry) }
}
