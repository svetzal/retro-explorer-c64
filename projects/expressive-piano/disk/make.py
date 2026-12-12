"""Write the music disks: the player, a menu, the scores and the credits on each D64.

Each disk, and the short version, has a settings file for the C64 Ultimate with the same name.

Run from the starter folder: uv run python projects/expressive-piano/disk/make.py
"""

import subprocess
import sys
import tempfile
import tomllib
import unicodedata
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[1]
ROOT = PROJECT.parents[1]
OUTPUT = ROOT / "build/projects/expressive-piano/disks"
WIDTH = 34  # MENU_WIDTH in menu.inc
MOST = 10  # MOST in menu.inc
LONGEST = 86 * 256 - 1  # BUFFER_PAGES in drive.inc, and one byte for the end
LICENCE = """These performances come from the MAESTRO dataset v3.0.0
by Google LLC (Magenta). They use CC BY-NC-SA 4.0.
Not for commercial use. EXP-004 converted them to scores.
https://creativecommons.org/licenses/by-nc-sa/4.0/
https://magenta.tensorflow.org/datasets/maestro
"""


def screen_codes(text: str) -> bytes:
    """The codes of character set 1 (c64-prg, PDF 396), filled to one menu line."""
    if len(text) > WIDTH:
        raise ValueError(f"{text!r} has more than {WIDTH} characters")
    codes = []
    for letter in text.upper().ljust(WIDTH):
        if not " " <= letter <= "Z":
            raise ValueError(f"{text!r}: {letter!r} is not in the character set")
        codes.append(ord(letter) & 63)
    return bytes(codes)


def menu(disk: dict, pieces: dict) -> bytes:
    if not 1 <= len(disk["pieces"]) <= MOST:
        raise ValueError(f"{disk['title']!r} must have 1 to {MOST} pieces")
    titles = [disk["title"], *(pieces[name]["menu"] for name in disk["pieces"])]
    return b"".join(map(screen_codes, titles))


def credits_text(disk: dict, pieces: dict) -> bytes:
    """Text for a program that reads sequential files, such as a C64 text viewer."""
    lines = [disk["title"], "", *LICENCE.splitlines()]
    for number, name in enumerate(disk["pieces"], 1):
        lines += ["", f"{number}. {pieces[name]['title']}", pieces[name]["performance"]]
    plain = unicodedata.normalize("NFD", "\n".join(lines)).encode("ascii", "ignore")
    return plain.swapcase().replace(b"\n", b"\r")


def files(disk: dict, pieces: dict, program: bytes) -> list[tuple[str, bytes]]:
    """Each file name and its contents. LOAD"*" finds the first file. The player opens 00*."""
    result = [("piano", program), ("00 menu", menu(disk, pieces))]
    for number, name in enumerate(disk["pieces"], 1):
        score = (PROJECT / f"scores/{name}.score").read_bytes()
        if len(score) > LONGEST:
            raise ValueError(f"{name} has more than {LONGEST} bytes")
        title = pieces[name]["menu"].split(": ")[-1]
        safe = "".join(letter for letter in title if letter not in ',:*?/"')
        result.append((f"{number:02} {safe}"[:16].strip(), score))
    return [*result, ("credits,s", credits_text(disk, pieces))]


def write_disk(c1541: str, name: str, contents: list[tuple[str, bytes]]) -> Path:
    image = OUTPUT / f"{name}.d64"
    with tempfile.TemporaryDirectory() as folder:
        command = [c1541, "-format", f"piano {name},ep", "d64", str(image)]
        for index, (title, data) in enumerate(contents):
            source = Path(folder) / f"{index:02}"
            source.write_bytes(data)
            command += ["-write", str(source), title]
        result = subprocess.run(command, capture_output=True, text=True, check=False)
    if result.returncode:
        raise RuntimeError(f"c1541 failed:\n{result.stdout}{result.stderr}")
    return image


def build(folder: Path, program: str) -> bytes:
    """Assemble a project folder and return its program."""
    command = [sys.executable, "scripts/c64.py", "build", str(folder)]
    subprocess.run(command, cwd=ROOT, check=True, stdout=subprocess.DEVNULL)
    return (ROOT / "build/projects/expressive-piano" / program).read_bytes()


def main() -> None:
    sys.path.insert(0, str(ROOT / "scripts"))
    from native import tool_path

    c1541 = tool_path("c1541")
    if not c1541:
        raise SystemExit("c1541 is missing. Run scripts/doctor.py.")
    program = build(PROJECT / "disk", "disk/main/main.prg")
    short = build(PROJECT, "main/main.prg")
    settings = (PROJECT / "disk/piano.cfg").read_bytes()
    music = tomllib.loads((PROJECT / "disk/disks.toml").read_text())
    OUTPUT.mkdir(parents=True, exist_ok=True)
    (OUTPUT / "piano.prg").write_bytes(short)
    (OUTPUT / "piano.cfg").write_bytes(settings)
    print(OUTPUT / "piano.prg")
    for name, disk in music["disk"].items():
        (OUTPUT / f"{name}.cfg").write_bytes(settings)
        print(write_disk(c1541, name, files(disk, music["piece"], program)))


if __name__ == "__main__":
    main()
