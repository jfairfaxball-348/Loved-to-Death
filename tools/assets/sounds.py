"""Every sound in the game, synthesised from noise and sine waves. Nothing is recorded."""
import wave

import numpy as np

SR = 32000
rng = np.random.default_rng(7)


def t_(sec):
    return np.arange(int(SR * sec)) / SR


def noise(sec):
    return rng.standard_normal(int(SR * sec))


def band(x, lo, hi, soft=0.35):
    """Band-pass with soft shoulders, by FFT."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    o = np.log2(np.maximum(f, 1.0))
    a = 1 / (1 + np.exp(-(o - np.log2(max(lo, 1.0))) / (soft * 0.35)))
    b = 1 / (1 + np.exp((o - np.log2(hi)) / (soft * 0.35)))
    return np.fft.irfft(np.fft.rfft(x) * a * b, len(x))


def sweep(x, points, width=1.6):
    """Noise through a filter whose centre moves: points are (when 0..1, hertz)."""
    n = len(x)
    out = np.zeros(n)
    k = 9
    pos = np.linspace(0, 1, n)
    for i in range(k):
        c = i / (k - 1)
        hz = np.exp(np.interp(c, [p[0] for p in points], [np.log(p[1]) for p in points]))
        w = np.clip(1 - np.abs(pos - c) * (k - 1), 0, 1)
        out += band(x, hz / width, hz * width) * w
    return out


def env(n, attack, decay, power=1.0):
    t = np.arange(n) / SR
    return np.minimum(1, t / max(attack, 1e-4)) * np.exp(-np.maximum(0, t - attack) / decay) ** power


def shape(n, points):
    return np.interp(np.linspace(0, 1, n), [p[0] for p in points], [p[1] for p in points])


def tone(hz, amps=(1,), phase=0.0):
    """Harmonics over a frequency curve."""
    ph = 2 * np.pi * np.cumsum(hz) / SR + phase
    out = np.zeros(len(hz))
    for i, a in enumerate(amps):
        out += a * np.sin(ph * (i + 1)) * (hz * (i + 1) < SR * 0.45)
    return out


def mix(sec, *parts):
    """parts are (start in seconds, level, signal)."""
    out = np.zeros(int(SR * sec))
    for at, level, s in parts:
        i = int(at * SR)
        n = min(len(s), len(out) - i)
        if n > 0:
            out[i:i + n] += level * s[:n]
    return out


def room(x, seconds=0.5, wet=0.25, dark=2600, tail=True):
    n = int(SR * seconds)
    ir = band(rng.standard_normal(n), 120, dark) * np.exp(-np.arange(n) / SR / (seconds / 5))
    ir /= np.sqrt((ir ** 2).sum())
    size = len(x) + (n if tail else 0)
    y = np.fft.irfft(np.fft.rfft(x, size + n) * np.fft.rfft(ir, size + n), size + n)[:size]
    out = np.zeros(size)
    out[:len(x)] = x * (1 - wet * 0.5)
    return out + y * wet


# ------------------------------------------------------------ building blocks

def thud(hz0, hz1, decay, body=0.35, bright=500, sec=None):
    sec = sec or decay * 5
    t = t_(sec)
    hz = hz1 + (hz0 - hz1) * np.exp(-t / (decay * 0.35))
    return tone(hz) * env(len(t), .004, decay) + body * band(noise(sec), 60, bright) * env(len(t), .002, decay * 0.5) * 3


def pop(hz=1500, sec=0.018):
    return band(noise(sec + .02), hz * .5, hz * 2.0) * env(int(SR * (sec + .02)), .0006, sec * .3) * 4


def reed(hz, breath=0.10, amps=(1, .55, .42, .22, .16, .10, .06)):
    """A toy's squeaker."""
    s = tone(hz, amps)
    s = np.tanh(s * 1.3)
    return s + breath * band(noise(len(hz) / SR), 1500, 9000)


