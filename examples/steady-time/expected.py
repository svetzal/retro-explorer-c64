"""A beat each 250 ms while other work takes up to 8 ms.

Sources: c64-prg PDF 348-350 (linked timers). One ms is 1023 clocks on NTSC and 985 on PAL.
"""

MS = {"c64-ntsc": 1023, "c64-pal": 985}
HALF_BEAT = 125
STEPS = 24  # [check] hit
SLOWEST = 10  # ms: 8 units of work, and the lines where the VIC-II stops the CPU


def verify_sound(sound, target, variant):
    """Control register writes are the events. The first one is the zero of the score."""
    times = [cycle / MS[target] for cycle, register, _ in sound.writes if register == 4]
    assert len(times) >= STEPS, f"{len(times)} events, not {STEPS}"
    times = times[-STEPS:]
    late = [time - times[0] - n * HALF_BEAT for n, time in enumerate(times)]
    if variant == "one-flag":
        assert late[-1] > 1000, f"the comparison lost only {late[-1]:.0f} ms"
        return f"for comparison: the last event is {late[-1]:.0f} ms late after {STEPS} events"
    assert max(map(abs, late)) < SLOWEST, f"an event is {max(late, key=abs):.1f} ms from its time"
    return (
        f"{STEPS} events from {min(late):.1f} to {max(late):.1f} ms of their times, without drift"
    )
