@echo off
setlocal

if not defined DELPHI_ROOT set "DELPHI_ROOT=C:\Program Files (x86)\Embarcadero\Studio\37.0"
set "DELPHI_BIN=%DELPHI_ROOT%\bin"
set "DELPHI_LIB=%DELPHI_ROOT%\lib\win32\release"
set "DELPHI_NAMESPACES=System;System.Win;Winapi;Data;Datasnap;Web;Soap;Xml;Vcl"
set "PROJECT_ROOT=%~dp0.."
set "OUTPUT_DIR=%PROJECT_ROOT%\build\delphi"
set "DUNITX_SOURCE=%DELPHI_ROOT%\source\DUnitX"
set "INDY_SOURCE=%DELPHI_ROOT%\source\Indy10\Core"

if not exist "%DELPHI_BIN%\rsvars.bat" (
  echo Delphi 13 nao encontrado em "%DELPHI_BIN%".
  exit /b 1
)

call "%DELPHI_BIN%\rsvars.bat"
if errorlevel 1 exit /b 1

if not exist "%OUTPUT_DIR%\dcu" mkdir "%OUTPUT_DIR%\dcu"

pushd "%PROJECT_ROOT%\src\delphi"
"%DELPHI_BIN%\dcc32.exe" -B -Q -NS"%DELPHI_NAMESPACES%" -U"%DELPHI_LIB%;%INDY_SOURCE%" -E"%OUTPUT_DIR%" -N0"%OUTPUT_DIR%\dcu" FoodSystem.Server.dpr
if errorlevel 1 goto :compileFailed
popd

pushd "%PROJECT_ROOT%\tests\delphi"
"%DELPHI_BIN%\dcc32.exe" -B -Q -NS"%DELPHI_NAMESPACES%" -U"%DELPHI_LIB%;%DUNITX_SOURCE%;%PROJECT_ROOT%\src\delphi\domain" -E"%OUTPUT_DIR%" -N0"%OUTPUT_DIR%\dcu" FoodSystem.Tests.dpr
if errorlevel 1 goto :compileFailed
popd

echo Compilacao Delphi concluida: "%OUTPUT_DIR%".
exit /b 0

:compileFailed
popd
exit /b 1
