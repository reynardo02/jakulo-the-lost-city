"""Generate small deterministic original PCM effects. No external dependencies.

python tools/generate_foley.py                 # alles
python tools/generate_foley.py --foley-only    # nur die 24 Schritt-/Landeclips
python tools/generate_foley.py --stones-only   # Schritte + Steinwurf der Affen
python tools/generate_foley.py --bird-only     # nur Schneegeier (Schrei, Schneeball-Aufprall)
python tools/generate_foley.py --wraith-only   # nur Eiswicht (Knurren beim Ausholen, Bodenschlag)
python tools/generate_foley.py --jaguar-only   # nur Jaguar (Knurren vor dem Sprung, Fauchen im Sprung)
python tools/generate_foley.py --shout-only    # nur James' Schrei beim Knüppelschlag (Level 9)
python tools/generate_foley.py --cry-only      # nur Kampfschrei der Bogenschützen (Rückkehr zum Baum)
"""
from pathlib import Path
import math
import random
import struct
import wave
import sys

ROOT = Path(__file__).resolve().parents[1] / "assets/music/sounds"
RATE = 44100


class Biquad:
    """RBJ biquad (lowpass, highpass, bandpass with constant peak gain)."""

    def __init__(self, kind, freq, q=0.707):
        w = math.tau * freq / RATE
        cw, alpha = math.cos(w), math.sin(w) / (2 * q)
        if kind == 'low':
            b = [(1 - cw) / 2, 1 - cw, (1 - cw) / 2]
        elif kind == 'high':
            b = [(1 + cw) / 2, -(1 + cw), (1 + cw) / 2]
        else:
            b = [alpha, 0.0, -alpha]
        a = [1 + alpha, -2 * cw, 1 - alpha]
        self.b = [x / a[0] for x in b]
        self.a = [a[1] / a[0], a[2] / a[0]]
        self.x1 = self.x2 = self.y1 = self.y2 = 0.0

    def __call__(self, x):
        y = self.b[0] * x + self.b[1] * self.x1 + self.b[2] * self.x2 - self.a[0] * self.y1 - self.a[1] * self.y2
        self.x2, self.x1, self.y2, self.y1 = self.x1, x, self.y1, y
        return y


def burst(start, decay, attack=0.0015):
    """Envelope of a short contact: fast attack, exponential decay."""
    def env(t):
        dt = t - start
        if dt < 0:
            return 0.0
        return min(1.0, dt / attack) * math.exp(-dt / decay)
    return env


# Per surface: impact colour, decay, texture band (Hz, Q), number and loudness of tiny grains.
SURFACES = {
    # forest floor: soft thud, leaves and small twigs crackle
    'earth': dict(body=('low', 420), decay=.016, grain=(3800, 1.2), grains=(14, 26), grain_amp=.22, toe=.55),
    # stone: short hard tap with sand grit
    'stone': dict(body=('band', 1900), decay=.006, grain=(5200, 1.6), grains=(8, 16), grain_amp=.16, toe=.6),
    # wood: hollow plank knock, barely any grit
    'wood': dict(body=('wood', 0), decay=.009, grain=(4200, 1.4), grains=(3, 7), grain_amp=.08, toe=.5),
    # water: wet slap, splash and a few drips
    'water': dict(body=('splash', 0), decay=.06, grain=(2200, 2.5), grains=(6, 12), grain_amp=.12, toe=.7),
}


