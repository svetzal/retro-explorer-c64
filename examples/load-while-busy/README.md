# Load a file while the program works

This example loads a file from disk while it does an event each 20 ms. No event is
late. The example does not show a fast loader, a game screen or how to use data
before the complete file is there.

## Choose a method

| Method | Use it when | Speed | Longest stop of the program |
| --- | --- | --- | --- |
| `main`: one byte when the drive is ready | Music or movement must continue | About 300 bytes each second | None in our trial |
| `blocking`: wait for each byte | For comparison only | About 340 bytes each second | 152 ms |
| KERNAL `LOAD` | Nothing else happens | Not measured here | The complete load |
| A fast loader | Long files and a program for the drive | Not measured here | Nobody has tested one here |

We measured the first two with a file of 6.5 KB on a C64 Ultimate. Opening the file
always stops the program, sometimes for more than one second. Open it when nothing
is due.

The `status` variant reads the message of the drive in place of a file. It uses the
same code and needs no disk.

## Find the example code

[main.asm](main.asm) has four marked parts:

1. Keep the time with CIA 2, and stop the interrupts of CIA 1. The KERNAL uses timer B
   of CIA 1 for each byte.
2. Open the file and tell the drive to talk: `SETNAM`, `SETLFS`, `OPEN` and `CHKIN`.
3. Take one byte with `ACPTR`, but only if bit 6 of `$DD00` is high. Then read the
   status. Bit 6 of the status marks the last byte.
4. Close the file with `CLRCHN` and `CLOSE`.

The main loop calls part 3 only when the next event is at least 4 ms away. Change
`BYTE_MS` if your program needs another margin. Change `name` to load your own file.

The moving mark, the numbers and the extra bytes at the end are context. The program
loads its own file, so that the disk needs only one.

The example turns off the interrupts of CIA 1. So the KERNAL does not read the
keyboard or change its clock.
[Keyboard scan](../held-keys/README.md) shows how to read the keys.

## Run and check

Run these commands in the starter folder. `--disk` puts the program on a disk image:

```sh
uv run python scripts/c64.py run examples/load-while-busy --disk  # no event is late
uv run python scripts/c64.py run examples/load-while-busy --disk --variant blocking  # for comparison
uv run python scripts/c64.py run examples/load-while-busy --variant status  # no disk
```

The screen shows the largest delay of an event in ms, as a hexadecimal number.

```sh
uv run python scripts/c64.py check examples/load-while-busy
```

The check has no disk. In the `status` variant, the emulated drive must send its
complete message of 27 bytes. In the other two, the program must find the error. Each
of 100 events must be at most 1 ms late. The check thus covers the KERNAL calls and the
test of the clock line. It does not cover a drive that moves its head, so it does
not show the fault of `blocking`.

### On a C64 Ultimate

On 2026-12-12 Claude ran the disk of each build two times on Stacey's C64 Ultimate,
firmware 1.1.0, NTSC. The drive was its internal 1541. Claude read the numbers from
memory:

| Build | Largest delay | Time for the file | Bytes |
| --- | --- | --- | --- |
| `main` | 0 ms | 21 s | Same as the file |
| `blocking` | 152 ms | 19 s | Same as the file |

## Sources

- Commodore, *Commodore 64 Programmer's Reference Guide* (1982), resource `c64-prg`.
  PDF 293 to 317 has the KERNAL calls, with the status on PDF 311. PDF 350 has `$DD00`.
  PDF 381 to 384 has the serial bus.
- The KERNAL itself, part 901227-03: `ACPTR` at `$EE13` uses `$DC07`, `$DC0F` and
  `$DC0D`, and ends with `CLI`. We read the bytes of the ROM.

Only the trial establishes that the name `*,p,r` opens the first program file.
Only the check establishes the text of the message.
