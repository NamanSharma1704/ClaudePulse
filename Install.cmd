@echo off
setlocal
title ClaudePulse setup
if not exist "%~dp0src\notify.ps1" (
    echo Extract the whole zip to a folder first, then run Install.cmd from there.
    goto failed
)
rem PowerShell 7 can leave a module path behind that breaks Windows PowerShell.
set "PSModulePath="
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"

"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0Install.ps1" %*
if errorlevel 1 goto failed
echo.
echo Checking the installation...
"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0Validate.ps1"
if errorlevel 1 goto failed
echo.
echo Sending four sample messages to your Discord channel...
"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0Test-Notifications.ps1"
if errorlevel 1 goto failed
echo.
echo ClaudePulse is ready.
pause
exit /b 0

:failed
echo.
echo Setup did not finish. See docs\TROUBLESHOOTING.md
pause
exit /b 1
