# Música del juego sintetizada (propia, sin bancos externos) y grillos.
#   cd tools/sonidos && python3 musica.py        (necesita numpy, scipy y ffmpeg con libvorbis)
# Instrumentos: guitarra punteada (Karplus-Strong), piano (parciales inarmónicos), fondos, cuerdas,
# metal, tambores y reverberación por convolución. Salida OGG estéreo en assets/audio/.
#   Exploración (piezas de ~2 min que no se repiten en bucle; entre una y otra hay silencio):
#     musica, musica_2 (general), musica_refugio, musica_poblado, musica_peligro (zonas rojas), musica_bunker
#   Capas en bucle: musica_tension (te han visto), musica_combate (peligro grande)
#   Avisos: aviso_peligro, victoria
import numpy as np, subprocess, os, wave
from scipy.signal import lfilter, fftconvolve, butter, sosfilt

SR = 32000
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../assets/audio')


def hz(m): return 440.0 * 2 ** ((m - 69) / 12.0)


def tt(d): return np.arange(int(SR * d)) / SR


def lowpass(x, f, order=2):
    return sosfilt(butter(order, min(f, SR * 0.45), 'low', fs=SR, output='sos'), x)


def highpass(x, f, order=2):
    return sosfilt(butter(order, f, 'high', fs=SR, output='sos'), x)


def bandpass(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, hi], 'band', fs=SR, output='sos'), x)


class Mix:
    def __init__(self, seconds):
        self.n = int(SR * seconds)
        self.L = np.zeros(self.n)
        self.R = np.zeros(self.n)

    def add(self, sig, t0, pan=0.0, gain=1.0):
        i = int(t0 * SR)
        if i >= self.n or i < 0:
            return
        s = sig[: self.n - i] * gain
        a = np.cos((pan + 1) * np.pi / 4)
        b = np.sin((pan + 1) * np.pi / 4)
        self.L[i:i + len(s)] += s * a
        self.R[i:i + len(s)] += s * b


# ------------------------------------------------------------------ instrumentos
def guitar(f, dur=2.5, bright=0.5, sustain=2.2, rng=None):
    """Cuerda punteada: Karplus-Strong con caja suave."""
    rng = rng or np.random.default_rng(int(f * 10))
    N = max(2, int(round(SR / f - 0.5)))
    n = int(SR * dur)
    exc = rng.uniform(-1, 1, N)
    exc = lowpass(np.concatenate([exc, np.zeros(64)]), 1500 + 6000 * bright)[:N]
    x = np.zeros(n)
    x[:N] = exc
    g = 10 ** (-3.0 / (f * sustain))
    a = np.zeros(N + 2)
    a[0] = 1.0
    a[N] = -0.5 * g
    a[N + 1] = -0.5 * g
    y = lfilter([1.0], a, x)
    y = lowpass(y, 4500) + 0.25 * bandpass(y, 90, 260)   # cuerpo de la caja
    rel = np.ones(n)
    k = int(SR * 0.08)
    rel[-k:] = np.linspace(1, 0, k)
    return y * rel


def piano(f, dur=2.0, vel=0.7):
    n = int(SR * (dur + 0.6))
    x = np.arange(n) / SR
    B = 0.00035
    out = np.zeros(n)
    for k in range(1, 11):
        fk = k * f * np.sqrt(1 + B * k * k)
        if fk > SR * 0.42:
            break
        amp = (1.0 / k ** 1.25) * (0.55 + 0.45 * vel) ** (k * 0.35)
        dec = (0.6 + 0.35 * k) * (f / 260.0) ** 0.45
        for det in (-0.6, 0.6):   # dos cuerdas casi afinadas: el batido le da vida
            out += amp * 0.5 * np.sin(2 * np.pi * fk * (1 + det / 1731.0) * x + k) * np.exp(-x * dec)
    att = np.minimum(x / 0.004, 1.0)
    end = np.clip((dur + 0.6 - x) / 0.6, 0, 1) ** 2
    hammer = lowpass(np.random.default_rng(int(f)).uniform(-1, 1, n), 2500) * np.exp(-x * 120) * 0.15
    return (out * att + hammer) * end * vel


