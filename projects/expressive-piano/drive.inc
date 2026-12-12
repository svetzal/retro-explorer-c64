; Play a piece while the drive still sends it. The KERNAL takes one byte at a time, and only
; when the drive is ready and no event is near, so the loading never delays a note.
;
; The calls are ACPTR (PDF 293), LISTEN (304), SECOND (315), TALK (320), TKSA (321),
; UNLSN (322) and UNTLK (323). They use the serial lines of $DD00. In KERNAL
; 901227-03, ACPTR also uses timer B of CIA 1 and turns interrupts on when it ends.
; So the clock of the player is in CIA 2, and CIA 1 sends no interrupts.

TEST_DRIVE :?= 0                ; for the check only: ms for each byte of a drive in RAM
STATUS  = $90                   ; PDF 311: bit 6 is the end of the file
BUFFER_PAGES = 86               ; the longest score has 21,983 bytes
HEAD    = 256                   ; bytes to wait for before a piece starts
MORE    = 64                    ; bytes to wait for when the music overtakes the drive
BYTE_MS = 4                     ; ms: a byte needs less
CLOSE_GAP = 40                  ; ms without a note, to close the file
SILENT  = 40                    ; 256 ms each: a drive that sends nothing has failed
MENU_FILE = 0

; --- Read the menu of the disk in the drive, then play its first piece.
read_disk
        jsr stop
        sta pieces              ; stop leaves 0 in A
        lda #SAY_READING
        jsr say
        lda #MENU_FILE
        jsr open_file
        lda #<(BUFFER+MENU_WIDTH*(MOST+1)+1)
        sta goal
        lda #>(BUFFER+MENU_WIDTH*(MOST+1)+1)
        sta goal+1
        jsr hold
        lda complete
        cmp #1                  ; 0: too long for a menu. 2: an error
        bne no_disk
        lda #<BUFFER
        sta ptr
        lda #>BUFFER
        sta ptr+1
        jsr show_menu
        lda pieces
        beq no_disk
        lda #FIRST
        jmp play_piece
no_disk jsr close_file
        lda #0
        sta pieces
        lda #SAY_NO_DISK
        jmp say

; --- Open file A of the disk: 0 is the menu, 1 to 10 are the pieces. The name starts with
; two digits. A drive that does not answer sets an error, and take_byte finds it.
open_file
        pha
        jsr close_file
        pla
        ldx #"0"
        cmp #10
        bcc +
        sbc #10
        inx
+       ora #"0"
        stx name
        sta name+1
        ldx #0
        stx filled
        stx complete
        stx STATUS
        inx
        stx opened
        lda #>BUFFER
        sta filled+1
        .cerror <BUFFER, "the buffer must start at a page"
        jmp drive_open

close_file
        lda opened
        beq +
        lda #0
        sta opened
        jmp drive_close
+       rts

; --- Take bytes until filled reaches goal, or the file is complete.
hold    jsr read_clock
        lda now
        sta since
        lda now+1
        sta since+1
-       lda complete
        bne +
        lda filled
        cmp goal
        lda filled+1
        sbc goal+1
        bcs +
        jsr take_byte
        bcs hold
        jsr read_clock
        lda now
        cmp since
        lda now+1
        sbc since+1
        cmp #SILENT
        bcc -
        lda #2
        jsr end_file
+       rts

; --- Take one byte, if the drive is ready. The drive keeps the clock line low until then.
take_byte
          lda complete
        bne not_ready
        jsr drive_ready
        bcc not_ready
        jsr drive_byte
        ldy #0
        sta (filled),y
        lda STATUS
        and #$83                ; no device, or a timeout
        bne +
        inc filled
        bne ++
        inc filled+1
        lda filled+1
        cmp #(>BUFFER)+BUFFER_PAGES
        bcc ++
+       lda #2                  ; an error, or a file that is too long
        bne end_file
+       lda STATUS
        bne +
        sec
        rts
+       lda #1
end_file                        ; the reader stops here, also after an error
        sta complete
        ldy #0
        lda #$ff
        sta (filled),y
not_ready
        clc
        rts

; --- The early reader needs three bytes for an event. Without them, stop the time of the
; score until the drive has sent more.
refill  lda now
        pha
        lda now+1
        pha
        clc
        lda filled
        adc #MORE
        sta goal
        lda filled+1
        adc #0
        sta goal+1
        jsr hold
        jsr read_clock
        pla
        sta high
        pla
        sta low
        sec
        lda now
        sbc low
        sta low
        lda now+1
        sbc high
        sta high
        ldx #4
