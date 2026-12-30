"""Master the four stereo recordings in .build/sound/raw for looping in Godot.

Run with Python 3, numpy, scipy, soundfile >= 0.13 and ffmpeg on PATH.
No generation or network access. Each loop begins just before a downbeat.
"""
import io
import json
from pathlib import Path
import subprocess

import numpy as np
import soundfile as sf
from scipy.ndimage import maximum_filter1d, uniform_filter1d

ROOT = Path(__file__).resolve().parents[2]
RAW = ROOT / ".build/sound/raw"
OUT = ROOT / "assets/sound"
RATE = 48_000
LOUDNESS = -17.5

# Period in stereo frames, blend start/end (seconds), Vorbis compression.
# The period lines up matching phrases. Small sample offsets align transients.
LOOPS = {
    "beacon": (4_396_361, .065, .400, .50),     # string bed between plucked calls
    "undertow": (2_674_288, .105, .420, .485),  # same stroke, 104 beats apart
    "oath": (2_880_000, .110, .665, .55),       # 72 beats under sustained strings
    "after": (3_255_392, .140, .680, .415),     # let the last pluck ring into the first
}


def loop(audio, period, start, end):
    """Overlap the tail onto the opening, keeping the attack from one side."""
    a, b = round(start * RATE), round(end * RATE)
    if period + b > len(audio):
        raise ValueError("The source is too short for the chosen loop")
    head = audio[a:b]
    tail = audio[period + a:period + b]
    # Closely aligned drum hits need a constant sum. Uncorrelated strings
    # need constant power. Interpolate according to the stereo correlation.
    rho = np.clip(np.sum(head * tail) / np.sqrt(np.sum(head**2) * np.sum(tail**2)), 0, 1)
    fade = np.sin(np.linspace(0, np.pi / 2, len(head), dtype=np.float32))[:, None] ** 2
    norm = np.sqrt(1 - 2 * (1 - rho) * fade * (1 - fade))
    blend = (tail * (1 - fade) + head * fade) / norm
    # Start in continuous recorded audio, not at the crossfade boundary.
    # Choose a quiet stereo crossing to minimize Vorbis edge error.
    lo, hi = period - int(.080 * RATE), period - int(.070 * RATE)
    crossing = audio[lo:hi]
    cost = crossing ** 2 + (8 * np.gradient(crossing, axis=0)) ** 2
    cut = lo + np.argmin(np.sum(cost, axis=1))
    return np.concatenate((audio[cut:period + a], blend, audio[b:cut]))


def measure(data, raw=False):
    """Read BS.1770 integrated loudness and oversampled true peak."""
    fmt = ["-f", "f32le", "-ar", str(RATE), "-ac", "2"] if raw else []
    command = ["ffmpeg", "-nostats", "-hide_banner", *fmt, "-i", "pipe:0",
               "-af", "loudnorm=print_format=json", "-f", "null", "-"]
    log = subprocess.run(command, input=data, capture_output=True, check=True).stderr
    values = json.loads(log[log.rindex(b"{"):log.rindex(b"}") + 1])
    return float(values["input_i"]), float(values["input_tp"])


def master(name, period, start, end, compression):
    source, rate = sf.read(RAW / f"{name}.wav", dtype="float32", always_2d=True)
    if rate != RATE or source.shape[1] != 2:
        raise ValueError(f"{name} needs its original 48 kHz stereo recording")
    audio = loop(source, period, start, end)
    level, _ = measure(audio.astype("<f4", copy=False).tobytes(), raw=True)
    audio *= 10 ** ((LOUDNESS - level) / 20)
    # Ride only the loudest pluck attacks, linking left and right. Leave
    # headroom for lossy encoding. Wrapping the envelope preserves the seam.
    peak = np.max(np.abs(audio), axis=1)
    ceiling = 10 ** (-2.8 / 20)
    if peak.max() > ceiling:
        envelope = maximum_filter1d(peak, int(.075 * RATE), mode="wrap")
        gain = ceiling / np.maximum(envelope, ceiling)
        audio *= uniform_filter1d(gain, int(.060 * RATE), mode="wrap")[:, None]

    encoded = io.BytesIO()
    with sf.SoundFile(encoded, "w", RATE, 2, format="OGG", subtype="VORBIS",
                      compression_level=compression) as stream:
        # Keep libsndfile's Vorbis input buffer bounded for long recordings.
        for offset in range(0, period, RATE):
            stream.write(audio[offset:offset + RATE])
    data = encoded.getvalue()
    encoded.seek(0)
    info = sf.info(encoded)
    level, peak = measure(data)
    kbps = len(data) * 8 * RATE / period / 1000
    print(f"{name}: {period / RATE:.3f} s, {kbps:.0f} kbps, {level:.2f} LUFS, {peak:.2f} dBTP")
    if (info.frames != period or info.samplerate != RATE or info.channels != 2
            or abs(level - LOUDNESS) > .2 or peak >= -2):
        raise ValueError(f"Check the encoded master of {name}")
    (OUT / f"{name}.ogg").write_bytes(data)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for title, settings in LOOPS.items():
        master(title, *settings)
