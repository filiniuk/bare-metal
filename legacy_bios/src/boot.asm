bits 16
org 0x7C00

start:
    cli

    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, 0x7C00

    sti
    cld

    ; Сохраняем номер загрузочного диска
    mov [boot_drive], dl

    ; Устанавливаем текстовый режим VGA
    mov ax, 0x0003
    int 0x10

    ; Проверяем поддержку LBA
    mov dl, [boot_drive]
    mov ah, 0x41
    mov bx, 0x55AA
    int 0x13

    jc disk_error

    cmp bx, 0xAA55
    jne disk_error

    test cx, 1
    jz disk_error

    ; Загружаем Stage 2 через LBA
    mov dl, [boot_drive]
    mov si, dap
    mov ah, 0x42
    int 0x13

    jc disk_error

    ; Передаём управление Stage 2
    jmp 0x0000:0x8000

disk_error:
    mov ax, 0x0E45
    mov bx, 0x0007
    int 0x10

halt:
    cli
    hlt
    jmp halt

boot_drive db 0

; ==========================================
; Disk Address Packet
; ==========================================

align 4, db 0

dap:
    db 0x10          ; Размер структуры
    db 0             ; Reserved
    dw 1             ; Количество секторов
    dw 0x8000        ; Offset
    dw 0x0000        ; Segment
    dq 1             ; Начальный LBA

; ==========================================
; MBR Partition Table
; ==========================================

times 446 - ($ - $$) db 0

; Partition 1

db 0x80
db 0x20, 0x21, 0x00
db 0x0C
db 0xFE, 0xFF, 0xFF

dd 2048
dd 129024

; Partition 2, 3, 4

times 16 * 3 db 0

; Boot Signature

dw 0xAA55
