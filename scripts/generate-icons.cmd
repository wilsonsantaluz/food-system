@echo off
rem Regenera os icones do administrativo VCL a partir de scripts\icons.py:
rem SVG (fonte versionada) -> PNG 24/48 px via Skia do Delphi -> RhemAliceFood.Desktop.Core.Icons.dfm
rem e mascaras brancas em src\delphi\components\RhemAliceFood.UI.Icons.res (pacote de componentes).
setlocal
if not defined DELPHI_ROOT set "DELPHI_ROOT=C:\Program Files (x86)\Embarcadero\Studio\37.0"
set "OUT=%~dp0..\build\icons"
call "%DELPHI_ROOT%\bin\rsvars.bat" || exit /b 1
python "%~dp0icons.py" svg || exit /b 1
if not exist "%OUT%\tool" mkdir "%OUT%\tool"
pushd "%~dp0..\src\delphi\tools"
"%DELPHI_ROOT%\bin\dcc32.exe" -B -Q -NS"System;System.Win;Winapi;Vcl" -U"%DELPHI_ROOT%\lib\win32\release" -E"%OUT%\tool" -N0"%OUT%\tool" IconRasterizer.dpr || (popd & exit /b 1)
popd
copy /Y "%DELPHI_ROOT%\Redist\win32\sk4d.dll" "%OUT%\tool\sk4d.dll" >nul || exit /b 1
"%OUT%\tool\IconRasterizer.exe" "%OUT%\svg" "%OUT%\png" || exit /b 1
python "%~dp0icons.py" dfm || exit /b 1
python "%~dp0icons.py" res || exit /b 1
echo Icones regenerados.
