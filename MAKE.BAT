@echo off
setlocal
cd /d "%~dp0"
call HOST\MAKEP110.BAT
if errorlevel 1 exit /b 1
call HOST\MAKEP108.BAT
if errorlevel 1 exit /b 1
if not exist BUILD md BUILD
copy /y _LOCAL\P110BUILD\NOWBAT1.EXE BUILD\NOWBAT1.EXE >nul
if errorlevel 1 exit /b 1
copy /y _LOCAL\P108BUILD\NOWBAT3.EXE BUILD\NOWBAT3.EXE >nul
exit /b %errorlevel%
