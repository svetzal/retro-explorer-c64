# Share three voices between more notes

This example plays a ringing low note below a moving pattern. The music needs more
notes than one SID has voices. The example does not show pedals, the choice of an
instrument or eight SIDs.

## Choose a rule

| Variant | Rule | Result in this score |
| --- | --- | --- |
| `main` | The quietest voice takes the new note | The low note rings for 90 ticks, until the next bar |
| `rotate` | The voices take turns | The low note stops after 18 ticks |

Use `main` for instruments that decay, such as a piano or a harp. The `rotate`
rule needs less code. It is good when all notes are short or have the same level.

## Find the example code

[main.asm](main.asm) has three marked parts:

1. `reserve` runs 60 ms before each note. It chooses a voice, silences it and puts
   its number in a queue.
2. `strike` takes the voice from the queue when the note starts.
3. `fade` follows the loudness of each voice.

Two readers go through the same score. The second one is six ticks later. The
timer, the strike, the pitch tables and the score are context.
[Note loudness](../note-loudness/README.md) explains the strike.

## Run and check

Run these commands in the starter folder. Listen for the low note at the start of
each bar.

```sh
uv run python scripts/c64.py run examples/voice-sharing  # the quietest voice
uv run python scripts/c64.py run examples/voice-sharing --variant rotate  # in turn
```

```sh
uv run python scripts/c64.py check examples/voice-sharing --audio
```

`expected.py` makes its own plan of the voices. The check compares the voice and
the time of each silence and each strike. It also measures how long the low notes
keep their voice. It does not show how the music sounds.

## Sources

- Commodore, *Commodore 64 Programmer's Reference Guide* (1982), resource
  `c64-prg`: PDF 480 to 485 for the voices and the envelope.
- Dag Lem, *reSID envelope generator*, resource `resid-envelope`: the period of
  release 12 is 3907 cycles.

The [voice sharing guide](../../guidance/techniques/voice-sharing.md) derives the
fall of the loudness and gives the results with 24 voices.
