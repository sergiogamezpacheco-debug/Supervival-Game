# Sonidos del juego sintetizados (propios, sin bancos externos). Requiere numpy.
#   cd tools/sonidos && python3 generar.py
import numpy as np, wave
SR = 22050
rng = np.random.default_rng(7)

def t(d): return np.arange(int(SR * d)) / SR
def env(n, a=0.005, decay=6.0):
    x = np.arange(n) / SR
    return np.minimum(x / a, 1.0) * np.exp(-x * decay)
def noise(n): return rng.uniform(-1, 1, n)
def lp(x, k):   # paso bajo simple (media móvil exponencial)
    y = np.empty_like(x); acc = 0.0
    for i, v in enumerate(x):
        acc += (v - acc) * k; y[i] = acc
    return y
def hp(x, k): return x - lp(x, k)
# La música y los grillos salen ahora de musica.py (OGG por capas): aquí se calculan igual para no mover
# los números al azar de los demás sonidos, pero no se guardan.
NUEVOS = {'grillos', 'musica', 'musica_refugio', 'musica_poblado', 'musica_peligro', 'musica_bunker', 'recargar', 'puerta'}
def save(name, x, vol=0.8):
    if name in NUEVOS: return
    x = x / (np.max(np.abs(x)) + 1e-9) * vol
    if name not in ('viento', 'lluvia', 'olas', 'pajaros'):   # sin silencio al principio (sonaba tarde)
        k = max(0, int(np.argmax(np.abs(x) > vol * 0.03)) - int(SR * 0.002)); x = x[k:]
    with wave.open(f'../../assets/audio/{name}.wav', 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype('<i2').tobytes())
def loopable(x, fade=0.4):   # funde el final con el principio
    n = int(SR * fade); r = np.linspace(0, 1, n)
    out = x[:-n].copy(); out[:n] = x[:n] * r + x[-n:] * (1 - r)
    return out

# Golpes
x = t(0.22); save('golpe', lp(noise(len(x)), 0.25) * env(len(x), decay=22) + 0.8 * np.sin(2 * np.pi * (140 - 300 * x) * x) * env(len(x), decay=18))
x = t(0.3); save('talar', lp(noise(len(x)), 0.5) * env(len(x), decay=30) + 0.7 * np.sin(2 * np.pi * 210 * x) * env(len(x), decay=20) + 0.3 * np.sin(2 * np.pi * 520 * x) * env(len(x), decay=35))
x = t(0.28); save('picar', hp(noise(len(x)), 0.3) * env(len(x), decay=40) * 0.6 + 0.6 * np.sin(2 * np.pi * 1850 * x) * env(len(x), decay=28) + 0.4 * np.sin(2 * np.pi * 2730 * x) * env(len(x), decay=34))
x = t(0.18); save('recoger', lp(noise(len(x)), 0.6) * env(len(x), a=0.03, decay=22), 0.5)
x = t(0.35); save('dano', (np.sin(2 * np.pi * (190 - 220 * x) * x) + 0.5 * lp(noise(len(x)), 0.15)) * env(len(x), decay=10))
x = t(0.5); save('romper', hp(noise(len(x)), 0.2) * env(len(x), decay=9) * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 37 * x))))
x = t(0.25); save('esquivar', lp(noise(len(x)), 0.3) * np.sin(np.pi * x / 0.25) ** 2, 0.5)
# Infectados especiales
x = t(1.3); save('grito', (np.sin(2 * np.pi * (620 + 160 * np.sin(2 * np.pi * 7 * x) + 260 * x) * x) * 0.6 + hp(noise(len(x)), 0.4) * 0.5) * np.minimum(x / 0.08, 1) * np.exp(-np.maximum(x - 0.9, 0) * 8), 0.85)
x = t(0.7); save('reventar', lp(noise(len(x)), 0.2) * env(len(x), a=0.004, decay=7) + 0.7 * np.sin(2 * np.pi * (90 - 60 * x) * x) * env(len(x), decay=9) + 0.3 * lp(noise(len(x)), 0.05) * np.exp(-((x - 0.25) * 9) ** 2), 0.8)
x = t(0.9); save('pisoton', lp(noise(len(x)), 0.06) * env(len(x), a=0.003, decay=5) + np.sin(2 * np.pi * (55 - 25 * x) * x) * env(len(x), decay=4.5), 0.95)
x = t(0.4); save('lanzar', lp(noise(len(x)), 0.3) * np.sin(np.pi * x / 0.4) ** 2, 0.6)
# Interfaz
# Toques en la pantalla (ajuste «Sonido al tocar»): madera = golpecito seco y cálido; suave = burbuja grave
x = t(0.09); save('clic_madera', (lp(noise(len(x)), 0.35) * env(len(x), a=0.001, decay=90) * 0.5
    + np.sin(2 * np.pi * 620 * x) * env(len(x), a=0.001, decay=55) * 0.8 + np.sin(2 * np.pi * 1310 * x) * env(len(x), a=0.001, decay=80) * 0.35), 0.45)
