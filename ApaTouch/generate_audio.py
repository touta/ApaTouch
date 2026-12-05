#!/usr/bin/env python3
"""Generate ApaTouch's original v2/v3 synthetic sound (44.1 kHz, mono PCM).

Dependencies: numpy, scipy. No input audio, samples or trained models are used.
Usage: python3 generate_audio.py [output.wav]
"""

import argparse
from pathlib import Path

import numpy as np
from scipy import signal
from scipy.io import wavfile

SAMPLE_RATE = 44100
DURATION = 1.0
SEED = 42

# (Centre frequency in Hz, Gaussian standard deviation in Hz, gain).
FORMANTS = [(950, 220, 1), (1550, 280, .85),
            (2900, 380, .22), (3500, 350, .15)]

# Piecewise-linear control points: (seconds, frequency in Hz).
PITCH_A = [(0, 495), (.035, 501), (.105, 508), (.15, 515),
           (.19, 505), (1, 505)]
PITCH_PA = [(0, 472), (.26, 470), (.30, 466), (.38, 470),
            (.48, 460), (.58, 458), (.70, 466), (.85, 466), (1, 466)]

# Amplitude envelopes for the two vowels and the /p/ release burst.
AMP_A = [(0, 0), (.012, .38), (.04, 1), (.10, .83),
         (.14, .58), (.19, 0), (1, 0)]
AMP_PA = [(0, 0), (.245, 0), (.26, .58), (.29, 1), (.34, .85),
          (.43, .60), (.55, .38), (.68, .20), (.78, .09), (.88, 0), (1, 0)]
AMP_BURST = [(0, 0), (.225, 0), (.232, .22), (.24, .08), (.255, 0), (1, 0)]

# Feed-forward delay taps: (seconds, linear gain).
DELAY_TAPS = [(.034, .12), (.071, .09), (.115, .055), (.179, .026)]


def generate_audio():
    """Return a one-second int16 PCM waveform."""
    t = np.arange(int(SAMPLE_RATE * DURATION)) / SAMPLE_RATE
    rng = np.random.default_rng(SEED)

    def env(points):
        return np.interp(t, *zip(*points))

    def vowel(f, amp, formants):
        # Integrate instantaneous frequency to maintain phase continuity.
        phase = 2 * np.pi * np.cumsum(f) / SAMPLE_RATE
        out = np.zeros_like(t)
        # Add 22 harmonics, weighted by a Gaussian formant envelope and
        # a harmonic-dependent spectral tilt (a simplified voice model).
        for k in range(1, 23):
            hz = k * f
            w = sum(g * np.exp(-0.5 * ((hz-c)/b)**2)
                    for c, b, g in formants)
            out += np.sin(k*phase + 0.13*k) * w / k**0.65
        return out * amp

    f1 = env(PITCH_A)
    f2 = env(PITCH_PA)
    # Delayed-onset vibrato: 6 Hz modulation, at most +/-1.8 Hz.
    f2 += 1.8*np.sin(2*np.pi*6*t)*np.clip((t-.35)*5, 0, 1)
    v = vowel(f1, env(AMP_A), FORMANTS) + vowel(f2, env(AMP_PA), FORMANTS)

    # Approximate the voiceless bilabial plosive /p/ with filtered noise.
    noise = signal.sosfilt(
        signal.butter(2, [900, 6500], btype='bandpass',
                      fs=SAMPLE_RATE, output='sos'),
        rng.standard_normal(len(t)))
    v += noise * env(AMP_BURST)

    # Short reflections: mix delayed copies of the dry signal.
    dry = v.copy()
    for delay, gain in DELAY_TAPS:
        n = int(delay * SAMPLE_RATE)
        v[n:] += dry[:-n] * gain

    # Peak normalization and quantization, matching the original generator.
    v = v / max(abs(v)) * .8
    return (v * 32767).astype(np.int16)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output', nargs='?', type=Path,
                        default=Path('apa_synthetic.wav'))
    args = parser.parse_args()
    wavfile.write(args.output, SAMPLE_RATE, generate_audio())
    print(f'Wrote {args.output} ({SAMPLE_RATE} Hz, mono, 16-bit PCM)')


if __name__ == '__main__':
    main()
