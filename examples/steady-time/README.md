# Keep steady time while the CPU is busy

This example does an event each 125 ms while other work takes up to 8 ms at a
time. The events never drift. The example does not show raster timing, interrupts
or music.

## Choose a clock

| Clock | Use it when | Limit |
| --- | --- | --- |
| `main`: two linked CIA timers | The program sometimes works for longer than one tick | It uses both timers of CIA 1 |
| `one-flag`: the flag of one timer | Each pass of the main loop is shorter than one tick | The flag holds one tick only, so longer work loses time |
| A count of display fields | The work belongs to the picture | NTSC and PAL give different speeds |

The `one-flag` variant is here for comparison only. With a tick of 1 ms and this
work, it loses most of the time.

The clock has 16 bits and steps of 1 ms. It starts again from 0 after 65.5
seconds. The comparison in part 3 stays correct for waits below 32.7 seconds.

## Find the example code

[main.asm](main.asm) has three marked parts:

1. Link the timers. Timer A counts 1 ms. Timer B counts the underflows of timer A.
2. Read timer B. It counts down, so invert the bits. Compare the high byte again
   after you read the low byte.
3. Compare the clock with the planned time of the event. Then add the interval to
   the planned time, not to the present time.

The slow work and the sound are context. The example turns interrupts off because
the KERNAL uses timer A for its own interrupt.

## Run and check

Run these commands in the starter folder:

```sh
uv run python scripts/c64.py run examples/steady-time  # linked timers
uv run python scripts/c64.py run examples/steady-time --variant one-flag  # for comparison
```

```sh
uv run python scripts/c64.py check examples/steady-time --audio
```

The check compares the cycle of each event with its planned time. Each of 24
events must be less than 10 ms from its time. The `one-flag` variant must be more
than one second late at the end.

## Sources

- Commodore, *Commodore 64 Programmer's Reference Guide* (1982), resource
  `c64-prg`: PDF 348 to 350 for the registers of CIA 1, PDF 449 and 450 for the
  modes of the timers.
- Christian Bauer, *The MOS 6567/6569 video controller (VIC-II)*, resource
  `bauer-vic-ii`: section 2.1 for the clocks.

Only the sound check of the [SID tune](../sid-tune/README.md) establishes that the
period is the latch value plus one. One ms is 1023 clocks on NTSC, so this clock
is 0.03% slow.
