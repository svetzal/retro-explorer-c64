; The text of the screen, the list of pieces and the keys.

MENU_WIDTH = 34                 ; characters in one line of the menu file
MENU_ROW = 2                    ; the first piece
MESSAGE = SCREEN+40*1+2
HELP_ROW = 12
MOST    = 10                    ; pieces in the list
KEY_STOP = MOST
KEY_DISK = MOST+1

; --- Write the fixed text. Each part has its address, its characters and $FF.
set_text
        lda #<texts
        sta ptr
        lda #>texts
        sta ptr+1
        ldx #0
-       jsr fetch
        sta cell
        jsr fetch
        sta cell+1
        ora #0
        beq +                   ; the end
        ldy #0
-       jsr fetch
        cmp #$ff
        beq --
        sta (cell),y
        iny
        bne -
+       lda chips
        ora #"0"                ; the same code on the screen (PDF 396)
        sta SCREEN+40*HELP_ROW+37
        rts

; --- Show the menu from ptr to filled: the title, then one line for each piece.
show_menu
        lda #0
        sta pieces
        ldx #0
menu_line
        lda line_lo,x
        sta cell
        lda line_hi,x
        sta cell+1
        clc                     ; is the next line complete?
        lda ptr
        adc #MENU_WIDTH
        tay
        lda ptr+1
        adc #0
        cpy filled
        beq +
        bcc +
        cmp filled+1
        bcc copy_line
        bcs empty_line
+       cmp filled+1
        bcc copy_line
        beq copy_line
empty_line
        ldy #MENU_WIDTH+2
        lda #" "
-       sta (cell),y
        dey
        bpl -
        bmi next_line
copy_line
        txa                     ; the key, then the title of the piece
        beq +
        stx pieces
        ldy #0
        lda digits-1,x
        sta (cell),y
        lda cell
        clc
        adc #3
        sta cell
+       ldy #MENU_WIDTH-1
-       lda (ptr),y
        sta (cell),y
        dey
        bpl -
        lda ptr
        clc
        adc #MENU_WIDTH
        sta ptr
        bcc next_line
        inc ptr+1
next_line
        inx
        cpx #MOST+1
        bne menu_line
        rts
digits  .enc "screen"
        .text "1234567890"
        .enc "none"

; --- Show the line of the current piece in yellow.
highlight
        ldx #MOST
-       lda #3                  ; cyan
        dex
        cpx current
        bne +
        lda #7                  ; yellow
+       inx
        pha
        lda line_lo,x
        sta cell
        lda line_hi,x
        clc
        adc #>(COLOURS-SCREEN)
        sta cell+1
        pla
        ldy #MENU_WIDTH+2
-       sta (cell),y
        dey
        bpl -
        dex
        bne --
        rts

line_lo .for n = 0, n <= MOST, n += 1
        .byte <(SCREEN+40*(n ? MENU_ROW-1+n : 0)+2)
        .endfor
line_hi .for n = 0, n <= MOST, n += 1
        .byte >(SCREEN+40*(n ? MENU_ROW-1+n : 0)+2)
        .endfor

; --- Keys 1 to 9 and 0 select a piece. Space stops. D reads another disk. Columns and
; rows: PDF 113, 347-348, and the key coordinates of VICE 3.10, C64/gtk3_sym.vkm.
scan    ldy #rows-columns-1     ; size(columns) would leave out D
-       lda columns,y
        sta $dc00
        lda $dc01
        and rows,y
        beq +
        dey
        bpl -
+       cpy pressed
        beq no_key
        sty pressed
        tya
        bmi no_key
        .if DISK
        cmp #KEY_DISK
        bne +
        jmp read_disk
+
        .endif
        cmp #KEY_STOP
        beq stop
press   cmp pieces
        bcs no_key
        jmp play_piece
stop    lda #0
        sta playing
        sta pausing
        sta pausing+1
        jmp silence
no_key  rts
columns .byte $7f,$7f,$fd,$fd,$fb,$fb,$f7,$f7,$ef,$ef,$7f
        .if DISK
        .byte $fb
        .endif
rows    .byte 1,8,1,8,1,8,1,8,1,8,16
        .if DISK
        .byte 4
        .endif

        .enc "screen"
texts   .word SCREEN+40*HELP_ROW+2
        .text "space  stop",$ff
        .if DISK
        .word SCREEN+40*HELP_ROW+16
        .text "d  disk",$ff
        .endif
        .word SCREEN+40*HELP_ROW+26
        .text "sid chips:",$ff
        .word SCREEN+40*LEGEND_ROW+4
        .text "key down",$ff
        .word SCREEN+40*LEGEND_ROW+19
        .text "still ringing",$ff
        .word SCREEN+40*24+2
        .text "maestro v3, google. cc by-nc-sa 4.0",$ff
        .word 0
        .enc "none"
