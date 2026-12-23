from pathlib import Path
p=Path(__file__).resolve().parent/'SRC/WAS.ASM'
s=p.read_text()
start=s.index('wasWinWaitPoll:'); end=s.index('wasWinChildDone:',start)
t=s[start:end]
if '; LS04:' not in t:
    assert '; LS03:' in s
    assert t.count(' call UiPump\n')==1
    t=t.replace(' call UiPump\n',' ; LS04: diagnostic only - bypass USER dispatch during SHELLWAIT.\n')
    s=s[:start]+t+s[end:]
    p.write_bytes(s.replace('\n','\r\n').encode('ascii'))
print('Stability 04: SHELLWAIT UiPump bypass; Yield and checkpoints retained')