def foley(surface, variant, landing=False):
    """A natural footstep: heel strike, toe roll and the surface's own texture."""
    rng = random.Random(9100 + variant * 131 + sum(map(ord, surface)) + int(landing) * 777)
    cfg = SURFACES[surface]
    duration = (.42 if landing else .3) + (.15 if surface == 'water' else 0.0)
    n = int(duration * RATE)
    heel_t = rng.uniform(.004, .009)
    toe_t = heel_t + (rng.uniform(.035, .06) if landing else rng.uniform(.06, .1))
    decay = cfg['decay'] * (1.8 if landing else 1.0) * rng.uniform(.85, 1.2)
    heel = burst(heel_t, decay)
    toe = burst(toe_t, decay * .8)
    toe_amp = cfg['toe'] * rng.uniform(.7, 1.1) * (.6 if landing else 1.0)

    kind, freq = cfg['body']
    if kind == 'wood':
        res = [Biquad('band', rng.uniform(150, 210), 3.5), Biquad('band', rng.uniform(430, 620), 4.5),
               Biquad('band', rng.uniform(1500, 2100), 2.0)]
        mix = [1.0, .55, .25]
    elif kind == 'splash':
        res = [Biquad('band', 700, .9), Biquad('band', 1800, 1.1), Biquad('low', 260)]
        mix = [.8, .55, .9]
    elif kind == 'band':
        res = [Biquad('band', freq * rng.uniform(.85, 1.15), 1.2), Biquad('low', 300)]
        mix = [1.0, .45]
    else:
        res = [Biquad(kind, freq * rng.uniform(.85, 1.15)), Biquad('band', 1400, .8)]
        mix = [1.0, .3]
    thump = Biquad('low', 120)
    hp = Biquad('high', 45)
    grain_filter = Biquad('band', cfg['grain'][0] * rng.uniform(.8, 1.2), cfg['grain'][1])

    # Texture: many tiny clicks around heel and toe contact (crackle, grit, drips).
    grains = []
    lo, hi = cfg['grains']
    for _ in range(int(rng.randint(lo, hi) * (1.6 if landing else 1.0))):
        around = heel_t if rng.random() < .55 else toe_t
        at = around + abs(rng.gauss(0, .045 if surface != 'water' else .12))
        grains.append((at, rng.uniform(.0006, .0025), cfg['grain_amp'] * rng.uniform(.25, 1.0)))
    drips = []
    if surface == 'water':
        for _ in range(rng.randint(2, 5) + (3 if landing else 0)):
            drips.append((rng.uniform(.08, duration - .06), rng.uniform(900, 1900), rng.uniform(.04, .1)))

    out = []
    for i in range(n):
        t = i / RATE
        noise = rng.uniform(-1, 1)
        if kind == 'splash':
            sw = max(0.0, t - heel_t)
            e = min(1.0, sw / .012) * math.exp(-sw / (decay * 1.4)) + toe(t) * toe_amp * .5
        else:
            e = heel(t) + toe(t) * toe_amp
        body = sum(m * f(noise) for m, f in zip(mix, res)) * e
        body += thump(noise) * e * (2.2 if landing else 1.2)
        g = 0.0
        for at, length, amp in grains:
            if at <= t < at + length * 6:
                g += amp * math.exp(-(t - at) / length) * rng.uniform(-1, 1)
        texture = grain_filter(g) * 3.0
        drip = 0.0
        for at, f, amp in drips:
            dt = t - at
            if 0 <= dt < .03:
                drip += amp * math.sin(math.tau * f * dt * (1 + dt * 18)) * math.exp(-dt / .008)
        fade = min(1.0, (duration - t) / .03)
        out.append(hp(body + texture + drip) * fade)
    name = ('land_' if landing else 'step_') + surface + ('' if variant == 0 else f'_{variant+1}')
    save(name, out, .5 if landing else .42)


def save(name, data, peak_level):
    peak = max(max(abs(x) for x in data), 1e-6)
    with wave.open(str(ROOT / (name + '.wav')), 'wb') as f:
        f.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
        f.writeframes(b''.join(struct.pack('<h', int(max(-1.0, min(1.0, x / peak * peak_level)) * 32767)) for x in data))


def effect(name, seconds, sample, seed=731):
    rng = random.Random(seed)
    save(name, [sample(i / RATE, rng) for i in range(int(seconds * RATE))], .6)


