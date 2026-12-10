@echo off
setlocal

if not defined DELPHI_ROOT set "DELPHI_ROOT=C:\Program Files (x86)\Embarcadero\Studio\37.0"
set "DELPHI_BIN=%DELPHI_ROOT%\bin"
set "DELPHI_LIB=%DELPHI_ROOT%\lib\win32\release"
set "DELPHI_NAMESPACES=System;System.Win;Winapi;Data;Datasnap;Web;Soap;Xml;Vcl;Vcl.Imaging"
set "PROJECT_ROOT=%~dp0.."
rem RHEMALICE_FOOD_BUILD_DIR permite compilar fora de build\delphi (por exemplo, com o app aberto).
set "OUTPUT_DIR=%PROJECT_ROOT%\build\delphi"
rem RHEMALICE_FOOD_INCREMENTAL=1: compilacao incremental (-M: refaz unidades modificadas), perfil Fast.
set "BUILD_FLAG=-B"
if defined RHEMALICE_FOOD_INCREMENTAL set "BUILD_FLAG=-M"
rem DCUs antigos ao lado dos fontes (gerados pelo IDE) fariam o -M reutilizar unidades velhas.
if defined RHEMALICE_FOOD_INCREMENTAL for /r "%PROJECT_ROOT%\src\delphi" %%D in (*.dcu) do del /q "%%D" >nul 2>nul
if defined RHEMALICE_FOOD_BUILD_DIR for %%A in ("%RHEMALICE_FOOD_BUILD_DIR%") do set "OUTPUT_DIR=%%~fA"
set "DUNITX_SOURCE=%DELPHI_ROOT%\source\DUnitX"
set "VTV_SOURCE=%PROJECT_ROOT%\build\deps\Virtual-TreeView\Source"
set "VTV_DESIGN=%PROJECT_ROOT%\build\deps\Virtual-TreeView\Design"
set "COMPONENTS=%PROJECT_ROOT%\src\delphi\components"
set "TRYSIL=%PROJECT_ROOT%\build\deps\Trysil\Trysil"
set "TRYSIL_UNITS=%TRYSIL%;%TRYSIL%\Data;%TRYSIL%\Data\FireDAC;%TRYSIL%\Data\SqlSyntax"
set "HORSE=%PROJECT_ROOT%\build\deps\horse\src"
set "ACBR=%PROJECT_ROOT%\build\deps\acbr"
set "FORTES=%PROJECT_ROOT%\build\deps\fortesreport-ce\Source"
set "FIREBIRD=%PROJECT_ROOT%\build\deps\firebird-5.0.4-x86"
rem Transporte HTTP do Horse (ADR-0015): HTTPSYS (padrao), IOCP ou INDY (provider padrao do Horse).
if not defined RHEMALICE_FOOD_HTTP_PROVIDER set "RHEMALICE_FOOD_HTTP_PROVIDER=HTTPSYS"
set "HORSE_DEFINE="
if /I "%RHEMALICE_FOOD_HTTP_PROVIDER%"=="HTTPSYS" set "HORSE_DEFINE=-DHORSE_PROVIDER_HTTPSYS"
if /I "%RHEMALICE_FOOD_HTTP_PROVIDER%"=="IOCP" set "HORSE_DEFINE=-DHORSE_PROVIDER_IOCP"

if not exist "%DELPHI_BIN%\rsvars.bat" (
  echo Delphi 13 nao encontrado em "%DELPHI_BIN%".
  exit /b 1
)

if not exist "%VTV_SOURCE%\VirtualTrees.pas" (
  echo Virtual TreeView ausente. Execute: powershell -ExecutionPolicy Bypass -File scripts\prepare-components.ps1
  exit /b 1
)

if not exist "%TRYSIL%\Trysil.Context.pas" (
  echo Trysil ausente. Execute: powershell -ExecutionPolicy Bypass -File scripts\prepare-trysil.ps1
  exit /b 1
)

if not exist "%HORSE%\Horse.pas" (
  echo Horse ausente. Execute: powershell -ExecutionPolicy Bypass -File scripts\prepare-horse.ps1
  exit /b 1
)

if not exist "%FIREBIRD%\plugins\engine13.dll" (
  echo Firebird Embedded ausente. Execute: powershell -ExecutionPolicy Bypass -File scripts\prepare-firebird.ps1
  exit /b 1
)

