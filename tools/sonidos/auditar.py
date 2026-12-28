#!/usr/bin/env python3
"""Megarevisión de sonidos: qué se usa y dónde, qué falta, qué sobra, y cómo suena cada archivo (duración, pico,
volumen percibido aproximado, silencio al principio, recortes, continua). Avisa de sonidos que se oirán demasiado
fuertes o flojos sumando el volumen de la llamada, y de parecidos entre sonidos que deberían distinguirse.
    python3 tools/sonidos/auditar.py [--json salida.json]
"""
import glob, json, os, re, sys, wave
import numpy as np

RAIZ = os.path.join(os.path.dirname(__file__), '..', '..')
AUDIO = os.path.join(RAIZ, 'assets', 'audio')


def leer(path):
    w = wave.open(path)
    n, sr, ch, sw = w.getnframes(), w.getframerate(), w.getnchannels(), w.getsampwidth()
    x = np.frombuffer(w.readframes(n), '<i2' if sw == 2 else 'u1').astype(np.float32)
    x = x / 32768.0 if sw == 2 else (x - 128) / 128.0
    if ch > 1:
        x = x.reshape(-1, ch).mean(1)
    return x, sr


def medidas(x, sr):
    a = np.abs(x)
    pico = float(a.max()) if len(a) else 0.0
    # volumen percibido aproximado: la ventana de 300 ms más fuerte (dBFS de su RMS), con un filtro que quita graves
    y = np.diff(x, prepend=0) * 0.5 + x * 0.5
    win = max(1, int(sr * 0.3))
    if len(y) < win:
        rms = float(np.sqrt((y ** 2).mean())) if len(y) else 0.0
    else:
        c = np.cumsum(np.concatenate([[0], y ** 2]))
        rms = float(np.sqrt(((c[win:] - c[:-win]) / win).max()))
    sil = int(np.argmax(a > 0.02)) / sr if pico > 0.02 else 0.0
    spec = np.abs(np.fft.rfft(x[: sr * 2] * np.hanning(len(x[: sr * 2])))) if len(x) > 32 else np.zeros(2)
    f = np.fft.rfftfreq(len(x[: sr * 2]), 1 / sr) if len(x) > 32 else np.zeros(2)
    cen = float((spec * f).sum() / max(spec.sum(), 1e-9))
    bands = np.array([spec[(f >= lo) & (f < hi)].sum() for lo, hi in
                      [(0, 150), (150, 400), (400, 900), (900, 2000), (2000, 4000), (4000, 7000), (7000, 12000)]])
    bands = bands / max(bands.sum(), 1e-9)
    return {
        'dur': round(len(x) / sr, 3), 'sr': sr, 'pico': round(pico, 3),
        'db': round(20 * np.log10(max(rms, 1e-6)), 1), 'silencio': round(sil, 3),
        'recortes': int((a > 0.999).sum()), 'continua': round(float(x.mean()), 4), 'centro_hz': int(cen),
        'bandas': [round(float(b), 3) for b in bands],
    }


def usos():
    """id -> lista de (archivo:línea, dB de la llamada)."""
    out = {}
    pat = re.compile(r'SFX\.play\(\s*"([^"]+)"\s*(?:,\s*(-?[\d.]+))?')
    pat_var = re.compile(r'SFX\.play\(\s*([a-zA-Z_][\w.]*)')
    dyn = set()
    for p in glob.glob(os.path.join(RAIZ, 'scripts', '**', '*.gd'), recursive=True):
        for i, line in enumerate(open(p, encoding='utf-8'), 1):
            for m in pat.finditer(line):
                out.setdefault(m.group(1), []).append((os.path.relpath(p, RAIZ) + ':%d' % i, float(m.group(2) or 0)))
            for m in pat_var.finditer(line):
                if not line[m.start():].startswith('SFX.play("'):
                    dyn.add(os.path.relpath(p, RAIZ) + ':%d' % i)
    # sonidos con nombre en datos y en listas del código (RELOAD_SEQ, TAP_SOUNDS, "sound": ...)
    for p in glob.glob(os.path.join(RAIZ, 'data', '*.json')) + glob.glob(os.path.join(RAIZ, 'scripts', '**', '*.gd'), recursive=True):
        txt = open(p, encoding='utf-8').read()
        for m in re.finditer(r'"(?:sound|sonido|sfx|hit_sfx|die_sfx|open_sfx)"\s*:\s*"([^"]+)"', txt):
            out.setdefault(m.group(1), []).append((os.path.relpath(p, RAIZ) + ' (datos)', 0.0))
        for m in re.finditer(r'\[\s*[\d.]+\s*,\s*"(rc_[a-z_]+)"\s*\]', txt):
            out.setdefault(m.group(1), []).append((os.path.relpath(p, RAIZ) + ' (recarga)', -3.0))
    return out, sorted(dyn)


