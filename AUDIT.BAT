@echo off
setlocal
cd /d "%~dp0"
if not exist _LOCAL md _LOCAL
if exist OUTPUT.ZIP del /q OUTPUT.ZIP
call MAKE.BAT >_LOCAL\MAKE.LOG 2>&1
if errorlevel 1 (
 type _LOCAL\MAKE.LOG
 powershell -NoProfile -Command "Compress-Archive -Path _LOCAL/MAKE.LOG -DestinationPath OUTPUT.ZIP -Force"
 exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File AUDITS\P111\RUNP111.ps1 %*
if not exist OUTPUT.ZIP exit /b 1
move /y OUTPUT.ZIP _LOCAL\NOWBAT1_AUDIT.ZIP >nul
powershell -NoProfile -ExecutionPolicy Bypass -File AUDITS\P108\RUNP108.ps1 %*
if not exist OUTPUT.ZIP exit /b 1
python HOST\mergeaudit.py
exit /b %errorlevel%
