@echo off
setlocal
pushd "%~dp0"
for %%P in (01 02 03) do if not exist "MiniMundos-Guarda-Roupa-Windows.zip.part%%P" (
  echo Falta a parte %%P. Baixe as tres partes e deixe-as ao lado deste CMD.
  popd
  exit /b 1
)
if exist "MiniMundos-Guarda-Roupa-Windows.zip" (
  echo O ZIP ja existe. Mova-o antes de tentar novamente.
  popd
  exit /b 1
)
copy /b "MiniMundos-Guarda-Roupa-Windows.zip.part01"+"MiniMundos-Guarda-Roupa-Windows.zip.part02"+"MiniMundos-Guarda-Roupa-Windows.zip.part03" "MiniMundos-Guarda-Roupa-Windows.zip.tmp" >nul
if errorlevel 1 goto falha
powershell.exe -NoProfile -Command "$p='MiniMundos-Guarda-Roupa-Windows.zip.tmp'; if ((Get-Item -LiteralPath $p).Length -ne 23304581 -or (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash -ne '1D19DF13BE24D2F3E25838519E9E4A87589534B36A1611804CC7ABAB4713CDBF') { exit 1 }"
if errorlevel 1 goto falha
ren "MiniMundos-Guarda-Roupa-Windows.zip.tmp" "MiniMundos-Guarda-Roupa-Windows.zip"
if errorlevel 1 goto falha
echo ZIP completo montado e verificado.
popd
exit /b 0
:falha
echo Falha na montagem ou na verificacao. Baixe novamente as partes.
popd
exit /b 1
