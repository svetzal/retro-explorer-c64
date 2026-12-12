# Use a C64 Ultimate over the network

Load this file before you send a program, a disk, a setting or a key to a C64
Ultimate. The machine has a REST API: you send it commands with HTTP requests.

The starter has no tool for this machine. `scripts/c64.py` uses VICE only. The
commands here use `curl`. VICE stays the place for repeatable checks, and the
real machine shows what VICE cannot show.

## Find the full list of calls

The machine describes its own API. Read that description first, because it
agrees with the installed firmware:

- `http://<address>/api.html` shows each call in a web browser.
- `http://<address>/openapi.yaml` is the same description as one text file.

Firmware 1.2.1 has these pages. An older firmware can be without them. Then read
the published sources:

```sh
uv run python scripts/setup.py --resource ultimate-openapi
```

| Resource | Contents |
| --- | --- |
| `ultimate-openapi` | Each call, its arguments, its answers and its effects. |
| `ultimate-rest-api` | The older manual page, with examples. |
| `ultimate-data-streams` | The packets of the video, audio and debug streams. |

The published description can be newer than the machine. If the two are
different, obey the copy on the machine.

## Prepare the machine

The network services are off until the owner turns them on. The owner must do
this at the machine:

1. Open the menu of the C64 Ultimate.
2. Open "Network Services & Timezone".
3. Set "Web Remote Control Service" to on. This service is the REST API.
4. Set the FTP service to on if you want to copy files to the machine.
5. Save the settings.

An update from firmware 1.1.0 to 1.2.1 put all settings back to the defaults. It
turned these services off again.

The owner can set a network password. Each request must then have an `X-Password`
header, or the machine answers 403. Do not write the password in a file that Git
tracks. Do not ask the owner to put it in the chat.

Never write the address of a machine in a tracked file. Write `<address>`.

## Obey these rules on a real machine

A person can be at the machine, and another program can use it at the same
time. The API does not lock the machine. Two clients can spoil each other's work.

1. Read the screen before each session. Send the first command only if the
   screen shows the BASIC prompt or your own program.
2. Read the screen and `machine:input` again after two seconds. If something
   changed, somebody uses the machine. Stop, and ask the owner.
3. Ask the owner before you change a setting. Read the old value first, and put
   it back when you finish.
4. Ask the owner each time before you use a call from this table.

| Call | Effect |
| --- | --- |
| `configs:save_to_flash` | The changed settings stay after the power goes off. |
| `configs:reset_to_default` | All settings go back to the factory values. |
| `configs:load_from_flash` | Settings that are not saved are lost. |
| `machine:poweroff` | The machine goes off. Only a person can turn it on again. |
| `files/<path>:create_d64` and the other `create` calls | A file with the same name is overwritten. |

At the end, release the keys, remove your disks and delete your files from the
machine. Then reset it.

## Send the requests

The base address is `http://<address>/v1/`. These rules apply to each call:

- `GET` reads. `PUT` uses the arguments in the address. `POST` sends data.
- Addresses and bytes of memory are hexadecimal, without `$`. A length is decimal.
- Names of settings contain spaces. Write a space as `%20` and `$` as `%24`.
- Put the address in quotation marks, because the shell reads `?` and `&`.
- The answer is JSON with an `errors` list. An empty list means success.
- Memory and the menu screen come back as bytes, not as JSON.

### Run a program

```sh
uv run python scripts/c64.py build <project-folder>
curl --data-binary @build/<folder>/<variant>/main.prg \
  -H 'Content-Type: application/octet-stream' \
  http://<address>/v1/runners:run_prg
```

The machine resets, loads the program and starts it. An answer without errors
does not prove that the program works. Read its memory to prove that.

| Call | Effect |
| --- | --- |
| `GET info` | The product, the firmware version and the core version. |
| `POST runners:run_prg` | Load and start a program. |
| `PUT runners:run_prg?file=<path>` | The same, for a file on the machine. |
| `POST runners:load_prg` | Load a program, but do not start it. |
| `POST runners:run_crt` | Start a cartridge image. |
| `POST runners:sidplay?songnr=<n>` | Play a SID file. |
| `PUT machine:reset` | Reset the C64. |
| `PUT machine:reboot` | Reset the C64 and start the cartridge again. |

