# Expressive piano

Four recorded piano performances play on the SID voices of a C64 Ultimate. The
loudness of each note, the timing and the sustain pedal come from the pianist.

## What the owner asked for

- "I'd like to see what I can do to play back the same expressive tones on the
  C64 Ultimate." This refers to the Expressive Piano project on the Amiga.
- "Let's make soft and loud notes sound right."
- The owner compared two sounds and said: "bright sounds more like a piano, let's
  build the piano project". In that sound, loud notes are also brighter.

## How to run it

Commands start in the starter folder. First build the program. Then send it to
the address of your C64 Ultimate. The machine resets and starts the program.

```sh
uv run python scripts/c64.py build projects/expressive-piano
curl --data-binary @build/projects/expressive-piano/main/main.prg \
  -H 'Content-Type: application/octet-stream' \
  http://<address>/v1/runners:run_prg
```

The screen shows the number of SID chips. Eight chips give the full piano. If the
screen shows fewer, set them up as
[SID music](../../guidance/techniques/sid-music.md#set-up-eight-sids-on-a-c64-ultimate)
describes. The program finds the chips at each address from `$D400` to `$D7E0`.
If it finds none, it plays on one chip at `$D400`.

| Key | Action |
| --- | --- |
| 1 to 4 | Play a piece from its start |
| Space | Stop |

The pieces play in order, with six seconds between them. Each column on the
screen is one voice. Its height follows the loudness of the note.

This command plays the same program in VICE:

```sh
uv run python scripts/c64.py run projects/expressive-piano
```

VICE has one SID in this starter, so only three notes can sound together. Most
notes stop too early. Use VICE to check the program, not to judge the sound.

## Contract

- C64 model and revision: C64 Ultimate (owner requirement). The checks use a C64
  NTSC (starter default) and a C64 PAL (agent choice).
- VICE machine and model: `x64sc`, models `ntsc` and `c64`
- Video standard: NTSC, VIC-II 6567 (starter default), and PAL, VIC-II 6569
- RAM: 64 KiB (starter default). The program and scores use `$0801` to `$9FFF`.
- Sound chip: one to eight SIDs. Eight UltiSIDs are the owner's hardware. VICE has
  one 6581 (starter default).
- Firmware: KERNAL 901227-03 (revision 3), BASIC V2 901226-01 and character ROM
  901225-01 (starter default)
- Controls: keys 1 to 4 and Space (agent choice)
- Loader: a BASIC line starts the PRG file (starter default)
- Pieces: the agent chose four of the ten in the Amiga sampler. They fit below the
  BASIC ROM.

## How it works

[main.asm](main.asm) starts the program, keeps the time and reads the keys.
[voices.inc](voices.inc) shares the voices. [tables.inc](tables.inc) holds the
sound and the scores.

- **Clock.** CIA 1 timer B counts the underflows of timer A, one for each ms
  (c64-prg, PDF 348 to 350 and 449). The CPU waits during a strike, but this clock
  continues.
- **Two readers.** One reader is 60 ms ahead of the other. It reserves a voice for
  each note and silences it. The
  [note loudness guide](../../guidance/techniques/note-loudness.md#prepare-the-voice)
  explains why a voice needs this time.
- **Choice of a voice.** A note takes the quietest voice, as
  [voice sharing](../../guidance/techniques/voice-sharing.md) describes. Notes below middle C
  prefer the left UltiSID and other notes prefer the right one. The other side
  must be 6 dB quieter. This is an agent choice.
- **Pedal.** A released key sounds on while the pedal is down. A damper then stops
  the note in about one second. The 20 highest keys have no damper.

### The piano settings

The sound of a piano string falls fast at first and slowly later. The player does
this with two release rates for each note.

We fitted the rates to the recordings of Salamander Grand Piano V3 by Alexander
Holm. It is also the piano of the Amiga project. The method was:

1. Take velocity layer 8 of the samples, one for each three keys.
2. Measure the RMS level in steps of 50 ms, for four seconds or to -36 dB.
3. Calculate the SID envelope from the periods in reSID, for each pair of rates
   and each change time.
4. For each octave, choose the pair with the smallest RMS error in dB.

The error for one octave was 1 to 5 dB. The gain of each octave follows the peak
level of its recordings, so high notes are softer. We rounded the results.

### The score format

The scores are files from the Amiga project. Its event format is:

| Byte | Meaning |
| --- | --- |
| `$00` to `$57` | Key down, A0 to C8. The next byte is the velocity. |
| `$58` to `$7F` | Wait 1 to 40 ms |
| `$80` to `$D7` | Key up |
| `$E0 n` | Wait `n` ms |
| `$E1 h l` | Wait `256 * h + l` ms |
| `$F0`, `$F1` | Pedal down, pedal up |
| `$FF` | End |

## Check

```sh
uv run python scripts/c64.py check projects/expressive-piano --audio
```

`expected.py` plays the same scores with its own model. The check compares every
voice after 240 strikes: its key, loudness, pitch, pulse width and decay. With
one SID, it also compares the time and length of each strike with the score.

These variants are only for the check. They put the registers of eight chips in
RAM, because VICE has one SID.

| Variant | What it checks |
| --- | --- |
| `eight-in-ram` | 24 voices with the split `1/4 (A5,A6)` |
| `bach-in-ram` | 24 voices with the split `1/4 (A7,A8)`, and another piece |
| `next` | A change of piece at the hundredth strike, from the code that handles a key |

In the model, the four complete pieces have 4,723 notes. With 24 voices, each note
finds a voice. 63 notes stop early, when they are at least 30 dB below the loudest
level. With three voices, 116 notes are lost and 2,849 stop early.

The check fails when a voice has 30 ms to prepare and when the two sides have no
effect. It does not press a key on the keyboard, and it cannot judge the sound.

### On the C64 Ultimate

On 2026-12-12 the program ran on Stacey's C64 Ultimate, firmware 1.1.0, NTSC. The
split was `1/4 (A7,A8)`, with UltiSID 1 at `$D400` and UltiSID 2 at `$D420`.
Stacey listened to all four pieces and reported that the playback worked well.

Claude read the memory of the machine during the performance. The program found
eight chips. In pieces 2 and 3, no note was more than 3 ms late and no note was
lost. In piece 2, 11 notes stopped early, as in the model. We did not observe the
change from piece 4 back to piece 1.

## Credits

The scores come from the MAESTRO dataset and use the licence CC BY-NC-SA 4.0. Do
not use them for commercial work. Read [Credits](Credits).
