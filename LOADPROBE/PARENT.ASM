 .8086
.model small
extrn InitTask:far
extrn WaitEvent:far
extrn InitApp:far
extrn LoadModule:far
extrn GetModuleHandle:far
extrn Yield:far
.data
startup_data_prefix dw 0,0,5,0,0,0,0,0
inst dw 0
fname db 'C:\WORK\PARENT.LOG',0
path db 'C:\WORK\WORKER.EXE',0
modname db 'WORKER',0
tail db 0,13
showstate dw 2,0
params dw 0,offset tail,0,offset showstate,0,0,0
job dw 0
polls dw 0
msg0 db "PARENT_START",13,10
msg1 db "LOAD1_ENTER",13,10
msg2 db "LOAD1_RETURN",13,10
msg3 db "UNLOAD1",13,10
msg4 db "LOAD2_ENTER",13,10
msg5 db "LOAD2_RETURN",13,10
msg6 db "UNLOAD2",13,10
msg7 db "PARENT_PASS",13,10
.code
public START
START:
 db 8 dup(090h)
 call InitTask
 or ax,ax
 jnz ready
 jmp fail
ready:
 mov inst,di
 xor ax,ax
 push ax
 call WaitEvent
 push inst
 call InitApp
 or ax,ax
 jnz appready
 jmp fail
appready:
 cld
 lea dx,msg0
 mov cx,14
 call mark
 mov ax,ds
 mov params+4,ax
 mov params+8,ax
 mov job,1
again:
 cmp job,1
 jne second
 lea dx,msg1
 mov cx,13
 call mark
 jmp launch
second:
 lea dx,msg4
 mov cx,13
 call mark
launch:
 push ds
 push es
 push ds
 mov ax,offset path
 push ax
 push ds
 mov ax,offset params
 push ax
 call LoadModule
 pop es
 pop ds
 cld
 cmp ax,32
 jae loaded
 jmp fail
loaded:
 cmp job,1
 jne ret2
 lea dx,msg2
 mov cx,14
 call mark
 jmp pollinit
ret2:
 lea dx,msg5
 mov cx,14
 call mark
pollinit:
 mov polls,2000
poll:
 push ds
 push es
 push ds
 mov ax,offset modname
 push ax
 call GetModuleHandle
 pop es
 pop ds
 or ax,ax
 jz unloaded
 push ds
 push es
 call Yield
 pop es
 pop ds
 dec polls
 jnz poll
 jmp fail
unloaded:
 cmp job,1
 jne done2
 lea dx,msg3
 mov cx,9
 call mark
 inc job
 jmp again
done2:
 lea dx,msg6
 mov cx,9
 call mark
 lea dx,msg7
 mov cx,13
 call mark
 jmp success
success:
 mov ax,4C00h
 int 21h
fail:
 mov ax,4C01h
 int 21h
mark proc near
 push dx
 push cx
 lea dx,fname
 mov ax,3D01h
 int 21h
 jnc opened
 lea dx,fname
 xor cx,cx
 mov ah,3Ch
 int 21h
 jc bad
opened:
 mov bx,ax
 xor cx,cx
 xor dx,dx
 mov ax,4202h
 int 21h
 pop cx
 pop dx
 mov ah,40h
 int 21h
 mov ah,3Eh
 int 21h
 ret
bad:
 pop cx
 pop dx
 ret
mark endp
end START
