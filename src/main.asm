BITS 16
org 0x7c00

;;; CONTROLS: Left shift

;;; variables
WIDTH equ 320
HEIGHT equ 200
MELON_WIDTH equ 18
MELON_HEIGHT equ 13
GRAVITY equ 3

PLAYER_X equ WIDTH/2 - MELON_WIDTH/2

NUM_MELONS equ 8
MELON_TIMER equ 10
X_VEL equ 5
COLLISION_OFFSET equ 1

COLOR_WHITE equ 0x0F
COLOR_GREEN equ 0x02
COLOR_LIGHTGREEN equ 0x48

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

    .draw:
    ;;; DRAW ================
    ; draw background
    push 0xA000             ; es automatically multiplies by 16, use A000
    pop es                  ; es = 0xA0000
    xor di, di              ; di = 0


    ; white background
    ; mov al, COLOR_WHITE
    ; mov cx, WIDTH*HEIGHT
    ; rep stosb

    ; colored background
    mov dx, WIDTH*10        ; num rows per color
    mov al, 0x67            ; starting color
    mov bx, 20              ; counter = height / rows
    .bg_loop:
        mov cx, dx          ; cx = num rows
        rep stosb
        dec bx              ; counter --
        dec al              ; change color
        test bx, bx
        jz .bg_loop_end
        jmp .bg_loop
    .bg_loop_end:


    ; draw player melon
    mov bx, PLAYER_X
    mov al, [player_y]
    call draw_melon

    ; draw enemy melons
    .draw_enemy_melons:
        mov si, melons          ; si = current melon pointer
        xor di, di

        .draw_enemy_loop:
            cmp word [si], 0
            jl .next_enemy_melon

            ; draw melon
            push si
            push di
            mov al, [si+2]      ; ax = y
            mov bx, [si]        ; bx = x
            call draw_melon
            pop di
            pop si

            .next_enemy_melon:
            add si, 3           ; skip 2 words
            inc di
            cmp di, NUM_MELONS
            je .draw_enemy_end

            jmp .draw_enemy_loop

        .draw_enemy_end:


    ; draw score
    mov ax, [score]
    mov bx, 10
    xor dx, dx
    div bx
    xor dx, dx
    div bx
    ; ax = score / 10
    ; dx = score % 10

    push dx                 ; score % 10
    ; reset cursor
    xor dx, dx              ; row = 0, col = 0
    mov ah, 0x02            ; func: set pos
    xor bh, bh
    int 0x10

    call write_char

    ; move cursor forward
    mov dx, 0x0001          ; row 0, col 1
    mov ah, 0x02            ; func: set pos
    xor bh, bh
    int 0x10

    pop ax
    call write_char


    ; draw death message
    cmp byte [dead], 0
    je .draw_end

    ; print dead_msg
    push 0
    pop es                  ; es = 0
    mov bp, game_over_msg
    mov cx, 11              ; string length

    ; ah: func: write string
    ; al: attribute in %bl, do not move cursor
    mov ax, 0x1300
                            
    mov bl, 0x0F            ; color

    ; dh: row 11
    ; dl: col 18
    mov dx, 0x0B0F
    int 0x10

    .draw_end:

    ;;; CHECK IF DEAD ================

    cmp byte [dead], 1
    jne .read_key

    ; wait for keypress
    mov ah, 0x00    ; func: wait for key
    int 0x16        ; keyboard interrupt

    ; reset game
    mov byte [dead], 0          ; dead = false
    mov word [player_y], HEIGHT/2 - MELON_HEIGHT/2
    mov word [score], 0

    .reset_melons:
        push 0
        pop es
        mov di, melons

        mov al, 0xFF            ; write -1 to all bytes
        mov cx, NUM_MELONS*3
        rep stosb

    jmp .update

    ;;; INPUT ================

    ; clear any keypresses
    .read_key:
    mov ah, 0x01            ; 0x01 func: keystroke status
    int 0x16
    jz .input
    xor ah, ah              ; 0x00 func: keyboard read
    int 0x16
    jmp .read_key


    .input:
    mov ah, 0x02            ; func: shift status, store in %al
    int 0x16                ; keyboard interrupt

    and al, 0b1111          ; bit mask: alt, ctrl, left shift, right shift
    cmp al, 0
    jz .key_up              ; jump if no key press

    ; left shift pressed
    mov al, -GRAVITY
    jmp .end_input

    .key_up:
    mov al, GRAVITY
    .end_input:

    ;;; UPDATE ================

    .update:
    
    .update_player:
        ; gravity in %al
        ; update player pos
        cbw                         ; movsx ax, al
        add ax, [player_y]          ; ax = updated player y

        .check_top_bound:
        test ax, ax                 ; cmp ax, 0
        jge .check_bottom_bound
        xor ax, ax                  ; ax = 0, y correction
        inc byte [dead]
        jmp .update_player_end
        
        .check_bottom_bound:
        cmp ax, HEIGHT - MELON_HEIGHT
        jle .update_player_end
        mov ax, HEIGHT - MELON_HEIGHT   ; y correction
        inc byte [dead]

        .update_player_end:
        mov [player_y], ax          ; update player y

    .update_melons:
    mov si, melons          ; si = current melon pointer
    xor di, di              ; di = 0

    ; update melon timer
    cmp byte [melon_timer], 0
    jz .update_melon_loop
    dec byte [melon_timer]

    .update_melon_loop:
        cmp word [si], 0
        jl .check_timer     ; if x < 0, check timer

        ; update melon x pos
        sub word [si], X_VEL
        
        ; check collision with player

        ; if p.x < m.x + 1 - width
            mov ax, PLAYER_X
            mov bx, [si]
            sub bx, MELON_WIDTH-COLLISION_OFFSET
            cmp ax, bx
            jl .no_collision
        
        ; if p.x > m.x + width-1
            ; mov ax, dx
            mov bx, [si]
            add bx, MELON_WIDTH-COLLISION_OFFSET
            cmp ax, bx
            jg .no_collision

        ; if p.y < m.y-(height-1)
            mov ax, [player_y]
            movzx bx, [si+2]
            sub bx, MELON_HEIGHT-COLLISION_OFFSET
            cmp ax, bx
            jl .no_collision

        ; if p.y > m.y + height-1
            ; mov ax, dx
            movzx bx, [si+2]
            add bx, MELON_HEIGHT-COLLISION_OFFSET
            cmp ax, bx
            jg .no_collision

        .yes_collision:
            mov byte [dead], 1      ; dead = true
            jmp .update_melon_loop_end

        .no_collision:
        jmp .next_melon

        .check_timer:
        cmp byte [melon_timer], 0
        jnz .next_melon

        ; reset timer
        mov byte [melon_timer], MELON_TIMER
        
        ; reset x pos
        mov word [si], WIDTH-MELON_WIDTH

        ; get new random y
        mov eax, [rand_next]
        mov ebx, 7057       ; prime 1
        mul ebx             ; eax = rand * prime
        add eax, 6101       ; eax += prime 2
        mov [rand_next], ax ; ax = rand

        ; time % height
        mov bx, HEIGHT-MELON_HEIGHT
        xor dx, dx
        div bx                      ; remainder in %dx

        mov [si+2], dl              ; set y pos

        inc word [score]            ; increment score

        .next_melon:
        add si, 3               ; skip 2 words
        inc di                  ; di++
        cmp di, NUM_MELONS      ; di == NUM_MELONS, break
        je .update_melon_loop_end

        jmp .update_melon_loop

        .update_melon_loop_end:

    ; wait for timer
    mov ah, 0x86            ; func: wait
    xor cx, cx              ; wait for one unit
    mov dx, TICK_RATE       ; 60 FPS = 16667 microseconds
    int 0x15                ; system services interrupt

    jmp game_loop


