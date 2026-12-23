@echo off
setlocal
cd /d "%~dp0"
set "PY=python"
where py >nul 2>&1
if not errorlevel 1 set "PY=py -3"
if not exist DIST\WIN101\NOWBAT.EXE (echo Run MAKE first.& exit /b 1)
%PY% -B HOST\iconaudit.py %*
exit /b %errorlevel%
