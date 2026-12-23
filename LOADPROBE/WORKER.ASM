 .8086
.model small
extrn InitTask:far
extrn WaitEvent:far
extrn InitApp:far
.data
startup_data_prefix dw 0,0,5,0,0,0,0,0
inst dw 0
fname db 'C:\WORK\WORKER.LOG',0
path db 'C:\WORK\WORKER.EXE',0
modname db 'WORKER',0
tail db 0,13
showstate dw 2,0
params dw 0,offset tail,0,offset showstate,0,0,0
job dw 0
polls dw 0
msg0 db "WORKER_START",13,10
msg1 db "WORKER_EXIT",13,10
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
 lea dx,msg1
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
