[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$Godot,
    [ValidateSet('suite','off','all','aguas','veu','petalas','vento','luz')][string]$Config = 'suite'
)
$ErrorActionPreference = 'Stop'
if ($env:MINIMUNDOS_FIRST_LIFE_TEST_ROOT) {
    throw 'Use um PowerShell limpo, sem a variável de teste de saves.'
}
$exe = (Resolve-Path -LiteralPath $Godot).Path
$runId = [guid]::NewGuid().ToString('N')
$base = Join-Path ([System.IO.Path]::GetTempPath()) "FirstLife-VisualQA-$runId"
$profile = "MiniMundos - First Life Visual QA - $runId"
New-Item -ItemType Directory -Path $base | Out-Null
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'game') -Destination $base -Recurse
$game = Join-Path $base 'game'
$project = Join-Path $game 'project.godot'
$raw = [IO.File]::ReadAllText($project)
$from = 'config/name="MiniMundos - First Life Visual Preview V1"'
if (-not $raw.Contains($from)) { throw 'Projeto base não reconhecido.' }
[IO.File]::WriteAllText($project,$raw.Replace($from,('config/name="' + $profile + '"')))
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'visual_qa.gd') -Destination $game
$metric = Join-Path $base 'resultado.json'
function Run-Godot([string[]]$Cli) {
    # Start-Process takes one command line; quote every path, including user profile paths.
    $argv = ($Cli | ForEach-Object { '"' + $_ + '"' }) -join ' '
    if ($Cli -contains '--headless') { (Start-Process -FilePath $exe -ArgumentList $argv -WorkingDirectory $game -WindowStyle Hidden -Wait -PassThru).ExitCode } else { (Start-Process -FilePath $exe -ArgumentList $argv -WorkingDirectory $game -Wait -PassThru).ExitCode }
}
Write-Host "Evidências em: $base"
$import = Run-Godot (@('--headless','--path',$game,'--editor','--import','--quit','--log-file',(Join-Path $base 'import.log')))
$code = $null
if ($import -eq 0) {
    $code = Run-Godot (@('--path',$game,'--resolution','960x540','--rendering-method','gl_compatibility','--max-fps','60','--log-file',(Join-Path $base 'jogo.log'),'--script','res://visual_qa.gd','--',$Config,$metric))
}
$report = if (Test-Path -LiteralPath $metric -PathType Leaf) {
    Get-Content -LiteralPath $metric -Raw -Encoding UTF8 | ConvertFrom-Json
} else { $null }
[ordered]@{
    schema = 1; source_sha256 = $expected; config = $Config; import_exit = $import;
    godot_exit = $code; profile = $profile; report = $report
} | ConvertTo-Json -Depth 16 | Set-Content -LiteralPath (Join-Path $base 'relatorio-final.json') -Encoding UTF8
if ($import -ne 0 -or $code -ne 0 -or $null -eq $report -or $report.mode -ne 'GRAFICO') {
    throw 'Rodada incompleta. Consulte relatorio-final.json e os logs. Não usar os dados como PASS.'
}
Write-Host 'Rodada medida. Anote também defeitos visuais vistos na janela; o JSON não avalia aparência.'
