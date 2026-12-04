param(
    [Parameter(Mandatory = $true)][string]$Godot,
    [switch]$OwnerTest
)

$ErrorActionPreference = 'Stop'
$Godot = (Resolve-Path -LiteralPath $Godot).Path
$game = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$testRoot = Join-Path ([IO.Path]::GetTempPath()) ('minimundos-issue75-' + [guid]::NewGuid())
$previousApp = $env:APPDATA
$previousLocal = $env:LOCALAPPDATA
$previousTest = $env:FLOWERS_TEST_ROOT

function Confirm-GodotRun($Mode, $ExitCode) {
    $log = Join-Path $testRoot "$Mode.log"
    if ($ExitCode -ne 0 -or (Select-String -LiteralPath $log -Pattern 'SCRIPT ERROR:|Parse Error:' -Quiet)) {
        throw "Godot failed in $Mode. See $log"
    }
}

try {
    $env:FLOWERS_TEST_ROOT = $testRoot
    $env:APPDATA = Join-Path $testRoot 'roaming'
    $env:LOCALAPPDATA = Join-Path $testRoot 'local'
    New-Item -ItemType Directory -Path $env:APPDATA, $env:LOCALAPPDATA | Out-Null
    Write-Output "Synthetic logs: $testRoot"

    & $Godot --headless --path $game --import --log-file (Join-Path $testRoot 'import.log')
    Confirm-GodotRun 'import' $LASTEXITCODE

    if ($OwnerTest) {
        foreach ($mode in 'owner-1', 'owner-2') {
            & $Godot --path $game --log-file (Join-Path $testRoot "$mode.log") res://pilot/flowers/flowers.tscn
            Confirm-GodotRun $mode $LASTEXITCODE
        }
    } else {
        foreach ($mode in 'choices', 'visits', 'writer', 'reader') {
            & $Godot --headless --fixed-fps 60 --path $game --log-file (Join-Path $testRoot "$mode.log") --script res://tests/flowers_smoke.gd -- $mode
            Confirm-GodotRun $mode $LASTEXITCODE
        }
    }
} finally {
    $env:APPDATA = $previousApp
    $env:LOCALAPPDATA = $previousLocal
    $env:FLOWERS_TEST_ROOT = $previousTest
}
