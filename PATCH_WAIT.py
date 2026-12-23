from pathlib import Path
import subprocess
root=Path(__file__).resolve().parent
p=root/'SRC/WAS.ASM'
s=p.read_text()
assert 'call UiHide' in s, 'Apply Stability 01 first'
marker='; LS02: module-name lifecycle'
if marker in s:
    import re
    s=re.sub(r'(?m)^lsModuleName db', 'lsModuleNameBuf db', s)
    s=re.sub(r'(?m)(offset |lea di,)lsModuleName\b', r'\1lsModuleNameBuf', s)
    p.write_bytes(s.replace('\n','\r\n').encode('ascii'))
    print('Stability 02 assembly repair applied'); raise SystemExit(0)
def rep(a,b):
    global s
    assert s.count(a)==1, repr(a)
    s=s.replace(a,b)
rep('wasShellUsage  dw 0', 'lsModuleNameBuf db 128 dup(0)\nlsPriorUsage dw 0\nlsModuleHandle dw 0\nwasShellUsage  dw 0')
rep('wasWinTailEnd:\n mov byte ptr [di],0\n mov byte ptr wasCmdTail,cl','''wasWinTailEnd:
 mov byte ptr [di],0
 mov byte ptr wasCmdTail,cl
 ; LS02: module-name lifecycle. Capture prelaunch usage, not a
 ; potentially stale instance handle returned after a short-lived task.
 cmp wasTemp,0
 je lsLaunchReady
 call LsModuleName
 call LsModuleUsage
 mov lsPriorUsage,ax
lsLaunchReady:''')
start=s.index('wasWindowsWait:'); end=s.index('wasWinWaitCancelled:',start)
s=s[:start]+'''wasWindowsWait:
 ; Record instance, prelaunch usage, current usage, phase in SWWAIT.DAT.
 mov ax,word ptr wasLHS
 mov wasWaitInfo,ax
 mov ax,lsPriorUsage
 mov wasWaitInfo+2,ax
 mov word ptr wasWaitInfo+6,1
 call LsModuleUsage
 mov wasWaitInfo+4,ax
 call SaveWaitInfo
 ; A module which has already exited is a completed wait, not a race
 ; requiring a synthetic reference count.
wasWinWaitPoll:
 call LsModuleUsage
 cmp ax,wasWaitInfo+4
 je lsUsageUnchanged
 mov wasWaitInfo+4,ax
 mov word ptr wasWaitInfo+6,2
 call SaveWaitInfo
lsUsageUnchanged:
 cmp ax,lsPriorUsage
 jbe wasWinChildDone
 call UiPump
 mov ax,@data
 mov ds,ax
 mov es,ax
 cld
 cmp wasStop,0
 jne wasWinWaitCancelled
 call Yield
 mov ax,@data
 mov ds,ax
 mov es,ax
 cld
 jmp wasWinWaitPoll
wasWinChildDone:
 mov wasWaitInfo+4,ax
 mov word ptr wasWaitInfo+6,3
 call SaveWaitInfo
 lea si,traceShellDone
 call TraceLine
 mov wasResult,0
 mov wasErrorCode,0
 jmp wasLoop
''' +s[end:]
# Helpers outside dispatch, immediately before existing diagnostic procedure.
rep('SaveWaitInfo proc near','''; Derive conventional NE module name from the executable basename.
; Preserve the original executable path and argument tail.
LsModuleName proc near
 push ax
 push si
 push di
 lea si,wasExecPath
 mov di,si
lsFindBase:
 lodsb
 or al,al
 jz lsCopyBase
 cmp al,5Ch
 je lsNewBase
 cmp al,'/'
 je lsNewBase
 cmp al,':'
 jne lsFindBase
lsNewBase:
 mov di,si
 jmp lsFindBase
lsCopyBase:
 mov si,di
 lea di,lsModuleNameBuf
lsCopyChar:
 lodsb
 or al,al
 jz lsNameEnd
 cmp al,'.'
 je lsNameEnd
 cmp al,'a'
 jb lsStoreChar
 cmp al,'z'
 ja lsStoreChar
 sub al,32
lsStoreChar:
 stosb
 jmp lsCopyChar
lsNameEnd:
 xor al,al
 stosb
 pop di
 pop si
 pop ax
 ret
LsModuleName endp

LsModuleUsage proc near
 push ds
 mov ax,offset lsModuleNameBuf
 push ax
 call GetModuleHandle
 push ax
 mov ax,@data
 mov ds,ax
 mov es,ax
 cld
 pop ax
 mov lsModuleHandle,ax
 or ax,ax
 jz lsUsageDone
 push ax
 call GetModuleUsage
 push ax
 mov ax,@data
 mov ds,ax
 mov es,ax
 cld
 pop ax
lsUsageDone:
 ret
LsModuleUsage endp

SaveWaitInfo proc near''')
p.write_bytes(s.replace('\n','\r\n').encode('ascii'))
print('Stability 02 applied: module usage baseline and lifecycle evidence')
