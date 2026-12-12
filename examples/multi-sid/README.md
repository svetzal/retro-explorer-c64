# Play voices on eight SIDs

This example finds the SIDs of a C64 Ultimate and plays three voices on each
one. The chips play "Frère Jacques" as a round. Each chip starts one bar after
the chip before it. The example does not show how to balance or filter the chips.

## Choose the settings

| Machine and settings | SIDs | Voices | What you hear |
| --- | --- | --- | --- |
| Stock C64, or C64 Ultimate with default settings | 1 | 3 | The tune in three octaves |
| C64 Ultimate, UltiSID 2 at `$D480`, no split | 2 | 6 | A round of two |
| C64 Ultimate, UltiSID 2 at `$D480`, split `1/4 (A5,A6)` | 8 | 24 | A round of eight |

The second row is a proposal that we did not test.

The program accepts each layout of the chips from `$D400` to `$D7E0`. The maker's
layout, with the split `1/4 (A7,A8)`, also gives eight SIDs.

If your machine does not have eight SIDs yet, set these values in the `SID Addressing` settings of the C64
Ultimate. Write down your own values first.

| Setting | Value |
| --- | --- |
| UltiSID 1 Address | `$D400` |
| UltiSID 2 Address | `$D480` |
| UltiSID Range Split | `1/4 (A5,A6)` |

## Find the example code

[main.asm](main.asm) has two marked parts:

1. Find the separate chips in the 32 places from `$D400` to `$D7E0`.
2. Make a table with the 16-bit address of each voice. The address is the address
   of the chip plus `7 * voice`. The player then uses `STA (pointer),Y`.

If all chips are in one page, `STA $D400,X` is faster. The example uses pointers
because the maker's layout needs two pages.

The player, the tune and the text are context. The
[SID tune](../sid-tune/README.md) explains the player. The `SEI` after the text
is important. CHROUT turns interrupts on. Without `SEI`, the KERNAL takes ticks
from the player.

## Run and check

Run the commands in the starter folder. This command plays the one-chip version
in VICE:

```sh
uv run python scripts/c64.py run examples/multi-sid  # one SID, three voices
```

To play it on a C64 Ultimate, build the program. Then send it to the address of
your machine. The machine resets and starts the program.

```sh
uv run python scripts/c64.py build examples/multi-sid
curl --data-binary @build/examples/multi-sid/main/main.prg \
  -H 'Content-Type: application/octet-stream' \
  http://<address>/v1/runners:run_prg
```

You can also send the settings. They stay until you change them or the machine
starts again, because these commands do not save them to flash memory.

```sh
curl -X PUT 'http://<address>/v1/configs/SID%20Addressing/UltiSID%201%20Address?value=%24D400'
curl -X PUT 'http://<address>/v1/configs/SID%20Addressing/UltiSID%202%20Address?value=%24D480'
curl -X PUT 'http://<address>/v1/configs/SID%20Addressing/UltiSID%20Range%20Split?value=1%2F4%20%28A5%2CA6%29'
```

The screen shows the number of SIDs. After 13 seconds, all eight play.

```sh
uv run python scripts/c64.py check examples/multi-sid --audio
```

VICE has one SID in this starter. The `main` variant checks the count of one, the
registers and the time of each note. The `eight-in-ram` variant is only for the
check. It writes the registers of eight chips to RAM and compares them. The
`two-pages-in-ram` variant does the same with the maker's layout. Both fail when
one voice address is wrong.

The check does not prove eight SIDs. The
[SID music guide](../../guidance/techniques/sid-music.md#evidence) gives the
trial on a C64 Ultimate.

## Sources

- Commodore, *Commodore 64 Programmer's Reference Guide* (1982), resource
  `c64-prg`: PDF 297 for CHROUT, PDF 480 to 488 for the SID.
- Gideon Zweijtzer, *Setting up the MultiSID configuration on the Ultimate 64*,
  resource `ultimate-multi-sid`: the range split.
- Gideon Zweijtzer, `u64_config.cc`, resource `ultimate-u64-config`: the setting
  names, their defaults and the address bits.
- Gideon Zweijtzer, *Ultimate REST API calls*, resource `ultimate-rest-api`: the
  network commands.
