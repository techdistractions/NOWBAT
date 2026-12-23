@echo off
setlocal
cd /d "%~dp0"
python UPDATE_SCRIPT.py
if errorlevel 1 exit /b 1
call MAKE.BAT
exit /b %errorlevel%
