@echo off
setlocal EnableExtensions
cd /d "%~dp0.."
if not defined TOOLS_ROOT set "TOOLS_ROOT=C:\Retro\Dosbox-X\CDrive\TOOLS"
if not defined JWASM_EXE set "JWASM_EXE=%TOOLS_ROOT%\JWASM.EXE"
if not defined NBJWLINK_EXE set "NBJWLINK_EXE=%TOOLS_ROOT%\NBJWLINK.EXE"
if not exist "%JWASM_EXE%" set "JWASM_EXE=%TOOLS_ROOT%\HOST\JWASM.EXE"
if not exist "%NBJWLINK_EXE%" set "NBJWLINK_EXE=%TOOLS_ROOT%\HOST\NBJWLINK.EXE"
if not exist _LOCAL\P108BUILD md _LOCAL\P108BUILD
if exist _LOCAL\P108BUILD\NOWBAT3.EXE del /q _LOCAL\P108BUILD\NOWBAT3.EXE
"%JWASM_EXE%" -0 -omf -DWAS_WIN300 -Fo_LOCAL\P108BUILD\WAS300.OBJ SRC\WAS.ASM
if errorlevel 1 exit /b 1
for %%M in (WASTAR WASFS WASUI) do (
 "%JWASM_EXE%" -0 -omf -Fo_LOCAL\P108BUILD\%%M.OBJ SRC\%%M.ASM
 if errorlevel 1 exit /b 1
)
"%JWASM_EXE%" -0 -omf -Fo_LOCAL\P108BUILD\WASSNAP300.OBJ SRC\WASSNAP.ASM
if errorlevel 1 exit /b 1
copy /y AUDITS\P108\NOWBAT3.RSP _LOCAL\P108BUILD\LINK.RSP >nul
if errorlevel 1 exit /b 1
"%NBJWLINK_EXE%" @_LOCAL\P108BUILD\LINK.RSP
if errorlevel 1 exit /b 1
powershell -NoProfile -ExecutionPolicy Bypass -File HOST\FIXNEP087.ps1 _LOCAL\P108BUILD\NOWBAT3.EXE
if errorlevel 1 exit /b 1
if not exist _LOCAL\P108BUILD\NOWBAT3.EXE exit /b 1
set "PY=python"
where python >nul 2>&1
if errorlevel 1 set "PY=py -3"
%PY% HOST\iconbuild.py WIN300 _LOCAL\P108BUILD\NOWBAT3.EXE
if errorlevel 1 exit /b 1
exit /b 0
