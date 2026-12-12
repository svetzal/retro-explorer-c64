"""Events each 20 ms while a drive sends bytes.

Sources: c64-prg PDF 311 (status bits) and 396-397 (screen codes). The message of the drive is
measured: the emulated 1541 of VICE 3.10 sends it after a reset.
"""

MESSAGE = b"73,CBM DOS V2.6 1541,00,00\r"
EVENTS = 100  # [check] hit


def verify_state(state, target, variant):
    ram, at = state.ram, state.symbols
    complete, late, place = (ram[at[name]] for name in ("complete", "late", "place"))
    assert place == EVENTS % 40, f"the mark is at {place} after {EVENTS} events"
    assert late <= 1, f"an event was {late} ms late"
    assert [n for n in range(40) if ram[0x0400 + 40 * 12 + n] == 0xA0] == [place]
    count = ram[0x03] + 256 * ram[0x04] - 0x4000
    if variant == "status":
        assert complete == 1, f"complete is {complete}"
        found = ram[0x4000 : 0x4000 + count]
        assert found == MESSAGE, f"the drive sent {found}"
        return f"{count} bytes from the drive, {EVENTS} events at most {late} ms late"
    assert (complete, count) == (2, 0), f"complete {complete}, {count} bytes without a disk"
    return f"the program found no disk, {EVENTS} events at most {late} ms late"
