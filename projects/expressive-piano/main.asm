; Play recorded piano performances on every SID voice of a C64 Ultimate.
; voices.inc shares the voices and plays the notes. keyboard.inc draws the keys.
; tables.inc holds the sound of the piano and the scores.
; Sources: Commodore 64 Programmer's Reference Guide (1982), c64-prg, PDF pages.
; guidance/techniques/sid-music.md (eight SIDs) and note-loudness.md (the strike).

SID     :?= $d400               ; the first chip
ASSUME  :?= 0                   ; for the check only: 8 skips the search for the chips
SPLIT_A8 :?= 0                  ; for the check only: where ASSUME puts them
FIRST   :?= 0                   ; for the check only: the first piece
TEST_PICTURE :?= 0              ; for the check only: show fixed keys and play nothing
TEST_NEXT :?= 0                 ; for the check only: press this key after 100 strikes

LEAD    = 60                    ; ms from the choice of a voice to its strike
TICK    = 20                    ; ms between two steps of the loudness
PAUSE   = 300                   ; ticks between two pieces
PIECES  = 4
VOICES  = 24
MIDDLE_C = 39                   ; key 0 is A0
BARS    = SCREEN+40*(FELT_ROW-3)+8        ; three rows of the screen

; Zero page. The KERNAL does not run after the start.
        .virtual $02
ptr     .word ?,?               ; the score: the sounding reader, then the early reader
due     .word ?,?,?             ; ms: the next event of each reader, then the next tick
now     .word ?                 ; ms
key     .byte ?
velocity .byte ?
zone    .byte ?
steps   .byte ?
curve   .word ?
voice   .word ?                 ; a chip or a voice
side    .byte ?                 ; 0 left, 1 right
low     .byte ?
high    .byte ?
chosen  .byte ?
least   .byte ?
last    .byte ?                 ; index of the last voice
pedal   .byte ?
playing .byte ?                 ; 0 when the score is at its end or stopped
early_end .byte ?               ; the early reader is at the end
fifo_in .byte ?
fifo_out .byte ?
pausing .word ?                 ; ticks before the next piece, 0 when there is none
current .byte ?                 ; the piece
pressed .byte ?                 ; the key of the last scan
cell    .word ?                 ; a character of the picture
ink     .byte ?
mask    .byte ?
others  .byte ?
light_at .byte ?                ; the last key that light compared
        .endvirtual

* = $0801
        .word (+),2026
        .null $9e,format("%4d",start)
+       .word 0

start   sei
        jsr find_chips
        ldx #0
-       lda page1,x             ; CHROUT, PDF 297
        beq +
        jsr $ffd2
        inx
        bne -
+       ldx #0
-       lda page2,x
        beq +
        jsr $ffd2
        inx
        bne -
+       lda chips
        ora #"0"
        sta $0400+40*8+36
        sei                     ; CHROUT turned interrupts on
        jsr set_screen
        jsr set_voices
        jsr set_clock
        lda #FIRST
        jsr play_piece
        .if TEST_PICTURE        ; for the check only
        ldx #KEYS_88-1
-       lda test_keys,x
        sta want,x
        dex
        bpl -
-       jsr light
        jsr struck
        jmp -
test_keys .for k = 0, k < KEYS_88, k += 1
        .byte (k*k/5+k) % 3
        .endfor
        .endif

; Do the earliest event when its time comes. The order never depends on the speed
; of the program, so the same score always uses the same voices.
loop    jsr read_clock
        ldx #4                  ; the tick
        lda playing
        beq ready
        lda due+4
        cmp due
        lda due+5
        sbc due+1
        bmi +
        ldx #0                  ; the sounding reader goes first in the same ms
+       lda early_end
        bne ready
        lda due+2
        cmp due,x
        lda due+3
        sbc due+1,x
        bpl ready
        ldx #2
ready   lda now
        cmp due,x
        lda now+1
        sbc due+1,x
        bmi idle
        jsr event
        jmp loop
idle    jsr scan
        jsr light
        jmp loop

event   cpx #4
        beq +
        jmp read_score
+       jmp tick_voices

; --- A clock of 1 ms that a long strike cannot stop. Timer A counts system clocks.
; Timer B counts the underflows of timer A, down from $FFFF (PDF 348-350, 449).
set_clock
        lda #0
        sta $dc0e
        sta $dc0f
        ldx $02a6               ; 0 = NTSC, 1 = PAL (PDF 337)
        lda latch_lo,x
        sta $dc04
        lda latch_hi,x
        sta $dc05
        lda #$ff
        sta $dc06
        sta $dc07
        lda #$51                ; B: load, count timer A
        sta $dc0f
        lda #$11                ; A: load, count system clocks
        sta $dc0e
        rts

read_clock
-       lda $dc07
        tax
        lda $dc06
        cpx $dc07
        bne -                   ; the high byte changed between the reads
        eor #$ff
        sta now
        txa
        eor #$ff
        sta now+1
        rts

; --- Keys 1 to 4 select a piece. Space stops. Columns and rows: PDF 113, 347-348,
; and the key coordinates of VICE 3.10, C64/gtk3_sym.vkm.
scan    ldy #PIECES
-       lda columns,y
        sta $dc00
        lda $dc01
        and rows,y
        beq +
        dey
        bpl -
+       cpy pressed
        beq +
        sty pressed
        tya
        bmi +
press   cmp #PIECES
        bne play_piece
        lda #0                  ; space
        sta playing
        sta pausing
        sta pausing+1
        jmp silence
+       rts
columns .byte $7f,$7f,$fd,$fd,$7f
rows    .byte 1,8,1,8,16

; --- Start piece A.
play_piece
        sta current
        jsr silence
        ldx #PIECES-1           ; show the piece
-       lda #3                  ; cyan
        cpx current
        bne +
        lda #7                  ; yellow
+       pha
        lda line_lo,x
        sta curve
        lda line_hi,x
        sta curve+1
        pla
        ldy #33
-       sta (curve),y
        dey
        bpl -
        dex
        bpl --
        ldx current
        lda score_lo,x
        sta ptr
        sta ptr+2
        lda score_hi,x
        sta ptr+1
        sta ptr+3
        lda #0
        sta early_end
        sta pausing
        sta pausing+1
        sta steals
        sta steals+1
        sta drops
        sta drops+1
        sta late
        lda #1
        sta playing
        jsr read_clock
        lda now
        sta due+2
        clc
        adc #LEAD
        sta due
        lda now+1
        sta due+3
        adc #0
        sta due+1
        lda now
        clc
        adc #TICK
        sta due+4
        lda now+1
        adc #0
        sta due+5
        rts

        .include "voices.inc"
        .include "keyboard.inc"
        .include "tables.inc"
