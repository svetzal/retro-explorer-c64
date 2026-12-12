; Give each note its own loudness on one SID voice.
; Two example parts prepare a voice and strike it at a chosen level.
; The timer, the pitch tables, the score and the player are context.
; Registers: Commodore 64 Programmer's Reference Guide (1982), c64-prg, PDF 480-485.
; Envelope counters: reSID envelope.h (resid-envelope).

METHOD :?= 0                    ; 0 strike, 1 strike and brightness, 2 sustain level only
RING = $0a                      ; release 10: 1.5 s from the highest level to zero
LEAD = 5                        ; ticks of 10 ms before a voice is used again
SID = $d400
END = $ff

* = $0801
        .word (+),2026
        .null $9e,format("%4d",start)
+       .word 0

start   sei                     ; the KERNAL interrupt also reads the timer flag
        ldx #24
        lda #0
-       sta SID,x               ; attack, decay, sustain and release are all 0
        dex
        bpl -
        ldy #14
-       lda #$08                ; square wave
        sta SID+3,y
        tya
        sec
        sbc #7
        tay
        bpl -
        lda #$0f
        sta SID+$18

; --- CONTEXT: a tick of 10 ms, as in examples/sid-tune.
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
wait    lda $dc0d
        and #$01
        beq wait
        jsr tick
sample  jmp wait                ; the check stops here

; --- CONTEXT: read the score. The notes use the three voices in turn.
tick    dec left
        beq next
        lda left
        cmp #LEAD
        beq prepare
        rts
next    ldx place
        lda score,x
        cmp #END
        bne +
        ldx #0
+       lda score+2,x
        sta left
        ldy score,x             ; note number
        lda pitch_lo-1,y
        sta low
        lda pitch_hi-1,y
        sta high
        ldy score+1,x           ; velocity, 1 to 127
        inx
        inx
        inx
        stx place
        ldx levels,y
        ldy offset
        lda low
        sta SID,y
        lda high
        sta SID+1,y
        jsr strike
        lda offset              ; 0, 7, 14, then 0 again
        clc
        adc #7
        cmp #21
        bne +
        lda #0
+       sta offset
        rts

; >>> EXAMPLE 1 of 2: prepare the next voice at least 40 ms before its strike.
; Release 0 stops the old note. It also brings the rate counter below 9.
; Without this, the counter can pass its target and count for 33 ms before it returns.
prepare ldy offset
        lda #$40                ; gate off
        sta SID+4,y
        lda #0
        sta SID+5,y
        sta SID+6,y
        rts
; <<< END EXAMPLE

; >>> EXAMPLE 2 of 2: strike voice Y at level X, from 1 to 240.
; Attack 0 rises one level each 9 cycles. Close the gate at the correct level.
; Open the gate while all rates are 0, and write the new release after it.
; Then the release is the decay of the note.
strike
        .if METHOD == 2
        lda #$41                ; for comparison: the usual way
        sta SID+4,y             ; the attack always rises to 255
        lda #$09                ; decay 750 ms
        sta SID+5,y
        txa
        and #$f0                ; then the note falls to a sustain level
        ora #RING
        sta SID+6,y
        rts
        .else
        .if METHOD == 1
        lda widths,x            ; a louder note has a narrower pulse
        sta SID+3,y
        lda #0
        sta SID+2,y
        .endif
-       lda $d012               ; the VIC-II stops the CPU on line 3 of each eight
        and #$07                ; start on line 4, so that a soft note is exact
        cmp #$04
        bne -
        lda #$41                ; pulse, gate on
        sta SID+4,y
        lda #RING               ; write this only after the gate opens
        sta SID+6,y
-       nop                     ; 9 cycles in each pass
        nop
        dex
        bne -
        lda #$40                ; gate off: the note decays from here
        sta SID+4,y
        rts
        .endif
; <<< END EXAMPLE

left    .byte 1
place   .byte 0
offset  .byte 0
low     .byte 0
high    .byte 0

; Level for each velocity: the curve of the expressive piano project on the Amiga.
levels  .byte 1
        .for v = 1, v < 128, v += 1
        .byte v < 4 ? 1 : round(240*(v/127.0)**1.5)
        .endfor
        .if METHOD == 1
; High byte of the pulse width: $8 is 50%, $1 is 6%.
widths  .for n = 0, n < 256, n += 1
        .byte n >= 210 ? 1 : 8-n/30
        .endfor
        .endif

; Note 1 is C2, 25 is C4. Each entry is a note, a velocity and a length in ticks.
score   .for n, v in [(25,16),(27,32),(29,48),(30,64),(32,80),(34,96),(36,112),(37,127)]
        .byte n,v,50
        .endfor
        .byte 37,127,100
; Broken chords from Beethoven, Piano Sonata 14, first movement, bars 1, 3 and 4.
; The velocities are ours: they grow to the middle and then fall.
chords  .for n, v in [(21,30),(26,24),(29,28),(21,34),(26,28),(29,32),(21,40),(26,32),(29,38),(21,46),(26,38),(29,44)]
        .byte n,v,36
        .endfor
        .for n, v in [(22,58),(26,50),(29,60),(22,68),(26,60),(29,74),(22,84),(27,76),(31,104),(22,92),(27,80),(31,96)]
        .byte n,v,36
        .endfor
        .for n, v in [(21,76),(25,64),(31,72),(21,60),(26,50),(29,56),(21,46),(26,38),(28,42),(19,36),(25,28),(28,24)]
        .byte n,v,36
        .endfor
        .byte 26,40,250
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
