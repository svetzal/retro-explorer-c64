"""Play a piece while a drive still sends it.

The notes come from the model in ../expected.py. The drive must not change them.
Source: c64-prg PDF 396-397 (screen codes).
"""

import runpy
from pathlib import Path

MODEL = runpy.run_path(str(Path(__file__).parents[1] / "expected.py"))
PIECE = {"next": 1}
SENT = 3000  # bytes of each piece in the test drive
MENU = (
    (0, "  A DISK IN RAM"),
    (2, "  1  CHOPIN: NOCTURNE OP. 9 NO. 2"),
    (3, "  2  CHOPIN: NOCTURNE IN C SHARP MINOR"),
    (4, ""),
)
ASK = "  NO MUSIC. INSERT A DISK AND PRESS D."


def row(state, number):
    codes = state.ram[0xC000 + 40 * number : 0xC028 + 40 * number]
    return "".join(chr(code + 64) if 1 <= code <= 26 else chr(code) for code in codes).rstrip()


def verify_state(state, target, variant):
    ram, at = state.ram, state.symbols
    found = {name: ram[at[name]] for name in ("pieces", "playing", "opened", "complete", "waits")}
    if variant not in ("streamed", "slow", "next"):  # VICE has no disk in its drive
        assert row(state, 1) == ASK, f"the message is {row(state, 1)!r}"
        assert not (found["pieces"] or found["playing"] or found["opened"]), found
        return "the program asks for a disk"
    for number, text in MENU:
        assert row(state, number) == text, f"line {number} is {row(state, number)!r}"
    assert row(state, 1) == "", f"the message is {row(state, 1)!r}"
    result = MODEL["verify_state"](state, target, variant)
    buffer = at["buffer"] if "buffer" in at else at["BUFFER"]
    count = int.from_bytes(ram[at["filled"] : at["filled"] + 2], "little") - buffer
    score = MODEL["piece"](PIECE.get(variant, 0))[:SENT]
    assert ram[buffer : buffer + count] == score[:count], "the buffer differs from the file"
    assert found["complete"] == (count == SENT), f"{count} bytes, complete {found['complete']}"
    if variant == "slow":
        assert found["waits"] > 0 and count < SENT, f"{found['waits']} waits, {count} bytes"
    else:
        assert found["waits"] == 0, f"the music waited {found['waits']} times"
    return f"{result}; {count} bytes came and the music waited {found['waits']} times"
