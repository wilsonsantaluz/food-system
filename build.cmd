@echo off
rem ============================================================================
rem  RhemAlice-Food - compila tudo sem abrir a IDE.
rem
rem  Uso:  build.cmd            compila Server, Desktop, AdminTool e testes
rem        build.cmd test       compila e roda os testes DUnitX (nucleo e Desktop)
rem        build.cmd run        compila e abre o Desktop
rem
rem  Saida: build\delphi (os mesmos executaveis que a IDE gera).
rem  Antes de compilar, para o servidor local em segundo plano (o .exe fica preso
rem  enquanto roda) e, no fim, sobe de novo. O Desktop precisa estar fechado.
rem  Delphi em outra pasta/versao: set DELPHI_ROOT=C:\...\Studio\37.0 antes.
rem ============================================================================
setlocal
set "ROOT=%~dp0"
set "OUT=%ROOT%build\delphi"
if defined RHEMALICE_FOOD_BUILD_DIR set "OUT=%RHEMALICE_FOOD_BUILD_DIR%"

tasklist /FI "IMAGENAME eq RhemAliceFood.Desktop.exe" 2>nul | "%SystemRoot%\System32\find.exe" /I "RhemAliceFood.Desktop.exe" >nul
if not errorlevel 1 (
  echo Feche o RhemAlice-Food Desktop antes de compilar.
  exit /b 1
)

rem Servico do Windows instalado e rodando: precisa ser parado por um administrador.
sc query RhemAliceFoodServer 2>nul | "%SystemRoot%\System32\find.exe" "RUNNING" >nul
if not errorlevel 1 (
  echo O servico RhemAliceFoodServer esta rodando. Pare com "sc stop RhemAliceFoodServer"
  echo num prompt de administrador, compile e inicie de novo com "sc start RhemAliceFoodServer".
  exit /b 1
)

rem Servidor em segundo plano (iniciado pelo Desktop): para antes de sobrescrever o .exe.
set "SERVER_WAS_RUNNING="
tasklist /FI "IMAGENAME eq RhemAliceFood.Server.exe" 2>nul | "%SystemRoot%\System32\find.exe" /I "RhemAliceFood.Server.exe" >nul
if not errorlevel 1 (
  set "SERVER_WAS_RUNNING=1"
  echo Parando o servidor local...
  taskkill /IM RhemAliceFood.Server.exe /F >nul
  timeout /t 1 /nobreak >nul
)

call "%ROOT%scripts\build-delphi.cmd"
if errorlevel 1 (
  echo.
  echo *** Falha na compilacao. Veja as mensagens acima.
  set "BUILD_FAILED=1"
)

rem Sobe o servidor de novo (mesmo se a compilacao falhou, para nao deixar o caixa parado).
if defined SERVER_WAS_RUNNING (
  if exist "%OUT%\RhemAliceFood.Server.exe" (
    echo Iniciando o servidor local em segundo plano...
    powershell -NoProfile -Command "Start-Process -FilePath '%OUT%\RhemAliceFood.Server.exe' -ArgumentList '--background' -WorkingDirectory '%OUT%' -WindowStyle Hidden"
  )
)
if defined BUILD_FAILED exit /b 1

if /I "%~1"=="test" (
  echo.
  echo == Testes do nucleo
  "%OUT%\RhemAliceFood.Tests.exe"
  if errorlevel 1 exit /b 1
  echo.
  echo == Testes do Desktop
  "%OUT%\RhemAliceFood.Desktop.TestRunner.exe"
  if errorlevel 1 exit /b 1
)

if /I "%~1"=="run" start "" /D "%OUT%" "%OUT%\RhemAliceFood.Desktop.exe"

echo.
echo Pronto: executaveis em %OUT%
exit /b 0
