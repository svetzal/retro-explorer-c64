# Expressive piano

Recorded piano performances play on the SID voices of a C64 Ultimate. The
loudness of each note, the timing and the sustain pedal come from the pianist.
Six music disks hold 33 performances. A short version holds four in one program file.

## What the owner asked for

- "I'd like to see what I can do to play back the same expressive tones on the
  C64 Ultimate." This refers to the Expressive Piano project on the Amiga.
- "Let's make soft and loud notes sound right."
- "Let's build the on-screen keyboard."
- The owner compared two sounds and said: "bright sounds more like a piano, let's
  build the piano project". In that sound, loud notes are also brighter.
- "More music, disk version." This refers to the rest of the Amiga programme.

## How to run it

Commands start in the starter folder.

### The music disks

This command writes six D64 files to `build/projects/expressive-piano/disks/`:

```sh
uv run python projects/expressive-piano/disk/make.py
```

| Disk | Title | Pieces |
| --- | --- | --- |
| `sampler` | Expressive Piano | 10 |
| `spain` | Postcards from Spain | 5 |
| `midnight` | After Midnight | 5 |
| `mist` | Mist, Snow and Moonlight | 5 |
| `early` | Before the Piano | 5 |
| `bach` | Two Hands in Conversation | 7 |

Four pieces are on two disks. Put a disk in drive 8. Then type `LOAD"*",8,1` and
`RUN`. You can also send the disk and the program to your C64 Ultimate:

```sh
curl --data-binary @build/projects/expressive-piano/disks/spain.d64 \
  -H 'Content-Type: application/octet-stream' \
  'http://<address>/v1/drives/a:mount?type=d64&mode=readonly'
curl --data-binary @build/projects/expressive-piano/disk/main/main.prg \
  -H 'Content-Type: application/octet-stream' \
  http://<address>/v1/runners:run_prg
```

To change the disk, put the other disk in the drive and press D. The program does not
load again, because it is the same on each disk.

### The short version

This version has four pieces and needs no disk. The machine resets and starts the program.

```sh
uv run python scripts/c64.py build projects/expressive-piano
curl --data-binary @build/projects/expressive-piano/main/main.prg \
  -H 'Content-Type: application/octet-stream' \
  http://<address>/v1/runners:run_prg
```

### Play

The screen shows the number of SID chips. Eight chips give the full piano. With the
default settings of the machine, the screen shows one chip.

`disk/make.py` writes a settings file beside each disk, such as `spain.cfg`. It also
writes the short version as `piano.prg`, with `piano.cfg`. Copy both files to the same folder
on a USB stick or an SD card. With firmware 1.2.1, the machine loads the settings when you
choose `Run Disk` or `Run`. With older firmware, load the CFG file first.

