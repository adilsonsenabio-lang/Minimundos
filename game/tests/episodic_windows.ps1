param(
    [Parameter(Mandatory = $true)][string]$Godot,
    [ValidateSet('Fixtures', 'Benchmark', 'OwnerTest')][string]$Mode = 'Fixtures'
)

$ErrorActionPreference = 'Stop'
$Godot = (Resolve-Path -LiteralPath $Godot).Path
$game = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$scene = 'res://pilot/episodic/episodic.tscn'
$previous = @{}
$variables = 'APPDATA', 'LOCALAPPDATA', 'FLOWERS_TEST_ROOT', 'MINIMUNDOS_LAUNCHER_ROOT', 'MINIMUNDOS_LAUNCHER_SHA'
foreach ($name in $variables) {
    $previous[$name] = [Environment]::GetEnvironmentVariable($name, 'Process')
}

function New-SyntheticProfile {
    $temp = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
    for ($parent = Get-Item -LiteralPath $temp; $parent; $parent = $parent.Parent) {
        if ($parent.Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw 'The temporary directory traverses a reparse point.'
        }
    }
    $testRoot = Join-Path $temp ('minimundos-issue84-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $testRoot | Out-Null
    $env:FLOWERS_TEST_ROOT = $testRoot
    $env:APPDATA = Join-Path $testRoot 'roaming'
    $env:LOCALAPPDATA = Join-Path $testRoot 'local'
    New-Item -ItemType Directory -Path $env:APPDATA, $env:LOCALAPPDATA | Out-Null
    Write-Host "Synthetic logs: $testRoot"
    return $testRoot
}

function Invoke-Godot84 {
    param([string]$LogName, [string[]]$Options, [string]$Expected, [int]$ExitCode = 0)
    $log = Join-Path $env:FLOWERS_TEST_ROOT "$LogName.log"
    & $Godot --path $game --log-file $log @Options | Out-Null
    $actual = $LASTEXITCODE
    $entries = Get-Content -LiteralPath $log -Encoding utf8
    $errors = $entries | Where-Object {
        $_ -match 'ERROR:|Parse Error:' -and
        $_ -notmatch '^ERROR: Failed to read the root certificate store\.$' -and
        ($ExitCode -ne 2 -or $_ -notmatch '^ERROR: Piloto epis.dico exige o perfil sint.tico exclusivo do roteiro #84\.$')
    }
    if ($actual -ne $ExitCode -or $errors -or ($Expected -and -not ($entries -match $Expected))) {
        $entries | Select-Object -Last 30 | Write-Host
        throw "Godot failed in $LogName (exit $actual). See $log"
    }
    if ($Expected) { $entries -match $Expected | Write-Host }
    if ($entries -match 'Failed to read the root certificate store') {
        Write-Host "$LogName reported the Windows CA store error."
    }
    Write-Host "$LogName exit=$actual"
}

try {
    Remove-Item Env:MINIMUNDOS_LAUNCHER_ROOT, Env:MINIMUNDOS_LAUNCHER_SHA -ErrorAction SilentlyContinue
    $testRoot = New-SyntheticProfile
    & $Godot --version | Out-Host
    Invoke-Godot84 -LogName import -Options @('--headless', '--import')
    $companion = @('--windowed', '--resolution', '480x270', '--always-on-top')
    switch ($Mode) {
        'Fixtures' {
            $headless = @('--headless', '--fixed-fps', '60', '--quit-after', '12000')
            Invoke-Godot84 -LogName clean -Options @('--headless', '--fixed-fps', '60', '--quit-after', '180', $scene)
            $testRoot = New-SyntheticProfile
            $env:MINIMUNDOS_LAUNCHER_SHA = '990ca4a185f9d65a45c223f9f2d33daf78599a16'
            $refused = 'Piloto epis.dico exige o perfil sint.tico exclusivo do roteiro #84'
            Invoke-Godot84 -LogName reject-launcher -Options ($headless + $scene) -Expected $refused -ExitCode 2
            Remove-Item Env:MINIMUNDOS_LAUNCHER_SHA
            $env:LOCALAPPDATA = Join-Path $testRoot 'other-local'
            New-Item -ItemType Directory -Path $env:LOCALAPPDATA | Out-Null
            Invoke-Godot84 -LogName reject-local -Options ($headless + $scene) -Expected $refused -ExitCode 2
            $env:LOCALAPPDATA = Join-Path $testRoot 'local'
            $data = Join-Path $env:APPDATA 'Godot/app_userdata/MiniMundos'
            New-Item -ItemType Directory -Path $data -Force | Out-Null
            $decoy = Join-Path $testRoot 'decoy'
            New-Item -ItemType Directory -Path $decoy | Out-Null
            New-Item -ItemType Junction -Path (Join-Path $data 'minilife_episodic_test_r3') -Target $decoy | Out-Null
            Invoke-Godot84 -LogName reject-junction -Options ($headless + $scene) -Expected $refused -ExitCode 2
            if (Get-ChildItem -LiteralPath $decoy -Force) { throw 'The rejected junction target was written.' }
            if (Get-ChildItem -LiteralPath $env:APPDATA -File -Recurse -Filter '*.json') {
                throw 'A rejected launch wrote memory files.'
            }
            foreach ($fixture in 'events', 'choices', 'writer', 'reader', 'corrupt-reader', 'recovery-reader', 'capacity-writer', 'capacity-reader') {
                if ($fixture -in @('events','choices','writer','capacity-writer')) { $testRoot = New-SyntheticProfile }
                if ($fixture -eq 'corrupt-reader') {
                    $episodeFile = Join-Path $env:APPDATA 'Godot/app_userdata/MiniMundos/minilife_episodic_test_r3/episodic_memory.json'
                    if (-not (Test-Path -LiteralPath $episodeFile)) { throw 'Missing restored episodic file' }
                    [IO.File]::WriteAllText($episodeFile, '{"version":1,"actors":false}')
                }
                Invoke-Godot84 -LogName $fixture -Options ($headless + @('--script', 'res://tests/episodic_smoke.gd', '--', $fixture)) -Expected "^$fixture PASS$"
            }
        }
        'Benchmark' {
            $index = 0
            foreach ($sample in 'base', 'episodic', 'episodic', 'base') {
                $testRoot = New-SyntheticProfile
                $index++
                Invoke-Godot84 -LogName "benchmark-$index" -Options ($companion + @(
                        '--max-fps', '60', '--disable-vsync', '--quit-after', '1050',
                        '--script', 'res://tests/episodic_benchmark.gd', '--', $sample)) -Expected "^${sample} .*PASS$"
            }
        }
        'OwnerTest' {
            foreach ($session in 'owner-1', 'owner-2') {
                Invoke-Godot84 -LogName $session -Options ($companion + @('--max-fps', '30', $scene))
            }
        }
    }
} finally {
    foreach ($name in $variables) {
        [Environment]::SetEnvironmentVariable($name, $previous[$name], 'Process')
    }
}
