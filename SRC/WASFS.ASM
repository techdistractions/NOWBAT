; WASFS.ASM - 8086/8088 filesystem primitives for WAS (Windows 1/2/3).
; -------------------------------------------------------------------------
; All operations use DOS 2.x/3.x INT 21h through WAS's shared FAR Dos3Call.
; NO Win16 imports, heap, handle table, recursion, or extra transfer segment.
;
; Register/procedure contracts (near calls, DS = WAS DGROUP):
;   FsUnary: AL = DOS function 39h MKDIR, 3Ah RMDIR, 3Bh CHDIR,
;             or 41h DELETE; path in wasInput.
;   FsBinary: AL = 0 COPY, 1 REN, 2 MOVE. Source wasLHS, target wasInput.
;   FsDir: pattern in wasInput (empty means *.*); names go to active LOG.
;   FsPwd: current directory (without drive letter) to active LOG.
; All entry points preserve BX/CX/DX/SI/DI/ES and set:
;   wasResult = 0 on success, 1 on error;
;   wasErrorCode = DOS error number, or 0 on success.
; AX is volatile. Caller does NOT treat error as interpreter abort: IF/ASSERT
; can inspect %RESULT% or %ERRORCODE% after every filesystem command.
;
; Important memory discipline:
;   COPY/MOVE borrow the already-allocated 260-byte wasLine input buffer
;   as a 256-byte transfer block. WAS has finished parsing the current
;   script line before calling us, so overwriting this buffer is safe.
;   DIR owns only a 43-byte DOS DTA (no directory cache or sorting).
;   All DOS handles and the caller's original DTA are restored on exit.
;   Only one WAS script executes at once; this module is non-reentrant.
;
; File semantics:
;   COPY rejects canonical self-copy and opens existing destinations without
;   truncation. Only newly created partial outputs are deleted on error. MOVE tries DOS rename first; on error 17 (different
;   device) it performs COPY then deletes source only after full success.
;   REN never replaces an existing file or crosses drives. Wildcards are
;   accepted for DIR only, not for the other filesystem operations.
;   COPY source/destination must identify different ordinary DOS files.
.8086
.model small
extrn Dos3Call:far
extrn EqualStrings:near
extrn LogLine:near
extrn wasInput:byte
extrn wasLHS:byte
extrn wasLine:byte
extrn wasRHS:byte
extrn wasResult:word
extrn wasErrorCode:word
PUBLIC FsUnary,FsBinary,FsDir,FsPwd,FsCanonical,FsDiskHandle

.data
fsSourceH   dw 0FFFFh            ; open source, or FFFFh when closed
fsDestH     dw 0FFFFh            ; open destination, or FFFFh when closed
fsLastError dw 0                ; survives DOS close/unlink cleanup
fsMode      db 0                ; 0=COPY, 1=REN, 2=MOVE
fsDestNew   db 0                ; unlink only when this call created the file
fsLocalOnly db 0                ; DOS 2 local path normalizer, no TRUENAME
extrn fsDta:byte ; DOS findfirst DTA: name at +30
fsOldDta    dw 0,0              ; old offset, segment

.code
; Consolidated DOS mkdir/rmdir/chdir/delete. AH is chosen by script dispatch.
FsUnary proc near
 push bx
 push cx
 push dx
 cmp byte ptr wasInput,0
 je fsUnaryBad
 mov ah,al
 lea dx,wasInput
 call Dos3Call
 jmp fsUnaryStatus
fsUnaryBad:
 mov ax,87                    ; invalid parameter: missing path
 stc
fsUnaryStatus:
 call FsStatus
 pop dx
 pop cx
 pop bx
 ret
FsUnary endp

; FsBinary: two-path dispatcher with a same-volume fast path for MOVE.
FsBinary proc near
 push bx
 push cx
 push dx
 push si
 push di
 push es
 mov fsMode,al
 cmp byte ptr wasLHS,0
 je fsBinaryBad
 cmp byte ptr wasInput,0
 je fsBinaryBad
 cmp al,0
 je fsBinaryCopy
 ; DOS rename uses DS:DX = source, ES:DI = destination.
 push ds
 pop es
 lea dx,wasLHS
 lea di,wasInput
 mov ah,56h
 call Dos3Call
 jnc fsBinaryStatus
 cmp fsMode,2
 jne fsBinaryStatus
 cmp ax,17                  ; DOS ERROR_NOT_SAME_DEVICE
 jne fsBinaryStatus
 ; Cross-drive MOVE: copy completely BEFORE deleting the old file.
 call FsCopy
 jc fsBinaryStatus
 lea dx,wasLHS
 mov ah,41h
 call Dos3Call
 jmp fsBinaryStatus
