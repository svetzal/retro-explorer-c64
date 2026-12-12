# Play a tune on one SID

This example plays a score on the three voices of a stock C64. The voices play
"Frère Jacques" as a round. Each voice starts one bar after the voice before it.
The example does not show the filter, sound effects or music behind a game.

## Choose a waveform

| Variant | Control value | Character (PDF 483) | Pulse width |
| --- | --- | --- | --- |
| `main` | `$40`, pulse | Bright and hollow as a square wave | Necessary |
| `triangle` | `$10`, triangle | Mellow, like a flute | Not used |
| `sawtooth` | `$20`, sawtooth | Bright, like brass | Not used |

The envelope is the same for each variant. Register 5 is `$19`: attack 8 ms and
decay 750 ms. Register 6 is `$60`: sustain level 6. These times are for a 1 MHz
clock (PDF 485).

## Find the example code

[main.asm](main.asm) has three marked parts and no context:

1. Set all registers to zero, then set the pulse widths and the volume.
2. Select the values for NTSC or PAL. Start CIA 1 timer A and wait for each tick
   of 10 ms.
3. At each tick, count down the note of each voice. Near the end of the note,
   clear the gate and set the envelope rates to 0. Then read the next note, set
   the gate and write the envelope.

The rates must be 0 before the gate opens. If they are not, the note can start
about 33 ms late. Read [the guide](../../guidance/techniques/note-loudness.md#know-the-rate-counter).

The score is a table of note numbers and lengths in ticks. Note 0 is a rest. The
assembler calculates the two pitch tables from the clocks.

This player waits for the timer and does nothing else. A game can call `tick`
from its main loop or from an interrupt. If you call the KERNAL first, read
[the warning about interrupts](../../guidance/techniques/sid-music.md#keep-time-with-a-cia-timer).

## Run and check

Run these commands in the starter folder. The `run` command opens the `main`
variant. The screen does not change while the music plays.

```sh
uv run python scripts/c64.py run examples/sid-tune  # pulse, NTSC
uv run python scripts/c64.py run examples/sid-tune --target c64-pal  # pulse, PAL
uv run python scripts/c64.py run examples/sid-tune --variant triangle  # triangle
uv run python scripts/c64.py run examples/sid-tune --variant sawtooth  # sawtooth
```

```sh
uv run python scripts/c64.py check examples/sid-tune --audio
```

The check plays ten seconds. It compares the SID registers, the time of each
gate change and the pitch of the first bar in the recorded sound. It fails when
the volume is 0, when the clock tables are exchanged and when the gate closes one
tick early. It also fails when a note starts late. It does not show how the music
sounds to a person or on a real SID.

## Sources

Commodore, *Commodore 64 Programmer's Reference Guide* (1982), resource
`c64-prg`:

- PDF 337: the PAL and NTSC flag.
- PDF 343 and 480: the registers.
- PDF 348 and 349: CIA 1 timer A.
- PDF 481 to 487: pitch, waveforms, envelope and volume.

Christian Bauer, *The MOS 6567/6569 video controller (VIC-II)*, resource
`bauer-vic-ii`, gives the two clocks. Only the check establishes that the timer
period is the latch value plus one.

"Frère Jacques" is a traditional tune. The
[SID music guide](../../guidance/techniques/sid-music.md) gives the design and
its limits.
