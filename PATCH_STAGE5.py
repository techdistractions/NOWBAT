from pathlib import Path
import sys
root=Path(__file__).resolve().parent
p=root/'SRC/WAS.ASM'; u=root/'SRC/WASUI.ASM'
# Exact previous overlay source, included in this package, is the reproducible baseline.
s=(root/'LS05_BASE/WAS.ASM').read_text(); ui=(root/'LS05_BASE/WASUI.ASM').read_text()
assert '; LS04:' in s
# Reuse the existing diagnostic buffer and file writer; keep SHELLWAIT witness intact
# until shutdown begins. Stage 30+ identifies shutdown progress.
a=s.index('IFDEF WAS_WIN300\ntraceAPI'); b=s.index('shutdownBad',a)
s=s[:a]+"lsUser db 'USER',0\ntraceAPI db 'WAS_SHUTDOWN_API',0\n"+s[b:]
s=s.replace('wasExit:\n call WasReleaseAll','wasExit:\n cmp wasShutdown,0\n je lsExitRelease\n mov word ptr wasWaitInfo+6,30\n call SaveWaitInfo\nlsExitRelease:\n call WasReleaseAll')
s=s.replace(' call UiClose\n cmp wasShutdown,0\n je wasNoTarClose',' cmp wasShutdown,0\n je lsExitClose\n mov word ptr wasWaitInfo+6,31\n call SaveWaitInfo\nlsExitClose:\n call UiClose\n cmp wasShutdown,0\n je wasNoTarClose\n mov word ptr wasWaitInfo+6,32\n call SaveWaitInfo')
a=s.index('IFDEF WAS_WIN300\n ; BOOL FAR PASCAL ExitWindows',s.index('wasTraceClosed:')); b=s.index(' ; A returning shutdown API',a)
s=s[:a]+''' ; LS05: select shutdown API by native host, not NE profile.
 mov word ptr wasWaitInfo+6,33
 call SaveWaitInfo
IFDEF WAS_WIN300
 jmp lsExitModern
ELSE
 cmp wasNativeMajor,3
 jb lsExitLegacy
 ; Resolve USER.7 dynamically: no new import on Windows 1/2.
 push ds
 mov ax,offset lsUser
 push ax
 call GetModuleHandle
 call WasWindowData
 or ax,ax
 jz lsExitMissing
 push ax
 xor ax,ax
 push ax
 mov ax,7
 push ax
 call GetProcAddress
 call WasWindowData
 mov word ptr wasLHS,ax
 mov word ptr wasLHS+2,dx
 or ax,dx
 jz lsExitMissing
 mov word ptr wasWaitInfo+6,34
 call SaveWaitInfo
 xor ax,ax
 push ax
 push ax
 push ax
 call dword ptr wasLHS
 jmp lsExitReturned
lsExitLegacy:
 mov word ptr wasWaitInfo+6,35
 call SaveWaitInfo
 call OldExitWindows
 jmp lsExitReturned
lsExitMissing:
 mov word ptr wasWaitInfo+6,38
 call SaveWaitInfo
 jmp wasShutdownReturned
ENDIF
IFDEF WAS_WIN300
lsExitModern:
 mov word ptr wasWaitInfo+6,34
 call SaveWaitInfo
 xor ax,ax
 push ax
 push ax
 push ax
 call ExitWindows
ENDIF
lsExitReturned:
 call WasWindowData
 mov wasWaitInfo+4,ax
 mov word ptr wasWaitInfo+6,36
 call SaveWaitInfo
'''+s[b:]
# Optional separate probe: only peek, no removal or dispatch, during SHELLWAIT.
if '--peek' in sys.argv:
 s=s.replace('extrn UiOpen:near,UiClose:near,UiPump:near,UiHide:near','extrn UiOpen:near,UiClose:near,UiPump:near,UiHide:near,UiPeekProbe:near')
 s=s.replace(' ; LS04: diagnostic only - bypass USER dispatch during SHELLWAIT.',' call UiPeekProbe ; LS05: isolate PeekMessage without dispatch')
 ui=ui.replace('public UiOpen,','public UiPeekProbe,UiOpen,',1)
 ui=ui.replace('UiPump proc near','''UiPeekProbe proc near
 push ax
 push bx
 push cx
 push dx
 push si
 push di
 push es
 push ds
 push ds
 mov ax,offset uiMsg
 push ax
 xor ax,ax
 push ax
 push ax
 push ax
 push ax ; PM_NOREMOVE
 call PeekMessage
 pop ds
 pop es
 pop di
 pop si
 pop dx
 pop cx
 pop bx
 pop ax
 cld
 ret
UiPeekProbe endp

UiPump proc near''',1)
for path,content in ((p,s),(u,ui)):
 path.write_bytes(content.replace('\n','\r\n').encode('ascii'))
print('LS05', 'peek-only experiment' if '--peek' in sys.argv else 'shutdown isolation')