x = t(0.11); save('clic_suave', np.sin(2 * np.pi * (520 - 1800 * x) * x) * np.sin(np.pi * np.minimum(x / 0.11, 1)) ** 0.6 * env(len(x), a=0.004, decay=28), 0.4)
x = t(0.06); save('clic', np.sin(2 * np.pi * 900 * x) * env(len(x), decay=60), 0.4)
x = t(0.5); save('fabricar', sum(np.sin(2 * np.pi * f * x) * env(len(x), decay=7) * (x > d) for f, d in [(523, 0), (659, 0.09), (784, 0.18)]), 0.5)
x = t(0.3); save('error', np.sign(np.sin(2 * np.pi * 150 * x)) * env(len(x), decay=9) * 0.5, 0.3)
x = t(0.45); save('comer', sum(lp(noise(len(x)), 0.4) * np.exp(-((x - c) * 38) ** 2) for c in (0.07, 0.22, 0.36)), 0.6)
x = t(0.5); save('beber', sum(np.sin(2 * np.pi * (300 + 500 * (x - c)) * x) * np.exp(-((x - c) * 30) ** 2) for c in (0.1, 0.25, 0.4)), 0.5)
x = t(0.14); save('paso', lp(noise(len(x)), 0.18) * env(len(x), a=0.01, decay=38), 0.45)
x = t(0.9); save('grunido', lp(np.sign(np.sin(2 * np.pi * (70 + 18 * np.sin(2 * np.pi * 5 * x)) * x)) + 0.5 * noise(len(x)), 0.12) * np.sin(np.pi * x / 0.9) ** 1.5, 0.7)
x = t(1.6); save('muerte', (np.sin(2 * np.pi * (220 * np.exp(-x * 1.4)) * x) + 0.4 * np.sin(2 * np.pi * (330 * np.exp(-x * 1.4)) * x)) * env(len(x), a=0.02, decay=2.2), 0.6)
# Ambiente (bucles)
x = t(8.4); g = lp(noise(len(x)), 0.02) * 6; save('viento', loopable(lp(noise(len(x)), 0.06) * (0.55 + 0.45 * np.clip(g, -1, 1))), 0.5)
x = t(6.4); c = sum(np.sin(2 * np.pi * f * x) * (np.sin(2 * np.pi * r * x + p) > 0.55) * (0.5 + 0.5 * np.sin(2 * np.pi * 38 * x)) for f, r, p in [(4200, 1.25, 0), (3900, 0.9375, 1.3), (4600, 0.625, 2.1)]); save('grillos', loopable(c * 0.5 + lp(noise(len(x)), 0.03) * 0.8), 0.35)
x = t(5.4); save('lluvia', loopable(hp(lp(noise(len(x)), 0.55), 0.08)), 0.5)
# Música: colchón lento en la menor (bucle de 16 s)
x = t(16.7); m = np.zeros(len(x))
for k, chord in enumerate([(110, 164.8, 220, 261.6), (87.3, 174.6, 220, 261.6), (130.8, 196, 261.6, 329.6), (98, 196, 246.9, 293.7)]):
    seg = (x >= k * 4) & (x < k * 4 + 4.6); xs = x[seg] - k * 4
    e = np.minimum(xs / 1.2, 1) * np.minimum((4.6 - xs) / 1.2, 1)
    m[seg] += sum(np.sin(2 * np.pi * f * xs) + 0.3 * np.sin(2 * np.pi * f * 2.003 * xs) for f in chord) * e
