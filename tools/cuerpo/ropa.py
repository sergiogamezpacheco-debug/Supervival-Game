# Corta la ropa a la medida de cada cuerpo (fase 3): tela con caída, cuellos, puños, bolsillos, suelas y gorros.
#   python3 tools/cuerpo/ropa.py <dir>     lee piel_<cuerpo>.json y deja ropa_<cuerpo>.json/.bin (ver exportar_ropa.gd)
# El cuerpo está en pose T (brazos a lo largo de X, piernas a lo largo de Y, mirando a +Z): cada corte es un plano.
# Cada vértice lleva: posición, posición de la tela antes de levantar piezas (para cortar), UV, color, posición de la
# piel que tiene debajo y pesos de todos los huesos. Color: rgb y, en el alfa,
# 255 = se multiplica por el color de la prenda, 0 = color fijo (cremalleras, suelas…).
import json, sys, numpy as np
DIR = sys.argv[1]
INFECTADOS = ['camiseta', 'chaqueta_piel', 'chaleco', 'pantalon_tela', 'pantalon_tela_bota', 'pantalon_cargo', 'pantalon_cargo_bota', 'botas', 'zapatillas', 'guantes', 'gorra', 'casco_obra']
BODIES = ['m', 'f', 'm_delgado', 'm_normal', 'm_musculado', 'f_delgado']
P, S, UV, C, K, W = slice(0, 3), slice(3, 6), slice(6, 8), slice(8, 12), slice(12, 15), slice(15, None)

def hexa(h): return [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)] + [0.0]
def tono(t): return [t, t, t, 1.0]
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

class Malla:
    def __init__(s, V, T): s.V, s.T = V, T
    def color(s, c): s.V = s.V.copy(); s.V[:, C] = c; return s
    def limpia(s):
        u, inv = np.unique(s.T, return_inverse=True); return Malla(s.V[u], inv.reshape(-1, 3))

def junta(*ms):
    ms = [m for m in ms if m is not None and len(m.T)]; off = 0; V = []; T = []
    for m in ms: V.append(m.V); T.append(m.T + off); off += len(m.V)
    return Malla(np.vstack(V), np.vstack(T))

def corta(m, f):
    """Parte la malla por f = 0 (f: función de la posición de la piel). Devuelve (f >= 0, f < 0)."""
    if m is None or not len(m.T): return m, m
    d = f(m.V[:, S]); d = np.where(np.abs(d) < 1e-6, 1e-6, d); V = list(m.V); pos, neg, cache = [], [], {}
    def mid(a, b):
        k = (min(a, b), max(a, b))
        if k not in cache:
            t = d[k[0]] / (d[k[0]] - d[k[1]]); cache[k] = len(V); V.append(m.V[k[0]] * (1 - t) + m.V[k[1]] * t)
        return cache[k]
    sg = d[m.T] > 0; n = sg.sum(1); pos += m.T[n == 3].tolist(); neg += m.T[n == 0].tolist()
    for t, q in zip(m.T[(n == 1) | (n == 2)], sg[(n == 1) | (n == 2)]):
        solo = 1 if q.sum() == 1 else 0; i = int(np.where(q == solo)[0][0]); a, b, c = t[i], t[(i + 1) % 3], t[(i + 2) % 3]
        ab, ac = mid(a, b), mid(a, c); uno, dos = (pos, neg) if solo else (neg, pos)
        uno.append([a, ab, ac]); dos += [[ab, b, c], [ab, c, ac]]
    V = np.array(V); mk = lambda l: Malla(V, np.array(l, int).reshape(-1, 3)).limpia() if l else Malla(V[:0], np.zeros((0, 3), int))
    return mk(pos), mk(neg)

def suelda(X):
    _, i, inv = np.unique(np.round(X, 5), axis=0, return_index=True, return_inverse=True); return i, inv.ravel()

def normales(X, T):
    i, inv = suelda(X); t = inv[T]; Y = X[i]
    n = np.cross(Y[t[:, 1]] - Y[t[:, 0]], Y[t[:, 2]] - Y[t[:, 0]]); N = np.zeros_like(Y)
    for k in range(3): np.add.at(N, t[:, k], n)
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12); return N[inv]

def bordes(m):
    i, inv = suelda(m.V[:, P]); t = inv[m.T]; e = {}
    for a, b, k in ((0, 1, 2), (1, 2, 0), (2, 0, 1)):
        for u, v, x, y in zip(t[:, a], t[:, b], m.T[:, a], m.T[:, b]): e.setdefault((min(u, v), max(u, v)), []).append((x, y))
    return [v[0] for v in e.values() if len(v) == 1]

def canto(m, hacia, c, fs=None):
    """Cierra el borde de la tela hacia `hacia(V)` (posición de cada vértice por dentro): da grosor a los bajos."""
    b = bordes(m)
    if not b: return None
    b = np.array(b)
    if fs is not None:      # solo los bordes de verdad (los cortes de los bolsillos dejan medios bordes por dentro)
        b = b[np.any([np.all(np.abs(f(m.V[:, S])[b]) < 2e-4, axis=1) for f in fs], axis=0)]
    a = m.V[b[:, 0]].copy(); d = m.V[b[:, 1]].copy(); a2, d2 = a.copy(), d.copy()
    a2[:, P] = hacia(a); d2[:, P] = hacia(d); n = len(b); V = np.vstack([a, d, a2, d2]); V[:, C] = c; k = np.arange(n)
    return Malla(V, np.vstack([np.c_[k + n, k, k + 2 * n], np.c_[k + n, k + 2 * n, k + 3 * n]]))

def fuera(m, h, recto=0.0):
    """Separa la pieza h metros por la normal; recto = cuánto se parece a la normal media (bolsillos: caja, no bulto)."""
    N = normales(m.V[:, P], m.T); N = N * (1 - recto) + recto * N.mean(0) / max(np.linalg.norm(N.mean(0)), 1e-6); N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9); m = Malla(m.V.copy(), m.T); m.V[:, P] += N * h; return m

