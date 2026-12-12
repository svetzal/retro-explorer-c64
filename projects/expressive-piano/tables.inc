; The sound of the piano, for each octave from the lowest A.
; Salamander Grand Piano V3, Alexander Holm, CC BY 3.0: we fitted the two release rates,
; the time between them and the gain to its recordings. The README gives the method.
;         first rate, ticks, second rate, gain
OCTAVES = [(13,60,14,1.0),(12,30,13,1.0),(12,50,13,1.0),(11,40,13,0.85),(10,40,14,0.9),(10,40,13,0.7),(9,25,14,0.45),(9,20,14,0.3)]
DAMPER  = 9                     ; 60 dB in about one second, as the Amiga piano
UNDAMPED = 68                   ; the highest strings of a piano have no damper
KEYS_88 = 88                    ; key 0 is A0, 48 is A4

; The fall of the loudness in one tick, times 256. The envelope halves in about 107 steps
; at each level (resid-envelope: the periods and the segments of the decay).
periods = [9,32,63,95,149,220,267,313,392,977,1954,3126,3907,11720,19532,31251]
slope   .sfunction rate,int(8192.0*TICK*1000.0/(periods[rate]*107.0)+0.5)

fast    .for o in OCTAVES
        .byte o[0]
        .endfor
fast_ticks .for o in OCTAVES
        .byte o[1]
        .endfor
slow    .for o in OCTAVES
        .byte o[2]
        .endfor
fast_lo .for o in OCTAVES
        .byte <slope(o[0])
        .endfor
fast_hi .for o in OCTAVES
        .byte >slope(o[0])
        .endfor
slow_lo .for o in OCTAVES
        .byte <slope(o[2])
        .endfor
slow_hi .for o in OCTAVES
        .byte >slope(o[2])
        .endfor
zones   .for k = 0, k < KEYS_88, k += 1
        .byte k/12
        .endfor

; The level for each velocity: the curve of the Amiga piano, times the gain.
levels  .for o in OCTAVES
        .for v = 0, v < 128, v += 1
        .byte 240.0*o[3]*(v/127.0)**1.5 < 1.5 ? 1 : int(240.0*o[3]*(v/127.0)**1.5+0.5)
        .endfor
        .endfor
curves_lo .for z = 0, z < 8, z += 1
        .byte <(levels+128*z)
        .endfor
curves_hi .for z = 0, z < 8, z += 1
        .byte >(levels+128*z)
        .endfor
loudness .byte 1,1
        .for n = 2, n <= 240, n += 1
        .byte int(32.0*log(n)/log(2.0)+0.5)
        .endfor
; High byte of the pulse width: $8 is 50%, $1 is 6%. The owner chose this sound.
widths  .for n = 0, n <= 240, n += 1
        .byte n >= 210 ? 1 : 8-n/30
        .endfor

; Pitch = frequency * 2^24 / clock (PDF 481). Clocks: bauer-vic-ii, section 2.1.
; The highest key does not fit in 16 bits, so it sounds an octave lower.
hertz   .sfunction k,440.0*2.0**((k-48)/12.0)
fit     .sfunction p,int((p < 65536.0 ? p : p/2.0)+0.5)
ntsc_lo .for k = 0, k < KEYS_88, k += 1
        .byte <fit(hertz(k)*16777216.0/1022700.0)
        .endfor
ntsc_hi .for k = 0, k < KEYS_88, k += 1
        .byte >fit(hertz(k)*16777216.0/1022700.0)
        .endfor
pal_lo  .for k = 0, k < KEYS_88, k += 1
        .byte <fit(hertz(k)*16777216.0/985248.0)
        .endfor
pal_hi  .for k = 0, k < KEYS_88, k += 1
        .byte >fit(hertz(k)*16777216.0/985248.0)
        .endfor
latch_lo .byte <1022,<984       ; timer A counts latch + 1 clocks for each ms
latch_hi .byte >1022,>984

; The bar of a voice has three characters, with 24 lines.
lines   .sfunction n,row,n*3/4-8*row < 0 ? 0 : (n*3/4-8*row > 8 ? 8 : n*3/4-8*row)
bar_low .for n = 0, n < 32, n += 1
        .byte BAR+lines(n+1,0)*(n > 0)
        .endfor
bar_middle .for n = 0, n < 32, n += 1
        .byte BAR+lines(n+1,1)
        .endfor
bar_high .for n = 0, n < 32, n += 1
        .byte BAR+lines(n+1,2)
        .endfor

        .if DISK
* = (*+255) & $ff00
BUFFER  .fill 256*BUFFER_PAGES,?
        .if TEST_DRIVE
        .enc "screen"
file0   .text format("%-34s","a disk in ram")
        .text format("%-34s","chopin: nocturne op. 9 no. 2")
        .text format("%-34s","chopin: nocturne in c sharp minor")
        .enc "none"
file1   .binary "scores/01-nocturne-op9-2.score",0,3000
file2   .binary "scores/09-nocturne-cs-minor.score",0,3000
file3
        .endif
        .else
        .enc "screen"           ; the same format as the menu file of a disk
menu    .text format("%-34s","expressive piano")
        .text format("%-34s","chopin: nocturne op. 9 no. 2")
        .text format("%-34s","chopin: nocturne in c sharp minor")
        .text format("%-34s","bach: prelude and fugue in c")
        .text format("%-34s","debussy: des pas sur la neige")
menu_end
        .enc "none"
score_lo .byte <score1,<score2,<score3,<score4
score_hi .byte >score1,>score2,>score3,>score4
score1  .binary "scores/01-nocturne-op9-2.score"
score2  .binary "scores/09-nocturne-cs-minor.score"
score3  .binary "scores/02-bwv846.score"
score4  .binary "scores/10-debussy-neige.score"
        .endif
        .cerror * > $a000, "the scores reach the BASIC ROM"
