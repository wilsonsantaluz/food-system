@echo off
setlocal

call "%~dp0build-delphi.cmd"
if errorlevel 1 exit /b %errorlevel%

set "OUT=%~dp0..\build\delphi"
if defined RHEMALICE_FOOD_BUILD_DIR set "OUT=%RHEMALICE_FOOD_BUILD_DIR%"
"%OUT%\RhemAliceFood.Tests.exe"
if errorlevel 1 exit /b %errorlevel%
"%OUT%\RhemAliceFood.Desktop.TestRunner.exe"
exit /b %errorlevel%