class Cuerpo:
    def __init__(s, id):
        s.id = id; d = json.load(open(f'{DIR}/piel_{id}.json')); s.sex = id[0]
        v = np.array(d['v']).reshape(-1, 3); T = np.array(d['idx']).reshape(-1, 3); nb = len(d['binds'])
        w = np.zeros((len(v), nb)); bo = np.array(d['bones'], int).reshape(len(v), -1); we = np.array(d['weights']).reshape(len(v), -1)
        np.add.at(w, (np.arange(len(v))[:, None], bo), we); w /= w.sum(1, keepdims=True)
        u, inv = np.unique(T, return_inverse=True); T = inv.reshape(-1, 3)[:, [0, 2, 1]]        # Godot: caras en sentido horario
        s.V = np.zeros((len(u), 15 + nb)); s.V[:, P] = s.V[:, S] = s.V[:, K] = v[u]; s.vf = np.array(d['v']).reshape(-1, 3); s.V[:, UV] = np.array(d['uv']).reshape(-1, 2)[u]; s.V[:, C] = 1; s.V[:, W] = w[u]
        s.T = T; s.B = {n: i for i, n in enumerate(d['binds'])}; s.h = {k: np.array(x) for k, x in d['heads'].items()}; s.nb = nb
        s.wi, s.inv = suelda(s.V[:, P]); s.X = s.V[s.wi][:, P]; s.t = s.inv[T]
        e = np.vstack([s.t[:, [0, 1]], s.t[:, [1, 2]], s.t[:, [2, 0]]]); s.e = np.unique(np.sort(e, 1), axis=0)
        s.N = normales(s.X, s.t); s.eye = 1.696 if s.sex == 'm' else 1.656
        if (s.N * (s.X - s.X.mean(0)))[:, 2].mean() < 0: raise SystemExit('caras al revés')
        s.top = s.X[:, 1].max(); s.arm = (np.abs(s.X[:, 0]) > s.h['upperarm_l'][0] - 0.01) & (s.X[:, 1] > s.h['upperarm_l'][1] - 0.13)
    def suave(s, X, n, k=0.5, solo=None):
        X = X.copy(); g = np.bincount(s.e.ravel(), minlength=len(X))[:, None]
        for _ in range(n):
            a = np.zeros_like(X); np.add.at(a, s.e[:, 0], X[s.e[:, 1]]); np.add.at(a, s.e[:, 1], X[s.e[:, 0]])
            Y = X + k * (a / np.maximum(g, 1) - X); X = Y if solo is None else np.where(solo[:, None], Y, X)
        return X
    def holgura(s, X, mn):
        d = ((X - s.X) * s.N).sum(1); return X + s.N * np.maximum((mn(s.X) if callable(mn) else mn) - d, 0)[:, None]
    def tela(s, off, mn, it=14, caida=None):
        """Piel alisada y separada: `caida(X)` recoloca los puntos para que la tela cuelgue."""
        X = s.suave(s.X, it); N = normales(X, s.t); o = off(s.X)[:, None] if callable(off) else off
        X = s.holgura(X + N * o, mn)
        if caida: X = s.holgura(caida(X), mn)
        X = s.holgura(s.suave(X, 2), mn); V = s.V.copy(); V[:, P] = V[:, S] = X[s.inv]; return Malla(V, s.T)
    def cuelga(s, X, sel, eje, a0, a1, pend, mezcla, nb=24):
        """De a0 a a1 (alturas o distancias), el radio no baja más deprisa que `pend`: quita cinturas y tobillos."""
        cx, ax, u, v = eje; q = X - cx; t = q @ ax; pu, pv = q @ u, q @ v; r = np.hypot(pu, pv); th = np.arctan2(pv, pu)
        ns = max(int(abs(a1 - a0) / 0.02), 2); si = np.clip(((t - a0) / (a1 - a0) * ns).astype(int), 0, ns - 1); ti = ((th + np.pi) / (2 * np.pi) * nb).astype(int) % nb
        m = sel & ((t - a0) / (a1 - a0) >= 0) & ((t - a0) / (a1 - a0) <= 1.0); R = np.zeros((ns, nb)); np.maximum.at(R, (si[m], ti[m]), r[m])
        for k in range(1, ns): R[k] = np.maximum(R[k], R[k - 1] - pend * abs(a1 - a0) / ns)
        for _ in range(2): R = (np.roll(R, 1, 1) + 2 * R + np.roll(R, -1, 1)) / 4
        f = (t - a0) / (a1 - a0) * ns - 0.5; k0 = np.clip(np.floor(f).astype(int), 0, ns - 1); k1 = np.minimum(k0 + 1, ns - 1); fr = np.clip(f - k0, 0, 1)
        g = (th + np.pi) / (2 * np.pi) * nb - 0.5; j0 = np.floor(g).astype(int); jf = g - j0; j1 = (j0 + 1) % nb; j0 %= nb
        rr = (R[k0, j0] * (1 - fr) + R[k1, j0] * fr) * (1 - jf) + (R[k0, j1] * (1 - fr) + R[k1, j1] * fr) * jf
        k = np.where(m, np.maximum(rr, r) / np.maximum(r, 1e-6), 1.0); k = 1 + (np.minimum(k, 1.9) - 1) * mezcla
        return cx + np.outer(t, ax) + np.outer(pu * k, u) + np.outer(pv * k, v)
    # --- piezas a partir de anillos (suelas, viseras, cuellos, faldones): filas de puntos y pesos iguales
    def rejilla(s, G, w, c, cerrada=True, uv=None):
        r, n = G.shape[:2]; V = np.zeros((r * n, 15 + s.nb)); V[:, P] = V[:, S] = V[:, K] = G.reshape(-1, 3); V[:, C] = c; V[:, W] = w.reshape(-1, s.nb) if w.ndim > 1 else w
        V[:, UV] = -1 if uv is None else uv; T = []
        for i in range(r - 1):
            for k in range(n if cerrada else n - 1):
                a, b = i * n + k, i * n + (k + 1) % n; T += [[a, b, a + n], [b, b + n, a + n]]
        return Malla(V, np.array(T))
    def tapa(s, ring, w, c, arriba):
        n = len(ring); V = np.zeros((n + 1, 15 + s.nb)); V[:n, P] = ring; V[n, P] = ring.mean(0); V[:, S] = V[:, K] = V[:, P]; V[:, C] = c; V[:, UV] = -1
        V[:n, W] = w; V[n, W] = np.atleast_2d(w).mean(0); k = np.arange(n); T = np.c_[k, (k + 1) % n, np.full(n, n)]; m = Malla(V, T)
        return orienta(m, np.array([0, 1.0 if arriba else -1.0, 0]))
    def hueso(s, *p):
        w = np.zeros(s.nb)
        for b, k in p: w[s.B[b]] = k
        return w
    def cerca(s, Q, sel=None):
        X = s.X if sel is None else s.X[sel]; Wt = s.V[s.wi][:, W]; Wt = Wt if sel is None else Wt[sel]
        d = ((Q[:, None] - X[None]) ** 2).sum(-1); return Wt[d.argmin(1)]

def orienta(m, dirv=None, centro=None):
    X = m.V[:, P]; n = np.cross(X[m.T[:, 1]] - X[m.T[:, 0]], X[m.T[:, 2]] - X[m.T[:, 0]]); c = X[m.T].mean(1)
    ref = np.broadcast_to(dirv, n.shape) if dirv is not None else c - (centro(c) if callable(centro) else centro)
    bad = (n * ref).sum(1) < 0; T = m.T.copy(); T[bad] = T[bad][:, [0, 2, 1]]; return Malla(m.V, T)

X_, Y_, Z_ = np.eye(3)
def entre(g, a):      # |g| < a como dos planos (con el valor absoluto un triángulo que cruza los dos lados se perdería)
    return [lambda p: a - g(p), lambda p: a + g(p)]
class Caja(list): recto = 0.8
def caja(x0, x1, y0, y1, frente=True):   # rectángulo en la parte de delante (o detrás)
    r = [lambda p: p[:, 0] - x0, lambda p: x1 - p[:, 0], lambda p: p[:, 1] - y0, lambda p: y1 - p[:, 1], (lambda p: p[:, 2] + 0.01) if frente else (lambda p: -0.03 - p[:, 2])]
    return Caja(r) if x1 - x0 < 0.1 and y1 - y0 < 0.12 else r

