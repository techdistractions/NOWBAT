@echo off
setlocal
cd /d "%~dp0"
set "NOWBAT_TOOLROOT=C:\Retro\Dosbox-X\CDrive\TOOLS"
set "NBROOT=C:\dev\NOWN16-WORK"
if not "%~1"=="" set "NBROOT=%~1"
if not exist "%NBROOT%\LOADPROBE.BAT" exit /b 2
call MAKE.BAT > LOADER_BUILD.LOG 2>&1
if errorlevel 1 goto failed
copy /y LOADPROBE.py "%NBROOT%\NOWN16\TESTS\REAL32\LOADPROBE.py" >nul
if errorlevel 1 goto failed
copy /y LOADPROBE\PARENT.C "%NBROOT%\NOWN16\TESTS\REAL32\LOADPROBE\PARENT.C" >nul
if errorlevel 1 goto failed
copy /y LOADPROBE\WORKER.C "%NBROOT%\NOWN16\TESTS\REAL32\LOADPROBE\WORKER.C" >nul
if errorlevel 1 goto failed
copy /y LOADPROBE\PARENT.ASM "%NBROOT%\NOWN16\TESTS\REAL32\LOADPROBE\PARENT.ASM" >nul
if errorlevel 1 goto failed
copy /y LOADPROBE\PARENT.RSP "%NBROOT%\NOWN16\TESTS\REAL32\LOADPROBE\PARENT.RSP" >nul
if errorlevel 1 goto failed
copy /y LOADPROBE\WORKER.ASM "%NBROOT%\NOWN16\TESTS\REAL32\LOADPROBE\WORKER.ASM" >nul
if errorlevel 1 goto failed
copy /y LOADPROBE\WORKER.RSP "%NBROOT%\NOWN16\TESTS\REAL32\LOADPROBE\WORKER.RSP" >nul
if errorlevel 1 goto failed
python RUN_MATRIX.py "%NBROOT%" %2
exit /b %errorlevel%
:failed
type LOADER_BUILD.LOG
python -c "import zipfile; z=zipfile.ZipFile(r'%NBROOT%\OUTPUT.ZIP','w',zipfile.ZIP_DEFLATED); z.write('LOADER_BUILD.LOG','NOWBAT/BUILD.LOG'); z.write('SRC/WAS.ASM','NOWBAT/SRC/WAS.ASM'); z.write('SRC/WASUI.ASM','NOWBAT/SRC/WASUI.ASM'); z.close()"
exit /b 1