fsBinaryCopy:
 call FsCopy
 jmp fsBinaryStatus
fsBinaryBad:
 mov ax,87
 stc
fsBinaryStatus:
 call FsStatus
 pop es
 pop di
 pop si
 pop dx
 pop cx
 pop bx
 ret
FsBinary endp

; Stream file bytes through borrowed 256-byte script-line space. Return
; CF=0 on success; CF=1 and AX=DOS error on failure. No Win16 API calls.
FsCopy proc near
 push bx
 push cx
 push dx
 push si
 push di
 mov fsSourceH,0FFFFh
 mov fsDestH,0FFFFh
 mov fsDestNew,0
 ; Open source before resolution so a missing file returns its real DOS error.
 mov ax,3D00h
 lea dx,wasLHS
 call Dos3Call
 jnc fsCopySourceOpened
 jmp fsCopyError
fsCopySourceOpened:
 mov fsSourceH,ax
 mov bx,ax
 call FsDiskHandle
 jnc fsCopySourceDisk
 jmp fsCopyError
fsCopySourceDisk:
 ; Canonical paths occupy dead parser scratch; no extra transfer buffer.
 lea si,wasLHS
 lea di,wasLine
 call FsCanonical
 jnc fsCopySourceNamed
 jmp fsCopyError
fsCopySourceNamed:
 lea si,wasInput
 lea di,wasRHS
 call FsCanonical
 jnc fsCopyDestNamed
 jmp fsCopyError
fsCopyDestNamed:
 lea si,wasLine
 lea di,wasRHS
 call EqualStrings
 jnc fsCopyDifferent
 mov ax,5
 jmp fsCopyError
fsCopyDifferent:
 ; An existing destination is NOT truncated on open. Even an unrecognised
 ; alias cannot erase the source: both handles start at offset zero and
 ; write identical bytes for a self-copy. Truncate only after complete EOF.
 mov ax,3D01h
 lea dx,wasInput
 call Dos3Call
 jnc fsCopyExisting
 cmp ax,2                     ; only file-not-found permits DOS create
 je fsCopyCreate
 jmp fsCopyError
fsCopyExisting:
 mov fsDestH,ax
 ; DOS2 cannot establish alias identity through mapped drives. Do not
 ; overwrite an existing cross-drive MOVE target and then delete the source.
 cmp fsMode,2
 jne fsCopyCheckDest
 cmp fsLocalOnly,0
 je fsCopyCheckDest
 mov ax,5
 jmp fsCopyError
fsCopyCreate:
 xor cx,cx
 mov ah,5Bh                  ; DOS 3+: create new, never truncate on a race
 cmp fsLocalOnly,0
 je fsCopyCreateNew
 mov ah,3Ch                  ; DOS 2: only after file-not-found open
fsCopyCreateNew:
 lea dx,wasInput
 call Dos3Call
 jnc fsCopyNewOpened
 jmp fsCopyError
fsCopyNewOpened:
 mov fsDestH,ax
 mov fsDestNew,1
fsCopyCheckDest:
 mov bx,fsDestH
 call FsDiskHandle
 jnc fsCopyRead
 ; Do not try to unlink a device name.
 mov fsDestNew,0
 jmp fsCopyError
fsCopyRead:
 mov bx,fsSourceH
 mov ah,3Fh                  ; DOS sequential read
 mov cx,256
 lea dx,wasLine              ; borrowed interpreter line buffer
 call Dos3Call
 jnc fsCopyReadOk
 jmp fsCopyError
fsCopyReadOk:
 or ax,ax
 jz fsCopyDone
 mov cx,ax                   ; requested write count
 mov bx,fsDestH
 mov ah,40h
 lea dx,wasLine
 call Dos3Call
 jnc fsCopyWriteOk
 jmp fsCopyError
fsCopyWriteOk:
 cmp ax,cx
 je fsCopyRead
 mov ax,112                  ; DOS disk full / short write
 jmp fsCopyError
fsCopyDone:
 ; A zero-byte DOS write sets EOF at the completed copy position, including
 ; empty files and replacements shorter than the original destination.
 mov bx,fsDestH
 xor cx,cx
 lea dx,wasLine
 mov ah,40h
 call Dos3Call
 jc fsCopyError
 mov bx,fsDestH
 mov ah,3Eh
 call Dos3Call
 jc fsCopyError
 mov fsDestH,0FFFFh
 mov bx,fsSourceH
 mov ah,3Eh
 call Dos3Call
 jc fsCopyError
 mov fsSourceH,0FFFFh
 xor ax,ax
 clc
 jmp fsCopyExit
