"""Master the second OpenAI Sound sessions. Original takes stay in .build/sound/raw.
The first sessions aren't needed. A handful of edits use the published mono cues.
"""
import numpy as np
import soundfile as sf
from scipy.signal import resample_poly
import pyloudnorm as pyln
from ambience import RAW, OUT, loop, limit
from foley import DEST, RATE, reel, layer, write


def existing(name, seconds):
    audio, rate = sf.read(DEST / (name + ".wav"))
    assert rate == RATE and audio.ndim == 1
    result = audio[:int(seconds * rate)].copy()
    result[-1200:] *= np.linspace(1, 0, 1200)
    return result / np.max(np.abs(result))


def spatial():
    guard, pull, wakes, siren, forge, sea, sky, work, goods, gasp, horn = map(
        reel, "guard pull wakes siren forge harbors sky work goods flinch rupture".split())
    write("parry_attempt", guard(.135, .56))
    write("parry", layer((guard(2.065, 4.70, .32), 0, 0), (existing("bronze_2", .46), 3, -8),
                         (guard(5.19, 6.75, .21, 1.23), 59, -11)))
    # A short reverse swell cuts straight to the tiny high tick.
    write("perfect", layer((existing("arc2", .31)[::-1], 0, -1),
                           (guard(5.20, 6.75, .29, 1.25), 158, -3)))
    write("riposte", layer((guard(8.13, 9.36, .15), 0, 0), (pull(14.89, 16.16, .25), 12, -4)))
    write("lock_on", guard(11.14, 11.58))
    write("lock_off", guard(13.165, 13.64, .13, 1.52))
    write("guardian_wave", layer((pull(0, 1.20, .16), 0, 0),
                                (wakes(.3, 1.54, .23)[::-1], 24, -4)))
    write("guardian_backhand", pull(3.015, 3.62, .12))
    write("wraith_backhand", existing("inhale", .55))
    for i, start in enumerate([4.996, 7.996]):
        write(f"guardian_step_{i}", pull(start, start+1.34, .26, speed=1+i*.09))
    write("lancer_windup", layer((pull(14.35, 15.27, .16), 0, 0),
                                (pull(3, 3.62, .12, 1.08), 0, -3)))
    write("lancer_strike", layer((pull(13.84, 14.47, .15), 0, 0),
                                (existing("arc1", .36), 3, -3)))
    write("cantor_windup", siren(7, 8.75, .19, 1.57))
    write("cantor_strike", layer((siren(10.085, 11.65, .22, .90), 0, -8),
                                (wakes(10.4, 11.55, .17, 1.21), 0, 0)))
    write("bolt_break", layer((wakes(10.46, 11.86, .21), 0, 0), (forge(11.06, 12.29, .18, 1.53), 8, -2)))
    write("bolt_reflect", wakes(15.72, 17.66, .19, 1.6))
    write("snap", forge(7.635, 8.97, .20))
    write("tighten", forge(.45, 2.15, .07))
    write("release", layer((forge(5.45, 6.69, .17), 0, -4), (forge(7.655, 9.13, .2), 5, 0),
                           (existing("pearl", 2.6), 124, -9)))
    write("sever", layer((forge(10.06, 10.84), 0, 0), (guard(8.186, 9.49, .32, .78), 8, -4)))
    write("dissolve_thessa", layer((forge(11.21, 14.86, .42, 1.24), 16, 0),
                                  (existing("veil", 2.45), 0, -6)))
    write("flood", sea(.14, 7.26, .75))
    write("reef", sea(9.05, 16.88, .6, 1.27))
    write("phase", horn(0, 3.67, .42))
    write("thunder_0", sky(.49, 5.88, .56))
    write("thunder_1", sky(6.98, 12.97, .46))
    write("hull", sky(14.455, 16.61, .2))
    write("sweep", work(.16, .95, .12, .87))
    write("mend", work(4.31, 5.52, .18))
    write("haul", work(6.23, 8.01, .22))
    write("basket", work(9.1, 10.21, .17))
    for i, time in enumerate([12.3,12.575,12.823]):
        write("mallet_" + str(i), work(time, time+.226, .05, .91))
    write("staff", work(16.19, 16.82, .12))
    write("jar", layer((goods(.125, 1.12, .13), 0, -7), (sea(4.68, 5.31, .11), 4, 0)))
    write("crate", goods(6.355, 7.15, .1))
    write("lantern", goods(9.37, 9.96, .11))
    for i, time in enumerate([.017, 2.0]):
        write("gasp_" + str(i), gasp(time, time+.81, .14))


def cyclic(name, audio, rate, loudness, quality=.72):
    # Preserve polarity across the wrap, then check level on the decoded loop.
    meter = pyln.Meter(rate)
    mixed = audio * 10**((loudness - meter.integrated_loudness(audio))/20)
    mixed = limit(mixed, rate, -3.5)
    filename = OUT / (name + ".ogg")
    sf.write(filename, mixed, rate, subtype="VORBIS", compression_level=quality)
    check, sr = sf.read(filename, always_2d=True)
    assert check.shape == audio.shape and sr == rate
    peak = np.max(np.abs(resample_poly(check, 4, 1, axis=0, padtype='wrap')))
    assert peak < .93
    print(name, round(len(check)/rate, 2), round(meter.integrated_loudness(check), 2), "LUFS")


def loops():
    for source, name in [("squall", "wind"), ("coals", "fire"), ("depart", "depart"), ("lament", "lament")]:
        audio, rate = sf.read(RAW / (source + ".wav"), always_2d=True)
        if name == "fire":
            audio = audio[rate:].mean(axis=1, keepdims=True)
        cyclic(name, loop(audio, rate, .85), rate, -17.5 if name in ("lament","depart") else -19)
    for source, name, start, end in [("wakes","crest",1.16,4.72), ("wakes","bolt",5.41,8.62), ("siren","hum",1.32,6.75)]:
        # Short, stationary textures with 200ms overlap. No transients at the seam.
        signal = reel(source)(start,end,0.002)[int(.05*RATE):-int(.05*RATE)]
        n = int(.2 * RATE)
        t = np.linspace(0, np.pi/2, n)
        joined = np.r_[signal[n:-n], signal[-n:]*np.cos(t) + signal[:n]*np.sin(t)]
        cyclic(name, joined[:, None], RATE, -18)


if __name__ == "__main__":
    spatial()
    loops()