def recorta(m, fs):
    # solo se cortan los triángulos que pueden tocar la zona: si no, cada plano partiría la prenda entera
    ok = np.ones(len(m.T), bool)
    for f in fs: ok &= f(m.V[:, S])[m.T].max(1) >= -1e-6
    resto = [Malla(m.V, m.T[~ok]).limpia()] if (~ok).any() else []; m = Malla(m.V, m.T[ok]).limpia() if ok.any() else Malla(m.V[:0], m.T[:0])
    for f in fs: m, o = corta(m, f); resto.append(o)
    return m, junta(*resto)

def pieza(m, fs, h, c, cb=None, recto=0.0):
    """Recorta una pieza (bolsillo, tapeta, banda), la levanta h y le pone canto. El resto se queda igual."""
    d, o = recorta(m, fs)
    if not len(d.T): return o
    base = d.V[:, P].copy(); e = fuera(d, h, max(recto, getattr(fs, 'recto', 0.0))).color(c); cc = cb if cb is not None else ([x * 0.72 for x in c[:3]] + [c[3]])
    key = {tuple(np.round(q, 5)): b for q, b in zip(e.V[:, P], base)}
    r = canto(e, lambda V: np.array([key[tuple(np.round(q, 5))] for q in V[:, P]]), cc); return junta(o, e, r, d if recto or hasattr(fs, 'recto') else None)      # debajo de un bolsillo sigue la tela

def banda(m, f, ancho, h, c):   # tira a lo largo de un borde f = 0
    return pieza(m, [lambda p: ancho - f(p)], h, c)

def bajo(cu, m, fs, t=0.6, prof=0.75):    # canto hacia la piel en todos los bordes
    def dentro(V): return V[:, P] + (V[:, K] - V[:, P]) * prof
    return junta(m, canto(m, dentro, tono(t), fs))

def torso(cu, off, mn, it, xs, yh, rn, zn=0.0, pend=0.12, mezcla=0.8, manga=None, yl=None, sisa=None):
    """Tela de tronco y mangas, cortada por puño (|x| < xs), bajo (y > yh) y cuello (cilindro de radio rn)."""
    h = cu.h; y3 = h['spine_03'][1]; xa = h['upperarm_l'][0]
    ejeT = (np.array([0, 0, -0.012]), Y_, X_, Z_); noarm = ~cu.arm
    def cae(X):
        X = cu.cuelga(X, noarm & (cu.X[:, 1] < y3 + 0.05), ejeT, y3 + 0.04, h['pelvis'][1] - 0.1, pend, mezcla)
        if manga:
            for sg, l in ((1, 'l'), (-1, 'r')):
                a = h['upperarm_' + l]; eje = (np.array([0, a[1], a[2] - 0.004]), X_ * sg, Y_, Z_)
                X = cu.cuelga(X, cu.X[:, 0] * sg > xa + 0.02, eje, xa + 0.05, h['hand_l'][0] - 0.01, manga, 0.85, 16)
        return X
    m = cu.tela(off, mn, it, cae); cz = h['neck_01'][2] + 0.012 + zn
    # el cuello corre algo hacia delante: así baja por el pecho y sube por la nuca
    ny = h['neck_01'][1]; rr = lambda p: rn + 4 * np.maximum(0, p[:, 1] - ny - 0.008) * ss(0.0, 0.03, p[:, 2] - cz)
    fn = lambda p: np.maximum(np.hypot(p[:, 0], (p[:, 2] - cz) * 0.92) - rr(p), (h['neck_01'][1] - 0.075 if yl is None else yl) - p[:, 1])
    fs = (lambda p: xs - np.abs(p[:, 0])) if sisa is None else (lambda p: np.maximum(xs - np.abs(p[:, 0]), (sisa - p[:, 1]) * 0.7)); fh = lambda p: p[:, 1] - yh
    m, _ = recorta(m, [fs, fh, fn, lambda p: h['Head'][1] - 0.012 - p[:, 1]]); cu.cub = [fs, fh, fn, lambda p: h['Head'][1] - 0.03 - p[:, 1]]; return m, fn, fs, fh

def boca(cu, m, fn, n=26, hueco=0.0, detras=np.pi / 2):
    """Puntos del borde del cuello por ángulo (0 = delante), con pesos."""
    ed = np.unique(np.array(bordes(m)).ravel()); V = m.V[ed]; V = V[np.abs(fn(V[:, S])) < 0.003]; cz = cu.h['neck_01'][2] + 0.012
    th = np.arctan2(V[:, 0], V[:, 2] - cz); o = np.argsort(th); th, V = th[o], V[o]; a = np.linspace(-np.pi + hueco, np.pi - hueco, n) + np.pi
    th2 = np.r_[th - 2 * np.pi, th, th + 2 * np.pi, th + 4 * np.pi]; V2 = np.vstack([V] * 4); B = np.stack([np.interp(a, th2, V2[:, k]) for k in range(V.shape[1])], 1)
    for _ in range(5):       # el borde lleva quiebros de los cortes: se alisa (cerrado o con los extremos quietos)
        A = np.vstack([B[1:2] if hueco else B[-2:-1], B, B[-2:-1] if hueco else B[1:2]]); B[:, P] = (A[:-2, P] + 2 * A[1:-1, P] + A[2:, P]) / 4
    if not hueco: B[-1] = B[0]
    return B, a

def cuello(cu, m, fn, perfil, c, hueco=0.0, uv=None):
    """Cuello con perfil [(hacia fuera, hacia arriba), …] que sale del borde; hueco = abertura delante (rad)."""
    B, a = boca(cu, m, fn, 27, hueco); out = np.stack([np.sin(a), np.zeros_like(a), np.cos(a)], 1); G = []
    for i, (o, u) in enumerate(perfil):
        q = B[:, P] + out * (o(a)[:, None] if callable(o) else o); q[:, 1] += u(a) if callable(u) else u; G.append(q)
    w = np.repeat(B[None][:, :, W], len(G), 0).copy(); r = cu.rejilla(np.array(G), w, c, hueco == 0.0); r.V[:, UV] = np.tile(B[:, UV], (len(G), 1)); return r

