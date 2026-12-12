; Play recorded piano performances on every SID voice of a C64 Ultimate.
; voices.inc shares the voices and plays the notes. keyboard.inc draws the keys.
; menu.inc lists the pieces and reads the keyboard. drive.inc loads them from a disk.
; tables.inc holds the sound of the piano.
; Sources: Commodore 64 Programmer's Reference Guide (1982), c64-prg, PDF pages.
; guidance/techniques/sid-music.md (eight SIDs) and note-loudness.md (the strike).

DISK    :?= 0                   ; 1 plays from a disk, 0 plays four pieces in the program
SID     :?= $d400               ; the first chip
ASSUME  :?= 0                   ; for the check only: 8 skips the search for the chips
SPLIT_A8 :?= 0                  ; for the check only: where ASSUME puts them
FIRST   :?= 0                   ; for the check only: the first piece
TEST_PICTURE :?= 0              ; for the check only: show fixed keys and play nothing
TEST_NEXT :?= 0                 ; for the check only: press this key after 100 strikes

LEAD    = 60                    ; ms from the choice of a voice to its strike
TICK    = 20                    ; ms between two steps of the loudness
PAUSE   = 300                   ; ticks between two pieces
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
pieces  .byte ?                 ; pieces in the menu
filled  .word ?                 ; the end of the bytes that we have
complete .byte ?                ; 1 when the file is complete, 2 after an error
opened  .byte ?
goal    .word ?
since   .word ?
source  .word ?                 ; for the check only: the drive in RAM
        .endvirtual

* = $0801
        .word (+),2026
        .null $9e,format("%4d",start)
+       .word 0

start   sei
        lda #$7f                ; CIA 1 sends no interrupts (PDF 449)
        sta $dc0d
        lda $dc0d
        .if DISK
        lda $ba                 ; the drive that loaded this program (PDF 334)
        cmp #8
        bcc +
        cmp #31
        bcs +
        sta device
+
        .endif
        jsr find_chips
        jsr set_screen
        jsr set_text
        jsr set_voices
        jsr set_clock
        lda #0
        sta opened
        sta pieces
        .if DISK
        jsr read_disk
        .else
        lda #<menu
        sta ptr
        lda #>menu
        sta ptr+1
        lda #<menu_end
        sta filled
        lda #>menu_end
        sta filled+1
        jsr show_menu
        lda #FIRST
        jsr play_piece
        .endif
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
        .if DISK
        lda complete
        bne +
        sec
        lda filled
        sbc ptr+2
        tay
        lda filled+1
        sbc ptr+3
        bne +
        cpy #3
        bcs +
        jsr refill
        jmp loop
+
        .endif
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
idle
        .if DISK
        jsr use_drive
        lda pieces
        bne +
        jsr waiting
+
        .endif
        jsr scan
        jsr light
        jmp loop
waiting rts                     ; the check stops here when there is no disk

event   cpx #4
        beq +
        jmp read_score
+       jmp tick_voices

; --- A clock of 1 ms that a long strike cannot stop. Timer A counts system clocks.
; Timer B counts the underflows of timer A, down from $FFFF (PDF 348-350, 449).
; CIA 2 has the same timers (PDF 451-452). It sends no interrupt, because we turn none on.
set_clock
        lda #0
        sta $dd0e
        sta $dd0f
        ldx $02a6               ; 0 = NTSC, 1 = PAL (PDF 337)
        lda latch_lo,x
        sta $dd04
        lda latch_hi,x
        sta $dd05
        lda #$ff
        sta $dd06
        sta $dd07
        lda #$51                ; B: load, count timer A
        sta $dd0f
        lda #$11                ; A: load, count system clocks
        sta $dd0e
        rts

read_clock
-       lda $dd07
        tax
        lda $dd06
        cpx $dd07
        bne -                   ; the high byte changed between the reads
        eor #$ff
        sta now
        txa
        eor #$ff
        sta now+1
        rts

; --- Start piece A.
play_piece
        sta current
        jsr silence
        jsr highlight
        .if DISK
        lda #0
        sta playing
        sta pausing
        sta pausing+1
        sta waits
        lda #SAY_LOADING
        jsr say
        ldx current
        inx
        txa
        jsr open_file
        lda #>(BUFFER+HEAD)
        sta goal+1
        lda #<(BUFFER+HEAD)
        sta goal
        jsr hold
        lda complete
        cmp #2
        bne +
        jmp no_disk
+       lda #SAY_NOTHING
        jsr say
        lda #<BUFFER
        sta ptr
        sta ptr+2
        lda #>BUFFER
        sta ptr+1
        sta ptr+3
        .else
        ldx current
        lda score_lo,x
        sta ptr
        sta ptr+2
        lda score_hi,x
        sta ptr+1
        sta ptr+3
        .endif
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
        .include "menu.inc"
        .if DISK
        .include "drive.inc"
        .endif
        .include "tables.inc"
        .if DISK                ; where the check stops
        .if TEST_DRIVE
checked = struck
        .else
checked = waiting
        .endif
        .endif