fsCopyError:
 mov fsLastError,ax          ; close/cleanup overwrites AX
 cmp fsDestH,0FFFFh
 je fsCopyRemoveNew
 mov bx,fsDestH
 mov ah,3Eh
 call Dos3Call
 mov fsDestH,0FFFFh
fsCopyRemoveNew:
 ; Never unlink a pre-existing destination: it might be an unknown alias.
 cmp fsDestNew,0
 je fsCopyCloseSource
 lea dx,wasInput
 mov ah,41h
 call Dos3Call
fsCopyCloseSource:
 cmp fsSourceH,0FFFFh
 je fsCopyRestoreError
 mov bx,fsSourceH
 mov ah,3Eh
 call Dos3Call
 mov fsSourceH,0FFFFh
fsCopyRestoreError:
 mov ax,fsLastError
fsCopyExitError:
 stc
fsCopyExit:
 pop di
 pop si
 pop dx
 pop cx
 pop bx
 ret
FsCopy endp

; BX=open handle. DOS 2+ IOCTL device info distinguishes ordinary files
; from CON/NUL/PRN etc. No writes to a device through COPY.
FsDiskHandle proc near
 push dx
 mov ax,4400h
 call Dos3Call
 jc fsDiskDone
 test dx,0080h
 jz fsDiskOk
 mov ax,5
 stc
 jmp fsDiskDone
fsDiskOk:
 clc
fsDiskDone:
 pop dx
 ret
FsDiskHandle endp

; DS:SI path, DS:DI at least 260 bytes of scratch. CF/AX=DOS error on
; failure. Preserve BX,CX,DX,SI,DI,ES,BP. DOS 3+ TRUENAME resolves local
; drive/path aliases; any error is a safe failure, not a destructive fallback.
; DOS 2.x has no TRUENAME: resolve conventional ASCII 8.3 local FAT paths
; using current drive/current directory and dot components. Unknown or
; ambiguous syntax is rejected. No assumptions about network redirectors.
FsCanonical proc near
 push bx
 push cx
 push dx
 push si
 push di
 push es
 push bp
 push ds
 pop es
 cld
 mov fsLocalOnly,0
 push si
 push di
 mov ax,3000h
 call Dos3Call
 pop di
 pop si
 cmp al,3
 jb fsCanonLocal
 mov ah,60h
 call Dos3Call
 jmp fsCanonDone
fsCanonLocal:
 mov fsLocalOnly,1
 mov bp,di
 cmp byte ptr [si],0
 jne fsCanonNotEmpty
 jmp fsCanonBad
fsCanonNotEmpty:
 cmp byte ptr [si+1],':'
 jne fsCanonDefaultDrive
 lodsb
 inc si
 and al,0DFh
 cmp al,'A'
 jae fsCanonDriveMin
 jmp fsCanonBad
fsCanonDriveMin:
 cmp al,'Z'
 jbe fsCanonDriveLetter
 jmp fsCanonBad
fsCanonDefaultDrive:
 push si
 push di
 mov ah,19h
 call Dos3Call
 pop di
 pop si
 add al,'A'
fsCanonDriveLetter:
 mov dl,al
 sub dl,'A'-1
 stosb
 mov al,':'
 stosb
 mov al,5Ch
 stosb
 cmp byte ptr [si],5Ch
 jne fsCanonShort1
 jmp fsCanonSkipSep
fsCanonShort1:
 cmp byte ptr [si],'/'
 jne fsCanonShort2
 jmp fsCanonSkipSep
fsCanonShort2:
 ; DOS 47h supplies a drive-relative directory without a leading slash.
 push si
 push di
 mov si,di
 mov ah,47h
 call Dos3Call
 pop di
 pop si
 jnc fsCanonScanCwd
 jmp fsCanonDone
fsCanonScanCwd:
 cmp byte ptr [di],0
 je fsCanonCwdEnd
 cmp byte ptr [di],32
 ja fsCanonCwdPrintable
 jmp fsCanonBad
fsCanonCwdPrintable:
 cmp byte ptr [di],127
 jb fsCanonCwdNext
 jmp fsCanonBad
fsCanonCwdNext:
 inc di
 mov ax,di
 sub ax,bp
 cmp ax,64
 jb fsCanonScanCwd
 jmp fsCanonBad