On firmware 1.2.1, a file that runs by its path can have a settings file. The
machine applies `name.cfg` from the same folder before it runs `name.prg`. A
program that you send with `POST` has no settings file. The
[SID music guide](../techniques/sid-music.md#set-up-eight-sids-on-a-c64-ultimate)
shows an example.

### Read and write memory

```sh
curl -s 'http://<address>/v1/machine:readmem?address=0400&length=1000' | xxd
curl -X PUT 'http://<address>/v1/machine:writemem?address=D020&data=02'
```

Get the address of a variable from the label file that the build writes. Then
compare the bytes with the expected bytes.

- `readmem` reads 1 to 65536 bytes. Without a length, it reads 256.
- `PUT machine:writemem` writes a maximum of 128 bytes.
- `POST machine:writemem?address=<hex>` writes a maximum of 65536 bytes. Send
  them as the body, with the `Content-Type` header from the example above.
- A read or a write past `$FFFF` fails with the answer 400.
- The program can change the memory during a long read. Send
  `PUT machine:pause` first. Send `PUT machine:resume` after the read. Without
  it, the machine stays stopped.
- The current memory banks apply. With the KERNAL in view, a read of `$E000`
  gives the ROM and not the RAM below it.
- Each read stops the CPU for a short time. Do not read memory while the C64
  uses the disk. A load then stopped after 753 of 25400 bytes and gave no error.
  Let the program set a flag when it finishes, and wait before you read it.
- A read of some I/O registers has an effect, such as the interrupt flags of a
  CIA. Do not read the I/O area while your program uses it.

The API cannot read the CPU registers, and it cannot stop at a label. To measure
a program, let it store its result in memory.

### Press keys and move a joystick

These calls need firmware 1.2.0 or later. Firmware 1.1.0 answers 404.

```sh
curl -H 'Content-Type: application/json' \
  -d '{"events":[{"kind":"keyboard","inputs":["d"],"transition":"tap"}]}' \
  http://<address>/v1/machine:input
```

The keys go into the keyboard matrix. Thus a program that reads the CIA sees
them. The check tool cannot do this in VICE.

- `kind` is `keyboard`, `joystick`, `mouse` or `release_all`. A joystick event
  also has a `port`, 1 or 2.
- `transition` is `press`, `release` or `tap`.
- A request can have 1 to 64 events. If one event is wrong, the machine ignores
  the full request.
- Some names are `a`, `1`, `space`, `return`, `left_shift`, `run_stop` and
  `cursor_up_down`. The joystick names are `up`, `down`, `left`, `right` and `fire`.
- A pressed key stays down until you release it. Send `release_all` at the end.
  It releases the keys of all API clients, so first make sure that you are alone.
- `GET machine:input` shows the keys that the API and the menu hold.
- If the menu is open, it gets the keys, and the program does not.
  `GET machine:menu_screen` answers 404 when the menu is closed.

### Use a disk

```sh
curl --data-binary @<disk>.d64 -H 'Content-Type: application/octet-stream' \
  'http://<address>/v1/drives/a:mount?type=d64&mode=readonly'
curl -X PUT http://<address>/v1/drives/a:remove
```

`GET drives` shows each drive, its number and its disk. Look there first, because
a mount replaces the disk of the owner. Use `mode=readonly` unless the program
writes to the disk. A mount does not apply a settings file.

To put a file on the machine, use FTP. The folder `/Temp` is for temporary files:

```sh
curl -T <file> ftp://<address>/Temp/
```

### Read and change settings

```sh
curl 'http://<address>/v1/configs/SID%20Addressing'
curl -X PUT 'http://<address>/v1/configs/SID%20Addressing/UltiSID%202%20Address?value=%24D480'
```

`GET configs` gives the categories. `GET configs/<category>/<item>` gives the
current value, the default and the permitted values. A change applies
immediately and stays after a reset. The description says that a reboot of the
device removes it, unless you save it to flash.

A project must not depend on the settings of one machine. Supply a `.cfg` file
with the program, or make the program find its hardware.

### Install a different KERNAL or drive ROM

The owner must supply the ROM files. JiffyDOS is a commercial product. Never put
its files in Git. For the fast protocol, the C64 and the drive must both have
JiffyDOS.

1. Use a KERNAL file of 8192 bytes, and a 1541 ROM file of 16384 bytes. Do not use
   the `.prg` version of a KERNAL. For JiffyDOS, use the 1541-II image.
2. Copy the files to the folder `/Flash/roms/` with FTP. The firmware looks for
   ROMs only in that folder.
3. Ask the owner. Then set the file names in these settings:

   ```sh
   curl -X PUT 'http://<address>/v1/configs/C64%20and%20Cartridge%20Settings/Kernal%20ROM?value=<file>'
   curl -X PUT 'http://<address>/v1/configs/Drive%20A%20Settings/ROM%20for%201541%20mode?value=<file>'
   ```

4. Send `PUT machine:reboot`. The machine loads the KERNAL at a reboot.
5. Read 8192 bytes from `E000` and compare them with the file. `GET drives` shows
   the ROM of the drive.
6. If the owner agrees, save the two categories with
   `PUT configs/<category>:save_to_flash`.

To go back, set `Kernal ROM` to an empty value and the drive ROM to `1541.rom`.
Then reboot. If the KERNAL file is absent or has the wrong size, the firmware uses
its own KERNAL (`c64.cc`, `init_system_roms`).

The projects and examples use the Commodore KERNAL. Do not test them with
JiffyDOS unless their contract names it.

### Get the picture and the sound

`PUT streams/video:start?ip=<computer>` sends the picture to UDP port 11000 of
your computer. `PUT streams/audio:start?ip=<computer>` sends the sound to port
11001. Stop them with `streams/video:stop` and `streams/audio:stop`.

The sources say that a video packet has four lines of 384 pixels, as colour
codes. An audio packet has 192 stereo samples of 16 bits, at about 48 kHz. They
also say that the streams use only the wired network port. The starter has no
receiver. The owner uses the streams with a separate program, `r64u`. Its
changelog gives this advice:

- If the machine cannot find your computer from its wired port, turn off the
  Wi-Fi of the machine.
- If the stream starts but no packets arrive, look for a firewall.
- On Wi-Fi, packets can arrive unevenly. Keep some sound in reserve before you
  play it.

## Know what is tested

Claude measured one C64 Ultimate in NTSC mode on 2026-12-12. It reports firmware
1.2.1 and core 1.50. No check in this repository repeats these results. To repeat
one, send the call from this guide and compare the answer.

| Subject | Result |
| --- | --- |
| `run_prg`, by body and by path | Works. The settings file applies only by path. |
| `readmem` | 65536 bytes in 0.3 s. 17 bytes from `$FFF0` give 400. |
| `writemem` | `PUT` accepts 128 bytes and refuses 129. `POST` wrote 4096 bytes, and a read gave them back. |
| Memory below the KERNAL | A read of `$E000` gave the same ROM bytes after a write there. |
| `pause` and `resume` | The KERNAL clock stopped for the pause. It counted 63 ticks in the next second. |
| Keys | A program that scans the matrix got D, Space and digits. A wrong name gave 400. |
| Disks | Mount by body and by path, and remove, work on drive A. |
| Settings | A change applied immediately and stayed after a reset. Two categories were saved to flash and read back. We did not turn the power off. |
| JiffyDOS 6.01 and the 1541-II ROM | Both were active after a reboot, before the settings were saved. A load of 25400 bytes took 11.5 s. With the Commodore ROMs it took 64.7 s. All bytes were correct. A CIA clock in the C64 measured the time. |
| `load_prg` | The machine loaded a program and showed `READY.` We did not examine the program. |

The owner reports that the joystick calls, the video stream and the audio stream
work on the same machine. Claude did not measure them.

Some subjects come from the description only. They are the mouse, cartridges,
and SID and MOD files. They are also the password and `configs:reset_to_default`. Test a call before a project depends on it.

## Report a result

Name the machine, its firmware version and its core version. Get them from
`GET info`, but do not copy the network addresses or the unique number from the
answer. A result from a C64 Ultimate does not establish the behaviour of a
Commodore 64. Keep it separate from a VICE result, as
[kinds of evidence](../README.md#kinds-of-evidence) describes.

## Sources

- *Ultimate 64 REST API*, the OpenAPI description on the machine,
  `http://<address>/openapi.yaml`, firmware 1.2.1, read on 2026-12-12. The
  published copy is in Gideon Zweijtzer, `1541ultimate`, resource
  `ultimate-openapi`. It supplies the limits, the event names and the effects.
- Gideon Zweijtzer, *Data Streams*, resource `ultimate-data-streams`: the packets.
- Gideon Zweijtzer, `1541ultimate`, `software/io/c64/c64.cc` and
  `software/drive/c1541.cc`, <https://github.com/GideonZ/1541ultimate>, read on
  2026-12-12: the folder and the size of the ROM files.
- Commodore, *Commodore 64 Ultimate firmware changelog*, 7 November 2026,
  <https://downloads.commodore-international.com/documentation/changelog-1.2.1.txt>,
  read on 2026-12-12: the settings files and the input calls of firmware 1.2.0.
