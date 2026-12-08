bits 64
org 0
default rel

; ==========================================
; DOS Header
; ==========================================

db 'MZ'
times 0x3C - ($ - $$) db 0
dd pe_header

; ==========================================
; PE / COFF Header
; ==========================================

pe_header:
    db 'PE', 0, 0

    dw 0x8664
    dw 1
    dd 0
    dd 0
    dd 0
    dw optional_end - optional_header
    dw 0x0022

; ==========================================
; Optional Header — PE32+
; ==========================================

optional_header:

    dw 0x020B
    db 0, 0

    dd section_raw_size
    dd 0
    dd 0

    dd 0x1000 + entry - section_start
    dd 0x1000

    dq 0x400000

    dd 0x1000
    dd 0x200

    dw 0, 0
    dw 0, 0
    dw 0, 0

    dd 0
    dd image_size
    dd 0x200
    dd 0

    dw 10
    dw 0

    dq 0x100000
    dq 0x1000
    dq 0x100000
    dq 0x1000

    dd 0
    dd 16

    times 5 dq 0

    dd 0x1000 + reloc - section_start
    dd reloc_end - reloc

    times 10 dq 0

optional_end:

; ==========================================
; Section Header
; ==========================================

    db '.text', 0, 0, 0

    dd section_end - section_start
    dd 0x1000
    dd section_raw_size
    dd 0x200

    dd 0
    dd 0
    dw 0
    dw 0

    dd 0xE0000020  ; Read + Write + Execute

times 0x200 - ($ - $$) db 0

; ==========================================
; Entry Point
; ==========================================

section_start:

entry:

    cld

    ; Сохраняем аргументы UEFI
    mov [image_handle], rcx

    ; EFI_SYSTEM_TABLE->BootServices
    mov rax, [rdx + 0x60]
    mov [boot_services], rax

    ; Shadow space + аргументы на стеке
    sub rsp, 56

; ==========================================
; LocateProtocol — получаем GOP
; ==========================================

    lea rcx, [gop_guid]
    xor edx, edx
    lea r8, [gop]

    mov rax, [boot_services]
    call [rax + 0x140]

    test rax, rax
    jnz halt

; ==========================================
; Получаем параметры framebuffer
; ==========================================

    mov rax, [gop]

    ; GOP->Mode
    mov rax, [rax + 0x18]

    ; GOP->Mode->FrameBufferBase
    mov rbx, [rax + 0x18]
    mov [framebuffer], rbx

    ; GOP->Mode->FrameBufferSize
    mov rbx, [rax + 0x20]
    mov [framebuffer_size], rbx

    ; GOP->Mode->Info
    mov rax, [rax + 0x08]

    mov ebx, [rax + 0x04]
    mov [screen_width], ebx

    mov ebx, [rax + 0x08]
    mov [screen_height], ebx

    mov ebx, [rax + 0x0C]
    mov [pixel_format], ebx

    mov ebx, [rax + 0x20]
    mov [pixels_per_scanline], ebx

    ; Поддерживаем RGBX и BGRX
    cmp dword [pixel_format], 1
    ja halt

    cmp qword [framebuffer], 0
    je halt

    cmp dword [screen_width], 252
    jb halt

    cmp dword [screen_height], 64
    jb halt

    mov eax, [pixels_per_scanline]
    cmp eax, [screen_width]
    jb halt

    ; Проверяем размер framebuffer
    mov eax, [pixels_per_scanline]
    mov ecx, [screen_height]
    imul rax, rcx
    shl rax, 2
    cmp rax, [framebuffer_size]
    ja halt

; ==========================================
; GetMemoryMap
; ==========================================

get_memory_map:

    mov qword [memory_map_size], 65536

    lea rcx, [memory_map_size]
    lea rdx, [memory_map]
    lea r8,  [map_key]
    lea r9,  [descriptor_size]

    lea rax, [descriptor_version]
    mov [rsp + 32], rax

    mov rax, [boot_services]
    call [rax + 0x38]

    test rax, rax
    jnz halt

; ==========================================
; ExitBootServices
; ==========================================

    mov rcx, [image_handle]
    mov rdx, [map_key]

    mov rax, [boot_services]
    call [rax + 0xE8]

    test rax, rax
    jz bare_metal

    ; EFI_INVALID_PARAMETER:
    ; карта памяти могла измениться
    mov rbx, 0x8000000000000002
    cmp rax, rbx
    je get_memory_map

    jmp halt