def zip_(sec, lo=1800, hi=5200):
    return sweep(noise(sec), [(0, lo), (1, hi)], 1.7) * shape(int(SR * sec), [(0, 0), (.15, 1), (.8, .8), (1, 0)]) * 2


def creak(sec, r0, r1, res=(620, 1350, 2300), rough=.25):
    """Threads under tension: a stick-slip pulse train ringing a few resonances."""
    n = int(SR * sec)
    rate = np.linspace(r0, r1, n) * (1 + rough * band(noise(sec), 2, 18) * 2)
    ph = np.cumsum(np.maximum(rate, 5)) / SR
    hits = np.flatnonzero(np.diff(np.floor(ph)) > 0)
    x = np.zeros(n)
    x[hits] = rng.uniform(.5, 1, len(hits))
    k = t_(.03)
    ring = sum(np.sin(2 * np.pi * r * k) * np.exp(-k / .0045) / (i + 1) for i, r in enumerate(res))
    return np.convolve(x, ring)[:n]


def tine(hz, sec=2.4, bright=1.0):
    """One comb tooth of a music box."""
    t = t_(sec)
    out = np.sin(2 * np.pi * hz * t) * np.exp(-t / .75)
    out += .30 * bright * np.sin(2 * np.pi * hz * 2.003 * t) * np.exp(-t / .32)
    out += .20 * bright * np.sin(2 * np.pi * hz * 5.42 * t) * np.exp(-t / .055) * (hz * 5.42 < 15000)
    click = band(noise(.02), 2500, 9000) * env(int(SR * .02), .0004, .003)
    out[:len(click)] += .5 * bright * click
    return out * np.minimum(1, t / .0012)


# ------------------------------------------------------------ the effects

