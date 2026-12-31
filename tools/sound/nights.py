"""Third Sound session. Run from the repository root with the eight raw takes
in .build/sound/raw/. The small layers use existing mastered Saltbound cues.
"""
import numpy as np
import soundfile as sf
from ambience import RAW, loop
from foley import RATE, reel, layer, write
from tides import cyclic, existing


def join(data, overlap):
    # Trim to the tempo first. Adjacent samples at the file boundary keep
    # the pulse in time while the equal-power blend happens inside the loop.
    fade = np.linspace(0, np.pi / 2, overlap)[:, None]
    cross = data[-overlap:] * np.cos(fade) + data[:overlap] * np.sin(fade)
    return np.concatenate([data[overlap:-overlap], cross])


def scores():
    for name, bpm, beats in [('breakwater',108,72), ('promise',66,48), ('bonds',72,32)]:
        a, rate = sf.read(RAW / (name + '.wav'), always_2d=True)
        center = a.mean(axis=1, keepdims=True)
        a = center + .86 * (a - center)
        if name == 'bonds':
            # Keep the first locking stroke in the scene, not in the score.
            # The repeat is clean here. Crossfade out of the two metal knocks.
            i = 11 * rate
            j = int(13.26 * rate)
            repl = a[i + round(40/3*rate):j + round(40/3*rate)]
            fade = np.ones((j-i,1))
            fade[:rate//2,0] = np.linspace(0,1,rate//2)
            fade[-rate//4:,0] = np.linspace(1,0,rate//4)
            a[i:j] += (repl - a[i:j]) * fade
            # Enter a quarter note before the downbeat of the second phrase.
            a = a[round(5.9*rate):]
        length = round(rate * 60 * beats / bpm)
        overlap = min(rate, len(a)-length)
        assert overlap > .2 * rate
        cyclic(name, join(a[:length+overlap], overlap), rate, -17.5, .61)


def effects():
    bronze, water, wreck, sky, ocean = map(reel, ['bronzenight','undertide','wreckage','ridge','pressure'])
    a, r = sf.read(RAW / 'pressure.wav',always_2d=True)
    cyclic('wall', loop(a.mean(axis=1,keepdims=True),r,0), r,-19,.57)
    for key, signal in [('link_drag',bronze(7.92,11.8,.02)),
                        ('link_hold',bronze(11.95,15.54,.035,.76))]:
        cyclic(key, join(signal[:,None],round(RATE*.24)), RATE,-18,.62)

    write('surge_warn',layer((water(2.25,3.94,.12)[::-1],0,0),
                             (existing('strain',1.3),40,-6)))
    write('surge',layer((water(.26,2.95,.35),0,0),(existing('slam',.6),12,-7)))
    write('net_cut',layer((bronze(17.42,18.8),0,0),(existing('water_1',.52),120,-5)))
    write('bell_full',layer((bronze(.14,5.84,.4),0,0),(bronze(.15,5.68,.4,.67),12,-7)))
    write('clapper',bronze(6.06,7.25))
    write('link_lock',layer((bronze(15.64,16.84,.14,.87),0,0),
                            (wreck(15.27,16.15,.12),24,-3)))
    grit = wreck(5.12,8.79,.6,.69)
    stone = existing('shatter',1.2)
    write('marble',layer((grit,0,-2),(stone,550,-10),(grit[::-1],2150,-6),
                         (grit,3880,-1),(stone,7200,-5)))
    write('drain',layer((water(.16,4.67,.45),0,0),
                        (wreck(12.56,15.1,.18,.86),965,-6)))
    write('mooring',layer((wreck(12.58,15.22,.23),8,-3),
                          (bronze(7.88,9.08,.3,.71),0,0),(existing('snap',.84),120,-4)))
    drag = grit[:3*RATE].copy()
    drag[-RATE//10:] *= np.linspace(1, 0, RATE//10)
    write('drag',layer((wreck(.16,3.66,.17),0,0),(drag,90,-6)))
    write('burn',layer((wreck(3.73,7.78,.27),0,0),(existing('ember',1.3),12,-5)))
    write('mist',layer((ocean(8.23,10.2,.22)[::-1],0,-3),
                       (existing('veil',2.3),120,-4)))
    write('refill',layer((water(7.29,12.97,.44,.92),0,0),
                         (existing('flood',5.75),340,-4),
                         (existing('thunder_0',3.5),55,-7)))
    write('court_fill',layer((water(.18,2.22,.45,1.18),0,-1),
                             (existing('slam',.8),25,-5)))
    write('court_drain',water(1.96,4.83,.45,.86))
    write('spout_warn',water(16.59,17.61,.07))
    write('spout_burst',layer((water(17.63,18.65,.12),0,0),
                              (existing('water_2',.59),250,-5)))
    write('guardian_geyser',layer((existing('strain',.86),0,0),
                                 (water(16.15,17.61,.06,1.58),0,-2)))
    write('ambush',wreck(10.07,11.93,.21))
    write('shield',layer((wreck(15.26,16.52,.25),0,0),
                         (existing('bronze_0',.42),5,-7)))
    write('lancer_backhand',layer((existing('wraith_backhand',.55),0,0),
                                  (existing('lancer_strike',.37),55,-6)))
    write('ridge',sky(.72,2.97,.24))
    write('mend_song',layer((sky(4.27,5.66,.14,.81),0,0),
                            (existing('pearl',1.12),245,-7)))
    write('rescued',layer((sky(6.97,9.53,.32),0,0),
                          (existing('water_3',.6),0,-8)))
    write('name_answer',sky(9.58,12.98,.43,1.15))


if __name__ == '__main__':
    scores()
    effects()
