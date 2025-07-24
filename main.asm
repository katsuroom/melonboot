BITS 16
org 0x7c00

;;; CONTROLS: Left shift

;;; variables
WIDTH equ 320
HEIGHT equ 200
MELON_WIDTH equ 18
MELON_HEIGHT equ 13
GRAVITY equ 3

NUM_MELONS equ 10
MELON_TIMER equ 12
X_VEL equ 3
COLLISION_OFFSET equ 2

COLOR_WHITE equ 0x0F
COLOR_GREEN equ 0x30

TICK_RATE equ 16667

;;; code

; set vga graphics mode
; ah: func: set mode
; al: VGA mode 13: 256 colors, 320x200, 8 bits per pixel, buffer at 0xA0000
mov ax, 0x0013
int 0x10                    ; video interrupt

; set random seed
xor ax, ax          ; mov ah, 0x00: read system time
int 0x1a            ; system timer interrupt, time in %cx:dx
mov [rand_next], dx

game_loop:
    ;;; INPUT ================

    mov ah, 0x02            ; func: shift status, store in %al
    int 0x16                ; keyboard interrupt

    and al, 0b10            ; mask bit 1: left shift key
    cmp al, 0
    jz .key_up              ; jump if no key press

    ; left shift pressed
    mov word [y_vel], -GRAVITY
    jmp .end_input

    .key_up:
    mov word [y_vel], GRAVITY

    .end_input:

    ; check if dead
    cmp byte [dead], 1
    jne .update

    ; reset game
    cmp al, 0
    jz .no_reset
    
    mov byte [dead], 0          ; dead = false    
    call reset_melons

    .no_reset:

    jmp .draw_end

    ;;; UPDATE ================

    .update:

    call update_player
    call update_melons

    .draw:
    ;;; DRAW ================
    ; draw background
    push 0xA000             ; es automatically multiplies by 16, use A000
    pop es                  ; es = 0xA0000
    xor di, di              ; di = 0
    mov al, COLOR_WHITE
    mov cx, WIDTH*HEIGHT    ; repeat 320*200 times
    rep stosb               ; mov %al starting at es:di for %cx times

    ; draw debug byte
    xor di, di
    mov al, [debug]
    mov es:di, al

    ; draw melon
    mov si, [player_x]
    mov di, [player_y]
    call draw_melon

    ; draw enemy melons
    call draw_enemy_melons

    ; draw death message
    cmp byte [dead], 0
    je .draw_end

    mov ah, 0x02            ; func: set cursor pos
    xor dx, dx              ; pos = 0, 0
    mov bh, 0               ; first page
    int 0x10                ; video interrupt

    ; print dead_msg
    push 0
    pop es                  ; es = 0
    mov bp, game_over_msg

    ; ah: func: write string
    ; al: attribute in %bl, do not move cursor
    mov ax, 0x1300
                            
    mov bl, 0x0F            ; color

    ; dh: row 11
    ; dl: row 16
    mov dx, 0x0B10
    mov cx, 9               ; string length
    int 0x10

    .draw_end:

    ; wait for timer
    mov ah, 0x86            ; func: wait
    mov cx, 0               ; wait for one unit
    mov dx, TICK_RATE       ; 60 FPS = 16667 microseconds
    int 0x15                ; system services interrupt

    jmp game_loop

reset_melons:
    mov si, melons          ; si = current melon pointer
    xor di, di

    .loop:
        mov word [si], -1
        mov word [si+2], -1

        ; next
        add si, 4           ; skip 2 words
        inc di
        cmp di, NUM_MELONS
        je .loop_end

        jmp .loop

    .loop_end:
    ret

update_player:
    ; update player pos
    mov ax, [y_vel]
    add [player_y], ax
    
    ; check bottom bound
    cmp word [player_y], HEIGHT - MELON_HEIGHT
    jle .check_top_bound
    mov word [player_y], HEIGHT - MELON_HEIGHT   ; y correction
    jmp .update_player_end

    .check_top_bound:
    cmp word [player_y], 0
    jge .update_player_end
    mov word [player_y], 0   ; y correction

    .update_player_end:
    ret



