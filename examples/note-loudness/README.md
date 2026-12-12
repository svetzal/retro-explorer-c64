# Play soft and loud notes

This example gives each note its own loudness on one SID voice. It opens the gate
for an exact time. Then the note decays. It plays a scale that becomes
louder. Then it plays broken chords that grow and fall. The example does not show
damper pedals, filters or eight SIDs.

## Choose a method

| Variant | How it sets the loudness | Result |
| --- | --- | --- |
| `main` | The length of the open gate | About 240 levels with one tone colour |
| `bright` | The length of the open gate, and a narrower pulse for loud notes | Loud notes are also brighter |
| `sustain` | The sustain level only | For comparison: each note starts with a full peak |

## Find the example code

[main.asm](main.asm) has two marked parts:

1. `prepare` clears the gate and sets all envelope rates to 0. It runs 50 ms
   before the voice is used again.
2. `strike` opens the gate, writes the decay of the note and waits 9 cycles for
   each level. Then it closes the gate.

The timer, the score, the pitch tables and the level table are context. The
[SID tune](../sid-tune/README.md) explains the timer. The notes use the three
voices in turn, so each note continues while the next two start.

## Run and check

Run these commands in the starter folder:

```sh
uv run python scripts/c64.py run examples/note-loudness  # timed strike
uv run python scripts/c64.py run examples/note-loudness --variant bright  # louder is brighter
uv run python scripts/c64.py run examples/note-loudness --variant sustain  # the usual way
```

To hear a variant on a C64 Ultimate, build it. Then send it to the address of your
machine. The machine resets and starts the program. No settings are necessary.

```sh
uv run python scripts/c64.py build examples/note-loudness --variant bright
curl --data-binary @build/examples/note-loudness/bright/main.prg \
  -H 'Content-Type: application/octet-stream' \
  http://<address>/v1/runners:run_prg
```

```sh
uv run python scripts/c64.py check examples/note-loudness --audio
```

The check compares the scale only. It measures each open gate in cycles and the
level of each note in the recorded sound. It fails when the voices are not
prepared. It does not show that the result sounds like a piano.

## Sources

- Commodore, *Commodore 64 Programmer's Reference Guide* (1982), resource
  `c64-prg`: PDF 480 to 483 for the registers, PDF 484 for the early end of an
  attack, PDF 485 for the rates.
- Dag Lem, *reSID envelope generator*, resource `resid-envelope`: 9 cycles for
  each level at attack 0, and the rate counter.
- Christian Bauer, *The MOS 6567/6569 video controller (VIC-II)*, resource
  `bauer-vic-ii`: section 3.5 for the lines that stop the CPU.

The chords follow the first movement of Beethoven's Piano Sonata 14. The
velocities are ours. The
[note loudness guide](../../guidance/techniques/note-loudness.md) gives the limits
and the trial on a C64 Ultimate.
