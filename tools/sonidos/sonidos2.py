# Megarevisión de sonidos (2.ª tanda, propios, sin bancos externos). Requiere numpy y scipy.
#   cd tools/sonidos && python3 sonidos2.py
# - Recargas de verdad por arma, cada una con sus materiales (polímero, acero, latón, madera) y su ritmo.
# - Toques de pantalla nuevos y sonidos de abrir/cerrar (cofres, armarios, cajas, bolsas, puertas, verjas, escotillas).
# Lo que sale lleva el principio limpio (sin silencio), sin continua y con un fundido corto al final.
import numpy as np, wave
from scipy import signal

SR = 22050
R = np.random.default_rng(20261228)


def t(d):
    return np.arange(int(SR * d)) / SR


def save(name, x, vol=0.85):
    x = np.asarray(x, dtype=np.float64)
    x = x - x.mean()
    a = np.abs(x)
    if a.max() > 0:
        start = max(0, int(np.argmax(a > a.max() * 0.03)) - int(SR * 0.002))
        x = x[start:]
    n = min(len(x), int(SR * 0.012))
    if n > 0:
        x[-n:] *= np.linspace(1, 0, n)
    x = np.tanh(1.2 * x / (np.max(np.abs(x)) + 1e-9)) / np.tanh(1.2) * vol
    with wave.open(f'../../assets/audio/{name}.wav', 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype('<i2').tobytes())


def band(x, lo, hi, order=2):
    hi = min(hi, SR / 2 - 100)
    b, a = signal.butter(order, [lo / (SR / 2), hi / (SR / 2)], 'band')
    return signal.lfilter(b, a, x)


def low(x, f):
    b, a = signal.butter(2, min(f, SR / 2 - 100) / (SR / 2))
    return signal.lfilter(b, a, x)


def high(x, f):
    b, a = signal.butter(2, f / (SR / 2), 'high')
    return signal.lfilter(b, a, x)


def mix(total, *parts):
    """parts = (instante, sonido, ganancia)."""
    out = np.zeros(int(SR * total))
    for at, s, g in parts:
        i = int(at * SR)
        n = min(len(s), len(out) - i)
        if n > 0:
            out[i:i + n] += s[:n] * g
    return out


# ---------- materiales ----------
MAT = {   # proporciones de los modos, amortiguación (1/s) y cuánto ruido lleva el golpe
    'acero':    ([1.0, 2.32, 3.95, 5.6, 7.9], 45, 0.5),
    'acero_fino': ([1.0, 2.76, 5.4, 8.9], 70, 0.4),
    'laton':    ([1.0, 2.0, 2.98, 4.1], 30, 0.25),
    'polimero': ([1.0, 1.9, 3.1], 160, 1.0),
    'madera':   ([1.0, 2.6, 4.2], 120, 0.9),
    'carton':   ([1.0, 1.7], 220, 1.4),
}


def hit(mat, f0, dur=0.25, gain=1.0, bright=1.0):
    """Golpe de una pieza: modos inarmónicos del material + chasquido de ruido."""
    ratios, damp, nz = MAT[mat]
    x = t(dur)
    s = np.zeros_like(x)
    for k, r in enumerate(ratios):
        f = f0 * r * R.uniform(0.985, 1.015)
        if f > SR / 2 - 300:
            continue
        s += (0.75 ** k) * np.sin(2 * np.pi * f * x + R.uniform(0, 6.28)) * np.exp(-x * damp * (1 + 0.35 * k) * R.uniform(0.9, 1.1))
    nb = R.uniform(-1, 1, len(x)) * np.exp(-x * (900 / bright))
    s += band(nb, min(f0 * 0.8, 3000), min(f0 * 6 * bright, 10000)) * nz * 2.2
    return s * gain * np.minimum(x / 0.0004, 1)


def thump(f=90, dur=0.15, gain=1.0):
    """Cuerpo grave (mano, culata, madera gruesa)."""
    x = t(dur)
    sweep = f * (1 + 0.6 * np.exp(-x * 40))
    return np.sin(2 * np.pi * np.cumsum(sweep) / SR) * np.exp(-x * 30) * gain


