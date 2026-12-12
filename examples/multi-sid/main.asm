; Address up to eight SIDs on a C64 Ultimate and play 24 voices.
; Two example parts count the separate chips and address every voice.
; The player and the tune are context. They come from examples/sid-tune.
; Registers: Commodore 64 Programmer's Reference Guide (1982), c64-prg, PDF 480-488.
; Addresses: 1541ultimate firmware, u64_config.cc (ultimate-u64-config), and the
; C64 Ultimate trial in guidance/techniques/sid-music.md.

SID :?= $d400                   ; one 256-byte page holds eight chips, 32 bytes apart
ASSUME :?= 0                    ; for the check only: 8 skips the count
QUARTER = 48                    ; ticks of 10 ms
BAR = 4*QUARTER
GAP = 6
END = $ff

* = $0801
        .word (+),2026
        .null $9e,format("%4d",start)
+       .word 0

start   sei                     ; keep interrupts out of the count

        .if ASSUME
        lda #ASSUME             ; for the check only
        sta chips
        .else
; >>> EXAMPLE 1 of 2: count the separate chips from $D400 up.
; Lock oscillator 3 of every chip at zero, then release it on one chip only.
; The next chip is separate if it moves and no lower chip moves with it.
        lda #32
        sta chip
test    ldx #$e0
lock    lda #$ff
        sta SID+$0e,x           ; fastest pitch for oscillator 3
        sta SID+$0f,x
        lda #$28                ; sawtooth and TEST: held at zero (PDF 482)
        sta SID+$12,x
        txa
        sec
        sbc #32
        tax
        bcs lock
        ldx chip
        lda #$20                ; release this one
        sta SID+$12,x
        jsr moves
        beq counted             ; no chip answers here
lower   txa
        sec
        sbc #32
        tax
        jsr moves
        bne counted             ; the same chip answers at a lower address
        cpx #0
        bne lower
        lda chip
        clc
        adc #32
        sta chip
        bne test                ; 0 after the eighth chip
counted lda chip
        lsr
        lsr
        lsr
        lsr
        lsr
        bne +
        lda #8
+       sta chips
; <<< END EXAMPLE
        .endif

; --- CONTEXT: report the count, choose values for the clock and start the timer.
        ldx #0
-       lda title,x
        beq +
        jsr $ffd2               ; CHROUT (PDF 297)
        inx
        bne -
+       lda chips
        ora #"0"
        jsr $ffd2
        sei                     ; CHROUT turned interrupts on, and the KERNAL's
                                ; handler would take timer flags from the player
        lda $02a6               ; 0 = NTSC, 1 = PAL (PDF 337)
        beq is_ntsc
        ldx #size(pal)-1
-       lda pal,x
        sta clocked,x
        dex
        bpl -
        bmi +
is_ntsc ldx #size(ntsc)-1
-       lda ntsc,x
        sta clocked,x
        dex
        bpl -
+       lda latch
        sta $dc04               ; CIA 1 timer A (PDF 348-349)
        lda latch+1
        sta $dc05
        lda #$11
        sta $dc0e
        lda $dc0d               ; drop a flag that the KERNAL timer left behind

; >>> EXAMPLE 2 of 2: reach every voice with one index register.
; offset = 32 * chip + 7 * voice. The largest voice register is $D4F4.
        ldx #0
        txa
-       sta SID,x               ; silence all eight chips
        inx
        bne -
        ldx chips               ; three voices for each chip found
        lda voices-1,x
        sta last
        tax
-       ldy offset,x
        lda #$08                ; pulse width $800: a square wave
        sta SID+3,y
        dex
        bpl -
        lda #$0f                ; each chip has its own volume and filter
        .for chip_number = 0, chip_number < 8, chip_number += 1
        sta SID+32*chip_number+$18
        .endfor
; <<< END EXAMPLE

; --- CONTEXT: the player of examples/sid-tune, with a transposition for each voice.
wait    lda $dc0d
        and #$01
        beq wait
        jsr tick
sample  jmp wait                ; the check stops here

tick    ldx last
voice   dec left,x
        beq next
        lda left,x
        cmp #GAP
        bne done
        ldy offset,x
        lda control,x           ; gate off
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
        ldy #tune-score
+       lda score+1,y
        sta left,x
        lda score,y
        sta note
        iny
        iny
        tya
        sta place,x
        lda note
        beq done
        clc
        adc transpose,x
        tay
        lda pitch_hi-1,y
        pha
        lda pitch_lo-1,y
        ldy offset,x
        sta SID,y
        pla
        sta SID+1,y
        lda control,x
        ora #$01                ; gate on
        sta SID+4,y
        lda #$19                ; attack 8 ms, decay 750 ms
        sta SID+5,y
        lda sustain,x
        sta SID+6,y
        bne done                ; always

moves   lda SID+$1b,x           ; oscillator 3 output (PDF 488)
        ora SID+$1b,x
        ora SID+$1b,x
        ora SID+$1b,x
        rts

title   .null $93,"frere jacques",13,13,"sid chips: "
chip    .byte 0
chips   .byte 0
last    .byte 0
note    .byte 0
voices  .for n = 1, n <= 8, n += 1
        .byte 3*n-1             ; index of the last voice
        .endfor
offset  .for n = 0, n < 8, n += 1
        .byte 32*n,32*n+7,32*n+14
        .endfor
control .for n = 0, n < 8, n += 1
        .byte $40,$10,$10       ; pulse tune, triangle octaves
        .endfor
sustain .for n = 0, n < 8, n += 1
        .byte $60,$40,$60
        .endfor
transpose .for n = 0, n < 8, n += 1
        .byte 0,12,256-12
        .endfor
left    .fill 24,1
place   .for n = 0, n < 8, n += 1
        .byte tune-score-2*n,tune-score-2*n,tune-score-2*n ; one bar later on each chip
        .endfor

; Note 1 is C2, 25 is C4. Each entry is a note and its length in ticks.
G3 = 20
C4 = 25
D4 = 27
E4 = 29
F4 = 30
G4 = 32
A4 = 34
score   .fill 14,[0,BAR]        ; one opening rest for each later chip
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
