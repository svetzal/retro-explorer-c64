; A picture of the 88 keys. A key is orange while it is down and yellow while the pedal
; or a string without a damper lets it ring.
;
; Multicolour characters (c64-prg, PDF 134-136): each pair of bits is one dot of two
; pixels. 00 is $D021, 01 is $D022, 10 is $D023 and 11 is the colour of the cell.
; Each column of the screen has one character for the part with black keys and one for the
; part below them. The rows of a part repeat the same character, so one write of 8 bytes
; changes the full height of a key.
;
; The screen and the characters are in VIC bank 3, which has no image of the character
; ROM (PDF 121-124).

SCREEN  = $c000
FONT    = $c800
COLOURS = $d800
UPPER   = 128                   ; 40 characters with black keys, then 40 without
LOWER   = 168
BAR     = 112                   ; nine characters, filled from 0 to 8 lines
HELD_MARK = 121
RING_MARK = 122
FELT    = 123
FELT_ROW = 14
UPPER_ROWS = 3
LOWER_ROWS = 2
LEGEND_ROW = 21

; --- Copy the text from $0400, where the KERNAL wrote it, and build the picture.
set_screen
        lda $01                 ; copy the letters from the character ROM (PDF 124, 280)
        pha
        lda #$33                ; the ROM is at $D000 while interrupts are off
        sta $01
        ldx #0
-       .for page = 0, page < 4, page += 1
        lda $d000+256*page,x
        sta FONT+256*page,x
        .endfor
        inx
        bne -
        pla
        sta $01
        ldx #0
-       .for page = 0, page < 4, page += 1
        lda $0400+256*page,x
        sta SCREEN+256*page,x
        lda #3                  ; cyan text
        sta COLOURS+256*page,x
        .endfor
        lda #0
        .for page = 0, page < 3, page += 1
        sta FONT+8*UPPER+256*page,x
        .endfor
        inx
        bne -
        ldx #size(marks)-1
-       lda marks,x
        sta FONT+8*BAR,x
        dex
        bpl -

        ldx #39
-       lda #1                  ; a white title
        sta COLOURS+40*1,x
        lda #5                  ; green bars
        .for row = FELT_ROW-3, row < FELT_ROW, row += 1
        sta COLOURS+40*row,x
        .endfor
        lda #2                  ; red felt above the keys
        sta COLOURS+40*FELT_ROW,x
        lda #FELT
        sta SCREEN+40*FELT_ROW,x
        lda #8+7                ; multicolour, and 11 is yellow
        .for row = 1, row <= UPPER_ROWS+LOWER_ROWS, row += 1
        sta COLOURS+40*(FELT_ROW+row),x
        .endfor
        txa
        clc
        adc #UPPER
        .for row = 1, row <= UPPER_ROWS, row += 1
        sta SCREEN+40*(FELT_ROW+row),x
        .endfor
        adc #LOWER-UPPER        ; the carry is clear
        .for row = 1, row <= LOWER_ROWS, row += 1
        sta SCREEN+40*(FELT_ROW+UPPER_ROWS+row),x
        .endfor
        dex
        bpl -
        lda #HELD_MARK          ; the legend
        sta SCREEN+40*LEGEND_ROW+3
        lda #RING_MARK
        sta SCREEN+40*LEGEND_ROW+18
        lda #8+7
        sta COLOURS+40*LEGEND_ROW+3
        sta COLOURS+40*LEGEND_ROW+18

        ldx #KEYS_88-1
-       lda #0
        sta want,x
        sta shown,x
        tay
        jsr draw
        dex
        bpl -
        stx light_at            ; $FF: start from the highest key

        lda #0
        sta $d020
        sta $d021
        lda #1                  ; white keys
        sta $d022
        lda #8                  ; orange
        sta $d023
        lda $d016
        ora #$10                ; multicolour characters (PDF 134)
        sta $d016
        lda #$02                ; screen at 0, characters at $0800 in the bank (PDF 122-123)
        sta $d018
        lda $dd00
        and #$fc                ; bank 3, $C000-$FFFF (PDF 120-121)
        sta $dd00
        rts

