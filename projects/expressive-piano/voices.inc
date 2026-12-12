; The voices of the piano. Each note reserves a voice LEAD ms before its strike.
; A voice then falls silent, and its rate counter returns (note-loudness.md).

; --- Read one event of the score. X = 0: sound it. X = 2: only reserve a voice.
; The README gives the format.
fetch   lda (ptr,x)
        inc ptr,x
        bne +
        inc ptr+1,x
+       rts

read_score
        jsr fetch
        cmp #$58
        bcs not_note
        sta key
        jsr fetch
        sta velocity
        cpx #0
        beq +
        jmp reserve
+       jmp strike
not_note
        cmp #$80
        bcs +
        sbc #$56                ; the carry is clear: this subtracts $57
wait    clc                     ; wait A ms
        adc due,x
        sta due,x
        bcc no_event
        inc due+1,x
no_event
        rts
+       cmp #$e0
        bne +
        jsr fetch
        jmp wait
+       cmp #$e1
        bne +
        jsr fetch
        clc
        adc due+1,x
        sta due+1,x
        jsr fetch
        jmp wait
+       cpx #0
        bne early
        cmp #$ff
        beq finish
        cmp #$f0
        beq pedal_down
        bcs pedal_up
        and #$7f
        jmp key_up
early   cmp #$ff
        bne no_event
        sta early_end
        rts
pedal_down
        lda #1
        sta pedal
        rts
finish  lda #0
        sta playing
        lda #<PAUSE
        sta pausing
        lda #>PAUSE
        sta pausing+1

; --- The pedal comes up: damp each note whose key is up.
pedal_up
        lda #0
        sta pedal
        ldx last
-       lda held,x
        bne +
        lda keys,x
        cmp #UNDAMPED           ; also $ff, a voice without a key
        bcs +
        jsr damp
+       dex
        bpl -
        rts

; --- Key A comes up. It sounds on while the pedal is down.
key_up  sta key
        ldx last
-       lda keys,x
        cmp key
        bne +
        lda #0
        sta held,x
        ldy key
        lda #1                  ; the key rings
        sta want,y
        lda pedal
        bne +
        lda key
        cmp #UNDAMPED
        bcs +
        jsr damp
+       dex
        bpl -
        rts

; --- Voice X falls at the speed of a damper. Keeps X.
damp    ldy keys,x
        lda #$ff
        sta keys,x
        lda #0
        sta want,y              ; the key goes dark
        sta held,x
        sta count,x
        lda #<slope(DAMPER)
        sta fall_lo,x
        lda #>slope(DAMPER)
        sta fall_hi,x
        jsr to_voice
        ldy #6
        lda #DAMPER
        sta (voice),y
        rts

; --- Reserve the quietest voice for a note that comes in LEAD ms, and silence it.
reserve ldy #$ff
        sty chosen
        sty least
        lda key                 ; low keys prefer the left voices
        cmp #MIDDLE_C
        lda #0
        rol
        and sides
        sta side
        ldx last
-       lda reserved,x
        bne not_free
        txa
        and sides
        eor side
        beq +
        lda loud,x              ; the other side must be 6 dB quieter
        clc
        adc #32
        bcc ++
        lda #$fe
        bne ++
+       lda loud,x
+       cmp least
        beq take                ; equal: take the lower index
        bcs not_free
take    sta least
        stx chosen
not_free
        dex
        bpl -
        ldx chosen
        bpl +
        inc drops               ; each voice already waits for its strike
        bne queue
        inc drops+1
        bne queue
+       ldy keys,x
        bmi +                   ; $ff: no key
        lda #0
        sta want,y
        inc steals
        bne +
        inc steals+1
+       lda #$ff
        sta keys,x
        lda #1
        sta reserved,x
        lda #0
        sta held,x
        sta count,x
        sta loud,x
        sta loud_lo,x
        jsr quiet
queue   ldy fifo_in
        txa
        sta fifo,y
        iny
        tya
        and #31
        sta fifo_in
        rts

; --- Voice X: gate off, then the fastest rates. Keeps X.
quiet   jsr to_voice
        ldy #4
        lda #$40
        sta (voice),y
        iny
        lda #0
        sta (voice),y
        iny
        sta (voice),y
        rts

; --- Strike the key on the voice that waits for it.
strike  ldy fifo_out
        lda fifo,y
        tax
        iny
        tya
        and #31
        sta fifo_out
        txa
        bpl +
        rts                     ; this note found no voice
+       sta chosen
        ldx last                ; the same key stops its earlier note
-       lda keys,x
        cmp key
        bne +
        jsr damp