m[: int(SR * 0.6)] += m[int(SR * 16):int(SR * 16) + int(SR * 0.6)]
save('musica', lp(m[: int(SR * 16)], 0.25), 0.5)
print('ok')

# subir de nivel: arpegio ascendente brillante (do-mi-sol-do)
notes = [523.25, 659.25, 783.99, 1046.5]
lvl = np.zeros(int(SR * 1.1))
for i, f in enumerate(notes):
    st = int(SR * 0.09 * i); n = int(SR * (0.6 if i == 3 else 0.35))
    x = t(n / SR)
    s_ = (np.sin(2 * np.pi * f * x) + 0.35 * np.sin(2 * np.pi * 2 * f * x) + 0.15 * np.sin(2 * np.pi * 3 * f * x)) * env(n, 0.004, 4.0 if i == 3 else 7.0)
    lvl[st:st + n] += s_[: len(lvl) - st]
save('nivel', lvl, 0.6)
# Armas a distancia
x = t(0.45); save('disparo', hp(noise(len(x)), 0.5) * env(len(x), a=0.001, decay=16) + 0.9 * lp(noise(len(x)), 0.08) * env(len(x), a=0.001, decay=9) + 0.5 * np.sin(2 * np.pi * 110 * x) * env(len(x), decay=14), 0.9)
x = t(0.7); save('disparo_escopeta', lp(noise(len(x)), 0.12) * env(len(x), a=0.001, decay=6) + 0.6 * hp(noise(len(x)), 0.4) * env(len(x), a=0.001, decay=20) + 0.6 * np.sin(2 * np.pi * 70 * x) * env(len(x), decay=7), 0.95)
x = t(0.55); save('disparo_fusil', hp(noise(len(x)), 0.6) * env(len(x), a=0.001, decay=22) + 0.8 * lp(noise(len(x)), 0.1) * env(len(x), a=0.001, decay=8) + 0.4 * np.sin(2 * np.pi * 160 * x) * env(len(x), decay=18), 0.9)
x = t(0.3); save('arco', 0.7 * np.sin(2 * np.pi * (180 + 60 * np.exp(-x * 30)) * x) * env(len(x), a=0.002, decay=14) + 0.4 * lp(noise(len(x)), 0.35) * np.sin(np.pi * np.minimum(x / 0.2, 1)) * np.exp(-x * 8), 0.6)
x = t(0.6); save('recargar', sum(hp(noise(len(x)), 0.5) * np.exp(-((x - c) * 60) ** 2) + 0.5 * np.sin(2 * np.pi * 1400 * x) * np.exp(-((x - c) * 70) ** 2) for c in (0.08, 0.3, 0.48)), 0.5)
x = t(0.25); save('encasquillado', (0.6 * np.sin(2 * np.pi * 900 * x) + hp(noise(len(x)), 0.5)) * np.exp(-((x - 0.05) * 40) ** 2) + 0.3 * np.sign(np.sin(2 * np.pi * 120 * x)) * env(len(x), decay=20), 0.5)

# Perro (añadidos al final para no cambiar los anteriores)
def _ladrido(n0, f0):
    x = t(0.16)
    f = f0 * (1.0 + 0.5 * np.exp(-x * 30)) - 120 * x
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.5 * np.sin(2 * np.pi * np.cumsum(f * 2.02) / SR)
    rough = lp(noise(len(x)), 0.35) * 0.6
    return (body + rough) * np.minimum(x / 0.01, 1) * np.exp(-x * 14)
sil = np.zeros(int(SR * 0.09))
save('ladrido', np.concatenate([_ladrido(0, 420), sil, _ladrido(1, 460)]), 0.75)
x = t(0.9)
f = 760 + 90 * np.sin(2 * np.pi * 3 * x) - 260 * x
save('gemido', (np.sin(2 * np.pi * np.cumsum(f) / SR) * 0.8 + 0.15 * lp(noise(len(x)), 0.2)) * np.minimum(x / 0.08, 1) * np.exp(-np.maximum(x - 0.5, 0) * 6), 0.45)

