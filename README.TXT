NOWBAT 0.0.56 - WINDOWS SCRIPT RUNNER
==============================

NOWBAT runs simple automation scripts under Windows 1.01, Windows 2.x, and
Windows 3.0 real mode. Use WIN101\NOWBAT.EXE for Windows 1/2 and
WIN300\NOWBAT.EXE for Windows 3. Start it from WITHIN Windows, giving
it the name of a .WAS script:

    NOWBAT.EXE HELLO.WAS

HELLO.WAS:

    ShowIcon=YES
    LOGFILE "HELLO.LOG"
    LOG "Hello from NOWBAT"
    WAIT 2000
    LOGCLOSE
    END

Supported tasks: file/directory operations, variables and branches,
logging, Windows application launch/wait, BMP screenshots, TAR archives,
window selection and native mouse/keyboard automation.
Read SCRIPT.TXT for syntax, EXAMPLES for samples and HISTORY.TXT for changes.

IMPORTANT
---------
END exits NOWBAT; Windows stays open. SHUTDOWN requests that Windows quit
and may present a confirmation dialog. ASSERT failure also requests a
Windows shutdown. SHELL and SHELLWAIT launch Win16 applications only,
not DOS programs; they do not provide a DOS child exit code.

WAIT supports 0-59000 milliseconds. Up to eight variables and four nested
GOSUB calls are supported. Quote paths containing spaces, and use DOS 8.3
filenames where possible. Screenshots are BMP; TAR output is uncompressed.
NOWBAT supports native mouse and keyboard automation, window selection,
window readiness, KEYCOMBO and TYPE (US printable ASCII). See SCRIPT.TXT.

On Windows 1, native menus use a held-button gesture: move to the menu
heading, press the left button, move to the desired item and release.
While a script holds a mouse button, NOWBAT defers cooperative yields and
message pumping until release. WAIT is then a clock-only delay; DOEVENTS
is deferred. WAITFOR and SHELL/SHELLWAIT return RESULT=2, ERRORCODE=87
while a button is held. Keep gestures short and release before waiting for
application state. Windows 2/3 retain normal cooperative scheduling.

BUILDING FROM SOURCE
--------------------
On a Windows build PC, install JWASM (assembler) and NBJWLINK (16-bit
Windows executable linker), plus Python 3 for icons and ZIP creation.
Run MAKE.BAT in the source directory. See README.md for tool setup.
MAKE builds both targets and creates versioned source and binary ZIPs
in DIST, e.g. NOWBAT_SOURCE_0.0.56.ZIP and NOWBAT_BINARIES_0.0.56.ZIP.
These build tools are NOT needed to run NOWBAT.

GUI automation tested in DOSBox-X on Windows 1/2/3 real mode.
Other drivers, layouts and physical hardware may behave differently.
Check RESULT and ERRORCODE after automation operations.

License: The Unlicense. See LICENSE.

RELIABILITY
-----------
COPY rejects equivalent paths and character devices. Overwriting a distinct
file is not transactional on I/O failure. On DOS 2, cross-drive MOVE may
reject an existing destination. TARADD rejects explicit archive self-adds
and skips the active archive in wildcard matches. Close the active archive
before TARCREATE. A ninth new variable returns RESULT=1, ERRORCODE=8;
successful SET preserves the previous status. Script reads are buffered.
EARLY.LOG is a startup/exit trace recreated when writable; reserve that
filename in the initial working directory. See SCRIPT.TXT for details.


0.0.64: automatic SNAP selection and capture context repairs; Windows 3
windowless lower-right activity icon. SNAPSAFE remains a slow emergency
fallback. Native audit uses the existing NOWN16 fixture tree (AUDIT.BAT).
