# Share SID voices between more notes

Use this guide when the music has more ringing notes than the machine has voices.
It applies to one SID with three voices and to a C64 Ultimate with up to 24. It is
for sounds that decay, such as a piano. The
[voice sharing example](../../examples/voice-sharing/README.md) shows the method.

The method is our adaptation. The rule of the quietest voice comes from Stacey
Vetzal's Amiga piano player (EXP-004, <https://github.com/svetzal/amiga-llm>). The
early choice is our addition for the SID.

## Choose the voice early

A SID voice needs at least 40 ms of silence before an exact strike.
[Note loudness](note-loudness.md#prepare-the-voice) explains why. Thus a player
cannot choose the voice at the moment of the note.

Read the score two times at the same speed:

1. The early reader is 60 ms ahead. For each note, it reserves a voice and
   silences it. It puts the number of the voice in a queue.
2. The second reader plays the score. For each note, it takes the next voice from
   the queue and strikes it. It also does the key releases and the pedal.

The queue keeps the order, so the two readers need no other contact. When each
voice is reserved, put an empty entry in the queue. The second reader then skips
that note and stays in step.

This method needs a stored score. For live input, the same preparation adds a
delay, unless some silent voices are always ready. Nobody has tested live input.

## Choose the quietest voice

Keep an estimate of the loudness of each voice. A program can read the envelope of
voice 3 only (Commodore, *Commodore 64 Programmer's Reference Guide*,
1982, PDF 489, resource `c64-prg`).

Use a logarithmic scale, so that one subtraction follows the decay:

- At the strike, loudness is `32 * log2(level)`. This is 32 for each halving of
  the level, or about 6 dB.
- In each tick, subtract `32 * tick / (107 * period)`. Use the same unit of time
  for the tick and the period.

The envelope needs 93 to 128 steps to halve above level 8, and 107 is a good
average. We derived these values from the segments of the decay in reSID (Dag Lem,
resource `resid-envelope`). The
period is the one of the release rate. Use 8 more bits for the fraction.

Take the voice with the smallest estimate. A silent voice has 0, so it always goes
first. A damped note falls fast, so it goes before a ringing note.

Do not use the remaining time of the note as the measure. A low note has a long,
quiet end, and that rule would keep it and stop a new high note. This is our
reasoning, not a measured result.

## Keep the result the same in each run

Process the events of both readers and the loudness ticks in the order of their
planned times. Use a fixed order for equal times. A late event then delays the
next one, but it never changes the order. The same score always uses the same
voices, so a model can predict each voice. The
[expressive piano](../../projects/expressive-piano/README.md) does this.

Use a clock that continues during a strike. The
[steady time example](../../examples/steady-time/README.md) shows one.

## Use the two sides of a C64 Ultimate

The two UltiSIDs can have different pan positions. A note that moves between them
also moves between the speakers. The piano prefers the left one for notes below
middle C and the right one for the others. It uses the other side only when a
voice there is 6 dB quieter. This is our choice.

## Evidence

```sh
uv run python scripts/c64.py check examples/voice-sharing --audio
uv run python scripts/c64.py check projects/expressive-piano --audio
```

With VICE 3.10 on NTSC and PAL, the low note of the example kept its voice for 90
ticks with the quietest voice. It kept its voice for 18 ticks when the voices took
turns. Each silence and each strike was on the planned voice.

The check of the piano compares all voices after 240 strikes. Its model gives these
results for four complete pieces with 4,723 notes:

| Voices | Notes without a voice | Notes that stop early |
| --- | --- | --- |
| 24 | 0 | 63, all very quiet |
| 3 | 116 | 2,849 |

On Stacey's C64 Ultimate, the second piece gave the number of the model: 11 notes
stopped early. Claude read the counter in the memory of the machine on 2026-12-12.

## Open questions

- **Three voices and dense music.** The quietest voice is not always the best
  choice. A rule that keeps the highest and lowest notes can be better. Compare the
  two rules by ear.
- **Two voices for one note.** A mellow voice and a bright voice together can give
  a richer sound. This halves the number of notes. Nobody has tested it.
