"""The three-part round as register values, note times and sounding pitches.

Sources: c64-prg PDF 480-487 (registers) and 481 (pitch). The clocks are from bauer-vic-ii.
"""

import math

import numpy as np

CLOCKS = {"c64-ntsc": 1022700, "c64-pal": 985248}
CONTROL = {"main": 0x40, "triangle": 0x10, "sawtooth": 0x20}
TICKS = 1000  # [check] hit
BAR, GAP = 192, 6
MIDI = {"G3": 55, "C4": 60, "D4": 62, "E4": 64, "F4": 65, "G4": 67, "A4": 69}
BARS = (
    (("C4", 48), ("D4", 48), ("E4", 48), ("C4", 48)),
    (("E4", 48), ("F4", 48), ("G4", 96)),
    (("G4", 24), ("A4", 24), ("G4", 24), ("F4", 24), ("E4", 48), ("C4", 48)),
    (("C4", 48), ("G3", 48), ("C4", 96)),
)
TUNE = [note for bar in BARS for _ in range(2) for note in bar]


def hertz(name):
    return 440 * 2 ** ((MIDI[name] - 69) / 12)


def pitch(name, target):
    return round(hertz(name) * 2**24 / CLOCKS[target])


def notes(voice, ticks):
    """(first tick, release tick, name) for each note that starts within the ticks."""
    start = voice * BAR
    while True:
        for name, length in TUNE:
            if start >= ticks:
                return
            yield start, start + length - GAP, name
            start += length


def verify_state(state, target, variant):
    """The last value written to each SID register, as VICE 3.10 reports it."""
    expected = bytearray(25)
    for voice in range(3):
        _, release, name = list(notes(voice, TICKS))[-1]
        gate = TICKS - 1 < release
        value = pitch(name, target)
        expected[voice * 7 : voice * 7 + 7] = (
            value & 255, value >> 8, 0, 8, CONTROL[variant] | gate, 0x19 * gate, 0x60 * gate,
        )  # fmt: skip
    expected[24] = 15
    actual = state.io[0x400:0x419]
    assert actual == bytes(expected), f"SID {actual.hex()} but expected {expected.hex()}"
    return "25 SID registers match the score after 10 seconds"


def gates(writes, control):
    """Follow the writes and yield (cycle, voice, pitch value) when a gate opens or closes."""
    registers = [0] * 32
    for cycle, register, value in writes:
        before, registers[register] = registers[register], value
        if register in (4, 11, 18) and (before ^ value) & 1:
            base = register - 4
            assert value & 0xFE == control, f"control register is ${value:02X}"
            opened = value & 1
            yield cycle, base // 7, registers[base] + 256 * registers[base + 1] if opened else 0


def loudest(samples, rate):
    """The frequency of the strongest partial, refined between the bins of the spectrum."""
    window = samples * np.hanning(len(samples))
    level = np.log(np.abs(np.fft.rfft(window, 8 * len(samples))) + 1e-9)
    low = int(100 * 8 * len(samples) / rate)
    peak = low + int(np.argmax(level[low:]))
    left, middle, right = level[peak - 1 : peak + 2]
    peak += (left - right) / (2 * (left - 2 * middle + right))
    return peak * rate / (8 * len(samples))


def verify_sound(sound, target, variant):
    events = []
    for voice in range(3):
        for start, release, name in notes(voice, TICKS):
            events.append((start, voice, pitch(name, target)))
            if release < TICKS:
                events.append((release, voice, 0))
    events.sort()
    actual = sorted(gates(sound.writes, CONTROL[variant]))
    assert len(actual) == len(events), f"{len(actual)} gate changes, not {len(events)}"
    period = round(CLOCKS[target] / 100)
    origin = actual[0][0]
    by_tick = sorted((round((cycle - origin) / period), v, p) for cycle, v, p in actual)
    assert by_tick == events, "the gates do not follow the score"
    late = max(
        abs(cycle - origin - round((cycle - origin) / period) * period) for cycle, *_ in actual
    )
    assert late < 500, f"a gate is {late} cycles from its tick"

    # Voice 1 plays alone in the first bar, so the recording must hold its pitches.
    # VICE starts to record after its fast boot, so count back from the checkpoint.
    samples = sound.samples.astype(float)
    worst = 0.0
    for start, release, name in notes(0, BAR):
        first, last = (
            len(samples) - round((TICKS - 1 - tick) * sound.rate / 100)
            for tick in (start + 10, release)
        )
        part = samples[first:last] - samples[first:last].mean()
        assert part.std() > 100, f"{name} is silent"
        # The attack takes 8 ms, so 12 ms after the gate opens the note must be at full strength.
        gate = len(samples) - round((TICKS - 1 - start) * sound.rate / 100)
        early = samples[gate + sound.rate * 12 // 1000 : gate + sound.rate * 28 // 1000]
        assert early.std() > 0.7 * part.std(), f"{name} starts late"
        worst = max(worst, abs(1200 * math.log2(loudest(part, sound.rate) / hertz(name))))
    assert worst < 5, f"a note is {worst:.1f} cents out of tune"
    return f"{len(events)} gate changes within {late} cycles; first bar within {worst:.1f} cents"