def pantalon(cu, bota, cargo):
    h = cu.h; yw = h['spine_01'][1] + 0.012; lx = h['thigh_l'][0]; yb = h['foot_l'][1] + 0.02
    g = 0.02 if cargo else 0.013
    def cae(X):
        for sg in (1, -1):
            eje = (np.array([lx * sg, 0, -0.045]), Y_, X_, Z_)
            X = cu.cuelga(X, (cu.X[:, 0] * sg > 0) & ~cu.arm & (cu.X[:, 1] < h['thigh_l'][1] - 0.05), eje, h['thigh_l'][1] - 0.12, yb - 0.03, 0.07 if cargo else 0.1, 0.9 if cargo else 0.75, 18)
            s_ = (cu.X[:, 0] * sg > 0) & (cu.X[:, 1] < h['pelvis'][1] - 0.04); X[s_, 0] = np.where(X[s_, 0] * sg < 0.004, 0.004 * sg, X[s_, 0])
        # arrugas en rodilla y tobillo
        y = cu.X[:, 1]; k = np.exp(-((y - h['calf_l'][1]) / 0.07) ** 2) + 0.9 * ss(0.24, 0.13, y); leg = y < h['thigh_l'][1] - 0.1
        X[:, 2] += np.where(leg, 0.0035 * k * np.sin(y * 150 + np.abs(cu.X[:, 0]) * 30), 0)
        if bota:      # metido en la caña: se ciñe justo encima
            k = (ss(0.42, 0.345, y) * leg)[:, None]; X = X * (1 - k) + (cu.X + cu.N * 0.004) * k
        return X
    m = cu.tela(lambda p: np.where(p[:, 1] > h['pelvis'][1], 0.007, g), lambda p: np.where(bota & (p[:, 1] < 0.345), 0.002, 0.006), 10, cae)
    fw = lambda p: yw - p[:, 1]; ya = 0.285 if bota else yb
    fa = lambda p: p[:, 1] - ya; m, _ = recorta(m, [fw, fa])
    if not bota: m = banda(m, fa, 0.028, 0.003, tono(0.84))
    m = banda(m, fw, 0.034, 0.003, [0.2, 0.16, 0.12, 0.0]); y0 = yw - 0.034      # cinturón con hebilla
    m = pieza(m, caja(-0.02, 0.02, yw - 0.031, yw - 0.003), 0.003, hexa('b9b2a0')); cu.cub = [fw, fa]
    for sg in (1, -1):
        xx = lambda p, sg=sg: p[:, 0] * sg
        if cargo:     # bolsillo de fuelle en el muslo, con tapa, y rodillera
            yt = (h['thigh_l'][1] + h['calf_l'][1]) / 2 + 0.045
            lado = [lambda p: xx(p) - lx - 0.03, lambda p: 0.035 - p[:, 2] - 0.0 , lambda p: p[:, 2] + 0.115]
            m = pieza(m, lado + [lambda p: p[:, 1] - yt + 0.13, lambda p: yt - 0.034 - p[:, 1]], 0.017, tono(0.9), None, 0.8)
            m = pieza(m, lado + [lambda p: p[:, 1] - yt + 0.034, lambda p: yt - p[:, 1]], 0.022, tono(0.78), None, 0.8)
            yk = h['calf_l'][1]; m = pieza(m, [*entre(lambda p: xx(p) - lx, 0.045), lambda p: p[:, 1] - yk + 0.055, lambda p: yk + 0.06 - p[:, 1], lambda p: p[:, 2] + 0.02], 0.005, tono(0.88))
        else:         # vaquero sencillo: bolsillos de atrás
            m = pieza(m, [lambda p: xx(p) - 0.045, lambda p: 0.115 - xx(p), lambda p: p[:, 1] - h['pelvis'][1] + 0.105, lambda p: h['pelvis'][1] - 0.012 - p[:, 1], lambda p: -0.06 - p[:, 2]], 0.004, tono(0.86))
    return bajo(cu, m, [fw, fa])

