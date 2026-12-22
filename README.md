# NOWBAT 0.0.57

A lightweight Windows automation script runner for Windows 1.01, Windows 2.x and Windows 3.0 real mode on 8086/8088-compatible PCs. Run applications, synchronize with windows and files, automate mouse and keyboard input, capture BMP screenshots, and collect evidence in uncompressed TAR archives.

## Downloads

Download the prebuilt Windows executables and source packages from the [NOWBAT 0.0.57 release](https://github.com/techdistractions/NOWBAT/releases/tag/v0.0.57) once the release assets are published. The [tagged source](https://github.com/techdistractions/NOWBAT/tree/v0.0.57) is also available.

Version 0.0.57 improves nested application loading, visible and headless script execution, and Windows-version-aware shutdown. Nested-loader tests passed under Windows 1.01, 2.x and Windows 3.0 real and standard modes.

## Run

Use `WIN101\NOWBAT.EXE` under Windows 1.01/2.x and `WIN300\NOWBAT.EXE` under Windows 3.0 real mode (`WIN /R`). Launch NOWBAT **inside Windows** with a `.WAS` script, e.g. `NOWBAT.EXE HELLO.WAS`. See [SCRIPT.TXT](SCRIPT.TXT) for the full language reference, [EXAMPLES](EXAMPLES) for sample scripts and [HISTORY.TXT](HISTORY.TXT) for version history.

## GUI automation

GUI commands use native Windows input callbacks rather than fabricated window messages. Select a window by its unique caption, focus it, and use relative client coordinates or absolute screen coordinates. For example, adapt the caption and coordinates to your own application:

```text
WAITFOR WINDOW "My Application" TIMEOUT 15000
IF %RESULT% NE 0 THEN GOTO FAILED
WINDOWFOCUS "My Application"
IF %RESULT% NE 0 THEN GOTO FAILED
MOUSEMOVE REL,20,20
IF %RESULT% NE 0 THEN GOTO FAILED
MOUSECLICK LEFT
IF %RESULT% NE 0 THEN GOTO FAILED
TYPE "Hello World!"
IF %RESULT% NE 0 THEN GOTO FAILED
KEYCOMBO CTRL+S
IF %RESULT% NE 0 THEN GOTO FAILED
RELEASEINPUT
END
:FAILED
RELEASEINPUT
END
```

`DOEVENTS` lets other Windows applications process queued events. `WAITFOR FILE` and `WAITFOR WINDOW` provide bounded readiness checks. Mouse down/up, double-click and held-button movement support drag operations. Keyboard commands include `KEYDOWN`, `KEYUP`, `KEYPRESS`, `KEYCOMBO` and `TYPE` (US printable ASCII, Caps Lock off). Use `RELEASEINPUT` to recover script-held keys and buttons. Check `%RESULT%` and `%ERRORCODE%`, and verify the application's actual state rather than relying on successful injection alone.

### Mouse: click, double-click and right-click

Move to a screen position (in pixels), then perform a native mouse action. These are independent examples; choose the action appropriate for the application.

```text
MOUSEMOVE 100,80
MOUSECLICK LEFT
```

```text
MOUSEMOVE 100,80
MOUSEDBLCLICK LEFT
```

```text
MOUSEMOVE 100,80
MOUSECLICK RIGHT
```

### Windows 1: select a native menu item

Windows 1 menus require press, move and release rather than separate clicks. Use screen coordinates appropriate for the menu heading and the desired item:

```text
MOUSEMOVE 16,26
MOUSEDOWN LEFT
MOUSEMOVE 20,36
MOUSEUP LEFT
DOEVENTS
```

The coordinates are illustrative, not universal. Since 0.0.55, Windows 1 defers cooperative processing while NOWBAT holds a button, avoiding a modal menu deadlock. Keep the gesture short. `WAIT` delays without yielding and `DOEVENTS` is deferred while held. Release the button before `WAITFOR` or `SHELL`/`SHELLWAIT`, which otherwise return `%RESULT%=2`, `%ERRORCODE%=87`. Verify that the application actually executes the selected command.

### Mouse: drag within a window

Select a window by its exact caption and drag from client position (20,20) to (100,60). Relative coordinates are measured in pixels from the top-left of the client area, excluding the title bar and borders. Adjust both points to suit the application.

```text
WINDOWFOCUS "My Application"
IF %RESULT% NE 0 THEN GOTO FAILED
MOUSEMOVE REL,20,20
IF %RESULT% NE 0 THEN GOTO FAILED
MOUSEDOWN LEFT
IF %RESULT% NE 0 THEN GOTO FAILED
MOUSEMOVE REL,100,60
IF %RESULT% NE 0 THEN GOTO FAILED
MOUSEUP LEFT
IF %RESULT% NE 0 THEN GOTO FAILED
DOEVENTS
END
:FAILED
RELEASEINPUT
END
```

### Keyboard: enter text and press individual keys

With the intended edit control already focused, type text, start a new line and enter more text. `TYPE` produces native keystrokes; use `KEYPRESS` for control and navigation keys.

```text
TYPE "Hello from NOWBAT!"
KEYPRESS ENTER
TYPE "Automated on an 8088."
KEYPRESS HOME
```

### Keyboard: shortcuts and held modifiers

Send a shortcut with `KEYCOMBO`. The application determines what the shortcut does.

```text
KEYCOMBO CTRL+S
KEYCOMBO ALT+F
```

For explicit control of modifier state, use separate down/up commands. This example selects five characters to the right of the current caret in a compatible text editor.

```text
KEYDOWN SHIFT
IF %RESULT% NE 0 THEN GOTO FAILED
KEYPRESS RIGHT
IF %RESULT% NE 0 THEN GOTO FAILED
KEYPRESS RIGHT
IF %RESULT% NE 0 THEN GOTO FAILED
KEYPRESS RIGHT
IF %RESULT% NE 0 THEN GOTO FAILED
KEYPRESS RIGHT
IF %RESULT% NE 0 THEN GOTO FAILED
KEYPRESS RIGHT
IF %RESULT% NE 0 THEN GOTO FAILED
KEYUP SHIFT
IF %RESULT% NE 0 THEN GOTO FAILED
END
:FAILED
RELEASEINPUT
END
```

These snippets assume the target window or control is ready and that the coordinates and shortcuts are appropriate for it. For unattended scripts, check `%RESULT%` after each operation, allow the application to process events, and verify the resulting application state. Keep physical modifiers released and use a US keyboard layout with Caps Lock off when entering text.

## Capture screenshots

`SNAP` uses fast direct-video capture on supported modes; `SNAPSAFE` uses the slower GDI compatibility path. Both accept the same syntax:

```text
SNAP "SCREEN.BMP"
SNAP "SCREEN.BMP" BPP=4
SNAP "PART.BMP",0,0,319,199,BPP=4
SNAPSAFE "SCREEN.BMP"
```

FAST returns `%RESULT%=2` for unsupported modes instead of silently falling back. FAST region X and width must be divisible by eight. See [capture notes](DOCS/SNAP_MODES.TXT) for limitations.

## Build from source

On a Windows build PC, install [JWASM](https://github.com/JWasm/JWasm), [NBJWLINK](https://github.com/techdistractions/NBJWLINK) and Python 3. Put the tools on PATH or in `TOOLS`, or configure `JWASM_EXE` and `NBJWLINK_EXE` in a private `MAKE.LOCAL.BAT`. Run `MAKE` to build both targets. The executables are in `DIST/WIN101` and `DIST/WIN300`. MAKE also creates `DIST/NOWBAT_SOURCE_0.0.57.ZIP` and `DIST/NOWBAT_BINARIES_0.0.57.ZIP` (versioned from `VERSION.TXT`). MAKE verifies the exact ZIP contents and prints their full paths and SHA-256 hashes. It does not require DOSBox-X or a Windows guest. The tools may also be located in a sibling `TOOLS` directory (including its `HOST` subdirectory).

## Compatibility and limits

GUI automation has been tested with Windows 1.01, 2.x and 3.0 real mode in DOSBox-X. Compatibility with every physical PC, display driver and keyboard layout is not guaranteed. `TYPE` assumes a US keyboard layout and Caps Lock off.

One script runs at a time; up to eight variables and four nested GOSUB calls. `WAIT` accepts 0–59,000 ms. `SHELL`/`SHELLWAIT` launch Windows NE programs, not DOS applications, and do not return a DOS ERRORLEVEL. `END` leaves Windows running; `SHUTDOWN` asks Windows to exit.

Released under [The Unlicense](LICENSE). Windows installations and external build tools are not included.

## Reliability

COPY rejects equivalent source and destination paths and character devices. Overwriting a distinct destination is not transactional on I/O failure. TARADD rejects explicit self-inclusion and skips the active archive in wildcard matches; close the active archive before TARCREATE. A ninth new variable returns RESULT=1, ERRORCODE=8; successful SET preserves the previous status. Script reads are buffered between captures. EARLY.LOG is a startup/exit diagnostic trace recreated at launch when writable; reserve that filename.

On DOS 2, cross-drive MOVE may reject an existing destination. The DOSBox-X qualification covered Windows 1/2/3; genuine DOS 2 and disk-full fault recovery have not been independently qualified. Buffered reads reduce DOS calls; actual speed gains depend on the workload and hardware.
