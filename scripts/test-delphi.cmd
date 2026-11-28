@echo off
setlocal

call "%~dp0build-delphi.cmd"
if errorlevel 1 exit /b %errorlevel%

"%~dp0..\build\delphi\FoodSystem.Tests.exe"
if errorlevel 1 exit /b %errorlevel%
"%~dp0..\build\delphi\FoodSystem.Desktop.TestRunner.exe"
exit /b %errorlevel%
