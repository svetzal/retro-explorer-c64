"""A scale that becomes louder, as strike lengths and as sounding levels.

Sources: c64-prg PDF 480-485 (registers, envelope) and resid-envelope (9 cycles for each level).
"""

import math

import numpy as np

CLOCKS = {"c64-ntsc": 1022700, "c64-pal": 985248}
TICKS = 450  # [check] hit
LENGTH = 50  # ticks for each note of the scale
SCALE = ((60, 16), (62, 32), (64, 48), (65, 64), (67, 80), (69, 96), (71, 112), (72, 127))
BAD_LINE = 43  # the VIC-II takes up to 43 cycles on every eighth line (bauer-vic-ii, line 850)
LINE = {"c64-ntsc": 65, "c64-pal": 63}


def level(velocity):
    return round(240 * (velocity / 127) ** 1.5)


def strikes(writes):
    """(cycle the gate opens, cycle it closes or None, voice) for each note."""
    control, opened, found = [0] * 3, {}, []
    for cycle, register, value in writes:
        if register not in (4, 11, 18):
            continue
        voice = register // 7
        if value & ~control[voice] & 1:
            opened[voice] = len(found)
            found.append([cycle, None, voice])
        elif control[voice] & ~value & 1:
            found[opened[voice]][1] = cycle
        control[voice] = value
    return found


def partial(samples, rate, hertz):
    """The level of one frequency in the samples."""
    window = samples * np.hanning(len(samples))
    turns = np.exp(-2j * math.pi * hertz * np.arange(len(samples)) / rate)
    return abs(np.dot(window, turns)) / window.size


def note_levels(sound):
    """For each note of the scale: its fundamental and its third to eighth partials."""
    samples = sound.samples.astype(float)
    result = []
    for n, (key, _) in enumerate(SCALE):
        start = len(samples) - round((TICKS - 1 - n * LENGTH) * sound.rate / 100)
        # From 5 to 45 ms after the strike, before the decay changes the level much.
        part = samples[start + round(0.005 * sound.rate) : start + round(0.045 * sound.rate)]
        hertz = 440 * 2 ** ((key - 69) / 12)
        partials = [partial(part, sound.rate, k * hertz) for k in range(1, 9)]
        result.append((partials[0], math.hypot(*partials[1:])))
    return result


def verify_sound(sound, target, variant):
    notes = strikes(sound.writes)
    assert len(notes) == 9, f"{len(notes)} notes, not 9"
    assert [voice for *_, voice in notes] == [n % 3 for n in range(9)], "wrong order of voices"
    heard = note_levels(sound)
    decibels = [20 * math.log10(fundamental / heard[-1][0]) for fundamental, _ in heard]
    print_levels = " ".join(f"{value:.0f}" for value in decibels)
    if variant == "sustain":
        assert max(map(abs, decibels)) < 6, f"levels {print_levels} dB"
        return f"the usual way: fundamentals at {print_levels} dB, all within 6 dB"

    for (opened, closed, _), (_, velocity) in zip(notes, SCALE, strict=False):
        shortest = 9 * level(velocity)
        bad_lines = shortest / (8 * LINE[target] - BAD_LINE) + 1
        length = closed - opened
        assert shortest - 5 <= length <= shortest + 12 + BAD_LINE * bad_lines, (
            f"velocity {velocity}: the gate is open for {length} cycles, not {shortest}"
        )
    if variant == "bright":
        ratio = [upper / fundamental for fundamental, upper in heard]
        assert ratio[-1] > 2 * ratio[0], "the loudest note is not brighter"
        return f"partials 2 to 8 grow from {ratio[0]:.1f} to {ratio[-1]:.1f} of the fundamental"
    for value, (_, velocity) in zip(decibels, SCALE, strict=True):
        wanted = 20 * math.log10(level(velocity) / level(127))
        assert abs(value - wanted) < 3, f"velocity {velocity}: {value:.1f} dB, not {wanted:.1f}"
    return f"fundamentals at {print_levels} dB follow the velocities within 3 dB"
