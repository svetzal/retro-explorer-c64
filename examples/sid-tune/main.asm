; Play a tune on the three voices of one SID, from a table of notes.
; Three example parts set up the sound chip, keep time and play the notes.
; There is no context code. The screen stays as BASIC left it.
; Source: Commodore 64 Programmer's Reference Guide (1982), resource c64-prg.

WAVE :?= $40                    ; control register: $10 triangle, $20 sawtooth, $40 pulse
SID = $d400                     ; PDF 343
QUARTER = 48                    ; ticks in a quarter note: 480 ms
GAP = 6                         ; ticks of silence before the next note
END = $ff

* = $0801
        .word (+),2026
        .null $9e,format("%4d",start)
+       .word 0

start   sei                     ; the KERNAL interrupt also reads the timer flag

; >>> EXAMPLE 1 of 3: silence the chip, then set the pulse width and the volume.
        ldx #24
        lda #0
-       sta SID,x               ; registers 0-24 are write-only (PDF 480)
        dex
        bpl -
        ldx #2
-       ldy offset,x
        lda #$08                ; pulse width $800 is a square wave (PDF 481)
        sta SID+3,y
        dex
        bpl -
        lda #$0f                ; no filter, full volume (PDF 487)
        sta SID+$18
; <<< END EXAMPLE

; >>> EXAMPLE 2 of 3: count ticks of 10 ms with CIA 1 timer A (PDF 348-349).
; The clock sets the pitch and the tick, so PAL and NTSC need their own values.
        lda $02a6               ; 0 = NTSC, 1 = PAL (PDF 337)
        beq is_ntsc
        ldx #size(pal)-1
-       lda pal,x
        sta clocked,x
        dex
        bpl -
        bmi clock
is_ntsc ldx #size(ntsc)-1
-       lda ntsc,x
        sta clocked,x
        dex
        bpl -
clock   lda latch
        sta $dc04
        lda latch+1
        sta $dc05
        lda #$11                ; load the latch, then run continuously
        sta $dc0e
        lda $dc0d               ; drop a flag that the KERNAL timer left behind
wait    lda $dc0d               ; a read clears the flag
        and #$01                ; timer A reached zero
        beq wait
        jsr tick
sample  jmp wait                ; the check stops here
; <<< END EXAMPLE

; >>> EXAMPLE 3 of 3: move each voice through the score, one tick at a time.
tick    ldx #2
voice   dec left,x
        beq next
        lda left,x
        cmp #GAP
        bne done
        ldy offset,x
        lda #WAVE               ; gate off
        sta SID+4,y
        lda #0                  ; the fastest rates, or the next note starts late
        sta SID+5,y
        sta SID+6,y
done    dex
        bpl voice
        rts

next    ldy place,x
        lda score,y
        cmp #END
        bne +
        ldy #tune-score         ; repeat the tune without the opening rests
+       lda score+1,y
        sta left,x
        lda score,y
        sta note
        iny
        iny
        tya
        sta place,x
        ldy note                ; 0 is a rest
        beq done
        lda pitch_hi-1,y
        pha
        lda pitch_lo-1,y
        ldy offset,x
        sta SID,y
        pla
        sta SID+1,y
        lda #WAVE|1             ; gate on: the attack starts
        sta SID+4,y
        lda #$19                ; attack 8 ms, decay 750 ms (PDF 484-485)
        sta SID+5,y
        lda #$60                ; hold level 6 of 15
        sta SID+6,y
        bne done                ; always
; <<< END EXAMPLE

offset  .byte 0,7,14            ; first register of each voice (PDF 480)
left    .byte 1,1,1             ; ticks to the next entry
place   .byte tune-score,tune-score-2,0 ; each voice starts one bar later
note    .byte 0

; Note numbers: 1 is C2, 25 is C4. Each entry is a note and its length in ticks.
G3 = 20
C4 = 25
D4 = 27
E4 = 29
F4 = 30
G4 = 32
A4 = 34
BAR = 4*QUARTER
score   .byte 0,BAR,0,BAR       ; opening rests for voices 3 and 2
; Frere Jacques, traditional.
tune    .for repeat = 0, repeat < 2, repeat += 1
        .byte C4,QUARTER,D4,QUARTER,E4,QUARTER,C4,QUARTER
        .endfor
        .for repeat = 0, repeat < 2, repeat += 1
        .byte E4,QUARTER,F4,QUARTER,G4,2*QUARTER
        .endfor
        .for repeat = 0, repeat < 2, repeat += 1
        .byte G4,QUARTER/2,A4,QUARTER/2,G4,QUARTER/2,F4,QUARTER/2,E4,QUARTER,C4,QUARTER
        .endfor
        .for repeat = 0, repeat < 2, repeat += 1
        .byte C4,QUARTER,G3,QUARTER,C4,2*QUARTER
        .endfor
        .byte END

; Values from the clock: Christian Bauer, VIC-II article, section 2.1 (bauer-vic-ii).
; Pitch = frequency * 2^24 / clock (PDF 481). Note 34 is A4 at 440 Hz.
; The timer counts latch + 1 cycles. The check measures this.
NOTES = 60                      ; C2 to B6
clock_values .macro
        .word round(\1/100.0)-1
        .for n = 1, n <= NOTES, n += 1
        .byte <round(440.0*2.0**((n-34)/12.0)*16777216.0/\1)
        .endfor
        .for n = 1, n <= NOTES, n += 1
        .byte >round(440.0*2.0**((n-34)/12.0)*16777216.0/\1)
        .endfor
        .endmacro
ntsc    .block
        .clock_values 1022700.0
        .endblock
pal     .block
        .clock_values 985248.0
        .endblock
clocked
latch   .word ?
pitch_lo .fill NOTES
pitch_hi .fill NOTES