# Tren y Central Nuclear (añadidos al final para no cambiar los anteriores)
x = t(1.6)
horn = sum(np.sign(np.sin(2 * np.pi * f * x)) * 0.5 + np.sin(2 * np.pi * f * x) for f in (311, 370, 466))
save('bocina', lp(horn, 0.25) * np.minimum(x / 0.06, 1) * np.minimum((1.6 - x) / 0.25, 1), 0.7)
x = t(0.03)
save('geiger', (hp(noise(len(x)), 0.6) + 0.6 * np.sin(2 * np.pi * 2400 * x)) * np.exp(-x * 260), 0.35)

# Gritos de socorro a lo lejos (aviso de La Atalaya): voces con formantes, subida y bajada de tono y eco
def _grito(dur, f0, f1, seed_ph):
    x = t(dur)
    f = f0 + (f1 - f0) * np.sin(np.pi * x / dur) + 6 * np.sin(2 * np.pi * 5.5 * x)
    ph = 2 * np.pi * np.cumsum(f) / SR + seed_ph
    v = sum(np.sin(k * ph) / k ** 0.8 for k in range(1, 14))
    form = np.zeros_like(v)
    for fc, bw in ((750, 0.06), (1150, 0.05), (2600, 0.03)):
        car = np.sin(2 * np.pi * fc * x)
        form += lp(v * car, bw) * car
    e = np.minimum(x / 0.06, 1) * np.minimum((dur - x) / 0.18, 1)
    return (0.5 * v * 0.15 + form) * e
g = np.concatenate([_grito(0.75, 420, 560, 0.0), np.zeros(int(SR * 0.12)), _grito(0.4, 470, 520, 1.0), np.zeros(int(SR * 0.05)), _grito(0.55, 520, 430, 2.0)])
out = np.zeros(len(g) + int(SR * 0.9))
for d, a in ((0.0, 1.0), (0.23, 0.35), (0.51, 0.15)):   # eco del bosque
    i = int(SR * d)
    out[i:i + len(g)] += lp(g, 0.35) * a
save('gritos', out, 0.55)

# Disparo con silenciador: un «fup» corto y apagado con el chasquido metálico de la corredera
x = t(0.22)
puff = lp(noise(len(x)), 0.12) * np.exp(-x * 38)
click = hp(noise(len(x)), 0.5) * np.exp(-np.maximum(x - 0.05, 0) * 90) * (x > 0.05) * 0.5
save('disparo_silenciado', puff + click, 0.5)

# Trueno: estallido grave con retumbo largo
x = t(2.6)
crack = hp(noise(len(x)), 0.3) * np.exp(-x * 14) * 0.6
rumble = lp(lp(noise(len(x)), 0.02), 0.03) * (0.6 + 0.4 * np.sin(2 * np.pi * 1.3 * x)) * np.exp(-x * 1.3) * 9
save('trueno', crack + rumble, 0.8)

# Música por zona (bucles de 16 s) y ambientes de mar y pájaros
def _pad(chords, bar=4.0, bright=0.3, total=16.0):
    x = t(total + 0.6); m = np.zeros(len(x))
    for k, chord in enumerate(chords):
        seg = (x >= k * bar) & (x < k * bar + bar + 0.6); xs = x[seg] - k * bar
        e = np.minimum(xs / 1.0, 1) * np.minimum((bar + 0.6 - xs) / 1.0, 1)
        m[seg] += sum(np.sin(2 * np.pi * f * xs) + bright * np.sin(2 * np.pi * f * 2.003 * xs) for f in chord) * e
    n = int(SR * total)
    m[: int(SR * 0.6)] += m[n:n + int(SR * 0.6)]
    return m[:n]
def _pluck(notes, step, total=16.0, decay=5.0):
    n = int(SR * total); m = np.zeros(n)
    for k, f in enumerate(notes):
        i = int(k * step * SR)
        if f <= 0 or i >= n: continue
        xs = np.arange(n - i) / SR
        m[i:] += (np.sin(2 * np.pi * f * xs) + 0.4 * np.sin(2 * np.pi * 2 * f * xs) + 0.15 * np.sin(2 * np.pi * 3 * f * xs)) * np.exp(-xs * decay)
    return m
