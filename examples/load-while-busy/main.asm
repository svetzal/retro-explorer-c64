; Load a file from disk while the program continues its work on time.
; Four example parts set the clock, open the file, take one byte at a time and close the file.
; The moving mark and the two numbers on the screen are context.
; KERNAL calls: Commodore 64 Programmer's Reference Guide (1982), c64-prg, PDF 293-323.

POLITE  :?= 1                   ; 0 for comparison: wait for each byte
STATUS_ONLY :?= 0               ; 1 reads the message of the drive, which needs no disk
TICK    = 20                    ; ms between two events
BYTE_MS = 4                     ; ms: one byte needs less
BUFFER  = $4000
BUFFER_END = $8000
FILE    = 2

now     = $fb                   ; ms, 16 bits
due     = $fd                   ; ms, 16 bits: the next event
filled  = $03                   ; the end of the bytes that came

* = $0801
        .word (+),2026
        .null $9e,format("%4d",start)
+       .word 0

start   jsr show_text
; >>> EXAMPLE 1 of 4: keep the time with CIA 2. ACPTR uses timer B of CIA 1, and it turns
; interrupts on when it ends. So CIA 1 must not send any. examples/steady-time shows this
; clock on CIA 1.
        sei
        lda #$7f
        sta $dc0d
        lda $dc0d               ; drop an interrupt that waits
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
        lda #$51                ; timer B counts the underflows of timer A
        sta $dd0f
        lda #$11
        sta $dd0e
; <<< END EXAMPLE

        jsr open_file           ; this can stop the program for seconds: no event is due yet
        jsr read_clock
        lda now
        clc
        adc #TICK
        sta due
        lda now+1
        adc #0
        sta due+1

loop    jsr read_clock
        sec                     ; ms until the next event
        lda due
        sbc now
        tay
        lda due+1
        sbc now+1
        bmi event
        bne +
        cpy #0
        beq event
        .if POLITE
        cpy #BYTE_MS
        bcc loop                ; too near: a byte would delay the event
        .endif
+       jsr take_byte
        jmp loop

event   jsr move_mark
        lda due
        clc
        adc #TICK
        sta due
        bcc step
        inc due+1
step    jmp loop                ; the check stops here

; >>> EXAMPLE 2 of 4: open the file and tell the drive to talk. Do this when nothing is due.
open_file
        lda #<BUFFER
        sta filled
        lda #>BUFFER
        sta filled+1
        .if STATUS_ONLY
        lda #0                  ; channel 15 has no name
        .else
        lda #size(name)
        .endif
        ldx #<name
        ldy #>name
        jsr $ffbd               ; SETNAM
        lda #FILE
        ldx #8                  ; the drive
        .if STATUS_ONLY
        ldy #15
        .else
        ldy #FILE               ; the channel
        .endif
        jsr $ffba               ; SETLFS
        jsr $ffc0               ; OPEN
        bcs failed
        ldx #FILE
        jsr $ffc6               ; CHKIN sends TALK and the channel
        bcs failed
        rts
name    .text "*,p,r"           ; the first program file, for reading
; <<< END EXAMPLE

; >>> EXAMPLE 3 of 4: take one byte if the drive has one. The drive keeps the clock line low
; until it is ready. Bit 6 of $DD00 reads this line (PDF 350).
take_byte
        lda complete
        bne +
        .if POLITE
        bit $dd00
        bvc +                   ; low: not ready. Do other work
        .endif
        jsr $ffa5               ; ACPTR
        ldy #0
        sta (filled),y
        jsr $ffb7               ; READST (PDF 311)
        tax
        and #$83                ; a timeout, or no drive
        bne failed
        inc filled
        bne last
        inc filled+1
        lda filled+1
        cmp #>BUFFER_END
        bcs failed              ; the file is too long
last    txa
        beq +
        lda #1                  ; bit 6: this was the last byte
        jmp close_file
+       rts
; <<< END EXAMPLE

; >>> EXAMPLE 4 of 4: close the file. This sends some bytes to the drive, so it can delay an
; event. Wait for a pause if your program cannot accept that.
failed  lda #2
close_file
        sta complete            ; 1 the file is complete, 2 an error
        jsr $ffcc               ; CLRCHN tells the drive to stop talking
        lda #FILE
        jmp $ffc3               ; CLOSE
; <<< END EXAMPLE
complete .byte 0

read_clock                      ; examples/steady-time explains this
        lda $dd07
        tax
        lda $dd06
        cpx $dd07
        bne read_clock
        eor #$ff
        sta now
        txa
        eor #$ff
        sta now+1
        rts

; --- CONTEXT: move a mark one character, and show the largest delay and the bytes.
MARKS   = $0400+40*12
DELAY   = $0400+40*4+20
BYTES   = $0400+40*6+20
move_mark
        sec
        lda now
        sbc due
        cmp late
        bcc +
        sta late
+       ldx place
        lda #$20
        sta MARKS,x
        inx
        cpx #40
        bcc +
        ldx #0
+       stx place
        lda #$a0                ; a solid block
        sta MARKS,x
        ldx #0
        lda late
        jsr show_hex
        ldx #BYTES-DELAY
        sec
        lda filled+1
        sbc #>BUFFER
        jsr show_hex
        lda filled
show_hex                        ; A at DELAY+X. Moves X two places
        pha
        lsr
        lsr
        lsr
        lsr
        jsr digit
        pla
        and #$0f
digit   tay
        lda hex,y
        sta DELAY,x
        inx
        rts
        .enc "screen"
hex     .text "0123456789abcdef"
        .enc "none"
late    .byte 0                 ; ms
place   .byte 0

show_text
        ldx #0
-       lda text,x
        beq +
        jsr $ffd2               ; CHROUT
        inx
        bne -
+       rts
text    .text $93,13,"   load while the program works",13,13,13
        .null "   largest delay:    $   ms",13,13,"   bytes loaded:     $"

latch_lo .byte <1022,<984       ; timer A counts latch + 1 clocks
latch_hi .byte >1022,>984

; --- CONTEXT: the program loads its own file, so this makes the file longer.
        .for n = 0, n < 6000, n += 1
        .byte n % 251
        .endfor
        .cerror * > BUFFER, "the program reaches the buffer"
