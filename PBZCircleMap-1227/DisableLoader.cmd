@echo off
setlocal
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0Loader.ps1" -Mode Disable
set "result=%errorlevel%"
pause
exit /b %result%

