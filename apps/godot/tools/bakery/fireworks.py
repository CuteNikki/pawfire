#!/usr/bin/env python3
"""tools/bakery/fireworks.py FOLDER: cuts the sounds of fireworks out of four recordings and puts them into own-sounds, finished.
Needs numpy, scipy and soundfile, and in FOLDER the recordings: see ORIGINALS, and recordings/README.md for whose they are.

They were made from as far away as a player is, but for the crackles, and keep their echo and their lows. What's cut away is only the wind and the
cars below the bursts, and the noise once an echo has gone."""
import subprocess
import sys
from pathlib import Path

import numpy as np
import soundfile
from scipy.ndimage import uniform_filter, uniform_filter1d
from scipy.signal import butter, istft, lfilter, sosfilt, sosfiltfilt, stft

OUT = Path(__file__).parent / 'own-sounds'
RATE = 48000
ORIGINALS = {
    'valley': 'https://archive.org/download/aporee_52767_62124/Fireworks821.mp3',
    'woods': 'https://archive.org/download/aporee_47469_53941/montage2.flac',
    'rockets': 'https://archive.org/download/SSE_Library_FIREWORKS/COMMERCIAL/FRWKComr_Many%20fireworks%20rockets%20whiz%20by_CS_USC.flac',
    'beach': 'https://archive.org/download/aporee_22604_26239/plagefeux2.WAV',
}
# Where each begins, in seconds, and how long it is
BURSTS = [(4.37, 1.40), (5.88, 1.45), (7.43, 1.65), (9.20, 1.9), (15.39, 1.9), (18.02, 1.9), (28.25, 2.0), (33.03, 1.9)]
BIG = [(175.29, 3.2), (185.15, 2.3), (63.11, 2.4), (47.98, 2.2), (32.10, 2.2)]
# Each a whole one, from its first cracks to its last ones: put together from several, they'd sound like a machine
CRACKLES = [(1.0, 2.05), (4.24, 2.05), (76.62, 2.15), (79.84, 1.62), (60.2, 1.15), (23.32, 1.15)]
# Nothing but the beach, for so many seconds, and what the air leaves of them from as far away as a player is
BEACH = (82.6, 1.2)
FAR = 3200
RISES = [(15.65, 2.1), (34.2, 1.9), (42.95, 2.1), (51.0, 1.7)]
RISE = 1.5
# The loudest 0.4 seconds, as in mastering.ts
LOUDNESS = -21
# How much of the noise of the place is left
LEFT = .06


def load(folder: Path, name: str) -> np.ndarray:
    out = subprocess.run(['ffmpeg', '-v', 'error', '-i', folder / ORIGINALS[name].rsplit('/', 1)[1].replace('%20', ' '), '-ac', '1', '-ar', str(RATE), '-f', 'f32le', '-'], capture_output=True, check=True)
    return np.frombuffer(out.stdout, np.float32).astype(float)


def loudness(x: np.ndarray) -> float:
    y = lfilter([1.53512485958697, -2.69169618940638, 1.19839281085285], [1, -1.69065929318241, 0.73248077421585], x)
    z = lfilter([1, -2, 1], [1, -1.99004745483398, 0.99007225036621], y)
    window = int(.4 * RATE)
    sums = np.concatenate([[0], np.cumsum(np.concatenate([z, np.zeros(window)]) ** 2)])
    # One ear for both
    return 10 * np.log10(2 * (sums[window:] - sums[:-window]).max() / window) - 0.691


def level(x: np.ndarray, seconds: float) -> np.ndarray:
    return np.sqrt(np.maximum(uniform_filter1d(x ** 2, int(seconds * RATE), mode='constant'), 0)) + 1e-9


