"""Share up to 24 SID voices between the notes of a recorded piano performance.

This model plays the same score as main.asm, one event at a time, in score time.
Sources: c64-prg PDF 480-485 (SID registers), resid-envelope (9 cycles for each level and the
rate periods), README.md (the piano settings for each octave and the score format).
"""

import math
from pathlib import Path

ROOT = Path(__file__).parent
PIECES = ("01-nocturne-op9-2", "09-nocturne-cs-minor", "02-bwv846", "10-debussy-neige")
CLOCKS = {"c64-ntsc": 1022700, "c64-pal": 985248}
MS = {"c64-ntsc": 1023, "c64-pal": 985}  # clocks in one ms of the player: 0.03% from true
CHIPS = {"eight-in-ram": 8, "bach-in-ram": 8, "next": 8}  # VICE has one SID in this starter
CHIPS |= {"streamed": 8, "slow": 8}  # the variants of disk/c64.toml
PIECE = {"bach-in-ram": 2, "next": 1}
STRIKES = 240  # [check] hit
LEAD, TICK = 60, 20  # ms
PERIODS = (9, 32, 63, 95, 149, 220, 267, 313, 392, 977, 1954, 3126, 3907, 11720, 19532, 31251)
# For each octave from A0: the first release rate, its ticks, the second rate, the gain.
OCTAVES = (
    (13, 60, 14, 1.0),
    (12, 30, 13, 1.0),
    (12, 50, 13, 1.0),
    (11, 40, 13, 0.85),
    (10, 40, 14, 0.9),
    (10, 40, 13, 0.7),
    (9, 25, 14, 0.45),
    (9, 20, 14, 0.3),
)
DAMPER = 9
UNDAMPED = 68  # the highest keys of a piano have no damper
MIDDLE_C = 39
# The address of each chip, so that the voices alternate between the two UltiSIDs.
SPLIT_A5 = (0x00, 0x80, 0x20, 0xA0, 0x40, 0xC0, 0x60, 0xE0)
SPLIT_A7 = (0x000, 0x020, 0x080, 0x0A0, 0x100, 0x120, 0x180, 0x1A0)