draw_melon:
    ; bx = x
    ; al = y
    xor ah, ah

    ; calculate offset from x and y
    mov cx, WIDTH
    mul cx                      ; ax *= 320
    add ax, bx                  ; ax += x
    mov di, ax                  ; di = offset

    mov bx, MELON_HEIGHT        ; loop HEIGHT times
    .loop:
        cmp bx, 4               ; change color
        je .light_green
        cmp bx, 10
        je .light_green

        mov al, COLOR_GREEN
        jmp .loop_draw
        .light_green:
        mov al, COLOR_LIGHTGREEN

        .loop_draw:
        mov cx, MELON_WIDTH
        rep stosb

        add di, WIDTH-MELON_WIDTH

        sub bx, 1
        cmp bx, 0
        jz .loop_end

        jmp .loop
    
    .loop_end:

    ret

write_char:
    ; int in %al
    add al, 48              ; 48: char '0'
    mov ah, 0x09            ; func: write attribute/character
    mov bx, 0x000F          ; page number 0, color
    mov cx, 1               ; char count: 1
    int 0x10
    ret


melons:
    times NUM_MELONS*3 db -1        ; init x (word) and y (byte) to -1
rand_next:
    dw 0
score:
    dw 0
player_y:
    dw HEIGHT/2 - MELON_HEIGHT/2    ; middle
melon_timer:
    db MELON_TIMER
dead:
    db 1
game_over_msg:
    db "press a key"


end:

;;; end signature
times 510-($-$$) db 0
dw 0xAA55