; ==========================================
; BARE METAL
;
; Начиная отсюда, никаких вызовов UEFI
; ==========================================

bare_metal:

    cli
    cld

    ; Очищаем framebuffer
    mov rdi, [framebuffer]

    mov eax, [pixels_per_scanline]
    mov ecx, [screen_height]
    imul rcx, rax

    xor eax, eax
    rep stosd

    ; Рисуем текст с координат (32, 32)
    mov r12d, 32
    mov r13d, 32

    lea rsi, [message]

next_char:

    movzx eax, byte [rsi]
    inc rsi

    test al, al
    jz halt

    ; Каждый символ представлен 8 байтами
    lea rbx, [font]
    lea rbx, [rbx + rax * 8]

    xor r14d, r14d

draw_row:

    movzx r15d, byte [rbx + r14]
    xor r10d, r10d

draw_column:

    test r15b, 0x80
    jz skip_pixel

    ; Увеличиваем каждый пиксель до 2x2
    mov eax, r10d
    shl eax, 1
    add eax, r12d

    mov edx, r14d
    shl edx, 1
    add edx, r13d

    ; offset = (y * stride + x) * 4
    mov ecx, [pixels_per_scanline]
    imul rdx, rcx
    add rdx, rax
    shl rdx, 2

    mov rdi, [framebuffer]
    add rdi, rdx

    ; Белый цвет для RGBX и BGRX
    mov dword [rdi],     0x00FFFFFF
    mov dword [rdi + 4], 0x00FFFFFF

    shl rcx, 2
    add rdi, rcx

    mov dword [rdi],     0x00FFFFFF
    mov dword [rdi + 4], 0x00FFFFFF

skip_pixel:

    shl r15b, 1

    inc r10d
    cmp r10d, 8
    jb draw_column

    inc r14d
    cmp r14d, 8
    jb draw_row

    add r12d, 16
    jmp next_char

halt:
    cli
    hlt
    jmp halt

; ==========================================
; Data
; ==========================================

align 8, db 0

image_handle         dq 0
boot_services        dq 0
gop                  dq 0

framebuffer          dq 0
framebuffer_size     dq 0

screen_width         dd 0
screen_height        dd 0
pixels_per_scanline  dd 0
pixel_format         dd 0

memory_map_size      dq 0
map_key              dq 0
descriptor_size      dq 0
descriptor_version   dd 0

; EFI_GRAPHICS_OUTPUT_PROTOCOL_GUID

gop_guid:

    dd 0x9042A9DE
    dw 0x23DC
    dw 0x4A38

    db 0x96, 0xFB, 0x7A, 0xDE
    db 0xD0, 0x80, 0x51, 0x6A

message db "HELLO WORLD!", 0

; ==========================================
; Собственный растровый шрифт 8x8
; ==========================================

font:

times ('!' * 8) db 0

; !
db 0x18,0x18,0x18,0x18
db 0x18,0x00,0x18,0x00

times ('D' - '!' - 1) * 8 db 0

; D
db 0x78,0x6C,0x66,0x66
db 0x66,0x6C,0x78,0x00

; E
db 0x7E,0x60,0x60,0x7C
db 0x60,0x60,0x7E,0x00

times ('H' - 'E' - 1) * 8 db 0

; H
db 0x66,0x66,0x66,0x7E
db 0x66,0x66,0x66,0x00

times ('L' - 'H' - 1) * 8 db 0

; L
db 0x60,0x60,0x60,0x60
db 0x60,0x60,0x7E,0x00

times ('O' - 'L' - 1) * 8 db 0

; O
db 0x3C,0x66,0x66,0x66
db 0x66,0x66,0x3C,0x00

times ('R' - 'O' - 1) * 8 db 0

; R
db 0x7C,0x66,0x66,0x7C
db 0x6C,0x66,0x66,0x00

times ('W' - 'R' - 1) * 8 db 0

; W
db 0x63,0x63,0x63,0x6B
db 0x6B,0x77,0x63,0x00

; ==========================================
; Memory Map Buffer
; ==========================================

align 8, db 0

memory_map:
    times 65536 db 0

; ==========================================
; Relocations
; ==========================================

align 4, db 0

reloc:
    dd 0x1000
    dd 12
    dw 0
    dw 0
reloc_end:

section_end:

align 512, db 0

section_raw_size equ $ - section_start

image_size equ 0x1000 + \
    ((section_end - section_start + 0xFFF) & ~0xFFF)
