; Share three voices between more notes than three.
; Three example parts reserve a voice early, strike it later and follow its loudness.
; The timer, the strike, the pitch tables and the score are context.
; Registers: Commodore 64 Programmer's Reference Guide (1982), c64-prg, PDF 480-485.
; Envelope periods: reSID (resid-envelope).

QUIETEST :?= 1                  ; 1 take the quietest voice, 0 for comparison: take turns
VOICES = 3
LEAD = 6                        ; ticks of 10 ms from the choice of a voice to its strike
RING = $0c                      ; release 12: 3 s from the highest level to zero
FALL = 196                      ; loudness in each tick, times 256: guidance/techniques/voice-sharing.md
SID = $d400
END = $ff
EARLY = 0                       ; the reader that reserves
SOUND = 1                       ; the reader that strikes, LEAD ticks later

* = $0801
        .word (+),2026
        .null $9e,format("%4d",start)
+       .word 0

start   sei                     ; the KERNAL interrupt also reads the timer flag
        ldx #24
        lda #0
-       sta SID,x
        dex
        bpl -
        lda #$08                ; square waves
        sta SID+3
        sta SID+10
        sta SID+17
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
        lda #$11
        sta $dc0e
        lda $dc0d               ; drop a flag that the KERNAL timer left behind
wait    lda $dc0d
        and #$01
        beq wait
        jsr fade
        ldx #SOUND              ; strike first: this frees the voice for the early reader
        jsr read
        ldx #EARLY
        jsr read
sample  jmp wait                ; the check stops here

; --- CONTEXT: reader X goes through the score. Each entry is a note, a strike level, its
; loudness and the ticks before the next entry.
read    dec left,x
        bne done
again   ldy place,x
        cpx #EARLY
        bne +
        jsr reserve
        ldx #EARLY
        beq ++
+       jsr strike
        ldx #SOUND
+       ldy place,x
        lda score+3,y
        sta left,x
        iny
        iny
        iny
        iny
        lda score,y
        cmp #END
        bne +
        ldy #0
+       tya
        sta place,x
        lda left,x
        beq again               ; a chord: the next note is in the same tick
done    rts

; >>> EXAMPLE 1 of 3: reserve a voice LEAD ticks before its note. The voice then has time
; to become silent. Put its number in a queue for the strike.
reserve
        .if QUIETEST
        lda #$ff
        sta least
        sta chosen
        ldx #VOICES-1
-       lda reserved,x
        bne +                   ; this voice already waits for a note
        lda loud,x
        cmp least
        bcs +
        sta least
        stx chosen
+       dex
        bpl -
        ldx chosen
        bmi queue               ; no voice: the note is lost, but it keeps its place
        .else
        ldx turn                ; for comparison: the next voice, whatever it plays
        inx
        cpx #VOICES
        bne +
        ldx #0
+       stx turn
        .endif
        lda #1
        sta reserved,x
        lda #0
        sta loud,x
        ldy offset,x
        lda #$40                ; gate off, then the fastest rates
        sta SID+4,y
        lda #0
        sta SID+5,y
        sta SID+6,y
queue   ldy queue_in
        txa
        sta waiting,y
        iny
        tya
        and #7                  ; room for eight notes in LEAD ticks
        sta queue_in
        rts
; <<< END EXAMPLE

; >>> EXAMPLE 2 of 3: the note takes the voice that waits for it.
strike  sty entry
        ldy queue_out
        lda waiting,y
        tax
        iny
        tya
        and #7
        sta queue_out
        txa
        bmi lost                ; this note found no voice
        ldy entry
        lda #0
        sta reserved,x
        sta loud_lo,x
        lda score+2,y
        sta loud,x              ; the loudness at the start of the decay
; <<< END EXAMPLE
; --- CONTEXT: the strike of examples/note-loudness.
        lda score+1,y
        sta level
        lda score,y
        tay
        lda pitch_lo-1,y
        sta low
        lda pitch_hi-1,y
        ldy offset,x
        sta SID+1,y
        lda low
        sta SID,y
        ldx level
-       lda $d012               ; start after the line where the VIC-II stops the CPU
        and #$07
        cmp #$04
        bne -
        lda #$41
        sta SID+4,y
        lda #RING
        sta SID+6,y
-       nop                     ; 9 cycles for each level
        nop
        dex
        bne -
        lda #$40
        sta SID+4,y
lost    rts

; >>> EXAMPLE 3 of 3: follow the loudness of each voice. A program cannot read the
; envelope of voices 1 and 2, so it must keep its own estimate.
fade    ldx #VOICES-1
-       lda loud,x
        beq +                   ; silent
        sec
        lda loud_lo,x
        sbc #FALL
        sta loud_lo,x
        bcs +
        dec loud,x
+       dex
        bpl -
        rts
; <<< END EXAMPLE

left    .byte 1,1+LEAD          ; EARLY, SOUND
place   .byte 0,0
offset  .byte 0,7,14
reserved .fill VOICES,0
loud    .fill VOICES,0          ; 32 for each doubling of the level
loud_lo .fill VOICES,0
waiting .fill 8,0
queue_in .byte 0
queue_out .byte 0
chosen  .byte 0
least   .byte 0
turn    .byte VOICES-1
entry   .byte 0
level   .byte 0
low     .byte 0

; A loud low note, then soft notes above it. Note 1 is C2, 25 is C4.
note    .macro
        .byte \1,\2,int(32.0*log(\2)/log(2.0)+0.5),\3
        .endmacro
bar     .macro
        .note \1,200,0
        .for n in [\2,\3,\4,\3,\2,\3,\4,\3]
        .note n,50,12
        .endfor
        .endmacro
score   .bar 1,25,29,32         ; C
        .bar 10,25,29,34        ; A minor
        .bar 6,25,30,34         ; F
        .bar 8,27,32,35         ; G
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