def hush(x: np.ndarray, quiet: np.ndarray, size: int = 2048) -> np.ndarray:
    """Takes out what was there all along, pitch by pitch, as it is in `quiet`. Echoes stay."""
    step = size // 8
    parts, alone = (stft(one, RATE, nperseg=size, noverlap=size - step)[2] for one in (x, quiet))
    noise = np.mean(np.abs(alone[:, 4:(len(quiet) - size) // step]) ** 2, axis=1, keepdims=True)
    # Over some pitches and moments around, or it would sound like water
    heard = uniform_filter(np.abs(parts) ** 2, (3, 5))
    share = np.sqrt(np.clip(1 - 2.2 * noise / (heard + 1e-20), LEFT ** 2, 1))
    return istft(parts * uniform_filter(share, (3, 3)), RATE, nperseg=size, noverlap=size - step)[1][:len(x)]


def cut(x: np.ndarray, begins: float, lasts: float, lows: float, hushes: bool = True) -> np.ndarray:
    # Filtered with what was before it, so nothing rings at the cut
    before = int(.5 * RATE)
    first = int(begins * RATE)
    piece = sosfiltfilt(butter(2, lows, 'hp', fs=RATE, output='sos'), x[first - before:first + int(lasts * RATE) + before])
    out = (hush(piece, piece[:int(before * .85)]) if hushes else piece)[before - int(.004 * RATE):before + int(lasts * RATE)].copy()
    fade = int(min(.9, lasts * .5) * RATE)
    out[-fade:] *= np.linspace(1, 0, fade) ** 1.5
    out[:96] *= np.linspace(0, 1, 96)
    return out


def crackle(x: np.ndarray, begins: float, lasts: float) -> np.ndarray:
    lows = butter(2, 260, 'hp', fs=RATE, output='sos')
    piece, quiet = (sosfiltfilt(lows, x[int(a * RATE):int((a + b) * RATE)]) for a, b in ((begins, lasts), BEACH))
    # In shorter parts than echoes, or every crack would come with a breath before it
    out = hush(piece, quiet, 512)[:len(piece)]
    out = out if FAR is None else sosfilt(butter(1, FAR, fs=RATE, output='sos'), out)
    into, end = int(.03 * RATE), int(.25 * RATE)
    out[:into] *= np.linspace(0, 1, into)
    out[-end:] *= np.linspace(1, 0, end)
    return out


def finish(name: str, takes: list[np.ndarray], differ: float = .1) -> None:
    folder = OUT / name
    folder.mkdir(parents=True, exist_ok=True)
    loud = [loudness(one) for one in takes]
    usual = float(np.mean(loud))
    for i, one in enumerate(takes):
        one = one * 10 ** ((LOUDNESS - loud[i] + (loud[i] - usual) * differ) / 20)
        # Peaks give way, as in mastering.ts
        high = np.abs(one) > .75
        one[high] = np.sign(one[high]) * (.75 + .23 * np.tanh((np.abs(one[high]) - .75) / .23))
        wav = folder / f'{i}.wav'
        soundfile.write(wav, one, RATE)
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', wav, '-c:a', 'libvorbis', '-q:a', '2', '-map_metadata', '-1', '-fflags', '+bitexact', '-flags:a', '+bitexact', wav.with_suffix('.ogg')], check=True)
        wav.unlink()
        print(f'{name} {i}: {len(one) / RATE:.2f} s, {loudness(one):.1f} LUFS, peak {np.abs(one).max():.2f}, loudest at {np.abs(one).argmax() / RATE:.3f} s')


def main() -> None:
    folder = Path(sys.argv[1])
    valley, woods, rockets, beach = (load(folder, name) for name in ORIGINALS)
    finish('firework', [cut(valley, *one, 55) for one in BURSTS])
    finish('firework_big', [cut(woods, *one, 32) for one in BIG])
    finish('firework_crackle', [crackle(beach, *one) for one in CRACKLES])
    rises = []
    for begins, lasts in RISES:
        x = cut(rockets, begins, lasts, 90, hushes=False)
        # As loud all along, and then from close by to far away: quieter and duller
        x /= np.maximum(level(x, .25), level(x, .25).max() * .06)
        x = x[int(.12 * RATE):][:int(RISE * RATE)]
        t = np.arange(len(x)) / len(x)
        dull = sosfilt(butter(2, 1100, fs=RATE, output='sos'), x)
        x = (x * (1 - t) ** 1.5 * .55 + dull * (1 - t) ** .8) * np.clip(t / .07, 0, 1)
        rises.append(x)
    finish('firework_rises', rises)


if __name__ == '__main__':
    main()
