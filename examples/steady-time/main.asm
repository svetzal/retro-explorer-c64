; Keep steady time while the CPU is busy with other work.
; Three example parts link two CIA timers, read them and do each event at its time.
; The slow work and the sound of the beat are context.
; Timers: Commodore 64 Programmer's Reference Guide (1982), c64-prg, PDF 348-350, 449-450.

LINKED :?= 1                    ; 1 linked timers, 0 for comparison: count one flag
HALF_BEAT = 125                 ; ms
SID = $d400

now = $fb                       ; ms, 16 bits
due = $fd                       ; ms, 16 bits: the next event

* = $0801
        .word (+),2026
        .null $9e,format("%4d",start)
+       .word 0

start   sei                     ; the KERNAL uses timer A for its own interrupt
        lda #$0f
        sta SID+$18
        lda #$20                ; pitch of the beat
        sta SID+1

; >>> EXAMPLE 1 of 3: link the timers. Timer A counts the clocks of one ms. Timer B
; counts the underflows of timer A. No code runs to keep the time.
        lda #0
        sta $dc0e               ; stop both
        sta $dc0f
        ldx $02a6               ; 0 = NTSC, 1 = PAL (PDF 337)
        lda latch_lo,x
        sta $dc04
        lda latch_hi,x
        sta $dc05
        lda #$ff                ; timer B counts down from $FFFF
        sta $dc06
        sta $dc07
        lda #$51                ; timer B: start, load, count underflows of timer A
        sta $dc0f
        lda #$11                ; timer A: start, load, count system clocks
        sta $dc0e
; <<< END EXAMPLE
        lda $dc0d               ; drop a flag that the KERNAL timer left behind
        lda #0
        sta now
        sta now+1
        sta due+1
        lda #HALF_BEAT
        sta due

loop    jsr work
        jsr read_clock
; >>> EXAMPLE 3 of 3: do an event when its time comes. Add the interval to the planned
; time, not to the present time. Then a late event does not delay the next one.
        lda now
        cmp due
        lda now+1
        sbc due+1
        bmi loop                ; correct for waits below 32768 ms
        lda due
        clc
        adc #HALF_BEAT
        sta due
        bcc +
        inc due+1
+
; <<< END EXAMPLE
        jsr beat
step    jmp loop                ; the check stops here

        .if LINKED
; >>> EXAMPLE 2 of 3: read the 16 bits. The high byte can change between the two reads,
; so compare it and try again.
read_clock
        lda $dc07
        tax
        lda $dc06
        cpx $dc07
        bne read_clock
        eor #$ff                ; down from $FFFF becomes up from 0
        sta now
        txa
        eor #$ff
        sta now+1
        rts
; <<< END EXAMPLE
        .else
read_clock                      ; for comparison: one flag, however many ms went by
        lda $dc0d
        and #$01
        beq +
        inc now
        bne +
        inc now+1
+       rts
        .endif

; --- CONTEXT: work that takes from 1 to 8 ms.
work    inc turn
        lda turn
        and #$07
        tay
-       ldx #203
-       dex                     ; 5 cycles in each pass
        bne -
        dey
        bpl --
        rts
turn    .byte 0

; --- CONTEXT: a short sound on each beat, as guidance/techniques/note-loudness.md advises.
beat    lda phase
        eor #1
        sta phase
        bne +
        lda #$10                ; gate off, then the fastest rates
        sta SID+4
        lda #0
        sta SID+5
        sta SID+6
        rts
+       lda #$11                ; triangle, gate on
        sta SID+4
        lda #$06                ; decay 168 ms
        sta SID+5
        rts
phase   .byte 0

; Timer A counts latch + 1 clocks. Clocks: bauer-vic-ii, section 2.1.
latch_lo .byte <1022,<984
latch_hi .byte >1022,>984