def stone_effects():
    """Stones thrown by the monkeys: whoosh, knock on ground or wood, splash into water."""
    sweep = {'f': None}

    def whoosh(t, rng):
        k = min(t / .35, 1.0)
        if sweep['f'] is None or int(t * RATE) % 64 == 0:
            old = sweep['f']
            sweep['f'] = Biquad('band', 500 + 1400 * k, .9)
            if old:
                sweep['f'].x1, sweep['f'].x2, sweep['f'].y1, sweep['f'].y2 = old.x1, old.x2, old.y1, old.y2
        return sweep['f'](rng.uniform(-1, 1)) * math.sin(math.pi * k) ** 2
    effect('stone_whoosh', .35, whoosh, 11)

    for i, (f1, f2) in enumerate([(240, 820), (300, 1000)]):
        r1, r2, lp = Biquad('band', f1, 5), Biquad('band', f2, 6), Biquad('low', 2500)

        def knock(t, rng, r1=r1, r2=r2, lp=lp):
            n = rng.uniform(-1, 1)
            bounce = .35 * math.exp(-(t - .07) / .003) if t > .07 else 0.0
            return lp(r1(n) * 1.2 + r2(n) * .7) * (math.exp(-t / .004) + bounce + .3 * math.exp(-t / .03))
        effect('stone_hit' + ('' if i == 0 else '_2'), .22, knock, 20 + i)

    lo, mid = Biquad('low', 400), Biquad('band', 1500, .8)

    def splash(t, rng):
        n = rng.uniform(-1, 1)
        env = min(1, t / .01) * math.exp(-t / .09)
        plop = math.sin(math.tau * 380 * t * (1 + t * 6)) * math.exp(-t / .03) * .5
        drips = 0.0
        for at, f in [(.13, 1300), (.19, 1700), (.27, 1100), (.33, 1500)]:
            dt = t - at
            if 0 <= dt < .03:
                drips += .12 * math.sin(math.tau * f * dt * (1 + dt * 20)) * math.exp(-dt / .007)
        return (lo(n) * .9 + mid(n) * .6) * env + plop + drips
    effect('stone_splash', .45, splash, 31)


def bird_effects():
    """Snow vulture (level 6): hoarse falling screech when it throws, soft thud of a snowball."""
    band, hiss = Biquad('band', 1800, 1.2), Biquad('high', 2500)

    def screech(t, rng):
        # falls from 1350 to 700 Hz, with a throaty wobble
        phase = math.tau * (1350 * t - 325 * t * t / .9) + 60 / 55 * (1 - math.cos(t * 55))
        tone = sum(math.sin(phase * h) / h for h in (1, 2, 3, 4)) * .55
        rasp = band(rng.uniform(-1, 1)) * (.6 + .4 * math.sin(math.tau * 70 * t))
        env = min(1.0, t / .03) * math.exp(-max(0.0, t - .15) / .35)
        return (tone * (.7 + .3 * math.sin(math.tau * 31 * t)) + rasp * .8 + hiss(rng.uniform(-1, 1)) * .1) * env
    effect('bird_screech', .9, screech, 41)

    lo, crunch = Biquad('low', 300), Biquad('band', 2200, .9)

    def thump(t, rng):
        n = rng.uniform(-1, 1)
        body = lo(n) * 2.2 * min(1.0, t / .004) * math.exp(-t / .05)
        grit = crunch(n) * .35 * math.exp(-t / .09) * (.5 + .5 * math.sin(t * 900) ** 2)
        return body + grit
    effect('snow_thump', .3, thump, 43)