+       dex
        bpl -

        ldy key
        ldx $02a6
        beq +
        lda pal_lo,y
        sta low
        lda pal_hi,y
        bne ++                  ; always: each pitch is above 255
+       lda ntsc_lo,y
        sta low
        lda ntsc_hi,y
+       sta high
        ldx zones,y
        stx zone
        lda curves_lo,x
        sta curve
        lda curves_hi,x
        sta curve+1
        ldy velocity
        lda (curve),y
        sta steps
        tax
        lda widths,x            ; a louder note has a narrower pulse, so it is brighter
        ldx chosen
        pha
        jsr to_voice
        pla
        ldy #3
        sta (voice),y
        ldy #0
        lda low
        sta (voice),y
        iny
        lda high
        sta (voice),y

; The strike of examples/note-loudness: open the gate for 9 cycles for each level.
        ldx zone
        lda fast,x
        sta high
        ldx steps
        ldy #4
-       lda $d012               ; start after the line where the VIC-II stops the CPU
        and #$07
        cmp #$04
        bne -
        lda #$41                ; pulse, gate on
        sta (voice),y
        ldy #6
        lda high                ; the first part of the decay
        sta (voice),y
        .page                   ; a page boundary would add a cycle
-       nop
        nop
        dex
        bne -
        .endpage
        ldy #4
        lda #$40                ; gate off: the note decays from here
        sta (voice),y

        ldx chosen
        lda #0
        sta reserved,x
        sta loud_lo,x
        lda #1
        sta held,x
        ldy key
        tya
        sta keys,x
        lda #2                  ; the key is down
        sta want,y
        ldy steps
        lda loudness,y
        sta loud,x
        ldy zone
        lda fast_ticks,y
        sta count,x
        lda fast_lo,y
        sta fall_lo,x
        lda fast_hi,y
        sta fall_hi,x

        sec                     ; keep the largest delay, for the check
        lda now
        sbc due
        cmp late
        bcc +
        sta late
+
        .if TEST_NEXT
        lda presses             ; for the check only
        beq +
        dec presses
        bne +
        lda #TEST_NEXT-1
        jmp press
+
        .endif
struck  rts                     ; the check stops here

; --- One step: follow the loudness of each voice and draw it.
tick_voices
        lda due+4
        clc
        adc #TICK
        sta due+4
        bcc +
        inc due+5
+       ldx last
each    lda loud,x
        beq show
        lda count,x
        beq +
        dec count,x
        bne +
        ldy keys,x              ; the second, slower part of the decay
        lda zones,y
        tay
        lda slow_lo,y
        sta fall_lo,x
        lda slow_hi,y
        sta fall_hi,x
        lda slow,y
        pha
        jsr to_voice
        pla
        ldy #6
        sta (voice),y
+       sec
        lda loud_lo,x
        sbc fall_lo,x
        sta loud_lo,x
        lda loud,x
        sbc fall_hi,x
        beq +
        bcs +++
+       ldy keys,x              ; silent
        bmi +
        lda #0
        sta want,y
+       lda #$ff                ; the voice has no key
        sta keys,x
        lda #0
        sta held,x
        sta loud_lo,x
+       sta loud,x
show    lsr
        lsr
        lsr
        tay
        lda bar_low,y
        sta BARS+80,x
        lda bar_middle,y
        sta BARS+40,x
        lda bar_high,y
        sta BARS,x
        dex
        bpl each

        lda pausing             ; the pause after a piece
        ora pausing+1
        beq +++
        lda pausing
        bne +
        dec pausing+1
+       dec pausing
        lda pausing
        ora pausing+1
        bne ++
        ldx current
        inx
        cpx pieces
        bcc +
        ldx #0
+       txa
        jmp play_piece
+       rts

; --- Silence all voices and forget their notes.
silence ldx last
-       jsr quiet               ; leaves 0 in A
        sta held,x
        sta reserved,x
        sta count,x
        sta loud,x
        sta loud_lo,x
        lda #$ff
        sta keys,x
        dex
        bpl -
        lda #0
        ldx #KEYS_88-1
-       sta want,x
        dex
        bpl -
        sta pedal
        sta fifo_in
        sta fifo_out
        rts

; --- Give each voice its registers. Voices alternate between the two UltiSIDs, so that an
; even voice is on the left and an odd voice is on the right.
set_voices
        ldy #7                  ; clear each chip
-       cpy chips
        bcs +
        sty low
        jsr to_chip
        ldy #23
        lda #0
-       sta (voice),y
        dey
        bpl -
        ldy #24
        lda #$0f                ; each chip has its own volume
        sta (voice),y
        ldy low
