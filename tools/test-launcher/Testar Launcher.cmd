@echo off
setlocal DisableDelayedExpansion
set "compiler=%SystemRoot%\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if not exist "%compiler%" set "compiler=%SystemRoot%\Microsoft.NET\Framework\v4.0.30319\csc.exe"
if not exist "%compiler%" exit /b 1
set "build=%TEMP%\MiniMundos Launcher Teste-%RANDOM%-%RANDOM%"
mkdir "%build%" || exit /b 1
"%compiler%" /nologo /codepage:65001 /target:exe /out:"%build%\Tests.exe" /reference:System.Web.Extensions.dll /resource:"%~dp0manifest.json",LauncherManifest "%~dp0Core.cs" "%~dp0Reports.cs" "%~dp0Tests.cs"
if errorlevel 1 goto failed
copy /y "%~dp0Launcher.config" "%build%\Tests.exe.config" >nul || goto failed
"%build%\Tests.exe"
set "result=%errorlevel%"
goto cleanup
:failed
set "result=1"
:cleanup
if exist "%build%\Tests.exe" del "%build%\Tests.exe"
if exist "%build%\Tests.exe.config" del "%build%\Tests.exe.config"
rmdir "%build%"
exit /b %result%
