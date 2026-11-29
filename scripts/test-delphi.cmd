@echo off
setlocal

call "%~dp0build-delphi.cmd"
if errorlevel 1 exit /b %errorlevel%

"%~dp0..\build\delphi\RhemAliceFood.Tests.exe"
if errorlevel 1 exit /b %errorlevel%
"%~dp0..\build\delphi\RhemAliceFood.Desktop.TestRunner.exe"
exit /b %errorlevel%