+       dey
        bpl --
        lda #$ff
        sta pressed
        lda chips               ; an odd number of chips has no sides
        lsr
        lda #0
        bcs +
        lda #1
+       sta sides

        ldx #0
        lda #0                  ; 0, 7, 14: the voice in the chip
-       sta low
        ldy #0
-       sty high
        lda chip_lo+2           ; $D440: the first four chips are UltiSID 1
        cmp #$40
        bne +
        lda order,y
        tay
+       cpy chips
        bcs +                   ; this chip is not there
        lda chip_lo,y
        ora low
        sta address_lo,x
        lda chip_hi,y
        sta address_hi,x
        inx
+       ldy high
        iny
        cpy #8
        bne -
        lda low
        clc
        adc #7
        cmp #21
        bne --
        dex
        stx last
-       jsr to_voice
        ldy #3
        lda #$08                ; a square wave, until the first strike
        sta (voice),y
        dex
        bpl -
        rts

to_chip lda chip_lo,y
        sta voice
        lda chip_hi,y
        sta voice+1
        rts

to_voice                        ; keeps X and Y
        lda address_lo,x
        sta voice
        lda address_hi,x
        sta voice+1
        rts

; --- Find the separate chips from $D400 to $D7E0, where each setting of the range split
; can put them. Lock oscillator 3 of every chip at zero. Then release one. It is a new
; chip if it moves and no chip that we found moves with it (sid-music.md).
find_chips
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
        rts
        .else
        ldx #31
-       jsr to_slot
        ldy #$0e
        lda #$ff                ; the fastest pitch
        sta (voice),y
        iny
        sta (voice),y
        ldy #$12
        lda #$28                ; sawtooth and TEST: held at zero (PDF 482)
        sta (voice),y
        dex
        bpl -
        inx                     ; 0
        stx chips
search  jsr to_slot
        jsr moves
        bne known               ; this address does not obey TEST
        ldy #$12
        lda #$20
        sta (voice),y
        jsr moves
        beq known
        ldy chips
-       dey
        bmi new
        sty low
        jsr to_chip
        jsr moves
        bne known               ; the same chip answers at a lower address
        ldy low
        bpl -
new     jsr to_slot
        ldy chips
        sta chip_hi,y           ; to_slot leaves the high byte in A
        lda voice
        sta chip_lo,y
        inc chips
known   jsr to_slot
        ldy #$12
        lda #$28
        sta (voice),y
        inx
        cpx #32
        beq +
        lda chips
        cmp #8
        bne search
+       lda chips
        bne +
        sta chip_lo             ; no oscillator answers: play on one chip at $D400
        lda #>SID
        sta chip_hi
        inc chips
+       rts

to_slot txa                     ; slot X: 32 bytes for each chip. Keeps X
        asl
        asl
        asl
        asl
        asl
        sta voice
        txa
        lsr
        lsr
        lsr
        clc
        adc #>SID
        sta voice+1
        rts

moves   ldy #$1b                ; the output of oscillator 3 (PDF 488)
        lda (voice),y
        ora (voice),y
        ora (voice),y
        ora (voice),y
        rts
        .endif

        .if ASSUME
        .if SPLIT_A8            ; the maker's layout: two chips in each half page
PLACES = [$000,$020,$080,$0a0,$100,$120,$180,$1a0]
        .else
PLACES = [$000,$020,$040,$060,$080,$0a0,$0c0,$0e0]
        .endif
assume_lo .for place in PLACES
        .byte <(SID+place)
        .endfor
assume_hi .for place in PLACES
        .byte >(SID+place)
        .endfor
        .endif
chip_lo .fill 8,0
chip_hi .fill 8,0
sides   .byte 0                 ; 1 when the voices have two sides
chips   .byte 0
order   .byte 0,4,1,5,2,6,3,7   ; with the split 1/4 (A5,A6)
steals  .word 0                 ; notes that gave up their voice
drops   .word 0                 ; notes that found no voice
late    .byte 0                 ; the largest delay of a strike, in ms
presses .byte 100
address_lo .fill VOICES,0
address_hi .fill VOICES,0
keys    .fill VOICES,$ff        ; $ff: no key
held    .fill VOICES,0          ; 1 while the key is down
reserved .fill VOICES,0         ; 1 while the voice waits for its strike
loud    .fill VOICES,0          ; 32 for each doubling of the level, 0 is silent
loud_lo .fill VOICES,0
fall_lo .fill VOICES,0
fall_hi .fill VOICES,0
count   .fill VOICES,0          ; ticks before the slower decay
fifo    .fill 32,0              ; the reserved voices, in the order of the notes
