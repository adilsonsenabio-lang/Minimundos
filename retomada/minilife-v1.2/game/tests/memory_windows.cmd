@echo off
setlocal
if "%~1"=="" (
    echo Usage: memory_windows.cmd path-to-godot-console.exe
    exit /b 2
)
set "DUO_GODOT=%~f1"
set "DUO_PROJECT=%~dp0.."
set "DUO_FIXTURE_DIR="
for /f %%G in ('powershell -NoProfile -Command "[guid]::NewGuid().ToString()"') do set "DUO_FIXTURE_DIR=%TEMP%\minimundos-duo-%%G"
if not defined DUO_FIXTURE_DIR exit /b 2
mkdir "%DUO_FIXTURE_DIR%\exclusive" || exit /b 1
set "APPDATA=%DUO_FIXTURE_DIR%\profile"
mkdir "%APPDATA%" || exit /b 1
echo Fixture logs: "%DUO_FIXTURE_DIR%"
powershell -NoProfile -Command "$p=Join-Path $env:DUO_FIXTURE_DIR 'exclusive/memory.json.bak'; [IO.File]::WriteAllText($p,'locked'); $lock=[IO.File]::Open($p,'Open','Read','None'); try { & $env:DUO_GODOT --headless --fixed-fps 60 --path $env:DUO_PROJECT --log-file (Join-Path $env:DUO_FIXTURE_DIR 'recovery.log') --script res://tests/memory_storage.gd -- recovery; $code=$LASTEXITCODE } finally { $lock.Dispose() }; if ([IO.File]::ReadAllText($p) -ne 'locked') { exit 1 }; exit $code"
if errorlevel 1 exit /b 1
call :check recovery "recovery PASS" || exit /b 1
call :fixture memory_storage writer "writer PASS" || exit /b 1
powershell -NoProfile -Command "[IO.File]::SetLastWriteTimeUtc((Join-Path $env:DUO_FIXTURE_DIR 'reopen/memory.json'),[datetime]::UtcNow.AddYears(-2))" || exit /b 1
call :fixture memory_storage reader "reader PASS" || exit /b 1
call :fixture memory_learning "" "L06 PASS" || exit /b 1
for %%S in (social_smoke lab_smoke pilot_smoke) do (
    call :fixture %%S "" "%%S: PASS"
    if errorlevel 1 exit /b 1
)
echo L01-L06 / P01-P04 / R01 PASS
exit /b 0

:fixture
"%DUO_GODOT%" --headless --fixed-fps 60 --path "%DUO_PROJECT%" --log-file "%DUO_FIXTURE_DIR%\%~1-%~2.log" --script res://tests/%~1.gd -- %~2
if errorlevel 1 exit /b 1
call :check %~1-%~2 "%~3"
exit /b %errorlevel%

:check
findstr /L /C:"SCRIPT ERROR" "%DUO_FIXTURE_DIR%\%~1.log" >nul && exit /b 1
findstr /L /C:"%~2" "%DUO_FIXTURE_DIR%\%~1.log" >nul
exit /b %errorlevel%
