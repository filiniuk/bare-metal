bits 16
org 0x8000

start:
    cli
    cld

    xor ax, ax
    mov ds, ax

    ; VGA text memory
    mov ax, 0xB800
    mov es, ax

    ; Очищаем экран
    xor di, di
    mov ax, 0x0720
    mov cx, 2000
    rep stosw

    ; Выводим строку
    xor di, di
    mov si, message
    mov ah, 0x0F

print:
    lodsb
    test al, al
    jz halt

    stosw
    jmp print

halt:
    hlt
    jmp halt

message db "HELLO WORLD!", 0

times 512 - ($ - $$) db 0