The machine does not load the settings when you send a program or mount a disk with the
commands above. Then load the CFG file first, or set up the chips as
[SID music](../../guidance/techniques/sid-music.md#set-up-eight-sids-on-a-c64-ultimate)
describes. The settings stay after a reset and change the sound of other programs.

The program finds the chips at each address from `$D400` to `$D7E0`.
If it finds none, it plays on one chip at `$D400`.

| Key | Action |
| --- | --- |
| 1 to 9, 0 | Play a piece from its start. 0 is piece 10. |
| Space | Stop |
| D | Read the disk in the drive |

The pieces play in order, with at least six seconds between them.

The screen shows the 88 keys of a piano. A key is orange while the pianist holds
it. It is yellow while the pedal lets it ring. It becomes white or black again when
the note stops. Each green bar is one voice, and its height follows the loudness of
the note.

This command plays the short version in VICE:

```sh
uv run python scripts/c64.py run projects/expressive-piano
```

VICE has one SID in this starter, so only three notes can sound together. Most
notes stop too early. Use VICE to check the program, not to judge the sound.

To play a disk in VICE, run `projects/expressive-piano/disk` instead. The program asks
for a disk. Attach a D64 file to drive 8 with the VICE menu. Then press D.

## Contract

- C64 model and revision: C64 Ultimate (owner requirement). The checks use a C64
  NTSC (starter default) and a C64 PAL (agent choice).
- VICE machine and model: `x64sc`, models `ntsc` and `c64`
- Video standard: NTSC, VIC-II 6567 (starter default), and PAL, VIC-II 6569
- RAM: 64 KiB (starter default). The program and scores use `$0801` to `$9FFF`. The
  screen is at `$C000` and the characters are at `$C800`. The disk version has a buffer
  of 22,016 bytes for one score.
- Disk drive: a 1541 as device 8 (agent choice). The program uses the drive that
  loaded it.
- Display: multicolour characters, 40 columns by 25 rows (agent choice)
- Sound chip: one to eight SIDs. Eight UltiSIDs are the owner's hardware. VICE has
  one 6581 (starter default).
- Firmware: KERNAL 901227-03 (revision 3), BASIC V2 901226-01 and character ROM
  901225-01 (starter default)
- Controls: the number keys, Space and D (agent choice)
- Loader: a BASIC line starts the PRG file (starter default)
- Pieces: the disks have the pieces of the Amiga project (owner requirement). For the
  short version, the agent chose four that fit below the BASIC ROM.

## How it works

The program has these parts:

- [main.asm](main.asm) starts the program and keeps the time.
- [menu.inc](menu.inc) lists the pieces and reads the keys of the C64.
- [drive.inc](drive.inc) loads the pieces from a disk.
- [voices.inc](voices.inc) shares the voices.
- [keyboard.inc](keyboard.inc) draws the keys of the piano.
- [tables.inc](tables.inc) holds the sound and the scores of the short version.

The player works as follows:

- **Clock.** CIA 2 timer B counts the underflows of timer A, one for each ms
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

### Loading during the music

The drive is slow. The longest score needs 98 seconds to load. But the music needs fewer
bytes each second than the drive sends. So a piece starts after its first 256 bytes, and
the rest comes during the music. The guide
[load while busy](../../guidance/techniques/load-while-busy.md) explains the method.

- **One byte at a time.** The KERNAL routine ACPTR takes one byte (c64-prg, PDF 293). The
  program calls it only when no event is due in the next 4 ms.
- **The drive must be ready.** The drive holds the serial clock line low until it has the
  next byte (c64-prg, PDF 381 to 384). The program looks at the line first, so it never
  waits for a drive that moves its head.
- **A clock for the player only.** ACPTR uses timer B of CIA 1 and turns interrupts on.
  We read this in KERNAL 901227-03, at `$EE13`. So the player uses the timers of CIA 2,
  and CIA 1 sends no interrupts.
- **If the drive is too slow.** The early reader needs three bytes for an event. Without
  them, the time of the score stops until 64 more bytes are there. Then the music
  continues with the correct rhythm.
- **If the drive stops.** After an error, or 10 seconds without a byte, the program plays
  the notes that it has. Then it asks for a disk.

The player opens files by number, such as `01*`. File `00 MENU` has the title of the
disk and one line for each piece. Each line has 34 characters, in screen codes.
[disk/disks.toml](disk/disks.toml) lists the disks and the pieces. To make a new disk,
add a table there.

### The picture of the keys

A dot of a multicolour character is two pixels wide and has one of four colours
(c64-prg, PDF 134 to 136). A white key has two dots and a dark gap. The 52 white
keys thus need 312 of the 320 pixels. A black key covers the gap and one dot of the
next white key.

Each column of the screen has one character for the part with black keys and one for
the part below. All rows of a part repeat the same character. A change of a key
then writes 8 to 32 bytes, for the full height of the key.

The note code writes only the state of a key, in the table `want`. The main loop
compares that table with the picture when no event is due. It draws one changed key
at a time, so the picture never delays a note by more than one key.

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
uv run python scripts/c64.py check projects/expressive-piano/picture
uv run python scripts/c64.py check projects/expressive-piano/disk
```

`expected.py` plays the same scores with its own model. The check compares every
voice after 240 strikes: its key, loudness, pitch, pulse width and decay. With
one SID, it also compares the time and length of each strike with the score. It
compares the state of the 88 keys, and the characters of the picture.

The second command is only for the check. It shows a fixed state for each key and
compares all pixels of the display with a model.

The third command checks the disk version, as the next section describes.

These variants are only for the check. They put the registers of eight chips in
RAM, because VICE has one SID.

| Variant | What it checks |
| --- | --- |
| `eight-in-ram` | 24 voices with the split `1/4 (A5,A6)` |
| `bach-in-ram` | 24 voices with the split `1/4 (A7,A8)`, and another piece |
| `next` | A change of piece at the hundredth strike, from the code that handles a key |

In the model, the 33 complete pieces have 59,916 notes. With 24 voices, each note
finds a voice. 455 notes stop early, when they are at least 22 dB below the loudest
level. With three voices, most notes of the short version stop early.

The check fails when a voice has 30 ms to prepare and when the two sides have no
effect. It does not press a key on the keyboard, and it cannot judge the sound.

### The disk version

The check cannot put a disk in the drive of VICE. Without a disk, it makes sure that
the program asks for one. These variants replace the drive with files in RAM:

| Variant | What it checks |
| --- | --- |
| `streamed` | A byte each 3 ms. The notes must be the same as without a drive. |
| `slow` | A byte each 40 ms. The music must wait, and the notes must be the same. |
| `next` | A change of piece while the first one still loads |

These variants do not use the KERNAL routines for the drive. Only the C64 Ultimate
tests those.

### On the C64 Ultimate

On 2026-12-12 the program ran on a C64 Ultimate, firmware 1.1.0, NTSC. The
split was `1/4 (A7,A8)`, with UltiSID 1 at `$D400` and UltiSID 2 at `$D420`.
The owner listened to all four pieces and reported that the playback worked well.

Claude read the memory of the machine during the performance. The program found
eight chips. In pieces 2 and 3, no note was more than 3 ms late and no note was
lost. In piece 2, 11 notes stopped early, as in the model. We did not observe the
change from piece 4 back to piece 1.

We added the picture of the keys later on the same day. Claude compared its
characters with the state of the keys 192 times in the first minute of piece 1. They
always agreed. The picture was at most two keys behind the notes, and no note was
more than 2 ms late.

The disk version ran later on the same day. Claude put disk images in the 1541
of the machine and read its memory during the music:

- `LOAD"*",8,1` took about eight seconds, and `RUN` showed the menu of the disk.
- A piece started less than three seconds after the choice.
- The drive sent about 230 to 270 bytes each second during the music. The longest score
  took 98 seconds, and the music was always at least 385 bytes behind the drive.
- The scores of three pieces in memory were the same as the files.
- In the loudest chords, a note was up to 10 ms late. In one test of Triana, the largest
  delay was 6 ms with loading and 4 ms without.
- The disk with ten pieces showed its full menu. Piece 1 came after piece 10.
- Claude removed a disk during a piece. The program played the notes that it had. Then
  it asked for a disk.

The owner then installed firmware 1.2.1, which set all settings to their defaults. We
tested the settings file in the RAM disk of the machine:

| Action | SID chips |
| --- | --- |
| Run the program without the settings file | 1 |
| Run `piano.prg` by its path, with `piano.cfg` beside it | 8 |
| `Run Disk` for `spain.d64` in the menu, with `spain.cfg` beside it | 8 |
| Mount `spain.d64` by its path | The settings did not change |

The owner reported that the eight chips were perfect. Claude also sent keys through the
network. D read another disk, found an empty drive and read the next disk. Keys 0, 1, 5,
6, 9 and Space worked too. The first trial showed that D had no effect, and we corrected
the program.

Nobody has reported on a complete piece from a disk. No one has tried a 1541 drive from
Commodore.

## Credits

The scores come from the MAESTRO dataset and use the licence CC BY-NC-SA 4.0. Do
not use them for commercial work. Read [Credits](Credits).
