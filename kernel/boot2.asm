; ErfanOS 0.2: a real-mode, BIOS-backed interactive monitor.
org 0x8000
bits 16
%define BASE 0x17
%define MUTED 0x13
%define BRIGHT 0x1f
%define ACCENT 0x1b
%define GREEN 0x1a
%define FIRST_ROW 18
%define LAST_ROW 23
%define INPUT_MAX 66
%macro label_at 4
    mov dh, %1
    mov dl, %2
    mov bl, %3
    mov si, %4
    call draw_text
%endmacro
start:
    cli
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, 0x7c00
    cld
    sti
    mov [boot_drive], dl
    int 0x12
    mov [memory_kb], ax
    mov ax, 3
    int 0x10
    mov ax, 0x1003
    xor bx, bx
    int 0x10
    mov ah, 1
    mov cx, 0x0607
    int 0x10
    call set_palette
    call dashboard
    jmp prompt
; Map text attributes to a restrained navy, teal and warm-white VGA palette.
set_palette:
    pusha
    mov si, palette
    mov bp, 8
.next:
    lodsb
    mov bl, al
    mov bh, al
    mov ax, 0x1000
    int 0x10
    xor bh, bh
    lodsb
    mov dh, al
    lodsb
    mov ch, al
    lodsb
    mov cl, al
    mov ax, 0x1010
    int 0x10
    dec bp
    jnz .next
    popa
    ret
; Draw a string at DH:DL using attribute BL.
draw_text:
    pusha
    push es
    mov ax, 0xb800
    mov es, ax
    xor ax, ax
    mov al, dh
    mov di, 160
    push dx
    mul di
    pop dx
    xor dh, dh
    shl dx, 1
    add ax, dx
    mov di, ax
    mov ah, bl
.next:
    lodsb
    test al, al
    jz .done
    stosw
    jmp .next
.done:
    pop es
    popa
    ret

dashboard:
    pusha
    push es
    mov ax, 0xb800
    mov es, ax
    xor di, di
    mov ax, (BASE << 8) | ' '
    mov cx, 2000
    rep stosw
    xor di, di
    mov ax, 0x3020
    mov cx, 80
    rep stosw
    mov di, 3840
    mov cx, 80
    rep stosw
    pop es
    label_at 0, 2, 0x30, header
    label_at 0, 58, 0x30, version
    label_at 3, 4, ACCENT, logo1
    label_at 4, 4, ACCENT, logo2
    label_at 5, 4, ACCENT, logo3
    label_at 6, 4, ACCENT, logo4
    label_at 7, 4, ACCENT, logo5
    label_at 4, 53, BRIGHT, welcome
    label_at 6, 53, BASE, intro1
    label_at 7, 53, BASE, intro2
    label_at 9, 4, MUTED, tagline
    label_at 11, 4, MUTED, rule
    label_at 12, 4, GREEN, ready
    label_at 12, 29, BRIGHT, machine
    label_at 12, 54, BRIGHT, keyboard
    label_at 13, 4, BASE, boot_desc
    label_at 13, 29, BASE, mem_desc
    label_at 13, 54, BASE, key_desc
    mov ax, [memory_kb]
    call format_number
    mov si, number
    mov dh, 13
    mov dl, 29
    mov bl, BASE
    call draw_text
    label_at 15, 4, MUTED, rule
    label_at 17, 2, ACCENT, console_title
    label_at 17, 29, MUTED, console_hint
    label_at 24, 2, 0x30, footer
    mov byte [row], FIRST_ROW
    mov byte [col], 2
    mov si, initial
    call puts
    call newline
    popa
    ret
; Terminal scroll region is independent of the dashboard.
putc:
    pusha
    push es
    mov [character], al
    mov ax, 0xb800
    mov es, ax
    xor ax, ax
    mov al, [row]
    mov bx, 160
    mul bx
    mov di, ax
    xor bx, bx
    mov bl, [col]
    shl bx, 1
    add di, bx
    mov al, [character]
    mov ah, [ink]
    stosw
    inc byte [col]
    cmp byte [col], 78
    jb .done
    call newline
.done:
    pop es
    popa
    ret
puts:
    pusha
.loop:
    lodsb
    test al, al
    jz .done
    call putc
    jmp .loop
.done:
    popa
    ret
newline:
    pusha
    mov byte [col], 2
    inc byte [row]
    cmp byte [row], LAST_ROW
    jbe .done
    mov ax, 0x0601
    mov bh, BASE
    mov cx, FIRST_ROW << 8
    mov dx, (LAST_ROW << 8) | 79
    int 0x10
    mov byte [row], LAST_ROW
