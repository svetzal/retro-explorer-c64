# Play music on one SID or eight

Use this guide to play a score on the SID of a stock C64. It also shows how to
address up to eight SIDs on a C64 Ultimate.

- The [SID tune example](../../examples/sid-tune/README.md) plays three voices
  on a stock C64, NTSC or PAL.
- The [multi SID example](../../examples/multi-sid/README.md) plays 24 voices
  on a C64 Ultimate. On a stock C64 it plays three.

In the citations, PRG is Commodore, *Commodore 64 Programmer's Reference Guide*
(1982), resource `c64-prg`.

## Know the registers of one SID

The SID is at `$D400`. Each of its three voices has seven registers. Voice 2
starts at offset 7 and voice 3 starts at offset 14 (PRG, PDF 480).

| Offset in the voice | Purpose |
| --- | --- |
| 0, 1 | Pitch, low byte then high byte |
| 2, 3 | Pulse width, 12 bits |
| 4 | Control: waveform in bits 4 to 7, gate in bit 0 |
| 5 | Attack in the high four bits, decay in the low four bits |
| 6 | Sustain in the high four bits, release in the low four bits |

Offsets 21 to 24 control the whole chip: filter cutoff, filter routing, filter
mode and volume. A program cannot read registers 0 to 24 (PRG, PDF 480). Keep a
copy in RAM when you must change only some bits.

## Start and stop a note

1. Write the pitch.
2. Write the waveform with the gate bit set. The attack starts.
3. Write the attack, decay and sustain of the note.
4. Before the next note, write the same waveform with the gate bit clear. Then
   write 0 to registers 5 and 6 of the voice.

Keep the waveform when you clear the gate. The envelope makes the voice silent
(PRG, PDF 482 and 483). The examples do step 4 60 ms before the next note.