; --- Compare eight keys with the picture, and draw the first one that changed. The main
; loop calls this only when no event is due.
light   ldx light_at
        ldy #8
-       dex
        cpx #KEYS_88
        bcc +
        ldx #KEYS_88-1
+       lda want,x
        cmp shown,x
        bne +
        dey
        bne -
        stx light_at
        rts
+       stx light_at
        sta shown,x
        tay

; --- Draw key X in state Y: 0 up, 1 ringing, 2 down. Keeps X.
draw    lda inks,y
        cpy #0
        bne +
        and white,x             ; a black key that is up is black
+       sta ink
        ldy column,x
        lda upper_lo,y
        sta cell
        lda upper_hi,y
        sta cell+1
        lda upper_left,x
        jsr blend
        lda upper_right,x
        jsr blend_next
        ldy column,x
        lda lower_lo,y
        sta cell
        lda lower_hi,y
        sta cell+1
        lda lower_left,x
        jsr blend
        lda lower_right,x
blend_next
        tay
        lda cell                ; the next character
        clc
        adc #8
        sta cell
        bcc +
        inc cell+1
+       tya
blend   beq +                   ; A: the bits of this key in the character
        sta mask
        ldy #0
        lda (cell),y
        ora mask
        eor mask
        sta others
        lda ink
        and mask
        ora others
        ldy #7
-       sta (cell),y
        dey
        bpl -
+       rts

inks    .byte $55,$ff,$aa       ; 01 white, 11 yellow, 10 orange
want    .fill KEYS_88,0         ; what each key does now
shown   .fill KEYS_88,0         ; what the picture shows

marks   .block                  ; the characters from BAR
        .for n = 0, n <= 8, n += 1
        .for row = 0, row < 8, row += 1
        .byte row >= 8-n ? $ff : 0
        .endfor
        .endfor
        .fill 8,$aa
        .fill 8,$ff
        .byte 0,0,0,0,0,$ff,$ff,0
        .endblock

; The place of each key, in multicolour dots. A white key has two dots and a dark gap.
; A black key covers the gap and the first dot of the next white key.
WHITES  = [0,0,1,2,2,3,3,4,5,5,6,6] ; white keys before each key of an octave from A
BLACKS  = [0,1,0,0,1,0,1,0,0,1,0,1]
left_dot .sfunction n,2+3*(7*(n/12)+WHITES[n%12])+2*BLACKS[n%12]
dot     .sfunction p,$c0>>(2*(p%4))
covered .sfunction n,n > 0 ? BLACKS[(n+11)%12] : 0 ; a black key covers the first dot
near    .sfunction p,n,p/4 == left_dot(n)/4 ? dot(p) : 0 ; the bits in the first character
far     .sfunction p,n,p/4 == left_dot(n)/4 ? 0 : dot(p) ; the bits in the next character
column  .for n = 0, n < KEYS_88, n += 1
        .byte left_dot(n)/4
        .endfor
white   .for n = 0, n < KEYS_88, n += 1
        .byte BLACKS[n%12] ? 0 : $ff
        .endfor
upper_left .for n = 0, n < KEYS_88, n += 1
        .byte (covered(n) ? 0 : near(left_dot(n),n)) | near(left_dot(n)+1,n)
        .endfor
upper_right .for n = 0, n < KEYS_88, n += 1
        .byte far(left_dot(n)+1,n)
        .endfor
lower_left .for n = 0, n < KEYS_88, n += 1
        .byte BLACKS[n%12] ? 0 : near(left_dot(n),n) | near(left_dot(n)+1,n)
        .endfor
lower_right .for n = 0, n < KEYS_88, n += 1
        .byte BLACKS[n%12] ? 0 : far(left_dot(n)+1,n)
        .endfor
upper_lo .for c = 0, c < 40, c += 1
        .byte <(FONT+8*(UPPER+c))
        .endfor
upper_hi .for c = 0, c < 40, c += 1
        .byte >(FONT+8*(UPPER+c))
        .endfor
lower_lo .for c = 0, c < 40, c += 1
        .byte <(FONT+8*(LOWER+c))
        .endfor
lower_hi .for c = 0, c < 40, c += 1
        .byte >(FONT+8*(LOWER+c))
        .endfor
