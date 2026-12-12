"""The rendered picture with a fixed state for each key.

Sources: c64-prg PDF 134-136 (multicolour characters), 396-397 (screen codes) and 402 (colours).
"""

import runpy
from pathlib import Path

import numpy as np

MODEL = runpy.run_path(str(Path(__file__).parents[1] / "expected.py"))
BLACK, WHITE, RED, CYAN, YELLOW, ORANGE = 0, 1, 2, 3, 7, 8
STATES = [(k * k // 5 + k) % 3 for k in range(88)]  # 0 up, 1 ringing, 2 down
TEXT = (
    (0, 2, WHITE, "EXPRESSIVE PIANO"),
    (2, 2, YELLOW, "1  CHOPIN: NOCTURNE OP. 9 NO. 2"),
    (3, 2, CYAN, "2  CHOPIN: NOCTURNE IN C SHARP MINOR"),
    (4, 2, CYAN, "3  BACH: PRELUDE AND FUGUE IN C"),
    (5, 2, CYAN, "4  DEBUSSY: DES PAS SUR LA NEIGE"),
    (12, 2, CYAN, "SPACE  STOP"),
    (12, 26, CYAN, "SID CHIPS: 1"),
    (23, 4, CYAN, "KEY DOWN"),
    (23, 19, CYAN, "STILL RINGING"),
    (24, 2, CYAN, "MAESTRO V3, GOOGLE. CC BY-NC-SA 4.0"),
)


def expected_frame(chargen):
    frame = np.zeros((200, 320), dtype=np.uint8)
    for row, column, colour, text in TEXT:
        for at, letter in enumerate(text, column):
            code = ord(letter) - 64 if letter.isalpha() else ord(letter)
            for line, byte in enumerate(chargen[8 * code : 8 * code + 8]):
                for x in range(8):
                    if byte << x & 128:
                        frame[8 * row + line, 8 * at + x] = colour
    frame[16 * 8 + 5 : 16 * 8 + 7] = RED  # the felt
    colours = np.array([BLACK, WHITE, ORANGE, YELLOW])
    upper, lower = MODEL["keyboard"](STATES)
    frame[17 * 8 : 20 * 8] = np.repeat(colours[upper], 2)
    frame[20 * 8 : 22 * 8] = np.repeat(colours[lower], 2)
    frame[23 * 8 : 24 * 8, 2 * 8 : 3 * 8] = ORANGE
    frame[23 * 8 : 24 * 8, 17 * 8 : 18 * 8] = YELLOW
    return frame


def expected_border():
    return BLACK