def pad(freqs, dur, attack=1.8, release=2.2, bright=0.35, seed=0):
    n = int(SR * (dur + release))
    x = np.arange(n) / SR
    out = np.zeros(n)
    rng = np.random.default_rng(seed)
    for f in freqs:
        for det in (-7, 0, 7):
            ff = f * 2 ** (det / 1200.0)
            ph = rng.uniform(0, 6.28)
            vib = 0.0015 * np.sin(2 * np.pi * rng.uniform(0.15, 0.35) * x)
            for k in range(1, 9):
                if ff * k > 5000:
                    break
                out += (1.0 / k ** (2.2 - bright * 1.4)) * np.sin(2 * np.pi * ff * k * x * (1 + vib) + ph * k)
    e = np.minimum(x / attack, 1.0) * np.clip((dur + release - x) / release, 0, 1)
    swell = 0.85 + 0.15 * np.sin(2 * np.pi * x / 7.0)
    return out * e * swell / (len(freqs) * 3)


def strings(f, dur, attack=0.012, decay=0.16, bright=0.8):
    n = int(SR * (dur + 0.25))
    x = np.arange(n) / SR
    out = np.zeros(n)
    for det in (-5, 5):
        ff = f * 2 ** (det / 1200.0)
        for k in range(1, 14):
            if ff * k > 7000:
                break
            out += (1.0 / k ** (1.6 - bright * 0.6)) * np.sin(2 * np.pi * ff * k * x)
    e = np.minimum(x / attack, 1.0) * (0.35 + 0.65 * np.exp(-x / decay)) * np.clip((dur + 0.25 - x) / 0.25, 0, 1)
    return lowpass(out * e, 3500) * 0.5


def brass(freqs, dur, attack=0.06):
    n = int(SR * (dur + 0.5))
    x = np.arange(n) / SR
    out = np.zeros(n)
    for f in freqs:
        for k in range(1, 12):
            if f * k > 6000:
                break
            open_ = np.minimum(x / (attack * 2), 1.0)   # se abre el timbre al entrar
            out += (1.0 / k ** (2.4 - 1.2 * open_)) * np.sin(2 * np.pi * f * k * x + 0.002 * np.sin(2 * np.pi * 5 * x))
    e = np.minimum(x / attack, 1.0) * np.clip((dur + 0.5 - x) / 0.5, 0, 1)
    return lowpass(out * e, 3000) / len(freqs)


def metal(f, dur=3.0, seed=0):
    """Golpe metálico lejano (parciales inarmónicos)."""
    n = int(SR * dur)
    x = np.arange(n) / SR
    out = np.zeros(n)
    for r, a, d in ((1.0, 1.0, 1.2), (2.76, 0.6, 2.0), (5.4, 0.35, 3.1), (8.93, 0.2, 4.5), (13.3, 0.1, 6.0)):
        out += a * np.sin(2 * np.pi * f * r * x) * np.exp(-x * d)
    return out * np.minimum(x / 0.002, 1)


def drop(f=1800):
    x = tt(0.25)
    return np.sin(2 * np.pi * (f + 900 * np.exp(-x * 40)) * x) * np.exp(-x * 28)


def taiko(gain=1.0, seed=0):
    x = tt(1.2)
    body = np.sin(2 * np.pi * (42 * x + 30 / 9.0 * (1 - np.exp(-x * 9)))) * np.exp(-x * 5.5)
    skin = lowpass(np.random.default_rng(seed).uniform(-1, 1, len(x)), 900) * np.exp(-x * 30)
    return (body + 0.6 * skin) * gain


def kick(gain=1.0):
    x = tt(0.45)
    return np.sin(2 * np.pi * (50 * x + 90 / 18.0 * (1 - np.exp(-x * 18)))) * np.exp(-x * 9) * gain


def snare(gain=1.0, seed=0):
    x = tt(0.35)
    nz = bandpass(np.random.default_rng(seed).uniform(-1, 1, len(x)), 1200, 7000) * np.exp(-x * 16)
    return (nz + 0.5 * np.sin(2 * np.pi * 185 * x) * np.exp(-x * 30)) * gain


def hat(gain=1.0, seed=0, open_=False):
    x = tt(0.3)
    nz = highpass(np.random.default_rng(seed).uniform(-1, 1, len(x)), 7000) * np.exp(-x * (14 if open_ else 55))
    return nz * gain


def shaker(gain=1.0, seed=0):
    x = tt(0.12)
    return bandpass(np.random.default_rng(seed).uniform(-1, 1, len(x)), 4000, 9000) * np.sin(np.pi * x / 0.12) ** 2 * gain


