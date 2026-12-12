"""Eight copies of the tune, one bar apart, as the registers of up to eight chips.

Sources: c64-prg PDF 480-487 (registers) and 481 (pitch). The clocks are from bauer-vic-ii.
"""

CLOCKS = {"c64-ntsc": 1022700, "c64-pal": 985248}
CHIPS = {"main": 1, "eight-in-ram": 8, "two-pages-in-ram": 8}  # VICE has one SID in this starter
TICKS = 1600  # [check] hit
BAR, GAP = 192, 6
VOICES = ((0, 0x40, 0x60), (12, 0x10, 0x40), (-12, 0x10, 0x60))  # semitones, wave, sustain
MIDI = {"G3": 55, "C4": 60, "D4": 62, "E4": 64, "F4": 65, "G4": 67, "A4": 69}
BARS = (
    (("C4", 48), ("D4", 48), ("E4", 48), ("C4", 48)),
    (("E4", 48), ("F4", 48), ("G4", 96)),
    (("G4", 24), ("A4", 24), ("G4", 24), ("F4", 24), ("E4", 48), ("C4", 48)),
    (("C4", 48), ("G3", 48), ("C4", 96)),
)
TUNE = [note for bar in BARS for _ in range(2) for note in bar]


def sounding(chip):
    """The note of the last tick and whether its gate is still open."""
    tick = (TICKS - 1 - chip * BAR) % (8 * BAR)
    for name, length in TUNE:
        if tick < length:
            return MIDI[name], tick < length - GAP
        tick -= length
    raise AssertionError("the tune is shorter than eight bars")


def chip_registers(chip, target):
    note, gate = sounding(chip)
    registers = bytearray(32)
    for voice, (semitones, wave, sustain) in enumerate(VOICES):
        hertz = 440 * 2 ** ((note + semitones - 69) / 12)
        pitch = round(hertz * 2**24 / CLOCKS[target])
        registers[voice * 7 : voice * 7 + 7] = pitch.to_bytes(2, "little") + bytes(
            (0, 8, wave | gate, 0x19 * gate, sustain * gate)
        )
    registers[24] = 15
    return bytes(registers)


def expected_screen(variant):
    lines = ["FRERE JACQUES", "", f"SID CHIPS: {CHIPS[variant]}"]
    text = "".join(line.ljust(40) for line in lines).ljust(1000)
    return bytes(ord(c) - 64 if c.isalpha() else ord(c) for c in text)


def verify_state(state, target, variant):
    if variant == "main":
        actual, expected = state.io[0x400:0x419], chip_registers(0, target)[:25]
    else:
        places = [32 * chip for chip in range(8)]
        if variant == "two-pages-in-ram":
            places = [0x000, 0x020, 0x080, 0x0A0, 0x100, 0x120, 0x180, 0x1A0]
        actual = b"".join(state.ram[0x4000 + place : 0x4019 + place] for place in places)
        expected = b"".join(chip_registers(chip, target)[:25] for chip in range(8))
    for at, (found, wanted) in enumerate(zip(actual, expected, strict=True)):
        place = f"chip {at // 25} register {at % 25}"
        assert found == wanted, f"{place} holds ${found:02X}, not ${wanted:02X}"
    return f"registers of {CHIPS[variant]} chip(s) match the score after 16 seconds"


def verify_sound(sound, target, variant):
    """Voice 1 of the first chip must open its gate on the beat. Late notes mean lost ticks."""
    if variant != "main":
        return "no SID writes to compare: this variant writes to RAM"
    expected, tick = [], 0
    while tick < TICKS:
        for _, length in TUNE:
            if tick < TICKS:
                expected.append(tick)
            tick += length
    control, gates = 0, []
    for cycle, register, value in sound.writes:
        if register == 4:
            if value & ~control & 1:
                gates.append(cycle)
            control = value
    assert len(gates) == len(expected), f"{len(gates)} notes, not {len(expected)}"
    period = round(CLOCKS[target] / 100)
    late = max(abs(gate - gates[0] - tick * period) for gate, tick in zip(gates, expected))
    assert late < 1000, f"a note is {late} cycles from its tick"
    return f"{len(gates)} notes start within {late} cycles of their ticks"