def level(key, velocity):
    return max(1, round(240 * OCTAVES[key // 12][3] * (velocity / 127) ** 1.5))


def slope(rate):
    """The fall of the loudness in one tick: 32 steps for each halving, times 256."""
    return round(8192 * TICK * 1000 / (PERIODS[rate] * 107))


def events(score):
    """(ms, kind, key, velocity) of each event."""
    now, at = 0, 0
    while True:
        byte = score[at]
        at += 1
        if byte < 0x58:
            yield now, "on", byte, score[at]
            at += 1
        elif byte < 0x80:
            now += byte - 0x57
        elif byte < 0xD8:
            yield now, "off", byte - 0x80, 0
        elif byte == 0xE0:
            now += score[at]
            at += 1
        elif byte == 0xE1:
            now += score[at] * 256 + score[at + 1]
            at += 2
        else:
            yield now, {0xF0: "down", 0xF1: "up", 0xFF: "end"}[byte], 0, 0
            if byte == 0xFF:
                return


class Voice:
    def __init__(self):
        self.key, self.held, self.reserved = None, False, False
        self.loud = self.slope = self.count = self.rate = 0
        self.note = (0, 0)  # the last key and velocity


class Piano:
    """Every note reserves a voice LEAD ms before its strike, and silences it."""

    def __init__(self, voices):
        self.voices = [Voice() for _ in range(voices)]
        self.queue, self.pedal = [], False
        self.sides = voices % 2 == 0
        self.drops, self.steals = 0, []
        self.struck = []  # (score ms, voice, key, velocity)

    def play(self, score, strikes=None):
        notes = list(events(score))
        timeline = [(ms + LEAD, 0, n, event) for n, (ms, *event) in enumerate(notes)]
        timeline += [(ms, 2, n, event) for n, (ms, *event) in enumerate(notes)]
        end = timeline[len(notes) - 1][0]
        timeline += [(ms, 1, 0, None) for ms in range(TICK, end, TICK)]
        for self.now, reader, _, event in sorted(timeline, key=lambda item: item[:3]):
            if reader == 1:
                self.tick()
            elif reader == 2:
                if event[0] == "on":
                    self.reserve(event[1])
            else:
                self.sound(*event)
                if len(self.struck) == strikes:
                    break
        return self

    def reserve(self, key):
        ready = [voice for voice in self.voices if not voice.reserved]

        def cost(voice):
            """A voice on the other side must be 6 dB quieter."""
            right = self.voices.index(voice) % 2 == 1
            other = self.sides and right != (key >= MIDDLE_C)
            return min(254, (voice.loud >> 8) + 32) if other else voice.loud >> 8

        if not ready:
            self.drops += 1
            self.queue.append(None)
            return
        voice = min(ready, key=cost)
        if voice.key is not None:
            self.steals.append(voice.loud >> 8)
        voice.key, voice.held, voice.reserved = None, False, True
        voice.loud = voice.count = voice.rate = 0
        self.queue.append(voice)

    def sound(self, kind, key, velocity):
        if kind == "on":
            if voice := self.queue.pop(0):
                self.strike(voice, key, velocity)
        elif kind == "off":
            for voice in self.voices:
                if voice.key == key:
                    voice.held = False
                    if not self.pedal and key < UNDAMPED:
                        self.damp(voice)
        else:
            self.pedal = kind == "down"
            for voice in self.voices:
                sustained = voice.key is not None and not voice.held
                if not self.pedal and sustained and voice.key < UNDAMPED:
                    self.damp(voice)

    def strike(self, voice, key, velocity):
        for other in self.voices:
            if other.key == key:
                self.damp(other)
        fast, ticks, _, _ = OCTAVES[key // 12]
        voice.key, voice.held, voice.reserved = key, True, False
        voice.note = key, velocity
        voice.loud = 256 * max(1, round(32 * math.log2(level(key, velocity))))
        voice.rate, voice.slope, voice.count = fast, slope(fast), ticks
        self.struck.append((self.now, self.voices.index(voice), key, velocity))

    def damp(self, voice):
        voice.key, voice.held, voice.count = None, False, 0
        voice.rate, voice.slope = DAMPER, slope(DAMPER)

    def tick(self):
        for voice in self.voices:
            if voice.loud < 256:
                continue
            if voice.count:
                voice.count -= 1
                if not voice.count:
                    voice.rate = OCTAVES[voice.key // 12][2]
                    voice.slope = slope(voice.rate)
            voice.loud -= voice.slope
            if voice.loud < 256:
                voice.loud, voice.key, voice.held = 0, None, False


def piece(number):
    return (ROOT / f"scores/{PIECES[number]}.score").read_bytes()


def dots(key):
    """The two dots of a key, 160 in a line, and whether it is black."""
    octave, step = divmod(key, 12)  # from A
    black = step in (1, 4, 6, 9, 11)
    whites = 7 * octave + (0, 0, 1, 2, 2, 3, 3, 4, 5, 5, 6, 6)[step]
    left = 2 + 3 * whites + 2 * black
    return (left, left + 1), black


def keyboard(states):
    """One line through the black keys and one below them: 0 dark, 1 white, 2 orange, 3 yellow.

    The state of a key is 0 up, 1 ringing or 2 down.
    """
    upper, lower = [0] * 160, [0] * 160
    for black in (False, True):  # a black key covers part of the white key after it
        for key, state in enumerate(states):
            place, is_black = dots(key)
            colour = (1, 3, 2)[state]
            if is_black == black:
                for dot in place:
                    upper[dot] = 0 if black and state == 0 else colour
                    if not black:
                        lower[dot] = colour
    return upper, lower


def pitch(key, target):
    value = 440 * 2 ** ((key - 48) / 12) * 2**24 / CLOCKS[target]
    return round(value if value < 65536 else value / 2)  # the top key sounds an octave low


def width(steps):
    return 1 if steps >= 210 else 8 - steps // 30


def verify_state(state, target, variant):
    chips = CHIPS.get(variant, 1)
    # In the next variant, key 2 replaces the hundredth strike.
    strikes = STRIKES - 99 if variant == "next" else STRIKES
    piano = Piano(3 * chips)
    if variant == "next":  # a silent voice keeps the pitch of the first piece
        for voice, old in zip(piano.voices, Piano(24).play(piece(0), 100).voices):
            voice.note = old.note
    piano.play(piece(PIECE.get(variant, 0)), strikes)
    at = state.symbols
    ram = state.ram
    count = len(piano.voices)
    assert ram[at["chips"]] == chips, f"{ram[at['chips']]} chips, not {chips}"
    for name, wanted in {
        "keys": [255 if voice.key is None else voice.key for voice in piano.voices],
        "held": [int(voice.held) for voice in piano.voices],
        "reserved": [int(voice.reserved) for voice in piano.voices],
        "loud": [voice.loud >> 8 for voice in piano.voices],
    }.items():
        found = list(ram[at[name] : at[name] + count])
        assert found == wanted, f"{name} {found}, not {wanted}"
    found = [int.from_bytes(ram[at[n] : at[n] + 2], "little") for n in ("steals", "drops")]
    assert found == [len(piano.steals), piano.drops], f"steals and drops {found}"
    sid = ram[0xA000:0xA200] if chips == 8 else state.io[0x400:0x500]
    bases = SPLIT_A7 if variant == "bach-in-ram" else SPLIT_A5
    for index, voice in enumerate(piano.voices):
        base = bases[index % chips] + 7 * (index // chips)
        key, velocity = voice.note
        steps = level(key, velocity) if velocity else 0
        wanted = pitch(key, target).to_bytes(2, "little") if velocity else bytes(2)
        wanted += bytes((0, width(steps) if velocity else 8, 0x40, 0, voice.rate))
        assert sid[base : base + 7] == wanted, (
            f"voice {index}: {sid[base : base + 7].hex()}, not {wanted.hex()}"
        )
    # What each key does, and the picture of what it did a moment ago.
    states = [0] * 88
    for voice in piano.voices:
        if voice.key is not None:
            states[voice.key] = 2 if voice.held else 1
    found = list(ram[at["want"] : at["want"] + 88])
    assert found == states, f"keys {found}, not {states}"
    shown = list(ram[at["shown"] : at["shown"] + 88])
    behind = sum(a != b for a, b in zip(shown, states))
    assert behind <= 4, f"{behind} keys of the picture are behind"
    for part, line in zip((128, 168), keyboard(shown)):
        for cell in range(40):
            a, b, c, d = line[4 * cell : 4 * cell + 4]
            byte, start = a << 6 | b << 4 | c << 2 | d, 0xC800 + 8 * (part + cell)
            found = ram[start : start + 8]
            assert found == bytes([byte] * 8), f"character {part + cell}: {found.hex()}"
    late = ram[at["late"]]
    assert late <= 5, f"a note was {late} ms late"
    return (
        f"{strikes} strikes on {count} voices: {len(piano.steals)} steals, {piano.drops} drops, "
        f"at most {late} ms late"
    )


def verify_sound(sound, target, variant):
    """Each strike must come at its time, last for its level and follow 40 ms of silence."""
    if CHIPS.get(variant, 1) == 8:
        return "no SID writes to compare: this variant writes to RAM"
    struck = Piano(3).play(piece(PIECE.get(variant, 0)), STRIKES).struck
    control, silenced, found = [0] * 3, [0] * 3, []
    for cycle, register, value in sound.writes:
        voice, part = divmod(register, 7)
        if voice > 2:
            continue
        if part == 4:
            if value & ~control[voice] & 1:
                found.append([cycle, None, voice, cycle - silenced[voice]])
            elif control[voice] & ~value & 1:
                found[-1][1] = cycle
            control[voice] = value
        elif part == 6 and value == 0:
            silenced[voice] = cycle
    assert len(found) == len(struck), f"{len(found)} strikes, not {len(struck)}"
    ms_clocks = MS[target]
    offsets, gaps = [], []
    for (opened, closed, voice, gap), (ms, wanted, key, velocity) in zip(found, struck):
        assert voice == wanted, f"a note at {ms} ms is on voice {voice}, not {wanted}"
        shortest = 9 * level(key, velocity)
        assert shortest - 5 <= closed - opened <= shortest * 1.12 + 55, (
            f"key {key} at {ms} ms: gate open for {closed - opened} cycles, not {shortest}"
        )
        offsets.append((opened - found[0][0]) / ms_clocks - ms + struck[0][0])
        gaps.append(gap / ms_clocks)
    assert -5 < min(offsets) and max(offsets) < 5, f"notes {min(offsets)}..{max(offsets)} ms off"
    assert min(gaps) > 40, f"a voice had {min(gaps):.1f} ms of silence"
    return (
        f"{len(found)} strikes from {min(offsets):.1f} to {max(offsets):.1f} ms of the score; "
        f"each voice had at least {min(gaps):.0f} ms to prepare"
    )