.done:
    popa
    ret
cursor:
    pusha
    mov ah, 2
    xor bh, bh
    mov dh, [row]
    mov dl, [col]
    int 0x10
    popa
    ret
prompt:
    mov byte [ink], ACCENT
    mov si, prompt_text
    call puts
    mov byte [ink], BRIGHT
    mov byte [length], 0
    mov byte [input], 0
.read:
    call cursor
    xor ah, ah
    int 0x16
    cmp ah, 0x3b
    je .help_key
    cmp ah, 0x3c
    je .home_key
    cmp ah, 0x48
    je .history
    cmp al, 13
    je .enter
    cmp al, 8
    je .backspace
    cmp al, 27
    je .erase
    cmp al, 32
    jb .read
    cmp al, 126
    ja .read
    cmp byte [length], INPUT_MAX
    jae .read
    xor bx, bx
    mov bl, [length]
    mov [input+bx], al
    mov byte [input+bx+1], 0
    inc byte [length]
    call putc
    jmp .read
.backspace:
    cmp byte [length], 0
    je .read
    call erase_char
    jmp .read
.erase:
    call erase_input
    jmp .read
.history:
    call erase_input
    mov si, history
.recall:
    lodsb
    test al, al
    jz .read
    xor bx, bx
    mov bl, [length]
    mov [input+bx], al
    mov byte [input+bx+1], 0
    inc byte [length]
    call putc
    jmp .recall
.help_key:
    call newline
    jmp cmd_help
.home_key:
    jmp cmd_home
.enter:
    call newline
    cmp byte [length], 0
    je prompt
    push ds
    pop es
    mov si, input
    mov di, history
    mov cx, INPUT_MAX+1
    rep movsb
    ; Normalize only the command word, preserving echo text.
    mov si, input
.lower:
    lodsb
    test al, al
    jz .dispatch
    cmp al, ' '
    je .dispatch
    cmp al, 'A'
    jb .lower
    cmp al, 'Z'
    ja .lower
    add byte [si-1], 32
    jmp .lower
.dispatch:
    mov byte [ink], BASE
    mov bx, commands
.match:
    mov di, [bx]
    test di, di
    jz .echo
    mov si, input
    call equal
    je .found
    add bx, 4
    jmp .match
.found:
    jmp word [bx+2]
.echo:
    cmp dword [input], 'echo'
    jne .unknown
    cmp byte [input+4], 0
    je .empty_echo
    cmp byte [input+4], ' '
    jne .unknown
    mov si, input+5
    call puts
.empty_echo:
    call newline
    jmp prompt
.unknown:
    mov byte [ink], 0x1e
    mov si, unknown
    call puts
    call newline
    jmp prompt
erase_char:
    dec byte [length]
    xor bx, bx
    mov bl, [length]
    mov byte [input+bx], 0
    dec byte [col]
    mov al, ' '
    call putc
    dec byte [col]
    ret
erase_input:
    cmp byte [length], 0
    je .done
    call erase_char
    jmp erase_input
.done:
    ret
equal:
    mov al, [si]
    cmp al, [di]
    jne .done
    inc si
    inc di
    test al, al
    jnz equal
.done:
    ret
cmd_help:
    mov byte [ink], BASE
    mov si, help1
    call puts
    call newline
    mov si, help2
    call puts
    call newline
    mov si, help3
    call puts
    call newline
    mov si, help4
    jmp print_done
cmd_about:
    mov si, about1
    call puts
    call newline
    mov si, about2
    call puts
    call newline
    mov si, about3
    jmp print_done
cmd_sysinfo:
    mov si, sys1
    call puts
    call newline
    mov ax, [memory_kb]
    call format_number
    mov si, number
    call puts
    mov si, sys2
    call puts
    call newline
    xor ax, ax
    mov al, [boot_drive]
    call format_number
    mov si, sys3
    call puts
    mov si, number
    jmp print_done
cmd_time:
    mov ah, 2
    int 0x1a
    jc .unavailable
    mov al, ch
    call print_bcd
    mov al, ':'
    call putc
    mov al, cl
    call print_bcd
    mov al, ':'
    call putc
    mov al, dh
    call print_bcd
    mov si, time_note
    jmp print_done
.unavailable:
    mov si, time_error
    jmp print_done
cmd_clear:
    mov ax, 0x0600
    mov bh, BASE
    mov cx, FIRST_ROW << 8
    mov dx, (LAST_ROW << 8) | 79
    int 0x10
    mov byte [row], FIRST_ROW
    mov byte [col], 2
    jmp prompt
