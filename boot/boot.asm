; ErfanOS BIOS floppy loader. Stage two occupies sectors 2..17.
; Original bootloader authors: Erfankeyhani-1 and mr-3.
org 0x7c00
bits 16
%ifndef KERNEL_SECTORS
%define KERNEL_SECTORS 16
%endif
    jmp 0x0000:start
start:
    cli
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, 0x7c00
    cld
    sti
    mov [drive], dl
    mov byte [attempts], 3
.retry:
    xor ax, ax
    mov es, ax
    mov bx, 0x8000
    mov ax, 0x0200 + KERNEL_SECTORS
    mov cx, 0x0002
    xor dh, dh
    mov dl, [drive]
    int 0x13
    jnc .loaded
    xor ah, ah
    mov dl, [drive]
    int 0x13
    dec byte [attempts]
    jnz .retry
    mov si, error
.print:
    lodsb
    test al, al
    jz .stop
    mov ah, 0x0e
    xor bx, bx
    int 0x10
    jmp .print
.stop:
    cli
    hlt
    jmp .stop
.loaded:
    mov dl, [drive]
    jmp 0x0000:0x8000
 drive db 0
 attempts db 0
 error db 'ErfanOS: disk read failed. Restart with a valid floppy image.', 0
 times 510-($-$$) db 0
 dw 0xaa55
