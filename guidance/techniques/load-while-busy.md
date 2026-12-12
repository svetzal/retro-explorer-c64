# Load from disk while music or a game continues

Use this guide when a program must read a disk without a stop in its music or
movement. It applies to a C64 with a 1541 drive and the KERNAL serial routines. It
also applies to the internal drive of a C64 Ultimate. The
[load while busy example](../../examples/load-while-busy/README.md) shows the method.

The method is our adaptation of the documented KERNAL calls. It needs no code in the
drive. Do not use it when the program can stop: `LOAD` is simpler.

## Take one byte when the drive is ready

`ACPTR` takes one byte from the drive (Commodore, *Commodore 64 Programmer's
Reference Guide*, 1982, PDF 293, resource `c64-prg`). It waits until the drive has the
byte. Sometimes the drive must first read a sector or move its head. The program then
stops for that time.

You can see this before the call:

1. While the drive has no byte ready, it keeps the serial clock line low
   (`c64-prg`, PDF 383 and 384).
2. Bit 6 of `$DD00` is the input of that line (`c64-prg`, PDF 350).
3. If the bit is 0, do other work. If it is 1, call `ACPTR`.

The drive waits for the C64 without a limit of time (`c64-prg`, PDF 384, listener
hold-off). So the program can also take bytes as late as it wants.

A byte takes time, and the KERNAL turns interrupts off during it. Call `ACPTR` only
when the next event is far enough away. The example uses a margin of 4 ms, and no event was
late.

## Keep CIA 1 free

In KERNAL 901227-03, `ACPTR` at `$EE13` uses timer B of CIA 1 and reads its interrupt
register. It ends with `CLI`. We read this in the ROM. There are two results:

- A clock on the timers of CIA 1 breaks. Use CIA 2, whose timers are free.
- Interrupts are on after each byte, also after your `SEI`. Stop each interrupt that
  you do not want in the CIA or the VIC-II.

Nobody has tested the method with a raster interrupt. Test this before you depend
on it.

Other code can change `$DD00` for the VIC bank. Keep the other bits of the register,
because they drive the serial lines.

## Open and close at the correct time

`OPEN` waits while the drive looks for the file. It can take seconds. Do it in a
silence, between levels or behind a still picture.

After the last byte, `CLRCHN` and `CLOSE` send some bytes to the drive. This is short,
but it can delay an event. The expressive piano closes the file between two notes that
are at least 40 ms away.

To change the file during a load, close the old one first. The piano does this between
two bytes, with the serial calls `UNTLK`, `LISTEN`, `SECOND` and `UNLSN`.

## Use the data before the file is complete

The drive sends about 230 to 300 bytes each second with this method. Compare that with
the speed at which the program uses the data:

- **The program uses fewer bytes.** Start after a small part. The expressive
  piano starts after 256 bytes and stays ahead of the reader.
- **The program sometimes uses more bytes.** Calculate the necessary start from the
  file. For each moment, subtract the bytes that the drive has sent from the bytes that
  the program has used. The largest result is the necessary start.
- **The drive is too slow.** Stop the clock of the music until more bytes are there.
  Then add the time of the stop to each planned event. The rhythm stays correct.

Put a byte that means "end" after the last byte that you have. The reader then stops
there, also when the drive fails.

## Find errors

Read the status after each byte with `READST` (`c64-prg`, PDF 311):

| Status | Meaning | Action |
| --- | --- | --- |
| `$00` | More bytes follow | Continue |
| `$40` | This was the last byte | Close the file |
| Bit 1 | Timeout. For the first byte, the drive did not open the file. | Ignore the byte and close |
| Bit 7 | No device answers | Ignore the byte and close |

A drive can also keep the clock line low and never send a byte. Stop after a
limit of time. The piano uses 10 seconds.

## Evidence

```sh
uv run python scripts/c64.py check examples/load-while-busy
uv run python scripts/c64.py check projects/expressive-piano/disk
```

The check has no disk. With VICE 3.10 on NTSC and PAL, the emulated 1541 sent its
message of 27 bytes through these calls. Each event was at most 1 ms late. Without a
disk, the program found the error. As a control, we moved the clock to CIA 1 on
NTSC. Its time stopped, and all three builds failed.

The second check uses files in RAM. It makes sure that the notes stay the same when
the drive is slow.

Claude measured the rest on Stacey's C64 Ultimate, firmware 1.1.0, NTSC, on
2026-12-12, from the memory of the machine. The example delayed no event in a load of
6.5 KB. When it waited for each byte, the largest delay was 152 ms. To repeat this, run
the two disks of the example and read the number on the screen.

The [expressive piano](../../projects/expressive-piano/README.md) loaded 22 KB during
dense music. The music never waited for the drive.

## Open questions

- **A 1541 from Commodore.** All trials used the internal drive of a C64 Ultimate. Run
  the example on a C64 with a real drive.
- **Interrupts and sprites during a byte.** The VIC-II stops the CPU for sprites, and
  this changes the timing of the serial bus. Run the example with eight sprites and a
  raster interrupt, and compare the bytes with the file.
- **Fast loaders.** They need code in the drive. Nobody has examined one here.