rem ACBr (ADR-0017): revisao SVN fixada em dependencies\acbr.lock.json; NFC-e com WinCrypt.
python -I "%PROJECT_ROOT%\scripts\prepare-acbr.py"
if errorlevel 1 (
  echo Falha ao preparar o ACBr.
  exit /b 1
)
for /f "usebackq delims=" %%P in ("%ACBR%\paths.txt") do set "ACBR_PATHS=%%P"
rem Fortes Report CE (Fase 8): DANFE NFC-e padrão do ACBr no Desktop.
python -I "%PROJECT_ROOT%\scripts\prepare-fortes.py"
if errorlevel 1 (
  echo Falha ao preparar o Fortes Report CE.
  exit /b 1
)

call "%DELPHI_BIN%\rsvars.bat"
if errorlevel 1 exit /b 1

if not exist "%OUTPUT_DIR%\dcu" mkdir "%OUTPUT_DIR%\dcu"
rem Firebird Embedded (ADR-0016): runtime em <saida>\firebird, sem servico nem instalacao.
robocopy "%FIREBIRD%" "%OUTPUT_DIR%\firebird" /E /NFL /NDL /NJH /NJS /NP /XD doc examples include lib misc system32 udr /XF firebird.exe fbguard.exe instsvc.exe instreg.exe instclient.exe install_service.bat uninstall_service.bat SECURITY5.FDB fbtracemgr.exe gpre.exe gsplit.exe fb_lock_print.exe fbsvcmgr.exe gsec.exe firebird.conf databases.conf replication.conf >nul
if errorlevel 8 exit /b 1
copy /Y "%PROJECT_ROOT%\dependencies\firebird.conf" "%OUTPUT_DIR%\firebird\firebird.conf" >nul
if errorlevel 1 exit /b 1
rem Schemas XSD da NF-e/NFC-e usados pelo ACBr (validacao local antes de enviar a SEFAZ).
robocopy "%ACBR%\Exemplos\ACBrDFe\Schemas\NFe" "%OUTPUT_DIR%\fiscal\schemas\NFe" /MIR /NFL /NDL /NJH /NJS /NP >nul
if errorlevel 8 exit /b 1
rem React (ADR-0018): o build de producao (src\web\dist, de npm run build) vai para <saida>\web;
rem o servidor publica essa pasta sozinho. Sem dist, o pacote sai sem web (avisado pelo diagnostico).
if exist "%PROJECT_ROOT%\src\web\dist\index.html" robocopy "%PROJECT_ROOT%\src\web\dist" "%OUTPUT_DIR%\web" /MIR /NFL /NDL /NJH /NJS /NP >nul
if errorlevel 8 exit /b 1
rem Fotos do restaurante de demonstracao (AdminTool sample copia para <banco>\images).
robocopy "%PROJECT_ROOT%\assets\demo-images" "%OUTPUT_DIR%\demo-images" /MIR /NFL /NDL /NJH /NJS /NP >nul
if errorlevel 8 exit /b 1
if not exist "%OUTPUT_DIR%\libsodium.dll" if exist "%PROJECT_ROOT%\build\delphi\libsodium.dll" copy /Y "%PROJECT_ROOT%\build\delphi\libsodium.dll" "%OUTPUT_DIR%\libsodium.dll" >nul

rem Versao mostrada pelo Desktop e usada no aviso de atualizacao.
copy /Y "%PROJECT_ROOT%\VERSION" "%OUTPUT_DIR%\version.txt" >nul

pushd "%PROJECT_ROOT%\src\delphi"
"%DELPHI_BIN%\dcc32.exe" %BUILD_FLAG% -Q %HORSE_DEFINE% -NS"%DELPHI_NAMESPACES%" -U"%OUTPUT_DIR%\dcu;%DELPHI_LIB%;%TRYSIL_UNITS%;%HORSE%;%ACBR_PATHS%" -I"%HORSE%;%ACBR_PATHS%" -R"%ACBR_PATHS%" -E"%OUTPUT_DIR%" -N0"%OUTPUT_DIR%\dcu" RhemAliceFood.Server.dpr
if errorlevel 1 goto :compileFailed
"%DELPHI_BIN%\dcc32.exe" %BUILD_FLAG% -Q -NS"%DELPHI_NAMESPACES%" -U"%OUTPUT_DIR%\dcu;%DELPHI_LIB%" -E"%OUTPUT_DIR%" -N0"%OUTPUT_DIR%\dcu" RhemAliceFood.AdminTool.dpr
if errorlevel 1 goto :compileFailed
popd

