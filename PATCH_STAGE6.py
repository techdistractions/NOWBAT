from pathlib import Path
import sys
root=Path(__file__).resolve().parent
s=(root/'LS06_BASE/WAS.ASM').read_text()
u=(root/'LS06_BASE/WASUI.ASM').read_text()
assert '; LS04: diagnostic only - bypass USER dispatch during SHELLWAIT.' in s
assert 'uiMsg db 18 dup(0)' in u
# Win16 MSG is 18 bytes, FAR Pascal argument order is already correct.
# Win3 PM_NOYIELD avoids implicit scheduler handoff inside PeekMessage.
# Explicit Yield remains in the SHELLWAIT loop. Keep Win1/2 flags unchanged.
a=' inc ax\n push ax                  ; fifth: PM_REMOVE (AX was zero)'
b=' inc ax\n cmp uiWinMajor,3\n jb ls06PeekFlags\n or ax,2                  ; PM_NOYIELD on Windows 3+\nls06PeekFlags:\n push ax                  ; PM_REMOVE, optionally PM_NOYIELD'
assert u.count(a)==1
u=u.replace(a,b)
# Optional full pump test; baseline keeps proven bypass.
if '--pump' in sys.argv:
 s=s.replace(' ; LS04: diagnostic only - bypass USER dispatch during SHELLWAIT.',' call UiPump ; LS06: test PM_NOYIELD with explicit Yield')
# Correct stale comments without allocating storage.
u=u.replace('uiClassRegistered db 0   ; set once; class descriptor becomes MSG','uiClassRegistered db 0   ; set once; MSG has separate storage')
u=u.replace('; UiClass is already registered before this union is used as message space.','; Separate MSG storage; never overwrite the registered class descriptor.')
for name,data in [('WAS.ASM',s),('WASUI.ASM',u)]:
 (root/'SRC'/name).write_bytes(data.replace('\n','\r\n').encode('ascii'))
print('LS06:', 'full pump PM_NOYIELD test' if '--pump' in sys.argv else 'baseline SHELLWAIT bypass; PM_NOYIELD elsewhere')