def make():
    s = {}
    # The best sound in the game: stitches going one by one, faster and faster, then the cloth.
    n = int(SR * .85)
    grains = []
    at, gap = 0.0, .046
    while at < .50:
        grains.append((at, rng.uniform(.5, 1.0) * (.5 + at), pop(rng.uniform(900, 1500) * (1 + 2.2 * at), rng.uniform(.010, .022))))
        at += gap * rng.uniform(.6, 1.3)
        gap = max(.006, gap * .90)
    rough = np.repeat(rng.uniform(.15, 1, n // 160 + 1), 160)[:n]
    cloth = sweep(noise(.85), [(0, 700), (.45, 2100), (.62, 3600), (1, 900)], 2.0) * rough * shape(n, [(0, .1), (.1, .35), (.5, .8), (.6, 1.4), (.68, .5), (1, 0)])
    s['tear'] = room(mix(.95, (0, .9, cloth * 1.5), (0, .55, thud(150, 70, .06)), (.50, 1.0, thud(120, 48, .11)), (.49, .9, pop(2400, .03)), *grains), .45, .22), .97

    s['snap'] = mix(.30, (0, 1, pop(3000, .012)), (.002, .55, tone(np.full(int(SR * .25), 840.) * (1 - .12 * t_(.25)), (1, .6, .5, .3)) * env(int(SR * .25), .001, .035)), (.0, .35, thud(200, 120, .03))), .8
    s['stitch'] = mix(.20, (0, .9, thud(260, 150, .018, .6, 1400)), (.030, .55, zip_(.12))), .62
    s['sewn'] = room(mix(1.5, (0, .7, zip_(.20, 1500, 6000)), (.17, .8, thud(170, 90, .06)), (.18, .42, tine(659.3)), (.33, .50, tine(987.8)), (.50, .26, tine(1318.5))), 1.0, .3), .8
    s['unpick'] = mix(1.25, *[(i * .085 * (1 - i * .025), .8, zip_(.09, 1300 + 220 * i, 4200 + 260 * i)) for i in range(11)], *[(i * .085 * (1 - i * .025) + .06, .6, pop(1500 + 90 * i)) for i in range(11)], (1.0, .6, thud(140, 80, .06))), .7
    s['strain'] = creak(.48, 34, 120) * shape(int(SR * .48), [(0, .2), (.8, 1), (1, .7)]) + .25 * band(noise(.48), 300, 1400) * shape(int(SR * .48), [(0, 0), (1, 1)]), .62
    s['loosen'] = mix(.62, (0, .5, creak(.36, 90, 38)), *[(rng.uniform(.02, .42), rng.uniform(.4, .9), pop(rng.uniform(1100, 2400))) for _ in range(9)], (.10, .30, reed(shape(int(SR * .32), [(0, 760), (.3, 980), (.6, 700), (1, 560)])) * env(int(SR * .32), .03, .12))), .7
    s['deflate'] = mix(.95, (0, 1, sweep(noise(.9), [(0, 1500), (1, 380)], 2.2) * env(int(SR * .9), .02, .26) * 2), (.03, .22, reed(shape(int(SR * .7), [(0, 720), (.4, 520), (1, 250)]), .3) * env(int(SR * .7), .05, .22))), .55
    pops = [(.10 + 1.25 * (i / 15) ** 1.6, .9 - .03 * i, pop(1900 - 60 * i, .016)) for i in range(16)]
    s['come_apart'] = room(mix(2.2, (0, .8, thud(120, 50, .14)), *pops, (.2, .7, sweep(noise(1.8), [(0, 1200), (1, 220)], 2.4) * env(int(SR * 1.8), .2, .6) * 2), (.15, .3, reed(shape(int(SR * 1.5), [(0, 640), (.3, 520), (1, 160)]), .2) * env(int(SR * 1.5), .08, .5))), .9, .3), .9

    s['squeak'] = mix(.26, (0, 1, reed(shape(int(SR * .13), [(0, 820), (.3, 1420), (1, 1180)])) * shape(int(SR * .13), [(0, 0), (.12, 1), (.75, .9), (1, 0)])), (.155, .45, reed(shape(int(SR * .07), [(0, 1050), (1, 820)]), .2) * shape(int(SR * .07), [(0, 0), (.2, 1), (1, 0)]))), .5
    s['heart_squeak'] = room(mix(1.1, (0, 1, reed(shape(int(SR * .42), [(0, 610), (.18, 1080), (.8, 1010), (1, 900)]), .07) * shape(int(SR * .42), [(0, 0), (.08, 1), (.8, .8), (1, 0)])), (.50, .55, reed(shape(int(SR * .30), [(0, 780), (1, 560)]), .16) * shape(int(SR * .30), [(0, 0), (.15, 1), (1, 0)]))), 1.8, .42), .75
    s['hurt'] = mix(.34, (0, 1, thud(190, 80, .05, .5, 900)), (.03, .42, reed(shape(int(SR * .2), [(0, 1250), (1, 620)]), .2) * env(int(SR * .2), .01, .07))), .72
    s['chitter'] = mix(.46, *[(i * .055 + rng.uniform(0, .01), .9 - .06 * i, reed(shape(int(SR * .036), [(0, 1500), (.5, 2150 + 60 * i), (1, 1700)]), .15) * shape(int(SR * .036), [(0, 0), (.2, 1), (1, 0)])) for i in range(8)]), .38
    t = t_(.85)
    f = shape(len(t), [(0, 1300), (.10, 2350), (.55, 2600), (1, 1500)]) * (1 + .055 * np.sin(2 * np.pi * 34 * t))
    s['shriek'] = room(reed(f, .35, (1, .7, .5, .3)) * shape(len(t), [(0, 0), (.05, 1), (.6, .8), (1, 0)]) + .5 * sweep(noise(.85), [(0, 1800), (.2, 4200), (1, 2000)]) * shape(len(t), [(0, 0), (.1, 1), (1, 0)]), .8, .3, 5000), .72
    s['sniff'] = mix(.42, *[(i * .17, 1, sweep(noise(.13), [(0, 1400), (1, 2900)], 1.6) * shape(int(SR * .13), [(0, 0), (.6, 1), (1, 0)])) for i in range(2)]), .35

    def voice(hz, amps, formants, breath, am=None):
        x = tone(hz, amps)
        y = sum(g * band(x, c / 1.35, c * 1.35, .5) for c, g in formants)
        y += breath * band(noise(len(hz) / SR), 300, 2600)
        return y * (am if am is not None else 1)
    saw = tuple(1 / k for k in range(1, 22))
    t = t_(.78)
    s['growl'] = room(voice(shape(len(t), [(0, 64), (.3, 92), (1, 58)]) * (1 + .04 * band(noise(.78), 3, 20)), saw, ((230, 1), (520, 1.4), (1100, .6)), .16, (.55 + .45 * np.sin(2 * np.pi * 27 * t))) * shape(len(t), [(0, 0), (.15, 1), (.7, .8), (1, 0)]), .5, .2), .8
    t = t_(.95)
    s['sob'] = room(voice(shape(len(t), [(0, 300), (.12, 415), (.42, 300), (.5, 290), (.6, 380), (1, 235)]) * (1 + .022 * np.sin(2 * np.pi * 6.2 * t)), saw[:12], ((420, 1), (900, .8), (1900, .35)), .13) * shape(len(t), [(0, 0), (.1, 1), (.40, .5), (.48, .1), (.6, .9), (1, 0)]), .8, .3), .62
    t = t_(1.6)
    s['howl'] = room(voice(shape(len(t), [(0, 260), (.22, 560), (.6, 590), (.85, 430), (1, 330)]) * (1 + .016 * np.sin(2 * np.pi * 5.1 * t)), saw[:14], ((480, 1), (1050, 1.0), (2400, .4)), .10) * shape(len(t), [(0, 0), (.12, .8), (.5, 1), (.85, .6), (1, 0)]), 1.7, .42, 3400), .8

    s['thump'] = thud(150, 58, .075, .5, 620), .85
    s['pat'] = thud(230, 120, .035, .6, 1300), .62
    s['slam'] = room(mix(.95, (0, 1.1, thud(105, 36, .17, .6, 800)), (0, .5, sweep(noise(.7), [(0, 1500), (1, 260)], 2.5) * env(int(SR * .7), .003, .13) * 2), *[(rng.uniform(.05, .32), .22, pop(rng.uniform(1800, 3800), .012)) for _ in range(7)]), .7, .25), .97
    s['step'] = band(noise(.11), 90, 900) * env(int(SR * .11), .004, .020) * 3 + thud(140, 90, .018, 0, sec=.11), .40
    s['step_wet'] = mix(.18, (0, .8, sweep(noise(.15), [(0, 500), (.4, 1700), (1, 700)], 1.5) * env(int(SR * .15), .01, .035) * 2), (.02, .4, tone(shape(int(SR * .06), [(0, 260), (1, 620)])) * env(int(SR * .06), .004, .02))), .42
    s['swish'] = sweep(noise(.20), [(0, 700), (.45, 2600), (1, 900)], 1.6) * shape(int(SR * .20), [(0, 0), (.4, 1), (1, 0)]), .42
    s['swoosh'] = sweep(noise(.40), [(0, 260), (.45, 1300), (1, 340)], 1.8) * shape(int(SR * .40), [(0, 0), (.45, 1), (1, 0)]), .62
    s['heave'] = mix(.42, (0, 1, sweep(noise(.38), [(0, 180), (.8, 820), (1, 500)], 1.9) * shape(int(SR * .38), [(0, 0), (.8, 1), (1, 0)]) * 1.4), (.02, .22, creak(.3, 40, 62))), .52
    s['inhale'] = sweep(noise(.26), [(0, 500), (1, 1900)], 1.6) * shape(int(SR * .26), [(0, 0), (.85, 1), (1, 0)]), .42
    s['roll'] = mix(.34, (0, .6, sweep(noise(.3), [(0, 500), (.5, 1200), (1, 400)], 2) * shape(int(SR * .3), [(0, 0), (.3, 1), (1, 0)])), *[(i * .075, .8 - .15 * i, thud(170, 100, .025, .5, 900)) for i in range(4)]), .5
    s['hop'] = mix(.22, (0, .7, tone(shape(int(SR * .14), [(0, 150), (1, 360)]), (1, .25)) * env(int(SR * .14), .01, .05)), (0, .6, band(noise(.2), 200, 1400) * env(int(SR * .2), .004, .035) * 2)), .5
    s['bite'] = mix(.26, (0, 1, pop(1100, .020)), (.055, 1, pop(1500, .024)), (.05, .8, thud(180, 90, .04)), (.07, .35, sweep(noise(.16), [(0, 2200), (1, 800)], 1.8) * env(int(SR * .16), .004, .05) * 2)), .72
    s['squeeze'] = mix(.72, (0, .8, creak(.6, 28, 72)), (.08, .4, reed(shape(int(SR * .5), [(0, 540), (.6, 1150), (1, 980)]), .25) * shape(int(SR * .5), [(0, 0), (.5, .8), (1, 0)])), (0, .6, thud(110, 60, .1))), .72

    n = int(SR * 1.05)
    gurgle = 1 + .8 * band(noise(1.05), 6, 40) * 3
    s['spray'] = sweep(noise(1.05), [(0, 1500), (.15, 3000), (1, 2100)], 2.2) * np.clip(gurgle, .2, 2.4) * shape(n, [(0, 0), (.06, 1), (.8, .8), (1, 0)]) + .25 * sum(np.roll(np.pad(tone(shape(int(SR * .04), [(0, h), (1, h * 1.7)])) * env(int(SR * .04), .002, .012), (0, n - int(SR * .04))), int(a * SR)) for a, h in zip(rng.uniform(.05, .95, 26), rng.uniform(420, 1300, 26))), .58
    s['hiss'] = band(noise(.75), 2600, 9500) * env(int(SR * .75), .008, .17), .5
    s['ignite'] = mix(.8, (0, 1, sweep(noise(.75), [(0, 160), (.25, 700), (1, 300)], 2.4) * shape(int(SR * .75), [(0, 0), (.18, 1), (1, 0)]) * 1.6), *[(rng.uniform(.05, .6), rng.uniform(.2, .6), pop(rng.uniform(1500, 4200), .006)) for _ in range(16)]), .72
    flick = 1 + 1.2 * band(noise(6.2), 3, 14) * 3
    s['fire'] = mix(6.2, (0, .7, band(noise(6.2), 90, 620) * np.clip(flick, .1, 3) * shape(int(SR * 6.2), [(0, 0), (.05, 1), (.85, .9), (1, 0)])), *[(rng.uniform(0, 5.9), rng.uniform(.1, .8) ** 2, pop(rng.uniform(1300, 4600), rng.uniform(.004, .010))) for _ in range(120)]), .5

    def knock(h, d=.05):
        t = t_(d * 6)
        return (np.sin(2 * np.pi * h * t) + .6 * np.sin(2 * np.pi * h * 2.42 * t) * np.exp(-t / .012)) * env(len(t), .0008, d)
    s['topple'] = mix(.8, (.18, 1, knock(330)), (.30, .6, knock(420)), (.38, .45, knock(380)), (.45, .3, knock(440)), (.17, .8, thud(140, 70, .07)), *[(.48 + i * .035, .16 - .012 * i, knock(300 + 14 * i, .02)) for i in range(8)]), .72
    t = t_(3.6)
    bell = sum(a * np.sin(2 * np.pi * h * t + i) * np.exp(-t / d) for i, (h, a, d) in enumerate(((73.4, 1, 1.5), (146.8, .8, 1.2), (174.6, .55, .9), (220, .4, .7), (293.7, .3, .5), (440.6, .16, .3), (587, .10, .2))))
    s['toll'] = room(bell * np.minimum(1, t / .012) + mix(3.6, (0, .6, thud(120, 60, .08))), 2.2, .35, 1800), .8
    s['pluck'] = tone(shape(int(SR * .09), [(0, 520), (1, 980)]), (1, .2)) * env(int(SR * .09), .003, .022) + .3 * band(noise(.09), 1200, 5000) * env(int(SR * .09), .002, .012), .36
    s['heartbeat'] = mix(.62, (0, 1, thud(74, 44, .075, .15, 200)), (.21, .72, thud(66, 40, .085, .12, 180))), .95
    return s


# ------------------------------------------------------------ the music

# A lullaby with pieces missing: (bar, beat, semitones above D). In three.
TUNE = [(0, 0, 12), (0, 2, 15), (1, 0, 19), (1, 1.5, 17), (1, 2, 15), (2, 0, 17), (2, 2, 12), (3, 0, 13), (3, 1, 16),
        (4, 0, 15), (4, 1, 12), (4, 2, 7), (5, 0, 10), (5, 1.5, 12), (5, 2, 14), (6, 0, 15), (6, 1, 14), (6, 2, 10), (7, 0, 9),
        (8, 0, 12), (8, 2, 15), (9, 0, 19), (9, 1, 22), (9, 2, 20), (10, 0, 19), (10, 2, 15), (11, 0, 16), (11, 1.5, 13), (11, 2, 9),
        (12, 0, 12), (12, 1, 10), (12, 2, 7), (13, 0, 8), (13, 2, 5), (14, 0, 7), (14, 1, 9), (14, 2, 13), (15, 0, 12)]
CHORDS = [(0, 3, 7), (-4, 0, 3), (3, 7, 10), (-5, -1, 4), (0, 3, 7), (5, 8, 12), (-4, 0, 3), (-5, -1, 4),
          (0, 3, 7), (-4, 0, 3), (3, 7, 10), (-5, -1, 4), (0, 3, 7), (-7, -4, 0), (-5, -1, 4), (0, 3, 7)]
D4 = 293.66


def loop_add(out, at, s, pan):
    """Add with wrap-around, so the loop has no seam."""
    i = (int(at * SR) + np.arange(len(s))) % len(out)
    np.add.at(out[:, 0], i, s * np.cos(pan * np.pi / 2))
    np.add.at(out[:, 1], i, s * np.sin(pan * np.pi / 2))


def hall(out, seconds, wet, dark):
    n = len(out)
    res = out.copy()
    for c in range(2):
        m = min(n, int(SR * seconds))
        ir = np.zeros(n)
        ir[:m] = band(rng.standard_normal(m), 100, dark) * np.exp(-np.arange(m) / SR / (seconds / 5.5))
        ir /= np.sqrt((ir ** 2).sum())
        res[:, c] += wet * np.fft.irfft(np.fft.rfft(out[:, c]) * np.fft.rfft(ir), n)
    return res


def pipe(hz, sec, amps=(1, .55, .22, .30, .06, .10, 0, .10), swell=.6):
    """An organ pipe that starts and ends softly."""
    t = t_(sec)
    out = sum(a * np.sin(2 * np.pi * hz * (i + 1) * (1 + d) * t + i * 1.7) for i, a in enumerate(amps) for d in (-.0011, .0013)) * .5
    n = int(SR * min(swell, sec / 2))
    out[:n] *= np.linspace(0, 1, n) ** 1.5
    out[-n:] *= np.linspace(1, 0, n) ** 1.5
    return out


def attic(bpm=63):
    beat = 60 / bpm
    out = np.zeros((int(16 * 3 * beat * SR), 2))
    bent = {k: 2 ** (rng.normal(0, 13) / 1200) for k in range(-24, 40)}
    for i, (bar, b, k) in enumerate(TUNE):
        late = rng.normal(0, .022)
        if i in (15, 28):  # two teeth are broken: only a click is left
            loop_add(out, (bar * 3 + b) * beat, .22 * pop(3200, .008), .55)
            continue
        loop_add(out, (bar * 3 + b) * beat + max(0, late), .30 * rng.uniform(.8, 1.05) * tine(D4 * 2 ** ((k) / 12) * bent[k], 3.0), .5 + rng.uniform(-.14, .14))
    for bar, ch in enumerate(CHORDS):
        for j, b in enumerate((1, 2)):
            if bar % 8 == 7 and j == 1:
                continue
            loop_add(out, (bar * 3 + b) * beat + rng.uniform(0, .03), .13 * tine(D4 * 2 ** (ch[1 + j] / 12) * bent[ch[1 + j]], 2.0, .6), .35 + .3 * j)
        root = D4 / 8 * 2 ** ((ch[0] % 12) / 12)
        for h, a in ((root, .20), (root * 1.4983, .10), (root * 2 * 2 ** ((ch[1] - ch[0]) / 12), .035)):
            loop_add(out, bar * 3 * beat - .25, a * pipe(h, 3 * beat + .7, swell=.7), .5)
    wind = band(rng.standard_normal(len(out)), 140, 420) * (1 + .7 * np.sin(2 * np.pi * np.arange(len(out)) / len(out) * 5))
    out += .010 * wind[:, None]
    return hall(out, 3.4, .55, 3200)


def favourite(bpm=144):
    beat = 60 / bpm
    out = np.zeros((int(32 * 3 * beat * SR), 2))
    bent = {k: 2 ** (rng.normal(0, 7) / 1200) for k in range(-30, 52)}
    for turn in range(2):
        for bar, b, k in TUNE:
            at = ((bar + 16 * turn) * 3 + b) * beat
            loop_add(out, at, .24 * tine(D4 * 2 ** ((k + 12) / 12) * bent[k + 12], 1.6), .62)
            loop_add(out, at, .20 * tine(D4 * 2 ** (k / 12) * bent[k], 1.8), .40)
            if turn:
                loop_add(out, at, .055 * pipe(D4 * 2 ** (k / 12), beat * 1.4, (1, .7, .5, .35, .25, .15), .05), .5)
    kick = thud(112, 41, .11, .4, 500)
    tick = band(noise(.05), 3000, 9000) * env(int(SR * .05), .001, .010)
    for bar in range(32):
        ch = CHORDS[bar % 16]
        root = D4 / 8 * 2 ** ((ch[0] % 12) / 12)
        for h, a in ((root, .24), (root * 1.4983, .10), (root * 2, .08), (root * 4 * 2 ** ((ch[1] - ch[0]) / 12), .035)):
            loop_add(out, bar * 3 * beat, a * pipe(h, 3 * beat + .08, (1, .7, .45, .35, .2, .16, .1, .1), .06), .5)
        for i in range(6):
            loop_add(out, (bar * 3 + i * .5) * beat, .085 * tine(D4 * 2 ** ((ch[(0, 1, 2, 1, 2, 1)[i]] + 12) / 12) * bent[ch[(0, 1, 2, 1, 2, 1)[i]] + 12], .7, .8), .25 + .1 * i)
        loop_add(out, bar * 3 * beat, .50 * kick, .5)
        if bar % 2 or bar >= 16:
            loop_add(out, (bar * 3 + 2) * beat, .28 * kick, .5)
        if bar >= 8:
            for b in (1, 2):
                loop_add(out, (bar * 3 + b) * beat, .10 * tick, .7)
    return hall(out, 2.0, .34, 3600)


def save(path, x, peak):
    x = np.asarray(x, float)
    x = x - x.mean(axis=0)
    rms = np.sqrt((x ** 2).mean())
    if np.abs(x).max() > 8 * rms:  # all spikes: squash them so the body can be heard
        x = np.tanh(x / (4.5 * rms))
    x = x / np.abs(x).max() * peak
    if x.ndim == 1:
        k = min(len(x) // 2, int(SR * .004))
        x[-k:] *= np.linspace(1, 0, k)
    with wave.open(path, 'wb') as w:
        w.setnchannels(1 if x.ndim == 1 else 2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype('<i2').tobytes())


def build(folder):
    sounds = make()
    sounds['music_attic'] = attic(), .80
    sounds['music_boss'] = favourite(), .85
    for name, (x, peak) in sounds.items():
        save(f'{folder}/{name}.wav', x, peak)
        print(f'AUDIO {name}.wav {len(x) / SR:.2f}s', flush=True)
