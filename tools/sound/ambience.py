#!/usr/bin/env python3
"""Master the four Sound recordings in .build/sound/raw to gapless stereo loops.

Run with Python 3, numpy, scipy, pyloudnorm and soundfile >= 0.13 with Vorbis.
The recordings stay at their native sample rate. Check the decoded files, since
lossy encoding can shift integrated loudness and raise transient peaks.
"""

from io import BytesIO
from pathlib import Path

import numpy as np
import pyloudnorm as pyln
import soundfile as sf
from scipy.ndimage import maximum_filter1d, uniform_filter1d
from scipy.signal import butter, resample_poly, sosfiltfilt


ROOT = Path(__file__).resolve().parents[2]
RAW = ROOT / ".build/sound/raw"
OUT = ROOT / "assets/sound"
LUFS = -19.0

# Side gain and Vorbis compression. The surf and dock recordings have very
# wide, negatively correlated channels. Retain their detail on mono speakers.
RECORDINGS = {
    "harbor": (0.80, 0.77),
    "grove": (0.92, 0.71),
    "temple": (1.00, 0.68),
    "surf": (0.68, 0.70),
}


def loop(samples, rate, width):
    # Remove DC and subsonic rumble before the large gain on the quiet takes.
    highpass = butter(2, 30, btype="highpass", fs=rate, output="sos")
    samples = sosfiltfilt(highpass, samples, axis=0)
    center = samples.mean(axis=1, keepdims=True)
    samples = center + width * (samples - center)

    # The two-second equal-power blend lives inside the file. The wrap itself
    # joins consecutive original samples, preserving the stereo phase.
    n = 2 * rate
    angle = np.linspace(0, np.pi / 2, n)[:, None]
    blend = samples[-n:] * np.cos(angle) + samples[:n] * np.sin(angle)
    return np.concatenate((samples[n:-n], blend))


def limit(samples, rate, ceiling):
    # A shared gain envelope keeps transients centered. Its lookahead and
    # release wrap around the loop, so there is no compressor reset at zero.
    span = round(rate * 0.018)
    peak = maximum_filter1d(np.abs(samples).max(axis=1), 2 * span + 1, mode="wrap")
    threshold = 10 ** (ceiling / 20)
    gain = threshold / np.maximum(threshold, peak)
    for _ in range(2):
        gain = uniform_filter1d(gain, span, mode="wrap")
    return samples * gain[:, None]


def master(name, width, compression):
    samples, rate = sf.read(RAW / (name + ".wav"), always_2d=True)
    if samples.shape[1] != 2 or rate not in (44100, 48000) or len(samples) <= 4 * rate:
        raise ValueError(f"{name}: expected stereo 44.1/48 kHz audio longer than four seconds")
    bed = loop(samples, rate, width)
    meter = pyln.Meter(rate)
    gain = LUFS - meter.integrated_loudness(bed)
    ceiling = -3.0
    for _ in range(4):
        mix = limit(bed * 10 ** (gain / 20), rate, ceiling)
        ogg = BytesIO()
        sf.write(ogg, mix, rate, format="OGG", subtype="VORBIS", compression_level=compression)
        ogg.seek(0)
        decoded, output_rate = sf.read(ogg)
        if decoded.shape != bed.shape or output_rate != rate:
            raise ValueError(f"{name}: encoder changed sample count, channels or rate")
        loudness = meter.integrated_loudness(decoded)
        # Include the transition through the first sample in the 4x peak scan.
        oversampled = resample_poly(decoded, 4, 1, axis=0, padtype="wrap")
        peak = 20 * np.log10(np.abs(oversampled).max())
        if abs(loudness - LUFS) <= 0.15 and peak <= -2.2:
            payload = ogg.getvalue()
            seconds = len(decoded) / rate
            kbps = len(payload) * 8 / seconds / 1000
            print(f"{name}: {seconds:g}s, {kbps:.1f} kbps, {gain:+.2f} dB gain, "
                  f"{loudness:.2f} LUFS, {peak:.2f} dBTP")
            (OUT / (name + ".ogg")).write_bytes(payload)
            return
        gain += LUFS - loudness
        if peak > -2.2:
            ceiling -= peak + 2.55
    raise RuntimeError(f"{name}: failed loudness or true peak check")


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True, parents=True)
    for recording, settings in RECORDINGS.items():
        master(recording, *settings)
