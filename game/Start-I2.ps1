param(
    [Parameter(Mandatory=$true)][string]$Godot,
    [ValidatePattern('^[a-f0-9]{32}$')][string]$ProfileId = ([guid]::NewGuid().ToString('N')),
    [ValidateSet('play','writer','reader','hold','crash')][string]$Mode = 'play',
    [ValidateRange(0,3600)][int]$HeadlessFrames = 0,
    [switch]$PrepareOnly
)
$ErrorActionPreference='Stop'
$game = $PSScriptRoot
$godot = (Resolve-Path -LiteralPath $Godot).Path
$envKeys='APPDATA','LOCALAPPDATA','MINIMUNDOS_I2_ROOT','MINIMUNDOS_I2_ID','MINIMUNDOS_I2_ENTRY_CONTRACT'
$old=@{}; foreach($k in $envKeys){ $old[$k]=[Environment]::GetEnvironmentVariable($k,'Process') }
function Assert-Plain([string]$path) {
    $full=[IO.Path]::GetFullPath($path)
    if($full -cne $path -or $full -notmatch '^[A-Za-z]:\\' -or $full.Substring(2).Contains(':') -or $full.Contains('~')){
        throw 'I2 noncanonical Windows path'
    }
    for($item=Get-Item -LiteralPath $full -Force; $item; $item=$item.Parent){
        if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'I2 reparse path refused'}
        if(!$item.PSIsContainer) {
            if($item.LinkType -eq 'HardLink'){throw 'I2 hard link refused'}
            $item=$item.Directory
            if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'I2 reparse path refused'}
        }
    }
}
$root=$null
try {
    foreach($key in 'FLOWERS_TEST_ROOT','MINIMUNDOS_LAUNCHER_ROOT','MINIMUNDOS_LAUNCHER_SHA','MINIMUNDOS_I2_ENTRY_CONTRACT'){
        if(Test-Path "Env:$key"){throw "I2 disallows existing launcher/synthetic variables"}
    }
    $manifest="$game\pilot\i2\manifest.json"
    $dll="$game\native\lease\minimundos_lease.dll"
    Assert-Plain $manifest; Assert-Plain $dll
    if((Get-FileHash -LiteralPath $manifest).Hash -ne '8B5DFC582BBF2FDB3EEE9AAADE88BE9DBBDC7593353C87FBB155891D4A1C828C'){throw 'I2 manifest identity refused'}
    $m=Get-Content -LiteralPath $manifest -Raw | ConvertFrom-Json
    if((Get-FileHash -LiteralPath $dll).Hash.ToLowerInvariant() -cne $m.dll_sha256){throw 'I2 DLL identity refused'}
    $temp=[IO.Path]::GetTempPath().TrimEnd('\')
    Assert-Plain $temp
    $root=Join-Path $temp ($m.root_prefix+$ProfileId)
    $roam=Join-Path $root 'roaming'
    $local=Join-Path $root 'local'
    $profile=Join-Path $roam ("Godot\app_userdata\MiniMundos\"+$m.profile)
    foreach($p in $root,$roam,$local,(Join-Path $roam 'Godot'),(Join-Path $roam 'Godot\app_userdata'),(Join-Path $roam 'Godot\app_userdata\MiniMundos'),$profile){
        if(Test-Path -LiteralPath $p){Assert-Plain $p; if(!(Test-Path -LiteralPath $p -PathType Container)){throw 'I2 directory required'}}
        else{New-Item -ItemType Directory -Path $p | Out-Null; Assert-Plain $p}
    }
    foreach($item in Get-ChildItem -LiteralPath $profile -Force){ Assert-Plain $item.FullName; if($item.PSIsContainer){throw 'I2 unexpected nested directory'} }
    $env:APPDATA=$roam; $env:LOCALAPPDATA=$local
    $env:MINIMUNDOS_I2_ROOT=$root.Replace('\','/')
    $env:MINIMUNDOS_I2_ID=$m.candidate
    $env:MINIMUNDOS_I2_ENTRY_CONTRACT='wrapper-i2.2'
    $log=Join-Path $root ('i2-'+[guid]::NewGuid().ToString('N')+'.log')
    $opts=@('--path',$game,'--log-file',$log)
    if($Mode -ne 'play' -or $HeadlessFrames -gt 0){$opts+=@('--headless','--fixed-fps','60')}
    if($HeadlessFrames -gt 0){$opts+=@('--quit-after',"$HeadlessFrames")}
    if($PrepareOnly){
        $opts=@('--path',$game,'--log-file',$log,'--headless','--import')
    }elseif($Mode -eq 'play'){$opts+=@($m.entry)}else{$opts+=@('--script','res://tests/i2_smoke.gd','--',$Mode)}
    Write-Output "I2.2 PRECHECK PASS mode=$Mode prepare=$([bool]$PrepareOnly)"
    & $Godot @opts
    $code=$LASTEXITCODE
    Write-Output "I2.2 ENGINE EXIT code=$code"
    if($code -eq 0 -and (!(Test-Path -LiteralPath $log) -or (Select-String -LiteralPath $log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script' -Quiet))){exit 4}
    exit $code
} catch {
    Write-Output ('I2 LAUNCHER REFUSED: '+$_.Exception.Message)
    exit 2
} finally {foreach($key in $envKeys){if($null -eq $old[$key]){Remove-Item -LiteralPath "Env:$key" -ErrorAction SilentlyContinue}else{[Environment]::SetEnvironmentVariable($key,$old[$key],'Process')}}}