def wraith_effects():
    """Ice wraith (level 6): rising grinding growl while it winds up, heavy ice slam on impact."""
    grind, rumble = Biquad('band', 420, 1.5), Biquad('low', 160)

    def growl(t, rng):
        k = min(t / 1.2, 1.0)
        # low voice rising from 55 to 85 Hz, roughened by creaking ice
        phase = math.tau * (55 * t + 12.5 * t * t) + 1.5 * math.sin(t * 23)
        voice = sum(math.sin(phase * h) / h for h in (1, 2, 3, 5)) * .5
        creak = grind(rng.uniform(-1, 1)) * (.5 + .5 * math.sin(math.tau * 9 * t) ** 8) * 1.4
        env = min(1.0, t / .15) * (.45 + .55 * k) * min(1.0, (1.3 - t) / .1)
        return (voice + creak + rumble(rng.uniform(-1, 1)) * .8) * env
    effect('wraith_growl', 1.3, growl, 51)

    boom, crack, debris = Biquad('low', 120), Biquad('band', 2600, 1.1), Biquad('band', 5200, 2.0)

    def slam(t, rng):
        n = rng.uniform(-1, 1)
        body = boom(n) * 5.0 * min(1.0, t / .003) * math.exp(-t / .18)
        thud = math.sin(math.tau * 48 * t * (1 - t)) * math.exp(-t / .12) * .9
        shatter = crack(n) * .7 * math.exp(-t / .05)
        tinkle = 0.0
        for at, f in [(.09, 3100), (.14, 4300), (.2, 3700), (.27, 5100), (.35, 2900), (.42, 4700)]:
            dt = t - at
            if 0 <= dt < .05:
                tinkle += .18 * math.sin(math.tau * f * dt) * math.exp(-dt / .012)
        return body + thud + shatter + debris(n) * .12 * math.exp(-t / .3) + tinkle
    effect('wraith_slam', .8, slam, 53)


def jaguar_effects():
    """Jaguar (level 1): rasping growl while it crouches, short snarl when it leaps."""
    throat, rasp = Biquad('low', 260), Biquad('band', 900, 0.9)

    def growl(t, rng):
        # Jaguars "sawing": rough low pulses, about four per second, getting louder.
        k = min(t / 0.8, 1.0)
        pulse = (.35 + .65 * max(0.0, math.sin(math.tau * 4.2 * t)) ** 2)
        phase = math.tau * (70 * t + 8 * t * t) + 2.0 * math.sin(t * 31)
        voice = sum(math.sin(phase * h) / h for h in (1, 2, 3, 4, 6)) * .45
        noise = rasp(rng.uniform(-1, 1)) * 1.6 + throat(rng.uniform(-1, 1)) * .9
        env = min(1.0, t / .08) * (.5 + .5 * k) * min(1.0, (1.0 - t) / .08)
        return (voice + noise) * pulse * env
    effect('jaguar_growl', 1.0, growl, 61)

    hiss, chest = Biquad('band', 2200, 0.7), Biquad('low', 300)

    def roar(t, rng):
        n = rng.uniform(-1, 1)
        phase = math.tau * (140 * t - 60 * t * t)
        voice = sum(math.sin(phase * h) / h for h in (1, 2, 3, 5)) * .6
        env = min(1.0, t / .02) * math.exp(-t / .22)
        return (voice + hiss(n) * 1.2 + chest(n) * .8) * env
    effect('jaguar_roar', .55, roar, 67)


# Sounds of a shouting male voice: formants F1, F2, F3 (Hz), voiced loudness, hiss (fricative).
PHONES = {
    'w': ((300, 700, 2200), .45, 0.0),
    'u': ((320, 800, 2300), 1.0, 0.0),
    'z': ((350, 1600, 2600), .35, .9),
    'e': ((500, 1500, 2500), .75, 0.0),   # unstressed "e" (schwa)
    'b': ((300, 900, 2300), .03, 0.0),    # lips closed, released with a burst
    'a': ((780, 1250, 2550), 1.0, 0.0),
    '_': ((500, 1500, 2500), 0.0, 0.0),   # breath pause
}

# Chant "WUU-ze BAA-ba, WUU-ze BAA-ba!": (sound, seconds, pitch factor), spoken CHANT_SPEED times faster
CHANT_SPEED = 1.6
CHANT = [('w', .06, 1.0), ('u', .30, 1.15), ('z', .10, 1.0), ('e', .13, .95), ('b', .06, 1.0),
         ('a', .30, 1.25), ('b', .06, 1.05), ('a', .18, 1.0), ('_', .14, 1.0),
         ('w', .06, 1.05), ('u', .30, 1.22), ('z', .10, 1.05), ('e', .13, 1.0), ('b', .06, 1.05),
         ('a', .36, 1.35), ('b', .06, 1.1), ('a', .30, 1.0)]