# Refugio: tranquilo, en do mayor, con arpegio suave
pad = _pad([(130.8, 196, 261.6, 329.6), (174.6, 220, 261.6, 349.2), (110, 164.8, 220, 261.6), (98, 196, 246.9, 293.7)], bright=0.2)
arp = _pluck([261.6, 329.6, 392, 329.6, 349.2, 440, 523.3, 440, 220, 261.6, 329.6, 261.6, 246.9, 293.7, 392, 293.7] * 2, 0.5, decay=4.0)
save('musica_refugio', lp(pad * 0.7 + arp * 0.35, 0.3), 0.45)
# Poblado: guitarra punteada en sol mayor
arp = _pluck([196, 246.9, 293.7, 392, 293.7, 246.9, 220, 261.6, 329.6, 440, 329.6, 261.6, 164.8, 246.9, 293.7, 392,
              146.8, 220, 293.7, 370, 293.7, 220, 196, 246.9, 293.7, 392, 293.7, 246.9, 196, 0, 0, 0], 0.5, decay=6.0)
save('musica_poblado', lp(arp + 0.25 * _pad([(98, 146.8, 196), (110, 164.8, 220), (82.4, 123.5, 164.8), (73.4, 110, 146.8)], bright=0.1), 0.35), 0.45)
# Peligro: zumbido grave con latido y disonancias
x = t(16.0)
drone = np.sin(2 * np.pi * 55 * x) + 0.6 * np.sin(2 * np.pi * 58.3 * x) + 0.3 * np.sin(2 * np.pi * 110 * x)
beat = sum(np.exp(-((x - c) * 14) ** 2) for c in np.arange(0.0, 16.0, 0.8)) * np.sin(2 * np.pi * 45 * x)
stab = _pluck([0, 0, 0, 233.1, 0, 0, 0, 220, 0, 0, 0, 246.9, 0, 0, 0, 207.7], 1.0, decay=1.5)
save('musica_peligro', lp(drone * 0.5 + beat * 1.2 + stab * 0.3, 0.2), 0.5)
# Búnker: oscuro, casi solo aire y metal lejano
drone = lp(noise(len(x)), 0.01) * 4 + 0.5 * np.sin(2 * np.pi * 41.2 * x) * (0.6 + 0.4 * np.sin(2 * np.pi * 0.125 * x))
ping = _pluck([0, 0, 0, 0, 0, 0, 659.3, 0, 0, 0, 0, 0, 0, 0, 622.3, 0], 1.0, decay=2.5)
save('musica_bunker', loopable(lp(drone, 0.15) + ping * 0.15, 0.6), 0.45)
# Mar: olas que rompen y se retiran
x = t(9.6)
swell = 0.5 + 0.5 * np.sin(2 * np.pi * x / 4.8 - 1.2) ** 3
save('olas', loopable(lp(noise(len(x)), 0.08) * (0.25 + 0.9 * np.clip(swell, 0, 1)), 0.8), 0.45)
# Pájaros: trinos sueltos sobre un poco de aire
x = t(8.0); b = lp(noise(len(x)), 0.02) * 0.6
for c, f0, n_ in ((0.6, 3200, 4), (2.3, 2700, 3), (3.9, 3600, 5), (5.8, 3000, 3), (6.9, 4100, 2)):
    for k in range(n_):
        cc = c + k * 0.13
        seg = (x >= cc) & (x < cc + 0.09); xs = x[seg] - cc
        b[seg] += np.sin(2 * np.pi * (f0 + 900 * xs / 0.09) * xs) * np.sin(np.pi * xs / 0.09) * 0.5
save('pajaros', loopable(b, 0.3), 0.3)

# Puerta de madera: roce de la hoja y golpe suave al final (sin chirrido: sonaba como un pitido aparte)
x = t(0.55)
squeak = np.sin(2 * np.pi * (520 + 260 * np.sin(2 * np.pi * 3.2 * x)) * x) * np.exp(-((x - 0.18) * 7) ** 2) * 0.25
thud = lp(noise(len(x)), 0.05) * np.exp(-np.maximum(x - 0.42, 0) * 30) * (x > 0.42) * 2.5
save('puerta', lp(noise(len(x)), 0.15) * 0.08 * np.exp(-x * 4) + thud, 0.5)