update_melons:
    mov si, melons          ; si = current melon pointer
    xor di, di              ; di = 0

    ; update melon timer
    sub byte [melon_timer], 1

    .melon_timer_end:

    .loop:
        cmp word [si], 0
        jl .check_timer     ; if x < 0, check timer

        ; update melon x pos
        sub word [si], X_VEL
        
        ; check collision with player

        ; if p.x < m.x + 1 - width
            mov ax, [player_x]
            mov bx, [si]
            sub bx, MELON_WIDTH-COLLISION_OFFSET
            cmp ax, bx
            jl .no_collision
        
        ; if p.x > m.x + width-1
            mov ax, [player_x]
            mov bx, [si]
            add bx, MELON_WIDTH-COLLISION_OFFSET
            cmp ax, bx
            jg .no_collision

        ; if p.y < m.y-(height-1)
            mov ax, [player_y]
            mov bx, [si+2]
            sub bx, MELON_HEIGHT-COLLISION_OFFSET
            cmp ax, bx
            jl .no_collision

        ; if p.y > m.y + height-1
            mov ax, [player_y]
            mov bx, [si+2]
            add bx, MELON_HEIGHT-COLLISION_OFFSET
            cmp ax, bx
            jg .no_collision

        .yes_collision:
            mov byte [dead], 1      ; dead = true
            jmp .loop_end

        .no_collision:
        jmp .next_melon

        .check_timer:
        cmp byte [melon_timer], 0
        jnz .next_melon
        
        .spawn_melon:

        ; reset timer
        mov byte [melon_timer], MELON_TIMER
        
        ; reset x pos
        mov word [si], WIDTH-MELON_WIDTH

        ; get new random y
        mov eax, [rand_next]
        mov ebx, 7057       ; prime 1
        mul ebx             ; eax = rand * prime
        add eax, 6101       ; eax += prime 2
        mov [rand_next], eax
        and eax, 0x0000FFFF ; ax = rand

        ; time % height
        mov bx, HEIGHT-MELON_HEIGHT
        xor dx, dx
        div bx                      ; remainder in %dx

        mov [si+2], dx              ; set y pos


        .next_melon:
        add si, 4               ; skip 2 words
        inc di                  ; di++
        cmp di, NUM_MELONS      ; di == NUM_MELONS, break
        je .loop_end

        jmp .loop

    .loop_end:
    ret


draw_enemy_melons:
    mov si, melons          ; si = current melon pointer
    xor di, di

    .loop:
        cmp word [si], 0
        jl .next_melon

        ; draw melon
        push si
        push di
        mov di, [si+2]      ; di = y
        mov si, [si]        ; si = x
        call draw_melon
        pop di
        pop si

        .next_melon:
        add si, 4           ; skip 2 words
        inc di
        cmp di, NUM_MELONS
        je .loop_end

        jmp .loop

    .loop_end:
    ret

draw_melon:
    ; si = x
    ; di = y

    ; calculate offset from x and y
    mov ax, di              ; ax = y
    mov bx, WIDTH
    mul bx                  ; ax *= 320
    add ax, si              ; ax += x
    mov di, ax              ; di = offset

    ; draw sprite
    mov bx, MELON_HEIGHT    ; loop HEIGHT times

    .loop:
        mov al, [player_color]  ; default: COLOR_GREEN
        mov cx, MELON_WIDTH
        rep stosb

        sub bx, 1
        cmp bx, 0
        jz .loop_end

        add di, WIDTH
        sub di, MELON_WIDTH
        jmp .loop
    
    .loop_end:
    ret



melons:
    times NUM_MELONS*2 dw -1        ; init x and y to -1
rand_next:
    dd 0
player_x:
    dw WIDTH/2 - MELON_WIDTH/2      ; middle
player_y:
    dw HEIGHT/2 - MELON_HEIGHT/2    ; middle
y_vel:
    dw GRAVITY
debug:
    db 0
melon_timer:
    db MELON_TIMER
player_color:
    db COLOR_GREEN
dead:
    db 0
game_over_msg:
    db "game over"


end:

;;; end signature
times 510-($-$$) db 0
dw 0xAA55