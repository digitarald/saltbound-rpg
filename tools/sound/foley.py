"""Cut and layer the approved OpenAI Sound takes. No network or synthesis.
Run from a checkout with the original stereo sessions under .build/sound/raw/.
"""
from pathlib import Path

import numpy as np
from scipy.signal import butter, resample_poly, sosfilt
import soundfile as sf

ROOT = Path(__file__).resolve().parents[2]
WORK = ROOT / ".build/sound"
DEST = ROOT / "assets/sound/foley"
RATE = 32000


def reel(name):
    audio, rate = sf.read(WORK / "raw" / (name + ".wav"), always_2d=True)
    assert rate == 48000
    mono = audio.mean(axis=1)
    mono = sosfilt(butter(2, 37, "highpass", fs=rate, output="sos"), mono)
    audio = resample_poly(mono, 2, 3)

    def cut(start, end, fade=.04, speed=1.):
        clip = audio[round(start*RATE):round(end*RATE)].copy()
        if speed != 1.:
            clip = resample_poly(clip, 100, round(speed*100))
        attack = 64
        release = min(len(clip)//3, int(fade * RATE))
        clip[:attack] *= np.linspace(0, 1, attack)
        clip[-release:] *= np.linspace(1, 0, release)
        return clip / max(.0001, np.max(abs(clip)))
    return cut


def layer(*tracks):
    """Each layer is a cut, a delay in milliseconds, and a relative trim in dB."""
    out = np.zeros(max(len(clip) + ms*32 for clip, ms, db in tracks))
    for clip, ms, db in tracks:
        out[ms*32:ms*32 + len(clip)] += clip * 10**(db/20)
    return out


def write(name, data):
    # Match the loudest 50ms rather than normalizing a quiet tail as a full hit.
    windows = np.pad(data**2, (0, -len(data) % 1600)).reshape(-1, 1600)
    gain = min(.77 / abs(data).max(), .18 / np.sqrt(windows.mean(axis=1).max()))
    sf.write(DEST / (name + ".wav"), data * gain, RATE, subtype="PCM_16")


def main():
    DEST.mkdir(exist_ok=True, parents=True)
    boot, motion, swing, splash, blade, beast, gift, place, omen, beacon = map(
        reel, "steps motion swings shallows blade beasts gifts places omens beacon".split())
    for material, times in {
        "stone": [.27, 1.13, 2.15, 3.15], "grass": [4.25, 5.20, 6.18, 7.21],
        "wood": [8.18, 9.19, 10.12, 11.12], "sand": [12.07, 13.07, 14.02, 15.13],
    }.items():
        for i, start in enumerate(times):
            step = boot(start, start + .52, .09)
            if material == "stone":
                step = layer((step, 0, -1), (motion(16.04,16.36,speed=1.08), 0, -4))
            if material == "sand":
                step = layer((step,0,-2), (boot(start+4,start+4.52,.08), 4, -6))
            write(f"{material}_{i}", step)
    for i, start in enumerate([.238, 1.11, 1.925, 4.42]):
        write(f"water_{i}", layer((splash(start,start+.54,.11),0,0), (boot(12.07,12.42),0,-6)))

    # The whoosh crests 0.1 s after its cue. The blade only rings on contact.
    write("arc1", layer((swing(.45,.91,speed=1.18),0,0), (blade(.36,.74),10,-5)))
    write("arc2", layer((swing(3.36,3.78),0,0), (blade(2.08,2.64),4,-4)))
    write("arc3", layer((swing(.49,.9,speed=.74),0,0), (motion(4.26,4.84),12,-5),
                        (swing(3.41,3.85,speed=.8),42,-4)))
    write("dodge",layer((blade(6.27,7.17),0,-2),(motion(8.1,9.18,speed=1.6),0,-4),
                        (motion(4.21,4.77),205,-3)))
    for i, start in enumerate([.74, 2.1]):
        write(f"cloth_{i}",motion(start,start+.62,.12))
    for i, start in enumerate([6.04,10.03,12.04]):
        write(f"hurt_{i}",layer((motion(start,start+.65),0,0), (blade(13.98,14.49),5,-4)))
    for i, start in enumerate([7.98,9.97,11.98]):
        write(f"bronze_{i}",layer((blade(start,start+.74,.16),0,-1),
                                  (motion(14.055,14.68),5,-4),(motion(6.05,6.61),13,-5)))
        write(f"cut_{i}",layer((motion(12.04,12.55),0,-2),(blade(start,start+.41,.15),4,-6),
                               (splash(4.45,5.14,.13,speed=.87),9,-3)))
    write("fall",layer((blade(13.98,14.55),0,-1),(blade(15.04,16.03),135,0)))
    write("inhale",beast(.018,.97,.22))
    write("lash",layer((beast(2.28,3.94,.38,speed=1.42),0,-2),(swing(.45,.92),0,-2)))
    write("dissolve",layer((beast(5.35,7.56),0,0),(motion(12.04,12.7),0,-3)))
    write("growl",beast(9.10,10.57,.16,speed=1.60))
    # The chain catches, then the stone winds up underneath it. Leave a
    # moment of air before impact at 1.35s. Phase two shortens both in game.
    write("strain",layer((place(19.98,21.26,.24),0,0),
                         (beast(14.42,15.46,.16),196,-4),
                         (swing(3.36,3.78,.09,speed=.68),630,-7)))
    write("roar",layer((beast(10.9,12.24,.21),0,-2), (swing(.43,.96,speed=.62),0,-3)))
    write("slam",layer((beast(12.29,15.53,.4),0,-1), (motion(10.04,10.54),0,-1)))
    write("shatter",layer((beast(16.627,20.85),0,0), (place(19.983,24.54,.65),140,-5),
                          (gift(.52,2.92),210,-7)))
    write("tide",layer((gift(.397,3.24),0,0),(splash(5.28,6.03),0,-2)))
    write("ember",gift(3.977,7.35,.21))
    write("veil",gift(8.155,10.97,.24))
    write("heal",layer((gift(11.974,13.85),0,-5),(omen(4,5.95),235,-5)))
    write("sight",gift(8.191,9.79,.35,1.27))
    write("bell",place(.10,4.92,.45))
    write("fountain",place(5.025,8.99,.35))
    write("rigging",place(9.98,13.27))
    write("gull",place(14.96,16.19))
    write("chains",place(19.98,24.96,.42))
    write("turn",omen(.401,.989))
    write("bead",omen(2.08,2.32))
    write("pearl",omen(4,6.73,.3))
    write("quill",omen(8.07,9.55,.21))
    write("signal",beacon(4.712,8.91,.66))
    print(f"Mastered {len(list(DEST.glob('*.wav')))} effects.")


if __name__ == "__main__":
    main()