fsCanonCwdEnd:
 lea ax,[bp+3]
 cmp di,ax
 je fsCanonNext
 mov al,5Ch
 stosb
 jmp fsCanonNext
fsCanonSkipSep:
 inc si
fsCanonNext:
 mov al,[si]
 cmp al,5Ch
 je fsCanonSkipSep
 cmp al,'/'
 je fsCanonSkipSep
 or al,al
 jnz fsCanonComponent
 jmp fsCanonFinish
fsCanonComponent:
 cmp al,'.'
 je fsCanonShort3
 jmp fsCanonName
fsCanonShort3:
 mov al,[si+1]
 or al,al
 jz fsCanonDot
 cmp al,5Ch
 je fsCanonDot
 cmp al,'/'
 je fsCanonDot
 cmp al,'.'
 je fsCanonShort4
 jmp fsCanonName
fsCanonShort4:
 mov al,[si+2]
 or al,al
 jz fsCanonParent
 cmp al,5Ch
 je fsCanonParent
 cmp al,'/'
 je fsCanonParent
 jmp fsCanonBad
fsCanonDot:
 inc si
 jmp fsCanonNext
fsCanonParent:
 add si,2
 lea bx,[bp+3]
 cmp di,bx
 ja fsCanonShort5
 jmp fsCanonNext
fsCanonShort5:
 dec di                       ; trailing separator of previous component
fsCanonBack:
 cmp di,bx
 ja fsCanonShort6
 jmp fsCanonNext
fsCanonShort6:
 cmp byte ptr [di-1],5Ch
 jne fsCanonShort7
 jmp fsCanonNext
fsCanonShort7:
 dec di
 jmp fsCanonBack
fsCanonName:
 xor cx,cx                    ; basename length before dot
 xor dx,dx                    ; extension length, DL=extension active
fsCanonChar:
 lodsb
 or al,al
 jnz fsCanonShort8
 jmp fsCanonNameEnd
fsCanonShort8:
 cmp al,5Ch
 jne fsCanonShort9
 jmp fsCanonNameEnd
fsCanonShort9:
 cmp al,'/'
 jne fsCanonShort10
 jmp fsCanonNameEnd
fsCanonShort10:
 cmp al,'.'
 jne fsCanonOrdinary
 cmp dl,0
 je fsCanonShort11
 jmp fsCanonBad
fsCanonShort11:
 or cx,cx
 jnz fsCanonShort12
 jmp fsCanonBad
fsCanonShort12:
 mov dl,1
 jmp fsCanonStore
fsCanonOrdinary:
 cmp al,32
 ja fsCanonShort13
 jmp fsCanonBad
fsCanonShort13:
 cmp al,127
 jb fsCanonShort14
 jmp fsCanonBad
fsCanonShort14:
 ; Refuse DOS path metacharacters and punctuation that DOS may normalise.
 cmp al,':'
 jne fsCanonShort15
 jmp fsCanonBad
fsCanonShort15:
 cmp al,'*'
 jne fsCanonShort16
 jmp fsCanonBad
fsCanonShort16:
 cmp al,'?'
 jne fsCanonShort17
 jmp fsCanonBad
fsCanonShort17:
 cmp al,34
 jne fsCanonShort18
 jmp fsCanonBad
fsCanonShort18:
 cmp al,'<'
 jne fsCanonShort19
 jmp fsCanonBad
fsCanonShort19:
 cmp al,'>'
 jne fsCanonShort20
 jmp fsCanonBad
fsCanonShort20:
 cmp al,'|'
 jne fsCanonShort21
 jmp fsCanonBad
fsCanonShort21:
 cmp al,'+'
 jne fsCanonShort22
 jmp fsCanonBad
fsCanonShort22:
 cmp al,'='
 jne fsCanonShort23
 jmp fsCanonBad
fsCanonShort23:
 cmp al,'['
 jne fsCanonShort24
 jmp fsCanonBad
fsCanonShort24:
 cmp al,']'
 jne fsCanonShort25
 jmp fsCanonBad
fsCanonShort25:
 cmp al,';'
 jne fsCanonShort26
 jmp fsCanonBad
fsCanonShort26:
 cmp al,','
 jne fsCanonShort27
 jmp fsCanonBad
fsCanonShort27:
 cmp dl,0
 jne fsCanonExt
 inc cx
 cmp cx,8
 jbe fsCanonShort28
 jmp fsCanonBad
fsCanonShort28:
 jmp fsCanonStore