# Volumen al que debe quedar cada tipo de sonido (dBFS de su trozo más fuerte), antes del ajuste de cada llamada.
OBJETIVOS = [
    (('toque_', 'clic'), -24), (('error',), -23), (('paso',), -26), (('geiger',), -25),
    (('disparo_silenciado',), -21), (('disparo',), -16), (('explosion', 'trueno'), -13),
    (('grito', 'grunido', 'chillido', 'gemido', 'ladrido', 'gritos', 'muerte'), -16),
    (('sirena', 'bocina', 'nivel'), -18), (('rc_', 'recargar', 'tensar', 'encasquillado'), -20),
    (('abrir_', 'cerrar_', 'puerta_', 'verja', 'escotilla', 'cerradura'), -20),
    (('golpe', 'picar', 'talar', 'romper', 'reventar', 'recoger', 'fabricar', 'comer', 'beber', 'lanzar', 'esquivar',
      'arco', 'dano', 'pisoton'), -19),
]


def objetivo(k):
    if k.startswith('musica') or k in ('viento', 'lluvia', 'grillos', 'olas', 'pajaros', 'victoria', 'aviso_peligro'):
        return None
    for pref, v in OBJETIVOS:
        if any(k == p or k.startswith(p) for p in pref):
            return v
    return None


def main():
    files = {os.path.splitext(os.path.basename(p))[0]: p for p in glob.glob(os.path.join(AUDIO, '*.wav')) + glob.glob(os.path.join(AUDIO, '*.ogg'))}
    us, dyn = usos()
    sfx_src = open(os.path.join(RAIZ, 'scripts', 'autoload', 'sfx.gd'), encoding='utf-8').read()
    especiales = set(re.findall(r'"([a-z_0-9]+)"', sfx_src))
    info = {}
    for k, p in sorted(files.items()):
        if p.endswith('.wav'):
            x, sr = leer(p)
            info[k] = medidas(x, sr)
    print('== %d archivos, %d nombres usados en el código' % (len(files), len(us)))
    falta = sorted(k for k in us if k not in files and k != 'clic')
    print('\n== FALTAN (se piden y no hay archivo):', falta or 'ninguno')
    sobra = sorted(k for k in files if k not in us and k not in especiales)
    print('\n== SIN USO (archivo que nadie pide):', sobra or 'ninguno')
    print('\n== Llamadas con nombre en variable (revisar a mano):')
    for d in dyn:
        print('   ', d)
    print('\n== Por archivo: dur s | pico | volumen dBFS | silencio inicial | recortes | Hz centro | llamadas (dB)')
    avisos = []
    for k, m in info.items():
        calls = us.get(k, [])
        dbs = sorted(set(c[1] for c in calls))
        print('  %-22s %5.2f  %.2f  %6.1f  %.3f  %4d  %5d  %s' % (k, m['dur'], m['pico'], m['db'], m['silencio'], m['recortes'], m['centro_hz'], dbs))
        if m['silencio'] > 0.03:
            avisos.append('%s: %.0f ms de silencio al principio (suena tarde)' % (k, m['silencio'] * 1000))
        if m['recortes'] > 20:
            avisos.append('%s: %d muestras recortadas (distorsión)' % (k, m['recortes']))
        if abs(m['continua']) > 0.01:
            avisos.append('%s: componente continua %.3f (chasquido al empezar/acabar)' % (k, m['continua']))
        if m['pico'] < 0.25 and not k.startswith('musica') and k not in ('viento', 'lluvia', 'grillos', 'olas', 'pajaros'):
            avisos.append('%s: muy flojo (pico %.2f)' % (k, m['pico']))
        for c in calls:
            eff = m['db'] + c[1]
            if not k.startswith('musica') and (eff > -6 or eff < -38):
                avisos.append('%s en %s: se oye a %.0f dBFS (%s)' % (k, c[0], eff, 'demasiado fuerte' if eff > -6 else 'casi no se oye'))
    print('\n== AVISOS')
    for a in avisos:
        print('  -', a)
    # parecidos: distancia entre perfiles de bandas
    grupos = {'recargas': [k for k in info if k.startswith('rc_')], 'toques': [k for k in info if k.startswith('clic')],
              'abrir': [k for k in info if k.startswith('abrir') or k.startswith('puerta') or k.startswith('cofre')]}
    print('\n== PARECIDOS (perfil de frecuencias y duración; < 0,12 = suenan casi igual)')
    for g, ks in grupos.items():
        for i in range(len(ks)):
            for j in range(i + 1, len(ks)):
                a, b = info[ks[i]], info[ks[j]]
                d = float(np.abs(np.array(a['bandas']) - np.array(b['bandas'])).sum()) + abs(a['dur'] - b['dur']) * 0.3 \
                    + abs(np.log2(max(a['centro_hz'], 50) / max(b['centro_hz'], 50))) * 0.2
                if d < 0.12:
                    print('   %s: %s ~ %s (%.3f)' % (g, ks[i], ks[j], d))
    if '--ganancias' in sys.argv:
        g = {}
        for k, m in info.items():
            tgt = objetivo(k)
            if tgt is None:
                continue
            d = round(max(-10.0, min(10.0, tgt - m['db'])), 1)
            if abs(d) >= 0.5:
                g[k] = d
        out = os.path.join(RAIZ, 'data', 'ganancias_sonido.json')
        json.dump(dict(sorted(g.items())), open(out, 'w'), indent=1)
        print('\n== Ganancias escritas en data/ganancias_sonido.json (%d sonidos)' % len(g))
    if '--json' in sys.argv:
        json.dump({'info': info, 'faltan': falta, 'sobran': sobra}, open(sys.argv[sys.argv.index('--json') + 1], 'w'), indent=1)


if __name__ == '__main__':
    main()