def swell_noise(dur):
    x = tt(dur)
    return highpass(np.random.default_rng(5).uniform(-1, 1, len(x)), 2500) * (x / dur) ** 3


# ------------------------------------------------------------------ mezcla final
def reverb(mix, t60=2.6, wet=0.3, seed=1):
    n = int(SR * t60)
    x = np.arange(n) / SR
    rng = np.random.default_rng(seed)
    out = []
    for ch in (mix.L, mix.R):
        ir = rng.uniform(-1, 1, n) * np.exp(-6.9 * x / t60)
        ir = lowpass(ir, 5000) + lowpass(ir, 1200) * 0.6
        ir[: int(SR * 0.018)] = 0
        ir /= np.sqrt(np.sum(ir ** 2))
        out.append(ch + wet * fftconvolve(ch, ir)[: len(ch)])
    mix.L, mix.R = out


def master(mix, peak=0.89, fade_in=0.0, fade_out=0.0):
    for name in ('L', 'R'):
        s = getattr(mix, name)
        s = highpass(s, 35)
        setattr(mix, name, s)
    m = max(np.max(np.abs(mix.L)), np.max(np.abs(mix.R))) + 1e-9
    for name in ('L', 'R'):
        s = getattr(mix, name) / m * 1.25
        s = np.tanh(s) / np.tanh(1.25) * peak   # limitador suave
        if fade_in > 0:
            k = int(SR * fade_in)
            s[:k] *= np.linspace(0, 1, k)
        if fade_out > 0:
            k = int(SR * fade_out)
            s[-k:] *= np.linspace(1, 0, k) ** 1.5
        setattr(mix, name, s)


