from pathlib import Path
import subprocess
root=Path(__file__).resolve().parent
assert subprocess.check_output(['git','rev-parse','HEAD'],cwd=root,text=True).strip()=='8dbe5f959089a80e9ee134547ae05a061b0a9e78', 'Unexpected baseline'
def replace(s,a,b):
    assert s.count(a)==1, repr(a)
    return s.replace(a,b)
p=root/'SRC/WASUI.ASM'; s=p.read_text(); t=s
s=replace(s,'public UiOpen,UiClose,UiPump,wasIconWnd,uiFailStage,uiPumpAny','public UiOpen,UiClose,UiPump,wasIconWnd,uiFailStage,uiPumpAny,UiHide')
s=replace(s,'uiMsg EQU uiClass','uiMsg db 18 dup(0)\nuiHidden db 0')
s=replace(s,'UiOpen proc near','UiHide proc near\n mov uiHidden,1\n call UiOpenCore\n ret\nUiHide endp\n\nUiOpen proc near\n mov uiHidden,0\n call UiOpenCore\n ret\nUiOpen endp\n\nUiOpenCore proc near')
s=replace(s,' jmp uiOpenGood\nuiNeedWindow:',' jmp uiShow\nuiNeedWindow:')
s=replace(s,' mov ax,2                ; second: SW_SHOWMINIMIZED',' xor ax,ax               ; SW_HIDE\n cmp uiHidden,0\n jne uiVisibilityReady\n mov ax,2                ; SW_SHOWMINIMIZED\nuiVisibilityReady:')
s=replace(s,'UiOpen endp\n\n; ChangeMenu','UiOpenCore endp\n\n; ChangeMenu')
# Restore data context at USER boundaries before touching interpreter data.
for api in ('LoadIcon','RegisterClass','CreateWindow','GetSystemMenu','ShowWindow','DestroyWindow'):
    s=s.replace(' call '+api+'\n',' call '+api+'\n push ax\n mov ax,@data\n mov ds,ax\n mov es,ax\n cld\n pop ax\n')
# Preserve nonvolatile callback registers explicitly.
s=replace(s,' mov bp,sp\n push ds\n mov ax,@data',' mov bp,sp\n push ds\n push es\n push si\n push di\n push bx\n mov ax,@data')
s=replace(s,'uiWndDone:\n pop ds','uiWndDone:\n pop bx\n pop di\n pop si\n pop es\n pop ds')
q=root/'SRC/WAS.ASM'; w=q.read_text()
w=replace(w,'extrn UiOpen:near,UiClose:near,UiPump:near','extrn UiOpen:near,UiClose:near,UiPump:near,UiHide:near')
w=replace(w,'commandShowIconNo:\n call UiClose','commandShowIconNo:\n call UiHide\n jc wasIconError')
# Explicit NO only in first experiment; omitted SHOWICON remains unchanged.
# Keep usage semantics unchanged to isolate window lifecycle.
for path,data in ((p,s),(q,w)):
    path.write_bytes(data.replace('\n','\r\n').encode('ascii'))
print('Loader candidate source applied')
