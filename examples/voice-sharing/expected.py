"""Which voice plays each note, when it is silenced and when it is struck.

Sources: c64-prg PDF 480-485 (registers) and resid-envelope (rate periods).
"""

import math

TICKS = 480  # [check] hit
MS10 = {"c64-ntsc": 10227, "c64-pal": 9852}  # clocks in one tick
LEAD, STEP, BAR = 6, 12, 96
BASS, SOFT = 200, 50  # strike levels
FALL = round(8192 * 10_000 / (3907 * 107))  # release 12, times 256, in each tick


def score():
    """(tick, level) of each note: a loud low note and a soft one, then seven soft ones."""
    notes = []
    for bar in range(TICKS // BAR + 2):
        notes.append((bar * BAR, BASS))
        notes += [(bar * BAR + n * STEP, SOFT) for n in range(8)]
    return notes


def plan(variant):
    """The events up to the last tick: (tick, "silence" or "strike", voice, level)."""
    notes, events, queue = score(), [], []
    loud, reserved = [0.0] * 3, [False] * 3
    early, turn, struck = iter(notes), -1, 0
    coming = next(early)
    for tick in range(TICKS):
        loud = [value - FALL if value >= 256 else value % 256 for value in loud]
        while struck < len(notes) and notes[struck][0] + LEAD == tick:
            voice, level = queue.pop(0), notes[struck][1]
            struck += 1
            if voice is None:
                continue
            reserved[voice] = False
            loud[voice] = 256 * round(32 * math.log2(level))
            events.append((tick, "strike", voice, level))
        while coming[0] == tick:
            free = [voice for voice in range(3) if not reserved[voice]]
            if variant == "rotate":
                turn = (turn + 1) % 3
                voice = turn
            elif free:
                voice = max(free, key=lambda v: (-(int(loud[v]) >> 8), v))
            else:
                voice = None
            if voice is not None:
                reserved[voice], loud[voice] = True, 0
                events.append((tick, "silence", voice, 0))
            queue.append(voice)
            coming = next(early)
    return events


def verify_sound(sound, target, variant):
    expected = plan(variant)
    control, found = [0] * 3, []
    for cycle, register, value in sound.writes:
        voice, part = divmod(register, 7)
        if voice > 2 or part not in (4, 6):
            continue
        if part == 4:
            if value & 1:
                found.append((cycle, "strike", voice))
            control[voice] = value
        elif value == 0 and control[voice]:  # not the writes that clear the SID
            found.append((cycle, "silence", voice))
    kinds = [event[1:3] for event in expected]
    assert [event[1:] for event in found] == kinds, "a note is on the wrong voice"
    first = found[0][0]
    for (cycle, kind, voice), (tick, *_) in zip(found, expected, strict=True):
        late = cycle - first - tick * MS10[target]
        assert -600 < late < 6000, f"{kind} of voice {voice} in tick {tick} is {late} cycles late"
    # How long does each low note ring before another note takes its voice?
    rings = []
    for n, (tick, _, voice, level) in enumerate(expected):
        if level == BASS:
            ends = [e[0] for e in expected[n + 1 :] if e[1] == "silence" and e[2] == voice]
            rings += [ends[0] - tick] if ends else []
    if variant == "rotate":
        assert max(rings) < 40, f"low notes ring for {rings} ticks"
    else:
        assert min(rings) >= BAR - LEAD, f"low notes ring for {rings} ticks"
    return f"{len(found)} events as planned; low notes ring for {min(rings)} to {max(rings)} ticks"
