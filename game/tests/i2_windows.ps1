param([Parameter(Mandatory=$true)][string]$Godot)
$ErrorActionPreference='Stop'
$Godot=(Resolve-Path -LiteralPath $Godot).Path
$game=Split-Path $PSScriptRoot -Parent
$launch=Join-Path $game 'Start-I2.ps1'
$pw=(Get-Process -Id $PID).Path
$temp=[IO.Path]::GetTempPath()
$logs=Join-Path $temp ('mm-i2-evidence-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory $logs | Out-Null
"LOGS=$logs"
$A=[guid]::NewGuid().ToString('N'); $B=[guid]::NewGuid().ToString('N')
function Root([string]$id){ Join-Path $temp "minimundos-i2-$id" }
function Profile([string]$id){ Join-Path (Root $id) 'roaming\Godot\app_userdata\MiniMundos\minilife_i2_v1' }
function Four([string]$id){
    $names='memory.json','environmental_memory.json','flower_memory.json','episodic_memory.json'
    ($names | ForEach-Object {(Get-FileHash -LiteralPath (Join-Path (Profile $id) $_)).Hash}) -join ','
}
function Run([string]$tag,[string]$id,[string]$mode,[int]$expected,[string]$pattern,[string]$entry=$launch){
    $log=Join-Path $logs "$tag.log"
    & $pw -NoProfile -File $entry -Godot $Godot -ProfileId $id -Mode $mode -HeadlessFrames 1800 *> $log
    $code=$LASTEXITCODE
    if($code -ne $expected -or !(Select-String -LiteralPath $log -Pattern $pattern -Quiet) -or (Select-String -LiteralPath $log -Pattern 'SCRIPT ERROR|Parse Error' -Quiet)){
        Get-Content -LiteralPath $log -Tail 25
        throw "$tag expected=$expected got=$code"
    }
    "$tag PASS exit=$code"
}
foreach($k in 'FLOWERS_TEST_ROOT','MINIMUNDOS_LAUNCHER_ROOT','MINIMUNDOS_LAUNCHER_SHA'){
    if(Test-Path "Env:$k"){throw 'Use clean testing PowerShell'}
}
Run write-A $A writer 0 'I2 writer PASS'
$hash=Four $A
Run read-A $A reader 0 'I2 reader PASS'
if((Four $A) -ne $hash){throw 'Read changed A'}
$hold=Join-Path $logs 'owner.log'
$held=Start-Process -PassThru -WindowStyle Hidden -FilePath $pw -ArgumentList @('-NoProfile','-File',('"' + $launch + '"'),'-Godot',('"' + $Godot + '"'),'-ProfileId',$A,'-Mode','hold') -RedirectStandardOutput $hold -RedirectStandardError (Join-Path $logs 'owner.err')
try{
    $clock=[Diagnostics.Stopwatch]::StartNew()
    do{
        Start-Sleep -Milliseconds 100
        if($held.HasExited){Get-Content -LiteralPath $hold; throw 'owner exited early'}
        $marker=if(Test-Path -LiteralPath $hold){Select-String -LiteralPath $hold -Pattern '^I2 HELD (\d+)$' | Select-Object -First 1}
    } until($marker -or $clock.ElapsedMilliseconds -gt 12000)
    if(!$marker){throw 'no owner marker'}
    if((Four $A) -ne $hash){throw 'A changed at start of hold'}
    Run refusal-same-profile $A reader 3 'I2 PROFILE BUSY OR UNAVAILABLE'
    Run writer-second-profile $B writer 0 'I2 writer PASS'
    if($held.HasExited){throw 'publisher ended before concurrency comparison'}
    if((Four $A) -ne $hash){throw 'A data changed while A passive and B writing'}
    $candidatePid=[int]$marker.Matches[0].Groups[1].Value
    $target=Get-Process -Id $candidatePid
    if($target.ProcessName -notlike 'Godot*' -or $target.StartTime -lt $held.StartTime){throw 'unexpected controlled test engine'}
    Stop-Process -Id $candidatePid -Force
    if(!$held.WaitForExit(10000)){throw 'test launcher did not exit'}
    if((Four $A) -ne $hash){throw 'crash changed A'}
    Run restore-after-crash $A reader 0 'I2 reader PASS'
    if((Four $A) -ne $hash){throw 'reopen changed A'}
    'OWNER CRASH / RESTORE FOUR / B ISOLATED PASS'
}finally{
    New-Item -ItemType File -Path (Join-Path (Root $A) 'release.test') -Force | Out-Null
    $held.WaitForExit(10000)|Out-Null
}
$bad=[guid]::NewGuid().ToString('N')
try{
    $env:MINIMUNDOS_LAUNCHER_SHA='synthetic-incompatible-channel'
    Run refusal-old-launcher $bad play 2 'I2 disallows existing launcher'
}finally{Remove-Item Env:MINIMUNDOS_LAUNCHER_SHA}
if(Test-Path (Root $bad)){throw 'rejection created profile'}
$decoy=Join-Path $logs 'decoy'; New-Item -Type Directory $decoy | Out-Null
New-Item -Type Junction -Path (Root $bad) -Target $decoy | Out-Null
Run refusal-reparse-profile $bad play 2 'I2 reparse path refused'
if(@(Get-ChildItem $decoy -Force).Count -ne 0){throw 'decoy modified'}
$shadow=Join-Path $logs 'manifest-fixture'
New-Item -Type Directory "$shadow\pilot\i2","$shadow\native\lease" -Force | Out-Null
Copy-Item -LiteralPath $launch -Destination "$shadow\Start-I2.ps1"
Copy-Item -LiteralPath "$game\native\lease\minimundos_lease.dll" -Destination "$shadow\native\lease\minimundos_lease.dll"
Copy-Item -LiteralPath "$game\pilot\i2\manifest.json" -Destination "$shadow\pilot\i2\manifest.json"
Add-Content -LiteralPath "$shadow\pilot\i2\manifest.json" -Value ' '
Run refusal-manifest ([guid]::NewGuid().ToString('N')) play 2 'I2 manifest identity refused' "$shadow\Start-I2.ps1"
Copy-Item -LiteralPath "$game\pilot\i2\manifest.json" -Destination "$shadow\pilot\i2\manifest.json" -Force
[IO.File]::WriteAllText("$shadow\native\lease\minimundos_lease.dll",'test placeholder, must never load')
Run refusal-dll ([guid]::NewGuid().ToString('N')) play 2 'I2 DLL identity refused' "$shadow\Start-I2.ps1"
$baseline=Join-Path $temp ('minimundos-issue84-'+[guid]::NewGuid().ToString('N'))
$oldApp=$env:APPDATA;$oldLocal=$env:LOCALAPPDATA
try {
    $env:APPDATA=Join-Path $baseline 'roaming'
    $env:LOCALAPPDATA=Join-Path $baseline 'local'
    $env:FLOWERS_TEST_ROOT=$baseline
    New-Item -ItemType Directory -Path $env:APPDATA,$env:LOCALAPPDATA|Out-Null
    & $Godot --headless --fixed-fps 60 --quit-after 120 --path $game res://pilot/episodic/episodic.tscn *> "$logs\legacy.log"
    if($LASTEXITCODE -ne 0 -or (Select-String -LiteralPath "$logs\legacy.log" -Pattern 'SCRIPT ERROR|Parse Error|ADMISSION REFUSED' -Quiet) -or !(Test-Path -LiteralPath "$env:APPDATA\Godot\app_userdata\MiniMundos\minilife_episodic_test_r3\profile-r3.lease")){
        throw 'legacy pilot failed'
    }
    'LEGACY SYNTHETIC ENTRY PASS'
} finally{$env:APPDATA=$oldApp;$env:LOCALAPPDATA=$oldLocal;Remove-Item Env:FLOWERS_TEST_ROOT}
'I2 MATRIX PASS'

