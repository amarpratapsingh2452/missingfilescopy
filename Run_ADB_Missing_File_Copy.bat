@echo off
title ADB Copy Missing Phone Files
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0ADB_Copy_Only_Missing_Phone_Files.ps1"
echo.
echo Script ended. Take a screenshot of any error above.
pause