def war_cry_effects():
    """Tribal archers (tree return): war cry when they spot the player, "Wuuze baaba, wuuze baaba!".

    Formant voice: a bright glottal pulse train (pitch of a shout, jitter, vibrato) through
    three parallel resonances that glide from sound to sound, hiss for the "z", a lip burst
    after each "b". Two voices (pitch), so two archers don't sound alike.
    """
    keys, bursts, t = [], [], 0.0
    for name, dur, pitch in CHANT:
        f, amp, fric = PHONES[name]
        dur /= CHANT_SPEED
        edge = min(.018, dur / 3)
        keys.append((t + edge, f, pitch, amp, fric))
        keys.append((t + dur - edge, f, pitch, amp, fric))
        t += dur
        if name == 'b':
            bursts.append(t)
    keys.append((t + .08, PHONES['a'][0], .85, 0.0, 0.0))
    length = t + .1

    def at(t):
        if t <= keys[0][0]:
            return keys[0][1], keys[0][2], keys[0][3] * t / keys[0][0], 0.0
        for (t0, f0, p0, a0, h0), (t1, f1, p1, a1, h1) in zip(keys, keys[1:]):
            if t <= t1:
                k = (t - t0) / (t1 - t0)
                return [x + (y - x) * k for x, y in zip(f0, f1)], p0 + (p1 - p0) * k, a0 + (a1 - a0) * k, h0 + (h1 - h0) * k
        return keys[-1][1], keys[-1][2], 0.0, 0.0

    def voice(name, base, seed):
        state = {'phase': 0.0, 'jit': 0.0, 'filters': None}
        breath, hiss, pop = Biquad('band', 1800, .6), Biquad('band', 5200, 1.2), Biquad('low', 1500)

        def sample(t, rng):
            f, pitch, amp, fric = at(t)
            if int(t * RATE) % 32 == 0:
                state['jit'] = state['jit'] * .7 + rng.uniform(-1, 1) * .3
                old = state['filters']
                new = [Biquad('band', f[0], 5), Biquad('band', f[1], 7), Biquad('band', f[2], 9)]
                if old:
                    for o, n in zip(old, new):
                        n.x1, n.x2, n.y1, n.y2 = o.x1, o.x2, o.y1, o.y2
                state['filters'] = new
            f0 = base * pitch * (1 + .02 * math.sin(math.tau * 5.5 * t) + .02 * state['jit'])
            state['phase'] += math.tau * f0 / RATE
            ph = state['phase']
            # strained, bright source: harmonics up to ~5 kHz, slight roughness
            src = sum(math.sin(ph * h) / h ** .85 for h in range(1, int(5000 / f0) + 1))
            src *= 1 + .25 * math.sin(ph * .5)
            src += rng.uniform(-1, 1) * .8
            f1, f2, f3 = state['filters']
            n = rng.uniform(-1, 1)
            out = (f1(src) + f2(src) * .75 + f3(src) * .35 + breath(n) * .25) * amp
            out += hiss(n) * fric * (.6 + .4 * math.sin(ph))   # voiced "z": hiss buzzes with the voice
            for b in bursts:
                if 0 <= t - b < .02:
                    out += pop(n) * 2.5 * math.exp(-(t - b) / .004)
            return out
        effect(name, length, sample, seed)

    voice('war_cry', 230, 81)
    voice('war_cry_2', 265, 83)


