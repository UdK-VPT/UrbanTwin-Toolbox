@echo off
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0dbmate.ps1" %*
exit /b %errorlevel%
