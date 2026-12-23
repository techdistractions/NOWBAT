from pathlib import Path
root=Path(__file__).resolve().parent
p=root/'SRC/WAS.ASM'; q=root/'SRC/WASUI.ASM'; g=root/'HOST/packdist.py'
s=p.read_text(); u=q.read_text(); v=g.read_text()
def rep(s,a,b):
    if s.count(a)!=1: raise ValueError('Expected one occurrence: '+repr(a))
    return s.replace(a,b)
if '; LS03:' not in s:
    assert '; LS02:' in s and 'lsModuleNameBuf db 128 dup(0)' in s
    s=rep(s,'lsModuleNameBuf db 128 dup(0)\n','; LS03: use existing expression scratch during synchronous SHELLWAIT.\n')
    s=s.replace('lsModuleNameBuf','wasRHS')
    # SaveWaitInfo preserves AX. Each checkpoint is closed before entering API.
    start=s.index('LsModuleUsage proc near'); end=s.index('LsModuleUsage endp',start)
    t=s[start:end]
    def mark(t,anchor,stage):
        return rep(t,anchor,' mov word ptr wasWaitInfo+6,'+str(stage)+'\n call SaveWaitInfo\n'+anchor)
    t=mark(t,' push ds\n',10)
    t=rep(t,' mov lsModuleHandle,ax',' mov word ptr wasWaitInfo+6,11\n call SaveWaitInfo\n mov lsModuleHandle,ax')
    t=mark(t,' push ax\n call GetModuleUsage',12)
    t=rep(t,'lsUsageDone:\n','lsUsageDone:\n mov word ptr wasWaitInfo+6,13\n call SaveWaitInfo\n')
    s=s[:start]+t+s[end:]
    start=s.index('wasWinWaitPoll:'); end=s.index('wasWinChildDone:',start)
    t=s[start:end]
    t=mark(t,' call UiPump\n',14)
    t=mark(t,' cmp wasStop,0\n',15)
    t=mark(t,' call Yield\n',16)
    t=mark(t,' jmp wasWinWaitPoll\n',17)
    s=s[:start]+t+s[end:]
    # Create without WS_MINIMIZE; ShowWindow performs the single visibility transition.
    u=rep(u,' mov ax,020C8h',' mov ax,00C8h')
    u=rep(u,' mov ax,020C0h',' mov ax,00C0h')
    u=u.replace('WS_MINIMIZE|CAPTION|SYSMENU','CAPTION|SYSMENU (initially hidden)').replace('minimized caption ONLY','caption ONLY (initially hidden)')
# Restore original gate, including user's temporary diagnostic modification.
v=v.replace('print(target, linked, allocation)\n    ','').replace('allocation > DGROUP_LIMIT + 512','allocation > DGROUP_LIMIT')
v=v.replace("raise ValueError(target + ': executable/DGROUP size limit exceeded')", "raise ValueError(f'{target}: linked={linked}/{LINKED_LIMIT[target]}, DGROUP={allocation}/{DGROUP_LIMIT}')")
for path,data in ((p,s),(q,u),(g,v)):
    path.write_bytes(data.replace('\n','\r\n').encode('ascii'))
print('Stability 03: checkpoint instrumentation, scratch reuse, window style, strict size gate')