# Sirena antiaérea (inicio de cada oleada del motín): rotor que sube despacio, aguanta y cae; dos tonos en quinta
# con armónicos de bocina, un poco de batido y el aire del rotor. Usa su propio azar para no mover los demás.
def _sirena():
    r2 = np.random.default_rng(1941)
    x = t(7.5)
    up = np.clip(x / 2.6, 0, 1); down = np.clip((7.5 - x) / 2.8, 0, 1)
    curve = np.minimum(up ** 0.7, 1.0) * np.minimum(down ** 1.4, 1.0)
    f = 140 + 420 * curve + 6 * np.sin(2 * np.pi * 5.5 * x)
    ph = 2 * np.pi * np.cumsum(f) / SR
    tone = sum(a * np.sin(k * ph) for k, a in ((1, 1.0), (2, 0.55), (3, 0.35), (4, 0.18), (5, 0.1)))
    tone += 0.7 * sum(a * np.sin(k * ph * 1.5 + 0.3) for k, a in ((1, 1.0), (2, 0.4), (3, 0.2)))
    air = lp(r2.uniform(-1, 1, len(x)), 0.12) * (0.2 + 0.6 * curve)
    s = np.tanh(1.6 * (tone * (0.15 + 0.85 * curve) + air * 0.6))
    echo = np.zeros_like(s); d = int(SR * 0.33); echo[d:] = s[:-d] * 0.35
    return lp(s + echo, 0.45) * np.minimum(x / 0.3, 1.0)
save('sirena', _sirena(), 0.7)

# Explosión de mina: golpe grave, crujido de metralla y cola de rumor con eco. Azar propio.
def _explosion():
    r2 = np.random.default_rng(2026)
    x = t(2.6)
    boom = np.sin(2 * np.pi * (55 * x - 18 * x * x)) * np.exp(-x * 3.2)
    crack = r2.uniform(-1, 1, len(x)) * np.exp(-x * 14.0)
    rumble = lp(r2.uniform(-1, 1, len(x)), 0.03) * np.exp(-x * 1.6) * 3.0
    debris = r2.uniform(-1, 1, len(x)) * (r2.uniform(0, 1, len(x)) > 0.995) * np.exp(-x * 2.0) * 0.6
    s = np.tanh(2.2 * (boom * 1.2 + lp(crack, 0.35) * 0.8 + rumble + debris))
    echo = np.zeros_like(s); d = int(SR * 0.42); echo[d:] = s[:-d] * 0.3
    return lp(s + echo, 0.5) * np.minimum(x / 0.004, 1.0)
save('explosion', _explosion(), 0.9)

# Chillido de la gritona (voz de mujer): tono alto que sube y se quiebra, vibrato nervioso, formantes de «iii-aaa»,
# aspereza y aire. Azar propio.
def _chillido():
    r2 = np.random.default_rng(1313)
    x = t(1.7)
    curve = np.interp(x, [0, 0.12, 0.5, 1.1, 1.7], [520, 980, 1120, 900, 640])
    jitter = lp(r2.uniform(-1, 1, len(x)), 0.002) * 60
    f = curve + 28 * np.sin(2 * np.pi * 7.5 * x) + jitter
    ph = 2 * np.pi * np.cumsum(f) / SR
    src = sum((0.75 ** k) * np.sin(k * ph) for k in range(1, 12))
    src += 0.35 * lp(r2.uniform(-1, 1, len(x)), 0.5) * (0.4 + 0.6 * np.abs(np.sin(ph * 0.5)))   # voz rota
    out = np.zeros_like(src)
    vowel = np.clip(x / 1.2, 0, 1)   # de «i» a «a»
    for f1, f2, g in ((300, 850, 1.0), (2600, 1250, 0.8), (3400, 2900, 0.5)):
        fc = f1 + (f2 - f1) * vowel
        out += g * src * (0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(fc) / SR) ** 2)
    env = np.minimum(x / 0.05, 1.0) * np.clip((1.7 - x) / 0.5, 0, 1)
    s = np.tanh(1.8 * out * env)
    echo = np.zeros_like(s); d = int(SR * 0.21); echo[d:] = s[:-d] * 0.25
    return lp(s + echo, 0.65)
save('chillido', _chillido(), 0.8)

# (Las recargas, «tensar», «recargar» y la puerta salen ahora de sonidos2.py.)