def slide(dur, lo, hi, rough=0.5, gain=0.4, shape='arco'):
    """Roce de dos piezas: ruido filtrado con aspereza (rough 0 = liso, 1 = traqueteo)."""
    x = t(dur)
    n = band(R.uniform(-1, 1, len(x)), lo, hi)
    grain = np.abs(low(R.uniform(-1, 1, len(x)), 80 + 600 * rough)) * 5
    g = (1 - rough) + rough * np.clip(grain, 0, 2)
    if shape == 'arco':
        e = np.sin(np.pi * np.clip(x / dur, 0, 1)) ** 0.6
    elif shape == 'sube':
        e = np.clip(x / dur, 0, 1) ** 1.5
    else:
        e = np.exp(-x * 8 / dur)
    return n * g * e * gain


def spring(f0, f1, dur=0.12, gain=0.2):
    """Muelle que vibra (zumbido que baja)."""
    x = t(dur)
    fr = f0 + (f1 - f0) * (x / dur)
    return np.sin(2 * np.pi * np.cumsum(fr) / SR) * np.exp(-x * 22) * gain


def ratchet(n, step, f0, gain=0.25, mat='acero_fino', decel=1.0):
    """Trinquete o tambor que gira: clics seguidos."""
    parts = []
    at = 0.0
    for k in range(n):
        parts.append((at, hit(mat, f0 * R.uniform(0.95, 1.05), 0.04, gain * R.uniform(0.7, 1.0)), 1.0))
        at += step * (decel ** k)
    return mix(at + 0.05, *parts)


def clatter(mat, f0, n=4, gain=0.6):
    """Algo que cae y rebota (cargador, casquillos)."""
    parts = []
    at, g, gap = 0.0, gain, 0.09
    for k in range(n):
        parts.append((at, hit(mat, f0 * R.uniform(0.9, 1.1), 0.12, g), 1.0))
        at += gap
        gap *= 0.62
        g *= 0.55
    return mix(at + 0.15, *parts)


def room(x, amt=0.1, d=0.045):
    k = int(SR * d)
    y = x.copy()
    y[k:] += x[:-k] * amt
    y[2 * k:] += x[:-2 * k] * amt * 0.5
    return y


def creak(dur, f0=160, gain=0.5, rough=0.7):
    """Bisagra que chirría: tono con vibración irregular (stick-slip)."""
    x = t(dur)
    jitter = np.cumsum(R.normal(0, 1, len(x))) * 0.002
    fr = f0 * (1 + 0.25 * np.sin(2 * np.pi * x / dur * 1.3) + jitter)
    ph = 2 * np.pi * np.cumsum(fr) / SR
    s = sum(np.sin(ph * h) * (0.6 ** h) for h in range(1, 7))
    pulses = (np.abs(low(R.uniform(-1, 1, len(x)), 30)) * 8).clip(0, 1) * rough + (1 - rough)
    e = np.sin(np.pi * np.clip(x / dur, 0, 1)) ** 0.5
    return band(s * pulses * e, 120, 4000) * gain


