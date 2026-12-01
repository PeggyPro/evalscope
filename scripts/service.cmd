@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0evalscope-service.ps1" %*
exit /b %errorlevel%
