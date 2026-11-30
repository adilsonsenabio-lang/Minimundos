@echo off
setlocal DisableDelayedExpansion
set "compiler=%SystemRoot%\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if not exist "%compiler%" set "compiler=%SystemRoot%\Microsoft.NET\Framework\v4.0.30319\csc.exe"
if not exist "%compiler%" (
    echo Compilador do .NET Framework 4.x indisponivel.
    pause
    exit /b 1
)
set "build=%TEMP%\MiniMundosLauncher-%RANDOM%-%RANDOM%"
mkdir "%build%" || exit /b 1
"%compiler%" /nologo /codepage:65001 /target:winexe /out:"%build%\Launcher.exe" /reference:System.Web.Extensions.dll /resource:"%~dp0manifest.json",LauncherManifest "%~dp0Core.cs" "%~dp0Reports.cs" "%~dp0Launcher.cs"
if errorlevel 1 goto failed
copy /y "%~dp0Launcher.config" "%build%\Launcher.exe.config" >nul || goto failed
start "" /wait "%build%\Launcher.exe" %*
set "result=%errorlevel%"
goto cleanup
:failed
set "result=1"
pause
:cleanup
if exist "%build%\Launcher.exe" del "%build%\Launcher.exe"
if exist "%build%\Launcher.exe.config" del "%build%\Launcher.exe.config"
rmdir "%build%"
exit /b %result%