# ---------- recargas: una familia por arma ----------
def recargas():
    s = {}
    # Pistola: cargador de polímero (golpe sordo y corto), corredera de acero fino que chasquea agudo
    s['rc_pist_fuera'] = room(mix(0.42, (0, hit('acero_fino', 3600, 0.05, 0.6), 1), (0.03, slide(0.07, 1500, 5000, 0.3, 0.35), 1),
                                  (0.16, clatter('polimero', 900, 3, 0.7), 1)))
    s['rc_pist_dentro'] = room(mix(0.3, (0, slide(0.05, 1200, 4500, 0.2, 0.3), 1), (0.05, hit('polimero', 700, 0.12, 1.0), 1),
                                   (0.065, hit('acero_fino', 4200, 0.05, 0.45), 1)))
    s['rc_pist_corredera'] = room(mix(0.32, (0, slide(0.06, 2500, 8000, 0.15, 0.4, 'sube'), 1),
                                      (0.07, hit('acero_fino', 2900, 0.15, 1.1, 1.3), 1), (0.07, spring(5200, 4300, 0.1, 0.25), 1)))
    # Fusil: cargador de acero que cae con estrépito, entra con golpe doble y maneta larga con muelle
    s['rc_fus_fuera'] = room(mix(0.6, (0, hit('acero', 2600, 0.06, 0.5), 1), (0.02, slide(0.12, 900, 4000, 0.6, 0.45), 1),
                                 (0.2, clatter('acero', 1300, 5, 0.9), 1)), 0.15)
    s['rc_fus_dentro'] = room(mix(0.4, (0, slide(0.08, 800, 3500, 0.5, 0.4), 1), (0.08, thump(110, 0.12, 0.8), 1),
                                  (0.08, hit('acero', 1500, 0.2, 1.0), 1), (0.15, hit('acero', 2400, 0.08, 0.5), 1)), 0.15)
    s['rc_fus_maneta'] = room(mix(0.55, (0, hit('acero', 2000, 0.06, 0.5), 1), (0.02, slide(0.16, 700, 3800, 0.7, 0.5, 'sube'), 1),
                                  (0.18, spring(2600, 1900, 0.18, 0.3), 1), (0.24, hit('acero', 1100, 0.25, 1.3, 0.8), 1),
                                  (0.24, thump(80, 0.15, 0.7), 1)), 0.18)
    # Subfusil: cerrojo abierto que golpea seco
    s['rc_sub_cerrojo'] = room(mix(0.4, (0, slide(0.09, 1200, 5000, 0.8, 0.45, 'sube'), 1), (0.1, hit('acero', 1800, 0.2, 1.2), 1),
                                   (0.1, hit('acero_fino', 3300, 0.06, 0.5), 1)), 0.12)
    # Revólver: tambor que se abre girando (trinquete largo), balas de latón que tintinean, cierre con giro
    s['rc_rev_abre'] = room(mix(0.65, (0, hit('acero', 2300, 0.08, 0.7), 1),
                                (0.05, ratchet(9, 0.035, 5200, 0.25, 'acero_fino', 1.08), 1)))
    s['rc_rev_bala'] = mix(0.18, (0, slide(0.02, 3000, 9000, 0.1, 0.15), 1), (0.02, hit('laton', 4600, 0.15, 0.7), 1))
    s['rc_rev_cierra'] = room(mix(0.4, (0, hit('acero', 1900, 0.2, 1.1), 1), (0.02, ratchet(3, 0.05, 4800, 0.3), 1)))
    # Escopeta de bomba: cartucho de plástico que se empuja con el pulgar y corredera de madera y acero, grave
    s['rc_esc_cartucho'] = mix(0.24, (0, slide(0.05, 600, 2500, 0.4, 0.35), 1), (0.05, hit('polimero', 420, 0.15, 0.9), 1),
                               (0.06, hit('acero_fino', 2200, 0.05, 0.35), 1), (0.04, thump(150, 0.08, 0.4), 1))
    s['rc_esc_bomba'] = room(mix(0.55, (0, slide(0.09, 400, 2600, 0.5, 0.55), 1), (0.09, hit('madera', 380, 0.12, 0.6), 1),
                                 (0.09, hit('acero', 950, 0.22, 1.2, 0.7), 1), (0.24, slide(0.08, 400, 2600, 0.5, 0.55), 1),
                                 (0.32, hit('acero', 820, 0.25, 1.4, 0.7), 1), (0.32, thump(70, 0.18, 0.9), 1)), 0.2)
    # Recortada: báscula que se abre (bisagra gorda), casquillos que saltan y caen, cartuchos y cierre seco
    s['rc_bas_abre'] = room(mix(0.75, (0, hit('acero', 1400, 0.1, 0.7), 1), (0.04, thump(95, 0.14, 0.8), 1),
                                (0.06, hit('acero', 700, 0.2, 0.9, 0.6), 1), (0.2, clatter('laton', 2900, 4, 0.5), 1),
                                (0.3, clatter('laton', 3300, 4, 0.4), 1)), 0.12)
    s['rc_bas_cartucho'] = mix(0.2, (0, slide(0.03, 700, 3000, 0.3, 0.3), 1), (0.03, hit('laton', 1700, 0.15, 0.6), 1),
                               (0.03, thump(130, 0.08, 0.5), 1))
    s['rc_bas_cierra'] = room(mix(0.45, (0, hit('acero', 1050, 0.3, 1.5, 0.7), 1), (0, thump(75, 0.2, 1.0), 1),
                                  (0.03, hit('acero_fino', 3100, 0.06, 0.5), 1)), 0.2)
    # Rifle de cerrojo: palanca que sube, recorrido largo y liso, balas a presión en el cargador interno
    s['rc_cer_abre'] = room(mix(0.45, (0, hit('acero', 2700, 0.06, 0.8), 1), (0.06, slide(0.15, 2000, 7000, 0.05, 0.5), 1),
                                (0.21, hit('acero', 1600, 0.15, 0.7), 1)))
    s['rc_cer_bala'] = mix(0.2, (0, slide(0.04, 1500, 5000, 0.6, 0.3), 1), (0.04, hit('laton', 2500, 0.12, 0.7), 1),
                           (0.05, hit('acero_fino', 3800, 0.04, 0.3), 1))
    s['rc_cer_cierra'] = room(mix(0.45, (0, slide(0.13, 2000, 7000, 0.05, 0.5), 1), (0.13, hit('acero', 1700, 0.15, 0.9), 1),
                                  (0.24, hit('acero', 2500, 0.08, 0.9), 1)))
    # Ballesta: manivela de madera con trinquete grave y la cuerda que engancha (zumbido)
    x = t(0.3)
    twang = (np.sin(2 * np.pi * 150 * x) + 0.4 * np.sin(2 * np.pi * 301 * x)) * np.exp(-x * 14)
    s['rc_bal_tensa'] = room(mix(1.05, (0, ratchet(12, 0.065, 1300, 0.45, 'madera', 1.0), 1),
                                 (0, slide(0.8, 300, 1500, 0.8, 0.25), 1), (0.82, hit('madera', 520, 0.15, 0.9), 1),
                                 (0.83, twang, 0.8)), 0.1)
    s['rc_bal_virote'] = mix(0.25, (0, slide(0.08, 1000, 6000, 0.2, 0.35), 1), (0.08, hit('madera', 900, 0.1, 0.6), 1))
    # Arco: cuerda que se tensa (crujido de madera y cuerda)
    s['tensar'] = mix(0.62, (0, creak(0.6, 230, 0.6, 0.5), 1), (0, slide(0.6, 500, 2500, 0.3, 0.15), 1))
    # Accesorio que se monta: clic de riel
    s['recargar'] = room(mix(0.3, (0, slide(0.06, 2000, 7000, 0.4, 0.3), 1), (0.06, hit('acero_fino', 3200, 0.1, 0.9), 1),
                             (0.09, hit('acero_fino', 4100, 0.05, 0.5), 1)))
    for k, v in s.items():
        save(k, v)


