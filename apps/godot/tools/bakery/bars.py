#!/usr/bin/env python3
"""tools/bakery/bars.py [NAME...]: makes the notes that Pawfire has none of and puts them into own-sounds, finished. Needs numpy, scipy
and soundfile.

All of them are the same small set of wooden bars, hit with something soft: low, short and without anything sharp."""
import sys

import numpy as np
from scipy.signal import butter, sosfilt

from fireworks import RATE, finish

C, E, G, LOW_G, LOW_A = 261.6, 329.6, 392.0, 196.0, 220.0
# What rings in a bar that's thinner in the middle, next to its note: how high, how loud and for how many seconds. The highest is only the knock.
RINGS = [(1, 1, .24), (3.93, .11, .06), (9.2, .025, .015)]
# How long the soft end of a mallet stays on the bar, in seconds, and how much is heard of the bar being pushed
PRESSES = .006
PUSH = .1
# Which bars are hit for each, how hard, and when in seconds
MELODIES = {
    # Food is golden, and comes off the fire as it should be
    'just_right': [(G, 1, 0)],
    # A game on a board is won, or over without that
    'won': [(LOW_G, .8, 0), (C, .8, .13), (E, .85, .26), (G, 1, .39), (C, .6, .39)],
    'over': [(E, .8, 0), (C, 1, .2)],
    # Someone who swims has to turn back
    'tired': [(LOW_A, .9, 0), (LOW_A, 1, .28)],
}
# How long the last one rings, in seconds
LASTS = 1.1


def bar(note: float, random: np.random.Generator) -> np.ndarray:
    t = np.arange(int(LASTS * RATE)) / RATE
    # Low bars ring for longer
    longer = (C / note) ** .5
    x = sum(loud * np.sin(2 * np.pi * note * high * t) * np.exp(-t / (lasts * longer)) for high, loud, lasts in RINGS)
    push = sosfilt(butter(2, note, fs=RATE, output='sos'), random.normal(size=len(t))) * np.exp(-t / .012)
    x = x + push / np.abs(push).max() * PUSH
    return x * (.5 - .5 * np.cos(np.pi * np.clip(t / PRESSES, 0, 1))) * np.clip((LASTS - t) / .2, 0, 1)


def main() -> None:
    for name in sys.argv[1:] or MELODIES:
        random = np.random.default_rng(7)
        x = np.zeros(int((LASTS + max(at for _, _, at in MELODIES[name])) * RATE))
        for note, hard, at in MELODIES[name]:
            one = bar(note, random) * hard
            first = int(at * RATE)
            x[first:first + len(one)] += one
        finish(name, [x])


if __name__ == '__main__':
    main()
