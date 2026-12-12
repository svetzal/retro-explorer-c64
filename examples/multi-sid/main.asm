; Address up to eight SIDs on a C64 Ultimate and play 24 voices.
; Two example parts find the separate chips and address every voice.
; The player and the tune are context. They come from examples/sid-tune.
; Registers: Commodore 64 Programmer's Reference Guide (1982), c64-prg, PDF 480-488.
; Addresses: 1541ultimate firmware, u64_config.cc (ultimate-u64-config), and the
; C64 Ultimate trial in guidance/techniques/sid-music.md.

SID :?= $d400
ASSUME :?= 0                    ; for the check only: 8 skips the search
SPLIT_A8 :?= 0                  ; for the check only: where ASSUME puts the chips
sid_at = $fb                    ; a pointer to a chip or a voice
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
        ldx #ASSUME             ; for the check only
        stx chips
        dex
-       lda assume_lo,x
        sta chip_lo,x
        lda assume_hi,x
        sta chip_hi,x
        dex
        bpl -
        .else
; >>> EXAMPLE 1 of 2: find the separate chips in the 32 places from $D400 to $D7E0.
; The range split decides which places they use. Lock oscillator 3 of every chip at
; zero, then release one. It is a new chip if it moves and no earlier chip moves with it.
        ldx #31
-       jsr to_place
        ldy #$0e
        lda #$ff
        sta (sid_at),y          ; fastest pitch for oscillator 3
        iny
        sta (sid_at),y
        ldy #$12
        lda #$28                ; sawtooth and TEST: held at zero (PDF 482)
        sta (sid_at),y
        dex
        bpl -
        ldx #0                  ; X: the place
        stx chips
search  jsr to_place
        jsr moves
        bne next_place          ; nothing here obeys TEST
        ldy #$12
        lda #$20                ; release this one
        sta (sid_at),y
        jsr moves
        beq next_place          ; no chip answers here
        ldy chips
-       dey
        bmi new_chip
        sty chip
        jsr to_chip
        jsr moves
        bne next_place          ; an earlier chip moves: this is the same one
        ldy chip
        bpl -
new_chip
        jsr to_place
        ldy chips
        lda sid_at
        sta chip_lo,y
        lda sid_at+1
        sta chip_hi,y
        inc chips
next_place
        jsr to_place
        ldy #$12
        lda #$28                ; lock it again
        sta (sid_at),y
        inx
        cpx #32
        beq +
        lda chips
        cmp #8
        bne search
+       lda chips
        bne +
        sta chip_lo             ; no oscillator answers: use one chip at $D400
        lda #>SID
        sta chip_hi
        inc chips
+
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

; >>> EXAMPLE 2 of 2: make a table with the address of each voice. Voices 0 to 2 are in
; the first chip. The chips can be in more than one page, so each address has 16 bits.
        ldx #0                  ; X: the voice
        ldy #0                  ; Y: the chip
-       jsr to_chip
        lda #0
-       pha                     ; 0, 7, 14: the voice in the chip
        clc
        adc sid_at
        sta voice_lo,x
        lda sid_at+1
        sta voice_hi,x
        inx
        pla
        clc
        adc #7
        cmp #21
        bne -
        sty chip
        ldy #23
        lda #0
-       sta (sid_at),y          ; silence the chip
        dey
        bpl -
        ldy #24
        lda #$0f                ; each chip has its own volume and filter
        sta (sid_at),y
        ldy chip
        iny
        cpy chips
        bne ---
        dex
        stx last
-       jsr to_voice
        ldy #3
        lda #$08                ; pulse width $800: a square wave
        sta (sid_at),y
        dex
        bpl -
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
        jsr to_voice
        ldy #4
        lda control,x           ; gate off
        sta (sid_at),y
        iny
        lda #0                  ; the fastest rates, or the next note starts late
        sta (sid_at),y
        iny
        sta (sid_at),y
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
        jsr to_voice
        lda pitch_hi-1,y
        pha
        lda pitch_lo-1,y
        ldy #0
        sta (sid_at),y
        iny
        pla
        sta (sid_at),y
        ldy #4
        lda control,x
        ora #$01                ; gate on
        sta (sid_at),y
        iny
        lda #$19                ; attack 8 ms, decay 750 ms
        sta (sid_at),y
        iny
        lda sustain,x
        sta (sid_at),y
        bne done                ; always

; The small routines of the example parts. Each keeps X.
to_voice                        ; voice X
        lda voice_lo,x
        sta sid_at
        lda voice_hi,x
        sta sid_at+1
        rts
to_chip lda chip_lo,y           ; chip Y
        sta sid_at
        lda chip_hi,y
        sta sid_at+1
        rts
to_place                        ; place X: 32 bytes for each
        txa
        asl
        asl
        asl
        asl
        asl
        sta sid_at
        txa
        lsr
        lsr
        lsr
        clc
        adc #>SID
        sta sid_at+1
        rts
moves   ldy #$1b                ; oscillator 3 output (PDF 488)
        lda (sid_at),y
        ora (sid_at),y
        ora (sid_at),y
        ora (sid_at),y
        rts

        .if ASSUME              ; for the check only
PLACES = SPLIT_A8 ? [$000,$020,$080,$0a0,$100,$120,$180,$1a0] : [$000,$020,$040,$060,$080,$0a0,$0c0,$0e0]
assume_lo .for p in PLACES
        .byte <(SID+p)
        .endfor
assume_hi .for p in PLACES
        .byte >(SID+p)
        .endfor
        .endif

title   .null $93,"frere jacques",13,13,"sid chips: "
chip    .byte 0
chips   .byte 0
last    .byte 0
note    .byte 0
chip_lo .fill 8,0
chip_hi .fill 8,0
voice_lo .fill 24,0
voice_hi .fill 24,0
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