# ---------- toques de pantalla ----------
def toques():
    # «gota»: burbuja suave y redonda (nuevo por defecto)
    x = t(0.09)
    f = 900 + 700 * np.exp(-x * 60)
    gota = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-x * 45) * np.minimum(x / 0.002, 1)
    save('toque_gota', gota, 0.55)
    # «tecla»: tecla mullida (golpe grave corto con un pelín de clic)
    tecla = mix(0.08, (0, hit('polimero', 520, 0.07, 1.0), 0.8), (0, hit('acero_fino', 3800, 0.02, 0.15), 1))
    save('toque_tecla', tecla, 0.5)
    # «cristal»: tintineo corto y brillante
    x = t(0.12)
    cristal = (np.sin(2 * np.pi * 2350 * x) + 0.5 * np.sin(2 * np.pi * 3520 * x)) * np.exp(-x * 38) * np.minimum(x / 0.001, 1)
    save('toque_cristal', cristal, 0.45)


# ---------- abrir y cerrar ----------
def abrir():
    s = {}
    s['abrir_cofre'] = room(mix(0.75, (0, hit('acero', 1900, 0.05, 0.6), 1), (0.02, hit('madera', 300, 0.1, 0.6), 1),
                                (0.06, creak(0.5, 170, 0.7), 1), (0.6, thump(110, 0.12, 0.4), 1)), 0.12)
    s['cerrar_cofre'] = room(mix(0.35, (0, hit('madera', 240, 0.2, 1.0), 1), (0, thump(85, 0.18, 1.0), 1),
                                 (0.03, hit('acero', 2100, 0.05, 0.4), 1)), 0.12)
    s['abrir_metal'] = room(mix(0.65, (0, hit('acero_fino', 2400, 0.08, 0.8), 1), (0.03, hit('acero_fino', 900, 0.3, 0.7), 1),
                                (0.08, creak(0.45, 420, 0.4, 0.8), 1)), 0.15)   # taquilla, armario metálico, nevera
    s['cerrar_metal'] = room(mix(0.4, (0, hit('acero_fino', 780, 0.35, 1.2), 1), (0.02, hit('acero_fino', 2600, 0.06, 0.5), 1)), 0.18)
    s['abrir_cajon'] = room(mix(0.45, (0, slide(0.28, 300, 2500, 0.7, 0.6), 1), (0.28, hit('madera', 450, 0.1, 0.8), 1)), 0.08)
    s['abrir_caja'] = room(mix(0.5, (0, hit('carton', 380, 0.1, 0.8), 1), (0.03, slide(0.25, 800, 6000, 0.9, 0.5, 'caida'), 1),
                               (0.15, hit('carton', 300, 0.1, 0.5), 1)), 0.06)   # caja de cartón o de madera fina
    # bolsa: cremallera (tren de clics que acelera) y tela
    zip_ = ratchet(16, 0.018, 3000, 0.35, 'acero_fino', 0.97)
    s['abrir_bolsa'] = mix(0.5, (0, zip_, 1), (0.05, slide(0.35, 1500, 8000, 0.95, 0.35), 1))
    s['puerta_madera'] = room(mix(1.0, (0, hit('acero', 2200, 0.06, 0.8), 1), (0.02, hit('acero', 1500, 0.05, 0.5), 1),
                                  (0.06, creak(0.7, 140, 0.8, 0.8), 1), (0.05, thump(100, 0.1, 0.3), 1)), 0.15)
    s['puerta_cerrar'] = room(mix(0.45, (0, hit('madera', 200, 0.25, 1.0), 1), (0, thump(70, 0.2, 1.0), 1),
                                  (0.05, hit('acero', 2400, 0.06, 0.6), 1)), 0.2)
    s['verja'] = room(mix(1.3, (0, hit('acero', 600, 0.4, 1.0, 0.6), 1), (0.02, hit('acero', 1200, 0.3, 0.6), 1),
                          (0.1, creak(1.0, 330, 0.7, 0.9), 1), (0.1, slide(1.0, 500, 2500, 0.8, 0.2), 1)), 0.25)   # verja y portón
    s['escotilla'] = room(mix(0.9, (0, hit('acero', 2000, 0.06, 0.8), 1), (0.05, hit('acero', 380, 0.6, 1.4, 0.5), 1),
                              (0.05, thump(60, 0.3, 1.0), 1), (0.15, creak(0.5, 110, 0.4), 1)), 0.3)
    s['cerradura'] = room(mix(0.4, (0, hit('acero_fino', 3400, 0.05, 0.6), 1), (0.06, ratchet(3, 0.04, 2800, 0.4), 1),
                              (0.2, hit('acero', 1800, 0.15, 0.9), 1)), 0.1)   # tarjeta o llave
    for k, v in s.items():
        save(k, v)


if __name__ == '__main__':
    recargas()
    toques()
    abrir()