rem Setup (instalacao e atualizacao, elevado pelo manifest).
pushd "%PROJECT_ROOT%\src\delphi\setup"
set "SETUP_STYLE_DEFINE="
if exist "%DELPHI_ROOT%\Redist\styles\vcl\Glow.vsf" set "SETUP_STYLE_DEFINE=-dRHEMALICE_SETUP_GLOW"
"%DELPHI_BIN%\brcc32.exe" %SETUP_STYLE_DEFINE% -i"%DELPHI_ROOT%\Redist\styles\vcl" -fo"%OUTPUT_DIR%\RhemAliceFood.Setup.Manifest.res" RhemAliceFood.Setup.rc
if errorlevel 1 goto :compileFailed
popd
pushd "%PROJECT_ROOT%\src\delphi"
"%DELPHI_BIN%\dcc32.exe" %BUILD_FLAG% -Q -DRHEMALICE_SETUP_SCRIPT_BUILD -NS"%DELPHI_NAMESPACES%" -U"%OUTPUT_DIR%\dcu;%DELPHI_LIB%;%VTV_SOURCE%;%COMPONENTS%;%ACBR_PATHS%" -I"%VTV_SOURCE%;%ACBR_PATHS%" -R"%OUTPUT_DIR%;%VTV_SOURCE%;%VTV_DESIGN%;%COMPONENTS%;%ACBR_PATHS%" -E"%OUTPUT_DIR%" -N0"%OUTPUT_DIR%\dcu" RhemAliceFood.Setup.dpr
if errorlevel 1 goto :compileFailed
popd
python "%PROJECT_ROOT%\scripts\test-setup-manifest.py" "%OUTPUT_DIR%\RhemAliceFood.Setup.exe"
if errorlevel 1 exit /b 1

set "DESKTOP_DIRS=%PROJECT_ROOT%\src\delphi\desktop;%PROJECT_ROOT%\src\delphi\desktop\Cash;%PROJECT_ROOT%\src\delphi\desktop\Catalog;%PROJECT_ROOT%\src\delphi\desktop\Core;%PROJECT_ROOT%\src\delphi\desktop\Customers;%PROJECT_ROOT%\src\delphi\desktop\Fiscal;%PROJECT_ROOT%\src\delphi\desktop\Floor;%PROJECT_ROOT%\src\delphi\desktop\Identity;%PROJECT_ROOT%\src\delphi\desktop\Operations;%PROJECT_ROOT%\src\delphi\desktop\Orders;%PROJECT_ROOT%\src\delphi\desktop\Organization;%PROJECT_ROOT%\src\delphi\desktop\Printing;%PROJECT_ROOT%\src\delphi\desktop\PublicPanel;%PROJECT_ROOT%\src\delphi\desktop\Reports;%PROJECT_ROOT%\src\delphi\desktop\SelfService;%PROJECT_ROOT%\src\delphi\desktop\Shell;%PROJECT_ROOT%\src\delphi\desktop\Support;%PROJECT_ROOT%\src\delphi\desktop\Users;%PROJECT_ROOT%\src\delphi\desktop\__history;%PROJECT_ROOT%\src\delphi\desktop\__recovery"
pushd "%PROJECT_ROOT%\src\delphi\desktop"
"%DELPHI_BIN%\brcc32.exe" -fo"%OUTPUT_DIR%\RhemAliceFood.Desktop.res" RhemAliceFood.Desktop.rc
if errorlevel 1 goto :compileFailed
popd

pushd "%PROJECT_ROOT%\src\delphi"
"%DELPHI_BIN%\dcc32.exe" %BUILD_FLAG% -Q -DVCL -NS"%DELPHI_NAMESPACES%" -U"%OUTPUT_DIR%\dcu;%DELPHI_LIB%;%VTV_SOURCE%;%COMPONENTS%;%ACBR_PATHS%;%FORTES%" -I"%DESKTOP_DIRS%;%VTV_SOURCE%;%ACBR_PATHS%;%FORTES%" -R"%OUTPUT_DIR%;%DESKTOP_DIRS%;%VTV_SOURCE%;%VTV_DESIGN%;%COMPONENTS%;%ACBR_PATHS%;%FORTES%" -E"%OUTPUT_DIR%" -N0"%OUTPUT_DIR%\dcu" RhemAliceFood.Desktop.dpr
if errorlevel 1 goto :compileFailed
popd

