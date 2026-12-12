# Play soft and loud notes on one SID voice

Use this guide to give each note its own loudness, like the keys of a piano. It
applies to each voice of the SID in a stock C64. It also applies to the UltiSID
of a C64 Ultimate. The
[note loudness example](../../examples/note-loudness/README.md) shows the method.

In the citations, PRG is Commodore, *Commodore 64 Programmer's Reference Guide*
(1982), resource `c64-prg`. reSID is Dag Lem, *reSID envelope generator*,
resource `resid-envelope`. VICE uses reSID code for the SID.

## Choose a method

| Method | Levels | Limit |
| --- | --- | --- |
| Sustain level | 16 | Each note starts with a full peak, so a soft note sounds loud. |
| Volume register | 16 | It changes the three voices of the chip together. |
| Timed strike | About 250 | The CPU waits during the strike. The voice needs preparation. |

Use the timed strike for a piano or another struck instrument. Use the sustain
level for a held sound, such as an organ.

## Strike the voice

The attack raises the envelope from 0 to 255. If the gate closes during the
attack, the release starts from the level that the envelope reached (PRG, PDF
484). Thus the length of the open gate sets the loudness of the note. The release
is then the decay of the note.

With attack 0, the envelope rises one level each 9 cycles (reSID, rate table).

1. Prepare the voice, as the next section describes.
2. Write the pitch.
3. Open the gate.
4. Write the release rate for the decay of the note.
5. Wait 9 cycles for each level, up to level 240.
6. Close the gate.

Do step 4 after step 3. If you write a slow release before the gate opens, the
attack can start late.

The loudest strike takes about 2.4 ms with the screen on. Eight loud notes at the
same time take about 20 ms. This is a derived value. Spread such a chord over two
ticks or use shorter strikes.

## Know the rate counter

Each voice has a hidden counter for its envelope. The counter goes up with each
clock. When it is equal to the period of the current rate, the envelope moves by
one level and the counter starts again (reSID, class comment).

A slow rate lets the counter go to a high value. If you then select a fast rate,
the counter is already past the new period. It must go up to 32,768 and start
again. This takes about 33 ms. The common name is the ADSR delay bug. The envelope
logic for the Ultimate cartridges has the same counter (Gideon Zweijtzer,
`adsr_multi.vhd`, resource `ultimate-adsr`).

In a strike, the gate closes again before the counter returns. Then the note is
lost or has the wrong level.

## Prepare the voice

At least 40 ms before a strike, do these steps:

1. Clear the gate.
2. Write 0 to the attack and decay register.
3. Write 0 to the sustain and release register.

The counter needs up to 33 ms to return. The old note then needs up to 7 ms to
become silent. Both are derived from the counter periods in reSID. The example
prepares the voice 50 ms before the strike.

A player must thus know the next note 40 ms early, or keep free voices that it
prepared before. A C64 Ultimate with eight SIDs has 24 voices, so it can keep
some free. Read [SID music](sid-music.md) for the settings.

## Make soft strikes exact

In the text area, the VIC-II stops the CPU on one line of each eight. Each stop
takes 40 to 43 cycles (Christian Bauer, *The MOS 6567/6569 video controller*, section 3.5,
resource `bauer-vic-ii`). The strike then continues for about 5 more levels. This
is a large error for a soft note.

Start the strike on the line after such a line. With the default screen, wait
until the low three bits of `$D012` are 4. The next seven lines are free, so a
strike up to about level 45 is exact. A louder strike can be about 10% too long.
That is less than 1 dB.

If you turn the screen off, all strikes are exact.

## Convert velocity to level

The example uses `level = 240 * (velocity / 127) ^ 1.5`. The expressive piano on
the Amiga uses the same curve. Level 240 leaves space for the CPU stops, so that
the envelope does not go past 255.

Choose the release rate for the decay. The example uses rate 10. It falls from
the highest level to zero in about 1.5 s (PRG, PDF 485). The fall becomes slower
at low levels, like an exponential curve (reSID, class comment). A piano holds low
notes longer than high notes. Use a slower rate for low notes.

A piano note falls fast at first and slowly later. You can write a slower release
during the note. The change to a slower rate has no delay, because the counter is
still below the new period. The change to a faster rate can wait up to 33 ms. The
[expressive piano](../../projects/expressive-piano/README.md#the-piano-settings)
gives two rates for each octave, fitted to recordings of a piano.

## Make loud notes brighter

A piano note is also brighter when it is louder. The `bright` variant of the
example uses a square wave for soft notes and a narrow pulse for loud notes. The
pulse width belongs to one voice, so it does not change other notes. The widths
are our choice.

## Evidence

Run this command to repeat the sound measurements on NTSC and PAL:

```sh
uv run python scripts/c64.py check examples/note-loudness --audio
```

With VICE 3.10, a scale with velocities from 16 to 127 covered about 25 dB. Each
fundamental was less than 3 dB from the curve. With the sustain method, all notes
were less than 4 dB apart. In the `bright` variant, the upper partials became
more than two times stronger in relation to the fundamental. The check fails when
the preparation leaves the old rates in place.

The check reads sound and register writes. VICE 3.10 gives values without meaning
for the envelope register `$D41C` when sound is off. Use `--audio` for a program
that reads it.

Claude measured the envelope on Stacey's C64 Ultimate on 2026-12-12. The machine
reports `C64 Ultimate (V1.49) 1.1.0`. A test program struck voice 3 with lengths
from 1 to 255 steps, four times each. It read `$D41C` after each strike.

| Condition | Largest error in the level |
| --- | --- |
| Screen off | 2 |
| Screen on, no wait for the raster line | 25 |
| Screen on, VICE 3.10 for comparison | 26 |

The same program also struck voices that still had release 9. More than 99% of
those strikes raised the envelope by less than 10 levels. The example also ran on
that machine. Its levels went up and down with the velocities in the score.

To repeat this, run the example. Read `$D41C` many times through the network
interface of the machine. These results show the envelope. They do not show what a
person hears.

## Open questions

- **Listening.** On 2026-12-12 Stacey compared the variants and reported that
  `bright` sounds more like a piano. Nobody has compared them on a real 6581 or
  8580.
- **Loudness on a real 6581.** Its converters are not exactly linear. A recording
  of the scale from a real chip would show the difference.
- **Clicks.** A strike rises in less than 2.5 ms. A loud note can have a hard
  start. Compare attack 1, which rises one level each 32 cycles.