-       clc
        lda due,x
        adc low
        sta due,x
        lda due+1,x
        adc high
        sta due+1,x
        dex
        dex
        bpl -
        inc waits
        bne +
        dec waits               ; stay at 255
+       rts

; --- Nothing is due before due,x. Use the time for the drive.
use_drive
        lda complete
        bne all_here
        sec
        lda due,x
        sbc now
        tay
        lda due+1,x
        sbc now+1
        bne +
        cpy #BYTE_MS
        bcc near_event
+       jmp take_byte
all_here
        lda opened              ; the file is complete: close it between two notes
        beq ++
        lda playing
        beq +
        ldx #2
-       sec
        lda due,x
        sbc now
        tay
        lda due+1,x
        sbc now+1
        bmi ++
        bne next_reader
        cpy #CLOSE_GAP
        bcc ++
next_reader
        dex
        dex
        bpl -
+       jmp close_file
+
near_event
        rts

        .if TEST_DRIVE
; --- For the check only: a drive in RAM with a menu and the first parts of two pieces.
drive_open
        lda name+1
        and #$0f
        tax
        lda files_lo,x
        sta source
        lda files_hi,x
        sta source+1
        jsr read_clock
        jmp later
drive_close
        rts
drive_ready                     ; C set when the next byte has had its time
        jsr read_clock
        lda now
        cmp ready_at
        lda now+1
        sbc ready_at+1
        eor #$80
        asl
        rts
drive_byte
        ldx #2                  ; as long as the KERNAL
-       ldy #130
-       dey
        bne -
        dex
        bne --
        lda (source),y
        pha
        inc source
        bne +
        inc source+1
+       lda source
        ldx name+1
        cmp ends_lo-"0",x
        bne later_byte
        lda source+1
        cmp ends_hi-"0",x
        bne later_byte
        lda #$40
        sta STATUS
later_byte
        jsr later
        pla
        rts
later   lda now
        clc
        adc #TEST_DRIVE
        sta ready_at
        lda now+1
        adc #0
        sta ready_at+1
        rts
ready_at .word 0
files_lo .byte <file0,<file1,<file2
files_hi .byte >file0,>file1,>file2
ends_lo .byte <file1,<file2,<file3
ends_hi .byte >file1,>file2,>file3

        .else
drive_open
        lda device
        jsr $ffb1               ; LISTEN
        lda #$f0                ; open channel 0, which reads a program file
        jsr $ff93               ; SECOND
        lda STATUS
        bmi no_drive
        ldx #0
-       lda name,x
        jsr $ffa8               ; CIOUT, which keeps X
        inx
        cpx #size(name)
        bne -
        jsr $ffae               ; UNLSN
        lda device
        jsr $ffb4               ; TALK
        lda #$60
        jsr $ff96               ; TKSA
        lda STATUS
        bmi no_drive
        rts
no_drive
        lda #2
        jmp end_file
drive_close
        jsr $ffab               ; UNTLK
        lda device
        jsr $ffb1
        lda #$e0                ; close channel 0
        jsr $ff93
        jmp $ffae
drive_ready                     ; C set while the clock line is high
        lda $dd00
        asl
        asl
        rts
drive_byte
        jmp $ffa5               ; ACPTR
        .endif

; --- Show message A in the second line.
SAY_NOTHING = 0
SAY_READING = 1
SAY_LOADING = 2
SAY_NO_DISK = 3
MESSAGE_WIDTH = 36
say     tax
        lda messages_lo,x
        sta cell
        lda messages_hi,x
        sta cell+1
        ldy #MESSAGE_WIDTH-1
-       lda (cell),y
        sta MESSAGE,y
        lda #7                  ; yellow. A higher colour would be multicolour
        sta MESSAGE-SCREEN+COLOURS,y
        dey
        bpl -
        rts
        .enc "screen"
messages .text format("%-36s",""),format("%-36s","reading the disk")
        .text format("%-36s","loading"),format("%-36s","no music. insert a disk and press d.")
        .enc "none"
messages_lo .for n = 0, n < 4, n += 1
        .byte <(messages+MESSAGE_WIDTH*n)
        .endfor
messages_hi .for n = 0, n < 4, n += 1
        .byte >(messages+MESSAGE_WIDTH*n)
        .endfor
name    .text "00*"             ; a star matches the rest of the name
device  .byte 8
waits   .byte 0                 ; how often the music overtook the drive
