#!/usr/bin/env python3
"""tools/bakery/leaves.py RECORDING: cuts steps on dry leaves out of a recording and puts them into own-sounds, finished. Needs numpy, scipy
and soundfile, and the recording: see ORIGINAL, and recordings/README.md for whose it is.

Each is a moment in which leaves are crushed in a hand, from one of its first cracks on, and is over as soon as a paw is."""
import subprocess
import sys

import numpy as np
from scipy.signal import butter, sosfilt, sosfiltfilt

from fireworks import RATE, finish

ORIGINAL = 'https://archive.org/download/Red_Library_Foley_Props_3/R22-38-Crush%20Leaves%20and%20Twigs.flac'
# Where each begins, in seconds
STEPS = [5.632, 6.137, 6.497, 9.607, 10.112, 12.847, 14.817, 15.097]
# How long one is, and how long until it's gone but for a bit, in seconds
LASTS = .3
FADES = .075
# Below this there's only the room, and what's sharp above this gets softer: leaves are on grass, below someone, in Hz
ROOM = 120
SHARP = 3400


def main() -> None:
    read = subprocess.run(['ffmpeg', '-v', 'error', '-i', sys.argv[1], '-ac', '1', '-ar', str(RATE), '-f', 'f32le', '-'], capture_output=True, check=True)
    x = np.frombuffer(read.stdout, np.float32).astype(float)
    x = sosfiltfilt(butter(2, ROOM, 'hp', fs=RATE, output='sos'), x)
    x = sosfilt(butter(1, SHARP, fs=RATE, output='sos'), x)
    takes = []
    for begins in STEPS:
        first, length = int(begins * RATE), int(LASTS * RATE)
        t = np.arange(length) / RATE
        # Pressed down quickly, and then only a few last leaves
        takes.append(x[first:first + length] * np.clip(t / .006, 0, 1) * np.where(t < .04, 1, np.exp(-(t - .04) / FADES)) * np.clip((LASTS - t) / .05, 0, 1))
    # One softer than the next, but only just
    finish('litter', takes, .2)


if __name__ == '__main__':
    main()