def shout_effects():
    """James swinging his club (level 9): one short, wordless, strained shout ("Haaa!").

    Same formant voice as above, but deep and rough: a breath of "h", then an open "a" whose
    pitch jumps up and falls off again, with the mouth closing a little at the end.
    """
    def lerp(points, t):
        for (t0, a), (t1, b) in zip(points, points[1:]):
            if t <= t1:
                return a + (b - a) * max(0.0, (t - t0) / (t1 - t0))
        return points[-1][1]

    def voice(name, base, length, seed):
        pitch = [(0, .8), (.09, 1.35), (.2, 1.5), (.62 * length, 1.25), (length, .72)]
        loud = [(0, 0), (.05, .25), (.1, 1.0), (.55 * length, .85), (.8 * length, .4), (length, 0)]
        air = [(0, 0), (.025, .9), (.09, .35), (.6 * length, .25), (length, 0)]
        form = [[(0, 620), (.1, 800), (.6 * length, 760), (length, 560)],
                [(0, 1150), (.1, 1280), (.6 * length, 1200), (length, 1000)],
                [(0, 2450), (length, 2500)], [(0, 3400), (length, 3350)]]
        state = {'phase': 0.0, 'jit': 0.0, 'filters': None}

        def sample(t, rng):
            if state['filters'] is None or int(t * RATE) % 32 == 0:
                state['jit'] = state['jit'] * .8 + rng.uniform(-1, 1) * .2
                new = [Biquad('band', lerp(f, t), q) for f, q in zip(form, (4, 6, 8, 8))]
                if state['filters']:
                    for o, n in zip(state['filters'], new):
                        n.x1, n.x2, n.y1, n.y2 = o.x1, o.x2, o.y1, o.y2
                state['filters'] = new
            state['phase'] += math.tau * base * lerp(pitch, t) * (1 + .035 * state['jit']) / RATE
            ph = state['phase']
            top = int(5200 / (base * 1.5))
            src = sum(math.sin(ph * h) / h ** .9 for h in range(1, top + 1))
            src *= 1 + .4 * math.sin(ph * .5) + .3 * state['jit']   # growl in the throat
            x = src * lerp(loud, t) + rng.uniform(-1, 1) * 1.6 * lerp(air, t) * (.6 + .4 * math.sin(ph))
            return math.tanh(1.3 * sum(f(x) * g for f, g in zip(state['filters'], (1, .8, .45, .25))))
        effect(name, length, sample, seed)

    voice('james_shout', 128, .62, 91)
    voice('james_shout_2', 140, .5, 92)


def write(name, seconds, sample):
    rng = random.Random(731)
    data = bytearray()
    for i in range(int(seconds * 22050)):
        t = i / 22050
        value = max(-1, min(1, sample(t, rng)))
        data.extend(struct.pack("<h", int(value * 23000)))
    with wave.open(str(ROOT / (name + ".wav")), "wb") as out:
        out.setparams((1, 2, 22050, 0, "NONE", "not compressed"))
        out.writeframes(data)


if __name__ == "__main__":
    ROOT.mkdir(parents=True, exist_ok=True)
    if '--bird-only' in sys.argv:
        bird_effects()
        sys.exit(0)
    if '--wraith-only' in sys.argv:
        wraith_effects()
        sys.exit(0)
    if '--jaguar-only' in sys.argv:
        jaguar_effects()
        sys.exit(0)
    if '--cry-only' in sys.argv:
        war_cry_effects()
        sys.exit(0)
    if '--shout-only' in sys.argv:
        shout_effects()
        sys.exit(0)
    for surface in ['earth', 'wood', 'stone', 'water']:
        for variant in range(3):
            foley(surface, variant)
            foley(surface, variant, landing=True)
    if '--foley-only' in sys.argv:
        sys.exit(0)
    stone_effects()
    if '--stones-only' in sys.argv:
        sys.exit(0)
    bird_effects()
    wraith_effects()
    jaguar_effects()
    war_cry_effects()
    shout_effects()
    write("jungle_call", 1.4, lambda t, r: math.sin(math.tau*(1600*t+95*math.sin(t*18))) * max(0, math.sin(t*13))**8 * math.sin(math.pi*t/1.4)**2 * .14)
    write("water_flow", 4.0, lambda t, r: r.uniform(-1,1)*.18*(.75+.15*math.sin(t*3)+.1*math.sin(t*7)))
