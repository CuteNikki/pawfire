#!/usr/bin/env python3
"""tools/bakery/sear.py: cuts what's heard of food over a fire out of the water on hot stones that's already in own-sounds/hiss, and puts it
into own-sounds, finished. Needs numpy, scipy and soundfile.

Each is a single bit of fat or juice that fries for a moment. The game plays more and more of them as it gets brown."""
import subprocess

import numpy as np
from scipy.signal import butter, sosfilt, sosfiltfilt

from fireworks import OUT, RATE, finish

# Which piece of `hiss` each is from, and where it begins there, in seconds
GRAINS = [(0, .02), (0, .33), (1, .06), (1, .62), (2, .11), (2, .5), (3, .23), (3, .02), (4, .15), (4, .7), (5, .08), (5, .4)]
LASTS = .32
# How long until it's gone but for a bit, in seconds
FADES = .075
# Only what fries, without the thud of a drop, and round enough for how often it's heard, in Hz
LOWS = 350
HIGHS = 3200


def main() -> None:
    takes = []
    t = np.arange(int(LASTS * RATE)) / RATE
    for piece, begins in GRAINS:
        read = subprocess.run(['ffmpeg', '-v', 'error', '-i', OUT / 'hiss' / f'{piece}.ogg', '-ac', '1', '-ar', str(RATE), '-f', 'f32le', '-'], capture_output=True, check=True)
        x = np.frombuffer(read.stdout, np.float32).astype(float)
        x = sosfiltfilt(butter(2, LOWS, 'hp', fs=RATE, output='sos'), x)
        x = sosfilt(butter(1, HIGHS, fs=RATE, output='sos'), x)
        first = int(begins * RATE)
        takes.append(x[first:first + len(t)] * np.clip(t / .008, 0, 1) * np.where(t < .03, 1, np.exp(-(t - .03) / FADES)) * np.clip((LASTS - t) / .05, 0, 1))
    finish('sear', takes, .05)


if __name__ == '__main__':
    main()
