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
    (1, 3, WHITE, "EXPRESSIVE PIANO"),
    (3, 3, YELLOW, "1  CHOPIN: NOCTURNE OP. 9 NO. 2"),
    (4, 3, CYAN, "2  CHOPIN: NOCTURNE IN C SHARP MINOR"),
    (5, 3, CYAN, "3  BACH: PRELUDE AND FUGUE IN C"),
    (6, 3, CYAN, "4  DEBUSSY: DES PAS SUR LA NEIGE"),
    (8, 3, CYAN, "SPACE  STOP"),
    (8, 25, CYAN, "SID CHIPS: 1"),
    (21, 5, CYAN, "KEY DOWN"),
    (21, 20, CYAN, "STILL RINGING"),
    (23, 3, CYAN, "PERFORMANCES: MAESTRO V3, GOOGLE"),
    (24, 3, CYAN, "CC BY-NC-SA 4.0"),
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
    frame[14 * 8 + 5 : 14 * 8 + 7] = RED  # the felt
    colours = np.array([BLACK, WHITE, ORANGE, YELLOW])
    upper, lower = MODEL["keyboard"](STATES)
    frame[15 * 8 : 18 * 8] = np.repeat(colours[upper], 2)
    frame[18 * 8 : 20 * 8] = np.repeat(colours[lower], 2)
    frame[21 * 8 : 22 * 8, 3 * 8 : 4 * 8] = ORANGE
    frame[21 * 8 : 22 * 8, 18 * 8 : 19 * 8] = YELLOW
    return frame


def expected_border():
    return BLACK
