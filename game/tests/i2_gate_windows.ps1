param([Parameter(Mandatory=$true)][string]$Godot)
$ErrorActionPreference='Stop'
$game=Split-Path $PSScriptRoot -Parent
$temp=[IO.Path]::GetTempPath()
$envNames='APPDATA','LOCALAPPDATA','MINIMUNDOS_I2_ROOT','MINIMUNDOS_I2_ID'
$old=@{}; foreach($k in $envNames){$old[$k]=[Environment]::GetEnvironmentVariable($k,'Process')}
try{
    foreach($test in 'missing-identity','no-wrapper'){
        $root=Join-Path $temp ('minimundos-i2-'+[guid]::NewGuid().ToString('N'))
        $env:MINIMUNDOS_I2_ROOT=$root.Replace('\','/')
        $env:APPDATA=Join-Path $root 'roaming'
        $env:LOCALAPPDATA=Join-Path $root 'local'
        $profile=Join-Path $env:APPDATA 'Godot\app_userdata\MiniMundos\minilife_i2_v1'
        New-Item -ItemType Directory -Force $profile,$env:LOCALAPPDATA | Out-Null
        if($test -eq 'missing-identity'){Remove-Item Env:MINIMUNDOS_I2_ID -ErrorAction SilentlyContinue}else{
            $env:MINIMUNDOS_I2_ID='minimundos-r3-i2-v1'

            New-Item -ItemType Directory -Force $env:LOCALAPPDATA | Out-Null
        }
        $log=Join-Path $root 'direct-gate.log'
        & $Godot --headless --fixed-fps 60 --quit-after 60 --path $game --log-file $log res://pilot/i2/i2.tscn | Out-Null
        $code=$LASTEXITCODE
        if($code -ne 2 -or !(Select-String -LiteralPath $log -SimpleMatch -Pattern 'I2 ADMISSION REFUSED' -Quiet) -or @(Get-ChildItem -LiteralPath $profile -Force).Count -ne 0){throw "I2 direct gate failed: $test / $code"}
        "DIRECT $test PASS, profile unchanged"
    }
}finally{foreach($k in $envNames){[Environment]::SetEnvironmentVariable($k,$old[$k],'Process')}}