def pie(cu, bota):
    """Bota o zapatilla por anillos a lo largo del pie: sin dedos marcados, con suela y cordones."""
    out = []; h = cu.h
    for sg, l in ((1, 'l'), (-1, 'r')):
        f = cu.X[(cu.X[:, 0] * sg > 0) & (cu.X[:, 1] < 0.095)]; q = f[:, [0, 2]]; tal = q[q[:, 1] < q[:, 1].min() + 0.03].mean(0); pun = q[q[:, 1] > q[:, 1].max() - 0.03].mean(0)
        ax = (pun - tal) / np.linalg.norm(pun - tal); lat = np.array([ax[1], -ax[0]]) * sg; lat = lat if lat[0] * sg > 0 else -lat
        a = (q - tal) @ ax; b = (q - tal) @ lat; a0, a1 = a.min() - 0.012, a.max() + 0.014; L = a1 - a0; ns, n = (10, 10) if '_' in cu.id else (15, 14)
        g = 0.013 if bota else 0.01; suelo = cu.X[:, 1].min() - 0.004; al = 0.026 if bota else 0.022; R = []; Rs = []; We = []
        t = (1 - np.cos(np.linspace(0.07, np.pi - 0.06, ns))) / 2; ab = (h['ball_' + l][[0, 2]] - tal) @ ax
        for k in t:
            s_ = a0 + L * k; near = np.abs(a - np.clip(s_, a.min() + 0.012, a.max() - 0.016)) < 0.024; lo, hi = b[near].min(), b[near].max(); alto = f[near][:, 1].max()
            fin = np.sqrt(np.clip(1 - np.abs(2 * k - 1) ** 4, 0, 1)); fin = max(fin, 0.2)   # puntera y talón redondos (antes cortados en plano)
            wd = ((hi - lo) / 2 + g) * fin; ce = (lo + hi) / 2
            alto = min(alto, 0.092) + g * 1.1; alto = max(alto * (0.62 + 0.38 * fin), (0.058 if bota else 0.05) * (0.78 + 0.22 * fin))
            an = np.linspace(0, np.pi, n); cx = np.sign(np.cos(an)) * np.abs(np.cos(an)) ** 0.75 * wd + ce; yy = al + suelo + np.abs(np.sin(an)) ** 0.8 * (alto - al - suelo)
            c2 = tal + ax * s_; R.append(np.stack([c2[0] + lat[0] * cx, yy, c2[1] + lat[1] * cx], 1))
            for_s = [(-1.0), (1.0)]; Rs.append([[c2[0] + lat[0] * (ce + z * (wd + 0.005)), 0, c2[1] + lat[1] * (ce + z * (wd + 0.005))] for z in for_s])
            kb = float(ss(ab - 0.03, ab + 0.03, s_)); We.append(cu.hueso(('foot_' + l, 1 - kb), ('ball_' + l, kb)))
        R = np.array(R); We = np.array(We); We2 = np.repeat(We[:, None], n, 1); cen = R.mean((0, 1)); cen[1] = 0.03
        up = orienta(cu.rejilla(R, We2, tono(1.0), False), centro=cen)
        for e in (0, -1):      # talón y puntera
            out.append(orienta(cu.tapa(R[e], We2[e], tono(0.95) if e == 0 else (tono(0.8) if bota else hexa('e4e0d6')), True), centro=cen))
        if not bota:   # puntera de goma y franja a los lados
            m2 = up; m2 = pieza(m2, [lambda p: (p[:, [0, 2]] - tal) @ ax - (a1 - 0.045)], 0.002, hexa('e4e0d6'))
            m2 = pieza(m2, [*entre(lambda p: (p[:, [0, 2]] - tal) @ ax - (a0 + L * 0.5) - (p[:, 1] - 0.05) * 0.5, 0.016), lambda p: 0.068 - p[:, 1]], 0.0015, hexa('e4e0d6')); up = m2
        else:
            up = pieza(up, [lambda p: (p[:, [0, 2]] - tal) @ ax - (a1 - 0.062)], 0.003, tono(0.8))
        out.append(up)
        # suela: contorno cerrado con dos alturas
        Rs = np.array(Rs); con = np.vstack([Rs[:, 0], Rs[::-1, 1]]); wc = np.vstack([We, We[::-1]]); cs = hexa('2b2622') if bota else hexa('ded9cd')
        pa = con.copy(); pa[:, 1] = al + suelo + 0.003; pb = con.copy(); pb[:, 1] = suelo; ex = np.array([cen[0], 0, cen[2]])
        out.append(orienta(cu.rejilla(np.array([pb, pa]), np.array([wc, wc]), cs), centro=lambda c: np.c_[np.full(len(c), ex[0]), c[:, 1], np.full(len(c), ex[2])] * [1, 1, 0] + np.c_[np.zeros((len(c), 2)), np.clip(c[:, 2], ex[2] - 0.06, ex[2] + 0.06)]))
        out.append(cu.tapa(pa, wc, cs, True)); out.append(cu.tapa(pb, wc, [x * 0.7 for x in cs[:3]] + [0], False))
        # caña (bota) o cuello del tobillo (zapatilla)
        ank = h['foot_' + l]; ks = [0.05, 0.1, 0.16, 0.25, 0.325] if bota else [0.045, 0.075, 0.1]; G = []; Gw = []; an = np.linspace(0, 2 * np.pi, 13)[:-1]
        for i, y in enumerate(ks):
            z = cu.X[(cu.X[:, 0] * sg > 0) & (cu.X[:, 2] < ank[2] + 0.075)]; z = z[np.argsort(np.abs(z[:, 1] - max(y, 0.1)))[:12]]; cc = (z.min(0) + z.max(0)) / 2; rr = (z.max(0) - z.min(0)) / 2 + (0.02 if bota else 0.012)
            if bota: rr = np.maximum(rr, [0.057, 0, 0.062])
            G.append(np.stack([cc[0] + np.cos(an) * rr[0], np.full(12, y), cc[2] + np.sin(an) * rr[2]], 1)); kf = float(ss(0.13, 0.06, y)); Gw.append(np.repeat(cu.hueso(('foot_' + l, kf), ('calf_' + l, 1 - kf))[None], 12, 0))
        G = np.array(G); Gw = np.array(Gw); eje = lambda c: np.c_[np.full(len(c), ank[0]), c[:, 1], np.full(len(c), G[:, :, 2].mean())]
        ca = orienta(cu.rejilla(G, Gw, tono(1.0)), centro=eje); borde = G[-1].copy(); m0 = borde.mean(0)
        def aro(y0, y1, e, c, gw): 
            r0 = (borde - m0) * e + m0; A = np.array([r0 + [0, y0, 0], r0 + [0, y1, 0]]); dn = (borde - m0) * 0.8 + m0; return [orienta(cu.rejilla(A, np.array([gw, gw]), c), centro=eje), cu.rejilla(np.array([r0 + [0, y1, 0], dn + [0, y1 - 0.012, 0]]), np.array([gw, gw]), [x * 0.6 for x in c[:3]] + [c[3]])]
        ar = aro(-0.03 if bota else -0.016, 0.008, 1.15, tono(0.72), Gw[-1]); ar[1] = orienta(ar[1], Y_); out += [ca] + ar
        # cordones sobre el empeine
        cl = hexa('b98a5a') if bota else hexa('f2efe6'); 
        pts = ([(0.45, None), (0.53, None), (0.0, 0.12), (0.0, 0.16), (0.0, 0.2), (0.0, 0.24)] if bota else [(0.42, None), (0.5, None), (0.58, None)])
        for k, y in pts:
            if y is None:
                i = int(np.argmin(np.abs(t - k))); c0 = (R[i][n // 2 - 1] + R[i][n // 2]) / 2 + [0, 0.002, 0]; w = We[i]; wd = 0.02; e1 = np.array([lat[0], 0, lat[1]]); e2 = np.array([ax[0], 0, ax[1]]); nn = Y_
            else:
                i = int(np.argmin(np.abs(np.array(ks) - y))); rz = np.interp(y, ks, G[:, :, 2].max(1)); c0 = np.array([G[i][:, 0].mean(), y, rz + 0.001]); w = Gw[i][0]; wd = 0.02; e1 = X_; e2 = Y_; nn = Z_
            q = [c0 + e1 * wd * a_ + e2 * 0.005 * b_ + nn * 0.004 * c_ for c_ in (0, 1) for a_, b_ in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; V = np.zeros((8, 15 + cu.nb)); V[:, P] = V[:, S] = V[:, K] = q; V[:, C] = cl; V[:, W] = w; V[:, UV] = -1
            out.append(orienta(Malla(V, np.array([[4, 5, 6], [4, 6, 7], [0, 1, 5], [0, 5, 4], [1, 2, 6], [1, 6, 5], [2, 3, 7], [2, 7, 6], [3, 0, 4], [3, 4, 7]])), centro=np.array(q).mean(0)))
    return junta(*out)

def guantes(cu):
    xh = cu.h['hand_l'][0]; m = cu.tela(0.0045, 0.004, 1); f = lambda p: np.abs(p[:, 0]) - (xh - 0.035); m, _ = corta(m, f); m = banda(m, f, 0.03, 0.006, tono(0.74))
    m = pieza(m, [lambda p: np.abs(p[:, 0]) - xh - 0.02, *entre(lambda p: p[:, 0], xh + 0.075), lambda p: p[:, 1] - cu.h['hand_l'][1] - 0.004, *entre(lambda p: p[:, 2] - cu.h['hand_l'][2], 0.03)], 0.003, tono(0.86)); return bajo(cu, m, [f])

def faldon(cu, y0, y1, g, c):
    """Faldón del abrigo: un tubo que envuelve las dos piernas y se mueve con ellas."""
    h = cu.h; n = 28; an = np.linspace(0, 2 * np.pi, n + 1)[:-1]; G = []; Wt = []; X = cu.X[~cu.arm]; prev = None
    for y in np.linspace(y0, y1, 6):
        z = X[np.abs(X[:, 1] - y) < 0.02]; r = np.array([(z[:, 0].max() - z[:, 0].min()) / 2, (z[:, 2].max() - z[:, 2].min()) / 2]) + g + 0.022 * ss(0, 0.07, y0 - y) + (y0 - y) * 0.09; cz = (z[:, 2].max() + z[:, 2].min()) / 2
        r = r if prev is None else np.maximum(r, prev); prev = r
        G.append(np.stack([np.cos(an) * r[0], np.full(n, y), cz + np.sin(an) * r[1]], 1)); k = float(ss(h['thigh_l'][1] + 0.03, h['thigh_l'][1] - 0.22, y)) * 0.95; L = ss(-0.6, 0.6, np.cos(an))
        Wt.append(np.array([cu.hueso(('pelvis', 1 - k), ('thigh_l', k * a), ('thigh_r', k * (1 - a))) for a in L]))
    m = orienta(cu.rejilla(np.array(G), np.array(Wt), c), centro=lambda c: c * [0, 1, 0]); b = G[-1]; dn = b * [0.9, 1, 0.9] + [0, 0.012, 0]
    return junta(m, orienta(cu.rejilla(np.array([b, dn]), np.array([Wt[-1], Wt[-1]]), [x * 0.55 for x in c[:3]] + [c[3]]), -Y_))

class Tapa(dict):      # guarda con cada prenda la zona de piel que tapa (cu.cub)
    def __init__(s, cu): super().__init__(); s.cu = cu; s.tapa = {}
    def __setitem__(s, k, v): super().__setitem__(k, v); s.tapa[k] = s.cu.cub

def prendas(cu):
    h = cu.h; g = Tapa(cu); xa = h['upperarm_l'][0]; xe = h['lowerarm_l'][0]; xh = h['hand_l'][0]; ys = h['spine_01'][1]; y3 = h['spine_03'][1]; m_ = cu.sex == 'm'; rn = 0.075 if m_ else 0.062
    mz = 0.8 if m_ else 0.45; yp = h['pelvis'][1]; an = 0.16 if m_ else 0.13
    # camiseta: holgada, manga corta, cuello acanalado
    m, fn, fs, fh = torso(cu, lambda p: 0.012 + 0.01 * ss(y3, ys + 0.02, p[:, 1]) + 0.006 * ss(xa, xe, np.abs(p[:, 0])), lambda p: 0.009 + 0.009 * ss(y3 - 0.05, ys + 0.03, p[:, 1]), 16, xa + 0.125, yp + (0.01 if m_ else 0.03), rn, 0.008, 0.1, mz, 0.0)
    m = banda(m, fn, 0.013, 0.002, tono(0.78)); m = banda(m, fs, 0.014, 0.002, tono(0.86)); m = banda(m, fh, 0.016, 0.002, tono(0.86)); g['camiseta'] = bajo(cu, m, [fn, fs, fh])
    yj = yp - (0.03 if m_ else 0.0)
    # chaqueta de piel: cremallera, solapas, bolsillos, puños y cinturilla
    m, fn, fs, fh = torso(cu, 0.021, 0.015, 20, xh - 0.02, yj, rn + 0.006, 0.0, 0.05, mz + 0.15, 0.05)
    m = banda(m, fs, 0.045, 0.004, tono(0.74)); m = banda(m, fh, 0.045, 0.004, tono(0.74)); m = pieza(m, caja(-0.009, 0.009, yj, h['neck_01'][1] - 0.02), 0.004, hexa('d8cfb8'))
    for sg in (1, -1):
        a, b = sorted((0.035 * sg, 0.115 * sg)); m = pieza(m, caja(a, b, ys + 0.0, ys + 0.06), 0.007, tono(0.86)); m = pieza(m, caja(a - 0.003, b + 0.003, ys + 0.055, ys + 0.077), 0.011, tono(0.7))
    sol = lambda a: 0.055 + 0.018 * np.abs(np.cos(a / 2 )) ** 2
    m0 = bajo(cu, m, [fn, fs, fh]); g['chaqueta_piel'] = junta(m0, cuello(cu, m, fn, [(-0.004, -0.004), (0.004, 0.03), (0.014, 0.034), (lambda a: sol(a) * 0.72, lambda a: -0.022 - 0.03 * ss(0.4, 1.0, np.cos(a)))], tono(0.8), 0.2 + 0.0))
    # abrigo: borrego en cuello, puños y tapeta; botones de madera y faldón
    fur = hexa('e6dcc8'); m, fn, fs, fh = torso(cu, 0.03, 0.022, 26, xh - 0.015, yp + 0.02, rn + 0.012, 0.0, 0.03, mz + 0.2, 0.0)
    m = banda(m, fs, 0.05, 0.01, fur); top = h['neck_01'][1] - 0.03; m = pieza(m, caja(-0.02, 0.02, yp + 0.02, top), 0.007, [x * 0.94 for x in fur[:3]] + [0])
    for k in range(4): y = ys + 0.03 + k * 0.085; m = pieza(m, caja(0.026, 0.044, y, y + 0.018), 0.008, hexa('5e3b1f'))
    fl = faldon(cu, yp + 0.03, h['thigh_l'][1] - 0.2, 0.036 if m_ else 0.046, tono(0.97))
    fl = pieza(fl, [*entre(lambda p: p[:, 0], 0.02), lambda p: p[:, 2]], 0.006, [x * 0.94 for x in fur[:3]] + [0])
    for sg in (1, -1): a, b = sorted((0.05 * sg, 0.13 * sg)); fl = pieza(fl, caja(a, b, yp - 0.13, yp - 0.05), 0.009, tono(0.84))
    cin = pieza(m, [lambda p: yp + 0.075 - p[:, 1], lambda p: p[:, 1] - yp - 0.035], 0.006, tono(0.72))
    g['abrigo_invierno'] = junta(bajo(cu, cin, [fn, fs, fh]), fl, cuello(cu, m, fn, [(-0.012, -0.01), (0.0, 0.035), (0.022, 0.052), (0.05, 0.03), (0.055, -0.005), (0.03, -0.03)], fur, 0.12))
    # chaleco táctico: placas delante y detrás, hombreras, correas y portacargadores
    m, fn, fs, fh = torso(cu, 0.016, lambda p: 0.011 + 0.008 * ss(y3 - 0.05, ys + 0.03, p[:, 1]), 24, xa - 0.035, ys - 0.045, rn + 0.018, 0.006, 0.06, mz, None, None, h['upperarm_l'][1] - 0.1)
    m = banda(m, fs, 0.014, 0.003, tono(0.7)); m = banda(m, fn, 0.014, 0.003, tono(0.7)); neg = hexa('2c2f2a')
    m = pieza(m, caja(-0.125 * an / 0.16, 0.125 * an / 0.16, ys - 0.03, y3 + 0.09), 0.016, tono(0.93)); m = pieza(m, caja(-0.13 * an / 0.16, 0.13 * an / 0.16, ys - 0.03, y3 + 0.1, False), 0.016, tono(0.93))
    for y in (ys + 0.012, ys + 0.125): m = pieza(m, [lambda p: p[:, 1] - y, lambda p: y + 0.017 - p[:, 1]], 0.0035, neg)
    for i in range(3):
        x = (i - 1) * 0.074 * an / 0.16; w = 0.03 * an / 0.16; m = pieza(m, caja(x - w, x + w, ys + 0.034, ys + 0.1), 0.018, tono(0.82)); m = pieza(m, caja(x - w - 0.002, x + w + 0.002, ys + 0.088, ys + 0.112), 0.023, tono(0.68))
    m = pieza(m, caja(0.03, 0.095 * an / 0.16, ys + 0.165, ys + 0.215), 0.01, tono(0.78))
    for sg in (1, -1): m = pieza(m, [lambda p: p[:, 0] * sg - rn - 0.024, lambda p: xa - 0.062 - p[:, 0] * sg, lambda p: p[:, 1] - y3 - 0.115], 0.008, tono(0.76))
    g['chaleco'] = bajo(cu, m, [fn, fs, fh])
    # correas de la mochila: del pecho al hombro, por encima de cualquier abrigo
    m, fn, fs, fh = torso(cu, 0.034, 0.03, 24, xa, ys + 0.06, rn + 0.01, 0.0, 0.05, mz)
    x0 = 0.12 if m_ else 0.098; m, _ = recorta(m, [*entre(lambda p: np.abs(p[:, 0]) - x0, 0.018), lambda p: p[:, 2] + 0.1])
    g['correas'] = junta(m.color(tono(1.0)), canto(m, lambda V: V[:, P] + (V[:, K] - V[:, P]) * 0.25, tono(0.7)))
    # trajes enteros
    def entero(off, mn, it, xs, rcu, pend, mez, man, ajust, bota=False):
        lx = h['thigh_l'][0]; yb = 0.285 if bota else h['foot_l'][1] + 0.02
        base, fn, fs, fh = torso(cu, off, mn, it, xs, -1.0, rcu, 0.0, pend, mez, man)
        if not ajust:       # perneras con caída
            Q = base.V[:, P]; y = base.V[:, 1 + 3]; k = ss(h['thigh_l'][1] - 0.1, yb, y)
            if bota: k = 0.6 * k * ss(0.36, 0.45, y)
            for sg in (1, -1): s_ = (base.V[:, 3] * sg > 0) & (y < h['thigh_l'][1] - 0.05) & (np.abs(base.V[:, 3]) < xa); c0 = np.array([lx * sg, 0, -0.045]); q = Q[s_] - c0; q[:, [0, 2]] *= (1 + 0.42 * k[s_])[:, None]; q[:, 0] = np.where((q[:, 0] + lx * sg) * sg < 0.004, 0.004 * sg - lx * sg, q[:, 0]); Q[s_] = q + c0
            if bota: e_ = (ss(0.42, 0.335, y) * (y < 0.6))[:, None]; Q[:] = Q * (1 - e_) + (base.V[:, K] + (Q - base.V[:, K]) * 0.2) * e_; base.V[:, S] = Q
            else: base.V[:, S] = Q
        fb = lambda p: p[:, 1] - yb; base, _ = corta(base, fb); cu.cub = [fn, fs, fb, lambda p: h['Head'][1] - 0.03 - p[:, 1]]; return base, fn, fs, fb
    m, fn, fs, fb = entero(0.006, 0.005, 5, xh - 0.01, rn - 0.006, 0.6, 0.2, None, True); az = hexa('4a86b0')
    m = pieza(m, caja(-0.007, 0.007, yp + 0.04, h['neck_01'][1] - 0.02), 0.003, hexa('e0b52a'))
    m = pieza(m, [*entre(lambda p: p[:, 2] + 0.045, 0.016), *entre(lambda p: p[:, 0], 0.24), lambda p: h['thigh_l'][1] - 0.06 - p[:, 1], lambda p: np.abs(p[:, 0]) - h['thigh_l'][0]], 0.002, az)
    m = pieza(m, [*entre(lambda p: p[:, 2] + 0.06, 0.016), lambda p: np.abs(p[:, 0]) - xa - 0.05, lambda p: p[:, 1] - h['hand_l'][1]], 0.002, az)
    m = banda(m, fs, 0.02, 0.003, tono(0.65)); m = banda(m, fb, 0.02, 0.003, tono(0.65)); g['traje_buzo'] = junta(bajo(cu, m, [fn, fs, fb]), cuello(cu, m, fn, [(-0.002, -0.004), (-0.004, 0.035), (-0.01, 0.036)], tono(0.7)))
    for bota in (False, True):
        m, fn, fs, fb = entero(0.022, 0.014, 26, xh - 0.005, rn + 0.004, 0.02, mz + 0.2, 0.0, False, bota); bl = hexa('e6e6dc'); go = hexa('2a2c2e')
        m = pieza(m, caja(-0.01, 0.01, yp + 0.02, h['neck_01'][1] - 0.02), 0.004, hexa('3a3e40'))
        for y in (ys + 0.03, h['calf_l'][1] + 0.1): m = pieza(m, [lambda p: p[:, 1] - y, lambda p: y + 0.024 - p[:, 1]], 0.003, bl)
        m = pieza(m, [lambda p: np.abs(p[:, 0]) - xe + 0.08, *entre(lambda p: p[:, 0], xe - 0.056)], 0.003, bl); m = banda(m, fs, 0.05, 0.005, go); m = m if bota else banda(m, fb, 0.05, 0.005, go)
        g['traje_nbq' + ('_bota' if bota else '')] = junta(bajo(cu, m, [fn, fs, fb]), cuello(cu, m, fn, [(-0.004, -0.004), (0.004, 0.03), (lambda a: 0.016 + 0.025 * ss(0, -1, np.cos(a)), 0.042), (lambda a: 0.03 + 0.045 * ss(0, -1, np.cos(a)), 0.022), (lambda a: 0.024 + 0.045 * ss(0, -1, np.cos(a)), -0.012)], tono(0.93)))
    # piernas, pies y manos
    for id, ca in (('pantalon_tela', False), ('pantalon_cargo', True)): g[id] = pantalon(cu, False, ca); g[id + '_bota'] = pantalon(cu, True, ca)
    cu.cub = [lambda p: 0.31 - p[:, 1]]; g['botas'] = pie(cu, True); cu.cub = [lambda p: 0.1 - p[:, 1]]; g['zapatillas'] = pie(cu, False); cu.cub = [lambda p: np.abs(p[:, 0]) - xh + 0.03]; g['guantes'] = guantes(cu)
    cu.cub = [lambda p: p[:, 1] * 0 - 1]      # los gorros no tapan piel
    # gorros (con el pelo rapado debajo)
    ey = cu.eye; hz = h['Head'][2]; wh = cu.hueso(('Head', 1.0))
    def casq(off, it, y0, kz, recto=0.0, alto=0.0):
        f = lambda p: p[:, 1] - (y0 + kz * (p[:, 2] - hz)); 
        def cae(X):
            c0 = np.array([0, hz - 0.002]); r = np.hypot(X[:, 0], X[:, 2] - c0[1]); t = np.clip((X[:, 1] - y0) / (cu.top - y0), 0, 1); hd = cu.X[:, 1] > h['Head'][1]
            k = 1 + recto * np.sin(np.pi * np.clip(t, 0, 1) ** 0.8) * (r > 0.03); X = X.copy(); X[hd, 0] *= k[hd]; X[hd, 2] = c0[1] + (X[hd, 2] - c0[1]) * k[hd]; X[hd, 1] += (alto * ss(0.0, 0.8, t))[hd]; return X
        m = cu.tela(off, off * 0.85, it, cae); m, _ = corta(m, f); m, _ = corta(m, lambda p: 0.15 - np.abs(p[:, 0])); m.V[:, W] = wh; return m, f
    def corona(m, f, a):          # radio y altura del borde del gorro por ángulo
        ed = np.unique(np.array(bordes(m)).ravel()); ed = ed[np.abs(f(m.V[ed][:, S])) < 2e-4]; q = m.V[ed][:, P]; th = np.arctan2(q[:, 0], q[:, 2] - hz); o = np.argsort(th); th, q = th[o], q[o]
        th2 = np.r_[th - 2 * np.pi, th, th + 2 * np.pi]; return np.stack([np.interp(a, th2, np.tile(q[:, k], 3)) for k in range(3)], 1)
    def ala(m, f, a, sal, cae, c, cerr, gr=0.005):
        B = corona(m, f, a); d = np.stack([np.sin(a), np.zeros_like(a), np.cos(a)], 1); s_ = sal(a)[:, None]; o = B + d * s_; o[:, 1] += cae(a); i = B - d * 0.004; md = (i + o) / 2; md[:, 1] += 0.004
        G = np.array([i, md, o, o - [0, gr, 0], md - [0, gr, 0], i - [0, gr, 0]]); r = cu.rejilla(G, wh, c, cerr); n = len(a); X = r.V[:, P]; arr = r.T.min(1) // n < 2
        A = orienta(Malla(r.V, r.T[arr]), Y_); mid = r.T.min(1) // n == 2; Bm = orienta(Malla(r.V, r.T[mid]), centro=np.array([0, B[:, 1].mean(), hz])); D = orienta(Malla(r.V.copy(), r.T[~arr & ~mid]), -Y_); D.V[:, C] = [x * 0.7 for x in c[:3]] + [c[3]]; return junta(A, Bm, D)
    m, f = casq(0.014, 22, ey + 0.02, 0.18, 0.1, 0.004); m = banda(m, f, 0.02, 0.002, tono(0.82)); m = pieza(m, [*entre(lambda p: p[:, 0], 0.012), lambda p: p[:, 2] - hz, lambda p: p[:, 1] - ey - 0.055, lambda p: ey + 0.077 - p[:, 1]], 0.004, hexa('b8a468'))
    a = np.linspace(-1.05, 1.05, 13); g['gorra'] = junta(bajo(cu, m, [f]), ala(m, f, a, lambda a: 0.008 + 0.062 * np.clip(np.cos(a * 1.42), 0, 1) ** 0.6, lambda a: -0.016 * np.cos(a) , tono(0.86), False))
    m, f = casq(0.024, 26, ey + 0.028, 0.1, 0.05, 0.006); m = pieza(m, [*entre(lambda p: p[:, 0], 0.013), lambda p: p[:, 1] - ey - 0.05], 0.009, tono(0.92)); a = np.linspace(-np.pi, np.pi, 29)[:-1]
    g['casco_obra'] = junta(bajo(cu, m, [f]), ala(m, f, a, lambda a: 0.016 + 0.024 * ss(0.2, 1.0, np.cos(a)), lambda a: -0.007 - 0.004 * np.cos(a), tono(0.88), True))
    m = cu.tela(0.013, 0.01, 14); go = hexa('55595a'); cab = lambda p: 0.13 - np.abs(p[:, 0])        # careta de goma: visores, filtro y correa
    yc = h['Head'][1] + 0.0; tira, _ = recorta(m, [cab, *entre(lambda p: p[:, 1] - ey - 0.028 + 0.25 * (hz - p[:, 2]), 0.009)]); tira = fuera(tira, 0.004).color(tono(0.75))
    m, _ = recorta(m, [cab, lambda p: p[:, 2] - hz - 0.03, lambda p: ey + 0.048 - p[:, 1], lambda p: p[:, 1] - yc + 0.004]); m.V[:, W] = wh; tira.V[:, W] = wh; ff = [lambda p: p[:, 2] - hz - 0.03, lambda p: ey + 0.048 - p[:, 1], lambda p: p[:, 1] - yc + 0.004]
    def tubo(c, d, r, l, col, n=10):
        d = np.array(d) / np.linalg.norm(d); e1 = np.cross(d, Y_); e1 /= np.linalg.norm(e1); e2 = np.cross(e1, d); a = np.linspace(0, 2 * np.pi, n + 1)[:-1]; an_ = np.outer(np.cos(a), e1) + np.outer(np.sin(a), e2)
        G = np.array([c + an_ * r, c + an_ * r + d * l]); t = cu.tapa(G[1], wh, col, True); return junta(orienta(cu.rejilla(G, wh, col), centro=c + d * l / 2), orienta(t, d))
    zf = lambda x, y: m.V[np.argmin(np.hypot(m.V[:, 0] - x, m.V[:, 1] - y)), 2]; pz = [tira, bajo(cu, m, ff)]
    for sg in (1, -1): c0 = np.array([0.033 * sg, ey + 0.002, zf(0.033 * sg, ey) - 0.008]); d0 = [0.35 * sg, 0, 1]; pz += [tubo(c0, d0, 0.027, 0.016, hexa('6a6f72')), tubo(c0, d0, 0.021, 0.018, hexa('24343a'))]
    yb_ = ey - 0.07; c0 = np.array([0, yb_, zf(0, yb_) - 0.012]); pz += [tubo(c0, [0, -0.35, 1], 0.03, 0.045, hexa('5a6a5a'), 12), tubo(c0, [0, -0.35, 1], 0.022, 0.049, hexa('3a443c'), 12)]; g['mascara_gas'] = junta(*pz)
    m, f = casq(0.013, 30, ey - 0.004, 0.42, 0.04, 0.012); m = banda(m, f, 0.04, 0.007, tono(0.8)); th = np.linspace(0, 2 * np.pi, 10)[:-1]; ph = np.linspace(0.15, np.pi - 0.15, 6); c0 = np.array([0, cu.top + 0.045, hz - 0.012])
    pom = np.array([[c0 + 0.03 * np.array([np.sin(p) * np.cos(t), np.cos(p), np.sin(p) * np.sin(t)]) for t in th] for p in ph]); w = hexa('efe6d6')
    g['gorro_lana'] = junta(bajo(cu, m, [f]), orienta(cu.rejilla(pom, wh, w), centro=c0), cu.tapa(pom[0], wh, w, True))
    return g

for b in BODIES:
    cu = Cuerpo(b); meta = {}; bin_ = b''; tot = 0; gg = prendas(cu)
    for k, m in gg.items():
        if '_' in b and k not in INFECTADOS: continue
        m = m.limpia(); X = m.V[:, P]; ar = np.linalg.norm(np.cross(X[m.T[:, 1]] - X[m.T[:, 0]], X[m.T[:, 2]] - X[m.T[:, 0]]), axis=1); m = Malla(m.V, m.T[ar > 1e-8]).limpia()
        # normales suaves dentro de cada color, duras entre piezas (los cortes repiten el vértice con otro color)
        key = np.round(np.c_[m.V[:, P], m.V[:, C] * 0.01], 5); _, inv = np.unique(key, axis=0, return_inverse=True); inv = inv.ravel(); X = m.V[:, P]
        fn = np.cross(X[m.T[:, 1]] - X[m.T[:, 0]], X[m.T[:, 2]] - X[m.T[:, 0]]); N = np.zeros((inv.max() + 1, 3))
        for q in range(3): np.add.at(N, inv[m.T[:, q]], fn)
        N = (N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12))[inv]
        o = np.argsort(-m.V[:, W], axis=1)[:, :4]; w = np.take_along_axis(m.V[:, W], o, 1); w /= w.sum(1, keepdims=True); T = m.T[:, [0, 2, 1]]
        F = np.c_[m.V[:, P], N, m.V[:, UV], w]; Cq = np.clip(m.V[:, C], 0, 1)
        _, i, inv = np.unique(np.round(np.c_[F[:, :3] * 1e4, F[:, 3:6] * 60, F[:, 6:8] * 2e3, Cq * 255], 0), axis=0, return_index=True, return_inverse=True)
        T = inv.ravel()[T]; F, o, Cq = F[i], o[i], Cq[i]
        meta[k] = {'at': len(bin_), 'n': len(F), 'i': int(T.size), 'tapa': (np.min([f(cu.vf) for f in gg.tapa[k]], axis=0) > 0.014).astype(int).tolist()}; tot += len(T)
        bin_ += F.astype('<f4').tobytes() + o.astype('<i4').tobytes() + (Cq * 255 + 0.5).astype('u1').tobytes() + T.astype('<i4').tobytes()
    json.dump(meta, open(f'{DIR}/ropa_{b}.json', 'w')); open(f'{DIR}/ropa_{b}.bin', 'wb').write(bin_); print(b, len(meta), 'prendas', {k: v['i'] // 3 for k, v in meta.items()})