cmd_home:
    mov byte [ink], BASE
    call dashboard
    jmp prompt
cmd_reboot:
    int 0x19
    jmp 0xffff:0
cmd_halt:
    mov si, halt_message
    call puts
    call cursor
    cli
.stop:
    hlt
    jmp .stop
print_done:
    call puts
    call newline
    jmp prompt
format_number:
    pusha
    mov bx, 10
    xor cx, cx
.divide:
    xor dx, dx
    div bx
    push dx
    inc cx
    test ax, ax
    jnz .divide
    mov di, number
.digit:
    pop ax
    add al, '0'
    mov [di], al
    inc di
    loop .digit
    mov byte [di], 0
    popa
    ret
print_bcd:
    push ax
    shr al, 4
    add al, '0'
    call putc
    pop ax
    and al, 15
    add al, '0'
    call putc
    ret
header db 'E / OS    PERSONAL COMPUTING, FROM SCRATCH', 0
version db 'v0.2  /  REAL MODE', 0
logo1 db ' _____       __             ___  ____', 0
logo2 db '| ____|_ __ / _| __ _ _ __ / _ \/ ___|', 0
logo3 db "|  _| | '__| |_ / _` | '_ \ | | \___ \", 0
logo4 db '| |___| |  |  _| (_| | | | | |_| |___) |', 0
logo5 db '|_____|_|  |_|  \__,_|_| |_|\___/|____/', 0
welcome db 'Small system. Big ideas.', 0
intro1 db 'A boot sector, a keyboard,', 0
intro2 db 'and somewhere to begin.', 0
tagline db 'Built from zero. Running on bare-metal ideas.', 0
rule times 72 db 0xc4
    db 0
ready db 0xfe, ' SYSTEM READY', 0
machine db '01 / MACHINE', 0
keyboard db '02 / INTERACTION', 0
boot_desc db 'BIOS boot / 2 stages', 0
mem_desc db '    KB conventional RAM', 0
key_desc db 'Keyboard shell / online', 0
console_title db 'TERMINAL', 0
console_hint db 'Type help to explore your system.', 0
footer db 'F1 Help   F2 Home   Up History   Esc Clear input       ERFANOS / 2026', 0
initial db 'Welcome to ErfanOS. Your machine, your starting point.', 0
prompt_text db 'erfan> ', 0
unknown db 'Unknown command. Type help for available commands.', 0
help1 db 'help     Command guide         about    The ErfanOS project', 0
help2 db 'sysinfo  Machine details       time     Read the hardware clock', 0
help3 db 'echo X   Print your text       clear    Clear the terminal', 0
help4 db 'home     Welcome screen        reboot   Restart    halt   Stop CPU', 0
about1 db 'ErfanOS 0.2 / A small operating system built from scratch.', 0
about2 db '16-bit x86 assembly. BIOS services. No host OS inside the guest.', 0
about3 db 'An experimental monitor: no filesystem, processes or networking yet.', 0
sys1 db 'CPU mode: 16-bit real mode  /  Display: VGA 80 x 25 text', 0
sys2 db ' KB conventional memory reported by BIOS', 0
sys3 db 'Boot drive (BIOS number): ', 0
time_note db '  /  BIOS hardware clock', 0
time_error db 'Hardware clock is unavailable.', 0
halt_message db 'System halted. You can close the emulator or reset the machine.', 0
name_help db 'help', 0
name_about db 'about', 0
name_sysinfo db 'sysinfo', 0
name_time db 'time', 0
name_clear db 'clear', 0
name_home db 'home', 0
name_reboot db 'reboot', 0
name_halt db 'halt', 0
commands dw name_help, cmd_help, name_about, cmd_about
         dw name_sysinfo, cmd_sysinfo, name_time, cmd_time
         dw name_clear, cmd_clear, name_home, cmd_home
         dw name_reboot, cmd_reboot, name_halt, cmd_halt, 0
palette db 0, 3, 6, 10, 1, 3, 6, 10, 3, 26, 37, 43, 7, 40, 46, 50
        db 10, 33, 54, 39, 11, 25, 54, 51, 14, 60, 47, 25, 15, 59, 60, 57
memory_kb dw 0
boot_drive db 0
row db FIRST_ROW
col db 2
ink db BASE
character db 0
length db 0
number times 6 db 0
input times INPUT_MAX+1 db 0
history times INPUT_MAX+1 db 0
