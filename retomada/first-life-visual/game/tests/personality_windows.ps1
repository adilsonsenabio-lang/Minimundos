param(
    [Parameter(Mandatory = $true)][string]$Godot,
    [switch]$OwnerTest
)

$ErrorActionPreference = 'Stop'
$Godot = (Resolve-Path -LiteralPath $Godot).Path
$game = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$testRoot = Join-Path ([IO.Path]::GetTempPath()) ('minimundos-issue73-' + [guid]::NewGuid())
$previousApp = $env:APPDATA
$previousLocal = $env:LOCALAPPDATA
$previousTest = $env:PERSONALITY_TEST_ROOT

try {
    $env:PERSONALITY_TEST_ROOT = $testRoot
    $env:APPDATA = Join-Path $testRoot 'roaming'
    $env:LOCALAPPDATA = Join-Path $testRoot 'local'
    New-Item -ItemType Directory -Path $env:APPDATA, $env:LOCALAPPDATA | Out-Null
    Write-Output "Logs sintéticos: $testRoot"

    & $Godot --headless --path $game --import --log-file (Join-Path $testRoot 'import.log')
    if ($LASTEXITCODE -ne 0) { throw 'Falha na importação.' }

    if ($OwnerTest) {
        foreach ($mode in 'owner-1', 'owner-2') {
            & $Godot --path $game --log-file (Join-Path $testRoot "$mode.log") res://pilot/personality/personality.tscn
            if ($LASTEXITCODE -ne 0 -or (Select-String -LiteralPath (Join-Path $testRoot "$mode.log") -Pattern "SCRIPT ERROR:" -Quiet)) { throw "Falha em $mode." }
        }
    } else {
        foreach ($mode in 'decisions', 'observe', 'writer', 'reader') {
            & $Godot --headless --fixed-fps 60 --path $game --log-file (Join-Path $testRoot "$mode.log") --script res://tests/personality_smoke.gd -- $mode
            if ($LASTEXITCODE -ne 0 -or (Select-String -LiteralPath (Join-Path $testRoot "$mode.log") -Pattern "SCRIPT ERROR:" -Quiet)) { throw "Falha em $mode." }
        }
    }
} finally {
    $env:APPDATA = $previousApp
    $env:LOCALAPPDATA = $previousLocal
    $env:PERSONALITY_TEST_ROOT = $previousTest
}
