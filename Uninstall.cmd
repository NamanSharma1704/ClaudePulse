@echo off
setlocal
title ClaudePulse uninstall
set "PSModulePath="
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0Uninstall.ps1" %*
set "CODE=%ERRORLEVEL%"
echo.
pause
exit /b %CODE%