def save_ogg(name, mix, quality=3):
    st = np.stack([mix.L, mix.R], axis=1)
    pcm = (np.clip(st, -1, 1) * 32767).astype('<i2').tobytes()
    path = os.path.join(OUT, name + '.ogg')
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 's16le', '-ar', str(SR), '-ac', '2', '-i', '-',
                    '-c:a', 'libvorbis', '-q:a', str(quality), path], input=pcm, check=True)
    print(name, '%.1f s' % (mix.n / SR), '%d KB' % (os.path.getsize(path) // 1024))


def loop_render(build, seconds, t60=2.6, wet=0.3):
    """Bucle sin costura: se toca dos veces y se queda la segunda vuelta (lleva la cola de la primera)."""
    mix = Mix(seconds * 2)
    build(mix, 0.0)
    build(mix, seconds)
    reverb(mix, t60, wet)
    k = int(SR * seconds)
    mix.L = mix.L[k:k * 2]
    mix.R = mix.R[k:k * 2]
    mix.n = k
    return mix


# ------------------------------------------------------------------ composición
SCALES = {'minor': [0, 2, 3, 5, 7, 8, 10], 'major': [0, 2, 4, 5, 7, 9, 11], 'dorian': [0, 2, 3, 5, 7, 9, 10],
          'phrygian': [0, 1, 3, 5, 7, 8, 10]}


def scale_notes(root, mode, lo, hi):
    out = []
    for m in range(lo, hi + 1):
        if (m - root) % 12 in SCALES[mode]:
            out.append(m)
    return out


def melody(rng, chords, root, mode, beats_per_chord=4, lo=64, hi=81, rhythm_bank=None, rest=0.15, start=None):
    """Melodía con motivos: ritmo elegido de un repertorio y notas del acorde en los tiempos fuertes."""
    rhythm_bank = rhythm_bank or [[2, 1, 1], [1.5, 0.5, 2], [1, 1, 2], [3, 1], [1, 0.5, 0.5, 2], [4]]
    pool = scale_notes(root, mode, lo, hi)
    notes = []
    cur = start if start is not None else pool[len(pool) // 2]
    t = 0.0
    for ch in chords:
        rh = rhythm_bank[rng.integers(len(rhythm_bank))]
        tones = [n for n in pool if (n - ch[0]) % 12 in [(c - ch[0]) % 12 for c in ch]]
        for i, d in enumerate(rh):
            if i == 0:   # tiempo fuerte: la nota del acorde más cercana
                cur = min(tones, key=lambda n: abs(n - cur) + rng.uniform(0, 2.5))
            else:
                idx = pool.index(min(pool, key=lambda n: abs(n - cur)))
                idx = int(np.clip(idx + rng.choice([-2, -1, -1, 1, 1, 2]), 0, len(pool) - 1))
                cur = pool[idx]
            if rng.uniform() > rest or i == 0:
                notes.append((t, cur, d))
            t += d
        t = round(t / beats_per_chord + 0.4999) * beats_per_chord if t % beats_per_chord else t
    return notes


def vary(notes, rng, amount=0.3, up=0):
    out = []
    for (t, m, d) in notes:
        if rng.uniform() < amount:
            m += rng.choice([-2, -1, 1, 2])
        out.append((t, m + up, d))
    return out


def arpeggio(mix, chord, t0, beat, pattern, octave_base=40, gain=0.32, rng=None, bright=0.45, pan=-0.25):
    """Guitarra punteada: patrón de índices sobre el acorde (0 = bajo)."""
    notes = sorted(chord)
    bass = notes[0]
    while bass > octave_base + 12:
        bass -= 12
    while bass < octave_base:
        bass += 12
    up = [n for n in notes]
    while up[0] < bass + 7:
        up = [n + 12 for n in up]
    seq = [bass] + up
    for i, p in enumerate(pattern):
        if p is None:
            continue
        m = seq[p % len(seq)]
        mix.add(guitar(hz(m), 2.6, bright, 2.4 if p == 0 else 1.8, rng), t0 + i * beat / 2, pan, gain * (1.1 if i == 0 else 0.85))


def strum(mix, chord, t0, down=True, gain=0.25, rng=None, pan=-0.2):
    notes = sorted(chord)
    while notes[0] < 43:
        notes = [n + 12 for n in notes]
    voicing = [notes[0], notes[1] + 12 if len(notes) > 1 else notes[0] + 7, notes[0] + 12, notes[-1] + 12]
    order = voicing if down else voicing[::-1]
    for i, m in enumerate(order):
        mix.add(guitar(hz(m), 1.4, 0.38, 1.0, rng), t0 + i * 0.014, pan, gain * (1.0 if down else 0.6))


def chord_from(root, kind):
    return [root, root + (3 if kind == 'm' else 4), root + 7]


def prog(text):
    """'A:m F C G' -> acordes midi en la octava 3-4."""
    names = {'C': 48, 'C#': 49, 'Db': 49, 'D': 50, 'D#': 51, 'Eb': 51, 'E': 52, 'F': 53, 'F#': 54, 'G': 55, 'G#': 56, 'Ab': 56, 'A': 57, 'Bb': 58, 'B': 59}
    out = []
    for tok in text.split():
        kind = 'm' if tok.endswith('m') else 'M'
        r = names[tok.rstrip('m')]
        out.append(chord_from(r, kind))
    return out


# ================================================================== piezas
def exploracion_general(name, seed, root, mode, bpm, a_text, b_text, lead='piano'):
    rng = np.random.default_rng(seed)
    beat = 60.0 / bpm
    bar = beat * 4
    A = prog(a_text)
    B = prog(b_text)
    # forma: intro(4) A(8) B(8) pausa(4) A'(8) final(4) = 36 compases
    plan = [('intro', A[:4])] + [('A', A + A)] + [('B', B + B)] + [('break', A[:4])] + [('A2', A + A)] + [('outro', [A[0], A[0], A[0], A[0]])]
    total = sum(len(c) for _, c in plan) * bar + 6
    mix = Mix(total)
    melA = melody(rng, A + A, root, mode, lo=root + 12 + 7, hi=root + 12 + 24)
    melB = melody(rng, B + B, root, mode, lo=root + 12 + 9, hi=root + 12 + 26, rhythm_bank=[[2, 2], [1, 1, 2], [3, 1], [4], [2, 1, 1]])
    pat = [0, 2, 3, 1, 2, 3, 1, 2]
    t = 0.0
    for sec, chords in plan:
        for ci, ch in enumerate(chords):
            t0 = t + ci * bar
            mix.add(pad([hz(n - 12) for n in ch], bar, 1.5, 2.0, 0.25, seed + ci), t0, 0.15, 0.16 if sec != 'break' else 0.1)
            if sec in ('A', 'B', 'A2', 'intro'):
                arpeggio(mix, ch, t0, beat, pat if sec != 'intro' else [0, None, 3, None, 2, None, 3, None], 40, 0.3, rng)
            if sec == 'break':
                mix.add(piano(hz(ch[0] - 12), bar * 0.9, 0.45), t0, 0.1, 0.35)
            if sec == 'outro' and ci == 0:
                mix.add(guitar(hz(ch[0] - 12), 6, 0.3, 4), t0, -0.2, 0.4)
        mel = {'A': melA, 'B': melB, 'A2': vary(melA, rng, 0.25, 12 if lead == 'guitar' else 0)}.get(sec)
        if mel:
            for (b0, m, d) in mel:
                if lead == 'piano':
                    mix.add(piano(hz(m), d * beat, 0.55 + 0.15 * rng.uniform()), t + b0 * beat, 0.2, 0.42)
                else:
                    mix.add(guitar(hz(m), d * beat + 1.0, 0.75, 2.6, rng), t + b0 * beat, 0.25, 0.42)
        if sec == 'break':   # notas sueltas en lo alto, como gotas
            for k in range(6):
                m = rng.choice(scale_notes(root, mode, root + 24, root + 36))
                mix.add(piano(hz(m), 1.5, 0.35), t + k * bar * 0.66 + 0.3, 0.4, 0.25)
        t += len(chords) * bar
    reverb(mix, 2.8, 0.35, seed)
    master(mix, 0.85, 2.0, 5.0)
    save_ogg(name, mix)


def refugio():
    rng = np.random.default_rng(21)
    bpm = 62
    beat = 60.0 / bpm
    bar = beat * 4
    A = prog('C Am F G')
    B = prog('F G Em Am')
    plan = [('intro', A), ('A', A + B), ('B', B + A), ('A2', A + B), ('outro', [A[0], A[0]])]
    total = sum(len(c) for _, c in plan) * bar + 6
    mix = Mix(total)
    melA = melody(rng, A + B, 48, 'major', lo=67, hi=84, rhythm_bank=[[2, 1, 1], [3, 1], [1, 1, 2], [4], [2, 2]])
    melB = melody(rng, B + A, 48, 'major', lo=69, hi=86, rhythm_bank=[[2, 2], [1, 1, 1, 1], [3, 1], [4]])
    t = 0.0
    for sec, chords in plan:
        for ci, ch in enumerate(chords):
            t0 = t + ci * bar
            mix.add(pad([hz(n - 12) for n in ch] + [hz(ch[0] - 24)], bar, 2.0, 2.4, 0.2, 21 + ci), t0, 0.0, 0.2)
            # piano: bajo y acorde partido suave
            mix.add(piano(hz(ch[0] - 12), bar * 0.95, 0.4), t0, -0.1, 0.3)
            for k, n in enumerate([ch[1], ch[2], ch[0] + 12]):
                mix.add(piano(hz(n), beat * 2.5, 0.3), t0 + beat * (1 + k), -0.15, 0.2)
            if sec in ('B', 'A2'):   # guitarra a contratiempo
                for k in (1, 3):
                    mix.add(guitar(hz(ch[2] + 12), 1.5, 0.35, 1.6, rng), t0 + beat * k + beat * 0.5, -0.45, 0.16)
        mel = {'A': melA, 'B': melB, 'A2': vary(melA, rng, 0.2)}.get(sec)
        if mel:
            for (b0, m, d) in mel:
                mix.add(piano(hz(m), d * beat, 0.5 + 0.2 * rng.uniform()), t + b0 * beat, 0.25, 0.45)
        t += len(chords) * bar
    reverb(mix, 3.0, 0.38, 21)
    master(mix, 0.85, 2.5, 6.0)
    save_ogg('musica_refugio', mix)


def poblado():
    rng = np.random.default_rng(33)
    bpm = 92
    beat = 60.0 / bpm
    bar = beat * 4
    A = prog('G D Em C')
    B = prog('C D G Em')
    plan = [('intro', A), ('A', A + A), ('B', B + B), ('A', A + A), ('B2', B + A), ('outro', [A[0]])]
    total = sum(len(c) for _, c in plan) * bar + 5
    mix = Mix(total)
    melA = melody(rng, A + A, 55, 'major', lo=71, hi=88, rhythm_bank=[[1, 1, 2], [1, 0.5, 0.5, 2], [2, 1, 1], [0.5, 0.5, 1, 2]])
    melB = melody(rng, B + B, 55, 'major', lo=72, hi=88, rhythm_bank=[[2, 2], [1, 1, 1, 1], [1.5, 0.5, 2]])
    strum_pat = [(0, True), (1, True), (1.5, False), (2.5, False), (3, True), (3.5, False)]
    t = 0.0
    for sec, chords in plan:
        for ci, ch in enumerate(chords):
            t0 = t + ci * bar
            mix.add(pad([hz(n - 12) for n in ch], bar, 1.0, 1.5, 0.15, 33 + ci), t0, 0.0, 0.1)
            if sec == 'outro':
                strum(mix, ch, t0, True, 0.3, rng)
                continue
            for b0, dn in strum_pat:
                strum(mix, ch, t0 + b0 * beat, dn, 0.22, rng)
            mix.add(guitar(hz(ch[0] - 12), 1.2, 0.3, 1.2, rng), t0, 0.0, 0.3)
            mix.add(guitar(hz(ch[2] - 12), 1.2, 0.3, 1.2, rng), t0 + beat * 2, 0.0, 0.25)
            if sec != 'intro':
                for k in range(8):
                    mix.add(shaker(0.05 if k % 2 else 0.08, k + ci), t0 + k * beat / 2, 0.5)
                mix.add(kick(0.35), t0, 0)
                mix.add(kick(0.25), t0 + beat * 2, 0)
        mel = {'A': melA, 'B': melB, 'B2': vary(melB, rng, 0.3)}.get(sec)
        if mel:
            for (b0, m, d) in mel:   # mandolina: punteo brillante con trémolo en las notas largas
                if d >= 2:
                    for r in range(int(d * 4)):
                        mix.add(guitar(hz(m), 0.5, 0.9, 0.6, rng), t + (b0 + r * 0.25) * beat, 0.3, 0.22 * (1 - r / (d * 6)))
                else:
                    mix.add(guitar(hz(m), d * beat + 0.6, 0.9, 1.2, rng), t + b0 * beat, 0.3, 0.38)
        t += len(chords) * bar
    mix.L = lowpass(mix.L, 7000)
    mix.R = lowpass(mix.R, 7000)
    reverb(mix, 2.2, 0.28, 33)
    master(mix, 0.85, 1.0, 4.0)
    save_ogg('musica_poblado', mix)


def peligro():
    rng = np.random.default_rng(44)
    bar = 4.0
    chords = prog('Em F Em Dm Em F G F')
    total = 30 * bar + 8
    mix = Mix(total)
    t = 0.0
    for i in range(30):
        ch = chords[i % len(chords)]
        mix.add(pad([hz(n - 12) for n in ch] + [hz(40)], bar, 2.5, 3.0, 0.1, 44 + i), t, 0.0, 0.22)
        if i % 2 == 0:   # piano grave y suelto
            mix.add(piano(hz(ch[0] - 24), 3.5, 0.5), t + rng.uniform(0, 1), -0.2, 0.4)
        if i % 3 == 1:   # segunda menor arriba: inquieta
            m = ch[0] + 24
            mix.add(piano(hz(m), 2.0, 0.3), t + 1.5, 0.4, 0.2)
            mix.add(piano(hz(m + 1), 2.0, 0.25), t + 2.3, 0.45, 0.17)
        if i % 4 == 3:
            mix.add(metal(rng.uniform(180, 260), 4.0), t + rng.uniform(0, 3), rng.uniform(-0.8, 0.8), 0.12)
        if 12 <= i < 22:   # latido en la parte central
            for k in (0, 0.35):
                mix.add(kick(0.3), t + k, 0)
                mix.add(kick(0.3), t + 2 + k, 0)
        t += bar
    reverb(mix, 3.6, 0.45, 44)
    master(mix, 0.8, 4.0, 7.0)
    save_ogg('musica_peligro', mix)


def bunker():
    rng = np.random.default_rng(55)
    total = 110.0
    mix = Mix(total)
    x = tt(total)
    drone = (np.sin(2 * np.pi * 55 * x) + 0.5 * np.sin(2 * np.pi * 82.4 * x + 1) + 0.3 * np.sin(2 * np.pi * 110.6 * x)) * (0.6 + 0.4 * np.sin(2 * np.pi * x / 13))
    air = lowpass(rng.uniform(-1, 1, len(x)), 400) * 2.0
    mix.add(drone * 0.18 + air * 0.25, 0, 0)
    mix.add(highpass(lowpass(rng.uniform(-1, 1, len(x)), 3000), 800) * 0.03, 0, 0.6)
    t = 3.0
    while t < total - 6:
        r = rng.uniform()
        if r < 0.5:
            mix.add(drop(rng.uniform(1300, 2400)), t, rng.uniform(-0.9, 0.9), 0.18)
        elif r < 0.7:
            mix.add(metal(rng.uniform(120, 200), 4.0), t, rng.uniform(-0.9, 0.9), 0.14)
        elif r < 0.85:
            m = rng.choice([69, 70, 72, 75])
            mix.add(piano(hz(m), 2.5, 0.3), t, 0.3, 0.22)
        t += rng.uniform(2.5, 7.0)
    reverb(mix, 4.0, 0.5, 55)
    master(mix, 0.75, 4.0, 6.0)
    save_ogg('musica_bunker', mix)


# ------------------------------------------------------------------ capas en bucle
def tension():
    bpm = 80
    beat = 60.0 / bpm
    bar = beat * 4
    seconds = bar * 8   # 24 s

    def build(mix, off):
        rng = np.random.default_rng(66)
        x = tt(seconds + 3)
        cluster = sum(np.sin(2 * np.pi * hz(m) * x + m) for m in (37, 38, 44)) * (0.55 + 0.45 * np.sin(2 * np.pi * x / seconds * 2 - 1.5))
        mix.add(lowpass(cluster, 500) * 0.12, off, 0)
        trem = (np.sin(2 * np.pi * hz(73) * x) + np.sin(2 * np.pi * hz(74) * x)) * (0.5 + 0.5 * np.sin(2 * np.pi * 11 * x)) * (x / (seconds + 3))
        mix.add(trem * 0.025, off, 0.5)
        for b in range(8):
            t0 = off + b * bar
            for k in (0, 0.28):
                mix.add(kick(0.55), t0 + k, 0)
                mix.add(kick(0.45), t0 + beat * 2 + k, 0)
            for k in range(8):   # tic apagado
                mix.add(guitar(hz(61 if k % 4 else 64), 0.3, 0.2, 0.15, rng), t0 + k * beat / 2, -0.4, 0.14)
    mix = loop_render(build, seconds, 2.6, 0.3)
    master(mix, 0.85)
    save_ogg('musica_tension', mix)


def combate():
    bpm = 104
    beat = 60.0 / bpm
    bar = beat * 4
    seconds = bar * 16
    chords = prog('Dm Bb C A Dm Bb Gm A')

    def build(mix, off):
        rng = np.random.default_rng(77)
        for b in range(16):
            t0 = off + b * bar
            ch = chords[b % len(chords)]
            r = ch[0] - 12
            # ostinato de cuerdas graves en semicorcheas
            pat = [0, 0, 12, 0, 0, 12, 7, 0, 0, 0, 12, 0, 3, 0, 7, 12]
            for k, p in enumerate(pat):
                mix.add(strings(hz(r + p - 12), beat / 4 * 0.9, 0.006, 0.09), t0 + k * beat / 4, -0.15, 0.22 if k % 4 == 0 else 0.15)
            # metales: acorde largo al empezar cada dos compases
            if b % 2 == 0:
                mix.add(brass([hz(n) for n in ch], bar * 1.8, 0.08), t0, 0.2, 0.3)
            # tambores
            for k, g in ((0, 1.0), (1.5, 0.6), (2, 0.85), (3, 0.5), (3.5, 0.7)):
                mix.add(taiko(g * 0.8, b * 7 + int(k * 2)), t0 + k * beat, rng.uniform(-0.3, 0.3))
            if b >= 4:
                for k in (1, 3):
                    mix.add(snare(0.45, b + k), t0 + k * beat, 0.1)
                for k in range(8):
                    mix.add(hat(0.12 if k % 2 else 0.18, b * 8 + k), t0 + k * beat / 2, 0.4)
            if b % 8 == 7:   # redoble al final de cada frase
                for k in range(8):
                    mix.add(taiko(0.35 + 0.08 * k, 90 + k), t0 + 2 * beat + k * beat / 4, -0.2 + 0.05 * k)
        # melodía de metales arriba en la segunda mitad
        mel = [(0, 74, 1.5), (1.5, 72, 0.5), (2, 74, 2), (4, 70, 1.5), (5.5, 69, 0.5), (6, 70, 2), (8, 72, 1.5), (9.5, 74, 0.5), (10, 76, 2), (12, 73, 4)]
        for (b0, m, d) in mel:
            mix.add(brass([hz(m)], d * beat, 0.05), off + 8 * bar + b0 * beat, 0.25, 0.32)
            mix.add(brass([hz(m)], d * beat, 0.05), off + 12 * bar + b0 * beat, 0.25, 0.3)
    mix = loop_render(build, seconds, 2.0, 0.25)
    master(mix, 0.9)
    save_ogg('musica_combate', mix)


def avisos():
    mix = Mix(4.0)
    mix.add(swell_noise(0.7) * 0.3, 0.0, 0)
    mix.add(taiko(1.0, 3), 0.7, 0)
    mix.add(brass([hz(38), hz(45), hz(50), hz(51)], 1.8, 0.03), 0.7, 0, 0.7)
    mix.add(strings(hz(74), 1.6, 0.01, 0.6), 0.7, 0.3, 0.25)
    mix.add(strings(hz(75), 1.6, 0.01, 0.6), 0.7, -0.3, 0.22)
    reverb(mix, 2.5, 0.35)
    master(mix, 0.9, 0.0, 1.0)
    save_ogg('aviso_peligro', mix)
    mix = Mix(5.0)
    for i, (m, t0) in enumerate(((62, 0.0), (66, 0.22), (69, 0.44))):
        mix.add(brass([hz(m)], 0.5, 0.03), t0, 0.1, 0.5)
    mix.add(brass([hz(50), hz(57), hz(62), hz(66), hz(69)], 2.6, 0.06), 0.66, 0, 0.8)
    mix.add(taiko(0.8, 4), 0.66, 0)
    for k, m in enumerate((74, 78, 81, 86)):
        mix.add(guitar(hz(m), 2.5, 0.8, 2.0), 0.7 + k * 0.08, 0.3, 0.2)
    reverb(mix, 2.6, 0.35)
    master(mix, 0.9, 0.0, 1.5)
    save_ogg('victoria', mix)


# ------------------------------------------------------------------ grillos (ambiente nocturno)
def grillos():
    """Varios grillos lejanos con pausas: cantos cortos y suaves, nunca un pitido seguido."""
    sr = 22050
    total = 24.0
    n = int(sr * total)
    out = np.zeros(n)
    rng = np.random.default_rng(88)
    for (f, pan_gain, start, gap) in ((3600, 1.0, 0.4, (2.5, 6.0)), (3350, 0.6, 3.1, (4.0, 9.0)), (3850, 0.45, 7.7, (6.0, 12.0))):
        t = start
        while t < total - 1.2:
            pulses = rng.integers(2, 5)   # cri-cri-cri
            for p in range(pulses):
                t0 = t + p * 0.075
                m = int(0.045 * sr)
                x = np.arange(m) / sr
                tone = np.sin(2 * np.pi * f * x) * np.sin(np.pi * x / 0.045) ** 2 * (0.6 + 0.4 * np.sin(2 * np.pi * 55 * x))
                i = int(t0 * sr)
                out[i:i + m] += tone * pan_gain
            t += pulses * 0.075 + rng.uniform(0.35, 0.9)
            if rng.uniform() < 0.35:
                t += rng.uniform(*gap)
    # suaviza el agudo (en el altavoz del móvil los tonos puros chillan)
    out = lowpass(out * 1.0, 4200) if sr == SR else sosfilt(butter(2, 4200, 'low', fs=sr, output='sos'), out)
    air = sosfilt(butter(2, 700, 'low', fs=sr, output='sos'), rng.uniform(-1, 1, n)) * 0.25
    out = out * 0.55 + air
    k = int(sr * 0.5)   # bucle sin salto
    out[:k] = out[:k] * np.linspace(0, 1, k) + out[-k:] * np.linspace(1, 0, k)
    out = out[:-k]
    out = out / (np.max(np.abs(out)) + 1e-9) * 0.3
    with wave.open(os.path.join(OUT, 'grillos.wav'), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes((out * 32767).astype('<i2').tobytes())
    print('grillos', '%.1f s' % (len(out) / sr))


if __name__ == '__main__':
    import sys
    want = sys.argv[1:]
    jobs = {
        'musica': lambda: exploracion_general('musica', 11, 57, 'minor', 72, 'Am F C G', 'F G Am Am Dm Em F E', 'piano'),
        'musica_2': lambda: exploracion_general('musica_2', 12, 52, 'minor', 66, 'Em C G D', 'Am Em C B', 'guitar'),
        'musica_refugio': refugio, 'musica_poblado': poblado, 'musica_peligro': peligro, 'musica_bunker': bunker,
        'musica_tension': tension, 'musica_combate': combate, 'avisos': avisos, 'grillos': grillos,
    }
    for k, f in jobs.items():
        if not want or k in want:
            f()