if not exist "%OUTPUT_DIR%\styles" mkdir "%OUTPUT_DIR%\styles"
for %%S in (Glow WindowsModern WindowsModernDark) do (
  if exist "%DELPHI_ROOT%\Redist\styles\vcl\%%S.vsf" (
    copy /Y "%DELPHI_ROOT%\Redist\styles\vcl\%%S.vsf" "%OUTPUT_DIR%\styles\%%S.vsf" >nul
    if errorlevel 1 exit /b 1
  ) else (
    echo Estilo opcional %%S nao instalado. O estilo nativo continua disponivel.
  )
)

rem Estilos do produto versionados em styles\ sobrescrevem o Redist (fontes/cores Rhema).
if exist "%PROJECT_ROOT%\styles\*.vsf" copy /Y "%PROJECT_ROOT%\styles\*.vsf" "%OUTPUT_DIR%\styles\" >nul

pushd "%PROJECT_ROOT%\tests\delphi"
"%DELPHI_BIN%\dcc32.exe" %BUILD_FLAG% -Q -NS"%DELPHI_NAMESPACES%" -U"%OUTPUT_DIR%\dcu;%DELPHI_LIB%;%DUNITX_SOURCE%;%TRYSIL_UNITS%" -E"%OUTPUT_DIR%" -N0"%OUTPUT_DIR%\dcu" RhemAliceFood.Tests.dpr
if errorlevel 1 goto :compileFailed
"%DELPHI_BIN%\dcc32.exe" %BUILD_FLAG% -Q -DVCL -NS"%DELPHI_NAMESPACES%" -U"%OUTPUT_DIR%\dcu;%DELPHI_LIB%;%DUNITX_SOURCE%;%VTV_SOURCE%;%COMPONENTS%;%ACBR_PATHS%;%FORTES%" -I"%DESKTOP_DIRS%;%VTV_SOURCE%;%ACBR_PATHS%;%FORTES%" -R"%OUTPUT_DIR%;%DESKTOP_DIRS%;%VTV_SOURCE%;%VTV_DESIGN%;%COMPONENTS%;%ACBR_PATHS%;%FORTES%" -E"%OUTPUT_DIR%" -N0"%OUTPUT_DIR%\dcu" RhemAliceFood.Desktop.TestRunner.dpr
if errorlevel 1 goto :compileFailed
"%DELPHI_BIN%\dcc32.exe" %BUILD_FLAG% -Q -NS"%DELPHI_NAMESPACES%" -U"%OUTPUT_DIR%\dcu;%DELPHI_LIB%;%VTV_SOURCE%;%COMPONENTS%" -I"%VTV_SOURCE%" -R"%OUTPUT_DIR%;%VTV_SOURCE%;%VTV_DESIGN%;%COMPONENTS%" -E"%OUTPUT_DIR%" -N0"%OUTPUT_DIR%\dcu" RhemAliceFood.ComponentGallery.dpr
if errorlevel 1 goto :compileFailed
"%DELPHI_BIN%\dcc32.exe" %BUILD_FLAG% -Q -NS"%DELPHI_NAMESPACES%" -U"%OUTPUT_DIR%\dcu;%DELPHI_LIB%" -E"%OUTPUT_DIR%" -N0"%OUTPUT_DIR%\dcu" RhemAliceFood.HttpProbe.dpr
if errorlevel 1 goto :compileFailed
"%DELPHI_BIN%\dcc32.exe" %BUILD_FLAG% -Q -NS"%DELPHI_NAMESPACES%" -U"%OUTPUT_DIR%\dcu;%DELPHI_LIB%" -E"%OUTPUT_DIR%" -N0"%OUTPUT_DIR%\dcu" RhemAliceFood.CryptoProbe.dpr
if errorlevel 1 goto :compileFailed
"%DELPHI_BIN%\dcc32.exe" %BUILD_FLAG% -Q -NS"%DELPHI_NAMESPACES%" -U"%OUTPUT_DIR%\dcu;%DELPHI_LIB%" -E"%OUTPUT_DIR%" -N0"%OUTPUT_DIR%\dcu" RhemAliceFood.DbProbe.dpr
if errorlevel 1 goto :compileFailed
popd

echo Compilacao Delphi concluida: "%OUTPUT_DIR%".
rem Atualiza a instalacao local (so no build padrao). RHEMALICE_FOOD_NO_DEPLOY=1 desliga.
if not defined RHEMALICE_FOOD_NO_DEPLOY if not defined RHEMALICE_FOOD_BUILD_DIR powershell -NoProfile -ExecutionPolicy Bypass -File "%PROJECT_ROOT%\scripts\update-installed-server.ps1"
if errorlevel 1 exit /b 1
exit /b 0

:compileFailed
popd
exit /b 1




