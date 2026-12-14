param(
    [Parameter(Mandatory = $true)][string]$Godot,
    [switch]$OwnerTest,
    [switch]$Capture,
    [switch]$P1Capture,
    [switch]$P22Trace
)

$ErrorActionPreference = 'Stop'
if (@($OwnerTest, $Capture, $P1Capture, $P22Trace).Where({ $_ }).Count -gt 1) { throw 'Escolha apenas um modo.' }
$Godot = (Resolve-Path -LiteralPath $Godot).Path
$game = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$tempRoot = (Resolve-Path -LiteralPath $env:TEMP).Path.TrimEnd('\')
if ($tempRoot -cne (Join-Path $env:USERPROFILE 'AppData\Local\Temp')) { throw 'TEMP fora do perfil Windows esperado.' }
$previousRoaming = $env:APPDATA
$previousLocal = $env:LOCALAPPDATA
$previousRoot = $env:MINIMUNDOS_FIRST_LIFE_TEST_ROOT
$fixture = 'res://tests/first_life_integration.gd'

for ($directory = Get-Item -LiteralPath $tempRoot; $null -ne $directory; $directory = $directory.Parent) {
    if ($directory.Attributes -band [IO.FileAttributes]::ReparsePoint) {
        throw "TEMP redirecionado: $($directory.FullName)"
    }
}

function New-FirstLifeProfile {
    $profile = Join-Path $tempRoot ('MiniMundos-FirstLife-P0-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $profile | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $profile 'roaming'), (Join-Path $profile 'local') | Out-Null
    return $profile
}

function Invoke-FirstLife($Profile, $Name, [string[]]$Options, [string]$Expected = '') {
    $env:MINIMUNDOS_FIRST_LIFE_TEST_ROOT = $Profile
    $env:APPDATA = Join-Path $Profile 'roaming'
    $env:LOCALAPPDATA = Join-Path $Profile 'local'
    $log = Join-Path $Profile "$Name.log"
    Write-Host "$Name   $log"
    & $Godot --path $game --log-file $log @Options
    $result = $LASTEXITCODE
    if ($result -ne 0 -or -not (Test-Path -LiteralPath $log)) {
        throw "Godot retornou $result em $Name. Consulte $log"
    }
    $errors = Select-String -LiteralPath $log -Pattern '(?:ERROR|Parse Error):' |
        Where-Object { $_.Line -notmatch '^ERROR: Failed to read the root certificate store\.$' }
    if ($errors -or ($Expected -and -not (Select-String -LiteralPath $log -SimpleMatch $Expected -Quiet))) {
        throw "O log não confirma $Name. Consulte $log"
    }
}

try {
    $version = & $Godot --version
    if ($LASTEXITCODE -ne 0 -or $version -notmatch '^4\.7\.2\.stable\.') {
        throw "Use Godot 4.7.2 estável. Versão encontrada $version"
    }
    $support = New-FirstLifeProfile
    Invoke-FirstLife $support 'import' @('--headless', '--import')
    if ($OwnerTest) {
        $owner = New-FirstLifeProfile
        foreach ($run in 'owner-1','owner-2') {
            Invoke-FirstLife $owner $run @()
        }
    } elseif ($Capture) {
        $window = New-FirstLifeProfile
        Invoke-FirstLife $window 'main-window' @('--resolution','960x540','--quit-after','900') 'First Life: res://world/island.tscn'
        $captureProfile = New-FirstLifeProfile
        Invoke-FirstLife $captureProfile 'capture' @('--resolution','960x540','--quit-after','900','--script',$fixture,'--','capture') 'capture PASS'
    } elseif ($P1Capture) {
        $window = New-FirstLifeProfile
        Invoke-FirstLife $window 'p1-main-window' @('--resolution','960x540','--quit-after','1500') 'First Life: res://world/island.tscn'
        $captureProfile = New-FirstLifeProfile
        Invoke-FirstLife $captureProfile 'p1-capture' @('--resolution','960x540','--script',$fixture,'--','p1-capture') 'p1-capture PASS'
    } elseif ($P22Trace) {
        $traceProfile = New-FirstLifeProfile
        $trace = 'res://tests/p21_autonomy_trace.gd'
        $expected = 'TRACE SHA-256 8b6567cc991f8f222cc0318f1835ad5bf62cd5894275c51f39350c30442de2ef frames=1200 terminals=39'
        Invoke-FirstLife $traceProfile 'p2.2-trace-off' @('--headless','--fixed-fps','60','--quit-after','12000','--script',$trace,'--','autonomy') $expected
    } else {
        $headless = @('--headless','--fixed-fps','60','--quit-after','12000')
        $pair = New-FirstLifeProfile
        foreach ($mode in 'writer','reader','navigation','autonomy','p1','p2.1','p2.2','p2.2-long','p22-invite') {
            $profile = if ($mode -in 'writer','reader') { $pair } else { New-FirstLifeProfile }
            $frameLimit = if ($mode -eq 'p2.2-long','p22-invite') { @('--headless','--fixed-fps','60','--quit-after','39000') } else { $headless }
            Invoke-FirstLife $profile $mode ($frameLimit + @('--script',$fixture,'--',$mode)) "$mode PASS"
        }
        $enabledPair = New-FirstLifeProfile
        Invoke-FirstLife $enabledPair 'p2.2-writer' ($headless + @('--script',$fixture,'--','p2.2-writer')) 'p2.2-writer PASS'
        Invoke-FirstLife $enabledPair 'p2.2-reader' ($headless + @('--script',$fixture,'--','reader')) 'reader PASS'
        foreach ($test in 'foundation_smoke','island_smoke','first_life_smoke','pilot_smoke','lab_smoke','social_smoke','memory_learning','ring_smoke','ring_play_smoke','ring_learning_smoke') {
            Invoke-FirstLife $support $test ($headless + @('--script',"res://tests/$test.gd"))
        }
    }
} finally {
    $env:APPDATA = $previousRoaming
    $env:LOCALAPPDATA = $previousLocal
    $env:MINIMUNDOS_FIRST_LIFE_TEST_ROOT = $previousRoot
}