**Open the gate only while the rates are 0.** If a slow rate was active, the next
attack can start about 33 ms late. The first version of the SID tune did this. In
VICE, its notes sounded about 32 ms after the gate opened. The sound check now
fails that version. [Note loudness](note-loudness.md#know-the-rate-counter)
explains the cause.

## Calculate the pitch from the clock

The pitch value is `frequency * 16777216 / clock` (PRG, PDF 481). The clock is
1,022,700 Hz on NTSC and 985,248 Hz on PAL (Christian Bauer, *The MOS 6567/6569
video controller*, resource `bauer-vic-ii`). The two machines need different
tables. With the wrong table, a tune is about 65 cents out of tune. This is a
derived value.

The KERNAL keeps the video standard at `$02A6`: 0 is NTSC and 1 is PAL (PRG,
PDF 337). The examples read it and copy one of two tables.

## Keep time with a CIA timer

CIA 1 timer A counts system clocks. A read of `$DC0D` gives its flag and clears
it (PRG, PDF 348 and 349). The examples use a tick of 10 ms. The tempo is then
the same on NTSC and PAL. A count of display fields gives different tempos.

The timer period is the latch value plus one. The sound check of the SID tune
establishes this.

**Keep the KERNAL interrupt off while you poll the flag.** The KERNAL handler
also reads `$DC0D`, and it takes flags from the player. `SEI` at the start is
not enough. CHROUT (`$FFD2`) turns interrupts on again when it writes to the
screen. In KERNAL 901227-03, the screen output code ends with `CLI` and `RTS` at
`$E6B4`. We read those bytes in the ROM.

Use `SEI` again after the last KERNAL call. Without it, a quarter note of 48
ticks was 49 to 62 ticks in PAL VICE 3.10. The sound check of the multi SID
example fails when you remove that `SEI`.

**Read `$DC0D` one time after you start the timer.** The KERNAL timer can leave a
flag there, and the player then takes it as the first tick. Without this read,
the sound check of the multi SID example failed in 2 of 8 NTSC runs.

**Use two linked timers when the program can work for longer than one tick.** The
flag holds only one tick. The
[steady time example](../../examples/steady-time/README.md) shows a clock that
continues without code.

## Plan for expression

A voice has no volume register. Use a timed strike to give each note its own
loudness. [Note loudness](note-loudness.md) gives the method.

These facts limit the other ways:

- The sustain level has 16 steps, but the attack always rises to the full level
  (PRG, PDF 484). Thus a quiet note still starts with a full peak.
- The volume register has 16 steps, but it changes all three voices of the chip
  (PRG, PDF 487).
- The filter is also shared. Each voice can go through it or around it (PRG,
  PDF 486).

With eight chips, a program has eight volumes and eight filters. One possible
plan gives each note two voices: a mellow one and a bright one. Two strikes then
set the loudness and the colour of 12 notes. This is a proposal. Nobody has
tested it.

A voice needs about 40 ms of preparation, so a fast repeat must use another voice.
The expressive piano reads its score 60 ms early and reserves a voice for each
note. Read [voice sharing](voice-sharing.md) for this method.

## Set up eight SIDs on a C64 Ultimate

The C64 Ultimate has two SIDs in its FPGA, named UltiSID 1 and UltiSID 2. The
range split divides each one into two or four SIDs. With two splits of four,
there are eight SIDs with 24 voices and eight filters (*Setting up the MultiSID
configuration on the Ultimate 64*, resource `ultimate-multi-sid`).

The default settings do not give eight SIDs. Both UltiSIDs are at `$D400`, and
the split is off (`u64_config.cc`, resource `ultimate-u64-config`). A write then
goes to both, and the program has three voices.

Use these values in the `SID Addressing` settings:

| Setting | Value |
| --- | --- |
| UltiSID 1 Address | `$D400` |
| UltiSID 2 Address | `$D480` |
| UltiSID Range Split | `1/4 (A5,A6)` |

Address lines A5 and A6 then select one of the four parts. This gives these
addresses:

| SID | Address | Part of |
| --- | --- | --- |
| 1, 2, 3, 4 | `$D400`, `$D420`, `$D440`, `$D460` | UltiSID 1 |
| 5, 6, 7, 8 | `$D480`, `$D4A0`, `$D4C0`, `$D4E0` | UltiSID 2 |

This layout is simple because one page holds all the registers. The offset of a
voice is `32 * chip + 7 * voice`. Thus `STA $D400,Y` reaches all 24 voices. The
maker's guide uses the split `1/4 (A7,A8)`, with addresses from `$D400` to
`$D5A0`. That layout needs more than one page, so use 16-bit addresses. The multi
SID example accepts both.

Put these settings in a CFG file with the program, because a firmware update or
another program can change them. From firmware 1.2.0, the machine looks for a CFG file with
the same name in the same folder. It loads that file before it runs the program or disk.
The source is Commodore, *Commodore 64 Ultimate firmware changelog*, 7 November 2026,
<https://downloads.commodore-international.com/documentation/changelog-1.2.1.txt>, read
on 2026-12-12. The [expressive piano](../../projects/expressive-piano/README.md#play)
has such a file. On firmware 1.2.1, the settings stayed after a reset.

The machine has a volume and a pan position for each UltiSID, not for each part
(`u64_config.cc`). To hear the two groups apart, set `Pan UltiSID 1` to the left
and `Pan UltiSID 2` to the right in the `Audio Mixer` settings.

If the machine has SID chips in its sockets, set their addresses away from the
eight addresses above. We did not test a machine with socketed chips.

## Count the chips before you play

A program cannot assume the settings. Count the chips that are separate:

1. Set the sawtooth and TEST bits of voice 3 on every chip. TEST holds the
   oscillator at zero (PRG, PDF 482).
2. Clear TEST on one chip only.
3. Read `$1B` on that chip and on each lower chip. This register shows the output
   of oscillator 3 (PRG, PDF 488).
4. The chip is separate when its oscillator moves and no lower one moves.

Test all 32 places from `$D400` to `$D7E0`. The maker's layout uses the page at
`$D500` too, so a search of one page is not enough. Keep the 16-bit address of each
chip that you find. The multi SID example does this. On 2026-12-12, it found eight
chips on a C64 Ultimate with the split `1/4 (A7,A8)`. UltiSID 1 was at
`$D400` and UltiSID 2 was at `$D420`.

If no oscillator answers, use one chip at `$D400`. VICE 3.10 gives values without
meaning for `$D41B` when sound is off.

Clear all registers after the count. Then give notes only to the chips that you
found. Without the count, notes for eight chips overwrite each other on one SID.

## Evidence

**VICE.** Run these commands to repeat the measurements on NTSC and PAL:

```sh
uv run python scripts/c64.py check examples/sid-tune --audio
uv run python scripts/c64.py check examples/multi-sid --audio
```

With VICE 3.10, each gate change of the SID tune was less than 250 cycles from
its tick. The notes of the first bar were less than 1 cent from equal
temperament. The starter runs VICE with one SID. The multi SID check proves the
count of one. It also writes the registers of eight chips to RAM and compares
the layouts of two range splits.

**C64 Ultimate.** Claude measured one machine over the network on
2026-12-12. It reports `C64 Ultimate (V1.49) 1.1.0`. It was in NTSC mode with
empty SID sockets. The method was:

1. Change the three settings above and send the program to the machine. The
   [example README](../../examples/multi-sid/README.md) gives the commands.
2. Read the screen at `$0450`. It showed `SID CHIPS: 8`. With the default
   settings, it showed `SID CHIPS: 1`.
3. Read 256 bytes from `$D400` many times. Offset `$1C` of each chip shows the
   envelope of voice 3 (PRG, PDF 489).

The envelopes started one after the other, in order of address. The eighth
started 13.4 seconds after the first. The score gives 13.44 seconds. A separate
trial of all 32 addresses from `$D400` to `$D7E0` found the same eight SIDs. They
repeat at `$D500`, `$D600` and `$D700`, because `Auto Address Mirroring` was on.

These are register results. They do not show how the music sounds.

## Open questions

- **Eight loud chips.** The owner listened to the expressive piano on eight SIDs and
  reported that the playback worked well. Nobody has reported on the multi SID
  example, where all chips play at a higher level. Listen for distortion when the
  eighth entry joins. Then compare with a lower chip volume.
- **A check with eight SIDs.** The starter cannot give VICE more than one SID or
  record sound from the C64 Ultimate. A check needs one of these abilities.
- **Differences between a 6581, an 8580 and an UltiSID.** The filter and the
  envelope can differ. The examples do not use the filter. Compare recordings of
  the same notes before you design an instrument.
