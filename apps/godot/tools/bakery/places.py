#!/usr/bin/env python3
"""tools/bakery/places.py FOLDER: makes the sounds of places that go on out of recordings and puts them into own-sounds, finished. Needs
numpy and scipy, and in FOLDER the recordings: see ORIGINALS, and recordings/README.md for whose they are."""
import subprocess
import sys
from pathlib import Path
from urllib.parse import unquote

import numpy as np
from scipy.signal import fftconvolve, firwin2, lfilter

OUT = Path(__file__).parent / 'own-sounds'
RATE = 48000
ORIGINALS = {
    'ear spring': 'https://archive.org/download/nps-yell-sounds-earspring/01-Ear-Spring.mp3',
    'spring': 'https://archive.org/download/aporee_59512_68326/ZombieSpringSource.flac',
}
# The rain that Pawfire has
RAIN = Path(__file__).parents[3] / 'pawfire/apps/game/src/sound/recordings/rain.ogg'
# All of what goes on, as in mastering.ts
LOUDNESS = -21
# How much more there is at both ends, where formats aren't exact, and how long the end goes over into the beginning, in seconds
PADDING = .1
OVERLAP = 1


def load(file: Path, begins: float, lasts: float) -> np.ndarray:
    out = subprocess.run(['ffmpeg', '-v', 'error', '-ss', str(begins), '-t', str(lasts), '-i', file, '-ac', '2', '-ar', str(RATE), '-f', 'f32le', '-'], capture_output=True, check=True)
    return np.frombuffer(out.stdout, np.float32).reshape(-1, 2).astype(float)


def loudness(x: np.ndarray) -> float:
    y = lfilter([1.53512485958697, -2.69169618940638, 1.19839281085285], [1, -1.69065929318241, 0.73248077421585], x, axis=0)
    z = lfilter([1, -2, 1], [1, -1.99004745483398, 0.99007225036621], y, axis=0)
    return 10 * np.log10((z ** 2).sum(1).mean()) - 0.691


def toned(x: np.ndarray, *tones: tuple[float, float]) -> np.ndarray:
    """Louder or quieter by so many decibels at each of these pitches, and in between for those between them."""
    pitches, by = zip(*tones)
    at = np.linspace(0, RATE / 2, 2049)
    gain = 10 ** (np.interp(np.log2(np.maximum(at, 1)), np.log2(pitches), by) / 20)
    tones_only = firwin2(4097, at, gain, fs=RATE)
    return np.stack([fftconvolve(ear, tones_only, 'same') for ear in x.T], 1)


def around(x: np.ndarray) -> np.ndarray:
    """What's at its end becomes what's at its beginning."""
    n = OVERLAP * RATE
    share = np.linspace(0, 1, n)[:, None]
    return np.concatenate([x[:n] * np.sqrt(share) + x[-n:] * np.sqrt(1 - share), x[n:-n]])


def finish(name: str, x: np.ndarray) -> None:
    folder = OUT / name
    folder.mkdir(parents=True, exist_ok=True)
    x = x * 10 ** ((LOUDNESS - loudness(x)) / 20)
    # Peaks give way, as in mastering.ts
    high = np.abs(x) > .75
    x[high] = np.sign(x[high]) * (.75 + .23 * np.tanh((np.abs(x[high]) - .75) / .23))
    more = int(PADDING * RATE)
    x = np.concatenate([x[-more:], x, x[:more]])
    encode = ['-c:a', 'libvorbis', '-q:a', '2', '-map_metadata', '-1', '-fflags', '+bitexact', '-flags:a', '+bitexact', folder / '0.ogg']
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(RATE), '-ac', '2', '-i', '-', *encode], input=x.astype('<f4').tobytes(), check=True)
    print(f'{name}: {len(x) / RATE:.2f} s, {loudness(x):.1f} LUFS, peak {np.abs(x).max():.2f}')


def main() -> None:
    files = {name: Path(sys.argv[1]) / unquote(url.rsplit('/', 1)[1]) for name, url in ORIGINALS.items()}
    # Water that bubbles up in a real hot spring, without the wind far below it, and a spring that trickles out of a hill
    bubbles = toned(load(files['ear spring'], .8, 14.4), (20, -24), (60, -12), (130, -3), (250, 0), (3000, 0), (6000, -5), (16000, -10))
    trickles = toned(load(files['spring'], 30, 14.4), (20, -30), (150, -12), (400, 0), (2500, 0), (5000, -5), (16000, -10))
    trickles *= 10 ** ((loudness(bubbles) - 6 - loudness(trickles)) / 20)
    finish('hot_spring', around(bubbles + trickles[:len(bubbles)]))
    # The rain as someone hears it who has cloth all around them: that takes away the more, the higher it is
    finish('rain_in_tent', around(toned(load(RAIN, .5, 15), (20, 0), (350, 0), (700, -5), (1400, -12), (2800, -20), (5600, -30), (16000, -45))))


if __name__ == '__main__':
    main()