fsCanonExt:
 inc dh
 cmp dh,3
 jbe fsCanonShort29
 jmp fsCanonBad
fsCanonShort29:
fsCanonStore:
 stosb
 mov ax,di
 sub ax,bp
 cmp ax,126
 jb fsCanonShort30
 jmp fsCanonBad
fsCanonShort30:
 jmp fsCanonChar
fsCanonNameEnd:
 or cx,cx
 jz fsCanonBad
 dec si                       ; process delimiter or NUL in outer loop
 cmp dl,0
 je fsCanonNameSep
 cmp dh,0
 jne fsCanonNameSep
 dec di                       ; DOS treats trailing dot as empty extension
fsCanonNameSep:
 mov al,5Ch
 stosb
 jmp fsCanonNext
fsCanonFinish:
 lea ax,[bp+3]
 cmp di,ax
 jbe fsCanonTerminate
 dec di                       ; final file must not have a trailing separator
fsCanonTerminate:
 mov byte ptr [di],0
 xor ax,ax
 clc
 jmp fsCanonDone
fsCanonBad:
 mov ax,87
 stc
fsCanonDone:
 pop bp
 pop es
 pop di
 pop si
 pop dx
 pop cx
 pop bx
 ret
FsCanonical endp


; Unsorted, streaming DOS findfirst/findnext directory listing. Each 8.3
; basename is written as one line into the current WAS log. No RAM array.
; Save/restore DOS DTA because WASTAR also changes it for wildcard TARADD.
FsDir proc near
 push bx
 push cx
 push dx
 push si
 push di
 push es
 cmp byte ptr wasInput,0
 jne fsDirPattern
 mov byte ptr wasInput,'*'
 mov byte ptr wasInput+1,'.'
 mov byte ptr wasInput+2,'*'
 mov byte ptr wasInput+3,0
fsDirPattern:
 mov ah,2Fh                  ; get old DTA pointer ES:BX
 call Dos3Call
 mov fsOldDta,bx
 mov fsOldDta+2,es
 lea dx,fsDta
 mov ah,1Ah                  ; set our private findfirst DTA
 call Dos3Call
 mov dx,offset wasInput
 mov cx,0037h                ; files + directory + hidden/system
 mov ah,4Eh
 call Dos3Call
 jc fsDirError
fsDirNext:
 ; DTA+30 = null-terminated 8.3 name (maximum 12 chars).
 ; wasInput is free after findfirst; reuse as LogLine's output string.
 lea si,fsDta+30
 lea di,wasInput
 mov cx,13
fsDirName:
 lodsb
 mov [di],al
 inc di
 or al,al
 jz fsDirNameDone
 loop fsDirName
 mov byte ptr [di],0
fsDirNameDone:
 lea si,wasInput
 call LogLine
 mov ah,4Fh                  ; find next in our private DTA
 call Dos3Call
 jnc fsDirNext
 cmp ax,18                   ; DOS no more files = successful listing
 je fsDirSuccess
fsDirError:
 mov fsLastError,ax
 stc
 jmp fsDirRestore
fsDirSuccess:
 xor ax,ax
 mov fsLastError,ax
 clc
fsDirRestore:
 pushf                        ; preserve enumeration status across restore
 mov dx,fsOldDta
 mov ax,fsOldDta+2
 push ds
 mov ds,ax
 mov ah,1Ah
 call Dos3Call
 pop ds
 popf
 mov ax,fsLastError
 call FsStatus
 pop es
 pop di
 pop si
 pop dx
 pop cx
 pop bx
 ret
FsDir endp

; PWD/CWD: DOS get current directory (47h). Appends it to the active LOG;
; drive prefix is not included, matching DOS 47h's documented contract.
FsPwd proc near
 push bx
 push dx
 push si
 mov byte ptr wasInput,0
 lea si,wasInput
 xor dl,dl                   ; DL=0 means current drive
 mov ah,47h
 call Dos3Call
 jc fsPwdResult
 lea si,wasInput
 call LogLine
 xor ax,ax
 clc
fsPwdResult:
 call FsStatus
 pop si
 pop dx
 pop bx
 ret
FsPwd endp

; Common result contract; CF from caller must survive to entry. No extra
; 16-bit Win16 state, no implicit abort and no hidden result conversion.
FsStatus proc near
 jnc fsStatusOk
 mov wasErrorCode,ax
 mov wasResult,1
 ret
fsStatusOk:
 mov wasErrorCode,0
 mov wasResult,0
 ret
FsStatus endp
end
