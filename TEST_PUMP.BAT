@echo off
call "%~dp0TEST_LOADER.BAT" "C:\dev\NOWN16-WORK" --pump
exit /b %errorlevel%
