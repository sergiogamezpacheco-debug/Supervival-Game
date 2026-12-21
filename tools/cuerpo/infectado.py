# Máscara de los infectados (512 px, en las UV del cuerpo C): se pinta sobre la posición en 3D de cada punto, así
# casa por las costuras y vale igual para la piel y para la ropa (que lleva las mismas UV).
#   python3 tools/cuerpo/infectado.py   -> assets/characters/cuerpo/infectados/mascara_<m|f>.png
# R = sangre (boca, barbilla, pecho, manos y salpicaduras)   G = manchas de piel podrida / mugre en la ropa
# B = venas y ojeras                                          A = heridas abiertas (tajos y mordiscos)
import json, os, numpy as np
from PIL import Image, ImageFilter
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
OUT = os.path.join(ROOT, 'assets', 'characters', 'cuerpo', 'infectados')
N = 512
rng = np.random.default_rng(20261221)

def load(path):
    g = json.load(open(path)); buf = open(os.path.join(os.path.dirname(path), g['buffers'][0]['uri']), 'rb').read()
    def acc(i):
        a = g['accessors'][i]; bv = g['bufferViews'][a['bufferView']]
        n = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}[a['type']]
        dt = np.dtype({5126: np.float32, 5123: np.uint16, 5121: np.uint8, 5125: np.uint32}[a['componentType']])
        off = bv.get('byteOffset', 0) + a.get('byteOffset', 0)
        return np.frombuffer(buf, dt, a['count'] * n, off).reshape(a['count'], n)
    return g, acc

def lattice(p, f, seed):   # ruido de valor en 3D, 0..1
    r = np.random.default_rng(seed).random((32, 32, 32)).astype(np.float32)
    q = p * f + 100.0; i = np.floor(q).astype(int); t = q - i; t = t * t * (3 - 2 * t)
    v = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (t[..., 0] if dx else 1 - t[..., 0]) * (t[..., 1] if dy else 1 - t[..., 1]) * (t[..., 2] if dz else 1 - t[..., 2])
                v = v + w * r[(i[..., 0] + dx) % 32, (i[..., 1] + dy) % 32, (i[..., 2] + dz) % 32]
    return v

def fbm(p, f, seed, o=4):
    v = 0; a = 0.5; s = 0
    for k in range(o):
        v = v + a * lattice(p, f * 2 ** k, seed + k); s += a; a *= 0.5
    return v / s

def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

for sexo, fn in (('m', 'Superhero_Male_FullBody'), ('f', 'Superhero_Female_FullBody')):
    g, acc = load(os.path.join(ROOT, 'third_party', 'ubc', fn + '.gltf'))
    prims = [m['primitives'][0] for m in g['meshes']]
    mats = [g['materials'][p['material']]['name'] for p in prims]
    body = max(prims, key=lambda p: g['accessors'][p['attributes']['POSITION']]['count'])
    eye = [p for p, n in zip(prims, mats) if 'Eye' in n][0]
    P = acc(body['attributes']['POSITION']).astype(np.float64); U = acc(body['attributes']['TEXCOORD_0']) % 1.0
    E = acc(eye['attributes']['POSITION']); I = acc(body['indices'])[:, 0].reshape(-1, 3)
    eyes = [E[E[:, 0] > 0].mean(0), E[E[:, 0] < 0].mean(0)]
    H = {g['nodes'][j]['name']: np.linalg.inv(m.reshape(4, 4).T)[:3, 3] for j, m in zip(g['skins'][0]['joints'], acc(g['skins'][0]['inverseBindMatrices']).astype(np.float64))}
    # posición en 3D de cada punto de la textura
    pos = np.full((N, N, 3), np.nan)
    for tri in I:
        uv = U[tri] * N - 0.5; lo = np.maximum(np.floor(uv.min(0)).astype(int) - 1, 0); hi = np.minimum(np.ceil(uv.max(0)).astype(int) + 2, N)
        a, b, c = uv; det = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(det) < 1e-9: continue
        X, Y = np.meshgrid(np.arange(lo[0], hi[0]), np.arange(lo[1], hi[1]))
        w1 = ((X - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (Y - a[1])) / det
        w2 = ((b[0] - a[0]) * (Y - a[1]) - (X - a[0]) * (b[1] - a[1])) / det
        m = (w1 > -0.12) & (w2 > -0.12) & (w1 + w2 < 1.12)
        pos[Y[m], X[m]] = P[tri[0]] + w1[m][:, None] * (P[tri[1]] - P[tri[0]]) + w2[m][:, None] * (P[tri[2]] - P[tri[0]])
    ok = ~np.isnan(pos[..., 0]); p = np.where(ok[..., None], pos, 0.0)
    ex = (eyes[0] + eyes[1]) / 2; ipd = abs(eyes[0][0] - eyes[1][0])
    mouth = ex + np.array([0, -1.12 * ipd, 0.01])      # el glTF mira a +Z
    front = smooth(-0.02, 0.05, p[..., 2] - (ex[2] - 0.08))
    d = lambda c, s=(1, 1, 1): np.sqrt((((p - c) * np.array(s)) ** 2).sum(-1))
    n1, n2 = fbm(p, 14, 1), fbm(p, 45, 9)
    head = p[..., 1] > H['Head'][1] - 0.02
    # --- sangre
    r = smooth(0.062, 0.022, d(mouth, (1.0, 1.25, 0.8)) + (n2 - 0.5) * 0.05) * front
    chorro = smooth(0.03, 0.008, np.abs(p[..., 0] - 0.012 * np.sin(p[..., 1] * 40)) + (n2 - 0.5) * 0.03) * (p[..., 1] < mouth[1]) * (p[..., 1] > mouth[1] - 0.16) * (p[..., 2] > H['neck_01'][2])
    r = np.maximum(r, chorro * 0.95)
    ch = H['spine_03']; chest = np.array([0.035, ch[1] + 0.06, 0.12])
    torso = np.abs(p[..., 0]) < 0.2
    r = np.maximum(r, smooth(0.54, 0.66, 0.75 * n1 + 0.25 * n2 + 0.3 * smooth(0.19, 0.02, d(chest, (1, 0.62, 0.6))) - 0.1) * torso * (p[..., 2] > 0.0) * (p[..., 1] < mouth[1]) * (p[..., 1] > H['spine_01'][1] - 0.05))
    for s in 'lr':                                     # manos y antebrazos
        h, e = H['hand_' + s], H['lowerarm_' + s]; ax = (h - e) / np.linalg.norm(h - e)
        along = ((p - e) @ ax) / np.linalg.norm(h - e); far = np.linalg.norm(p - e - ((p - e) @ ax)[..., None] * ax, axis=-1)
        r = np.maximum(r, (far < 0.13) * smooth(0.52, 0.68, 0.7 * n1 + 0.3 * n2 + 0.15 * smooth(0.6, 1.4, along) - 0.02) * (along > 0.4) * (np.abs(p[..., 0]) > 0.25))
    for k in range(70):                                # salpicaduras sueltas
        c = P[rng.integers(len(P))]
        if c[1] < 0.35: continue
        r = np.maximum(r, smooth(1.0, 0.6, d(c) / rng.uniform(0.004, 0.014) + (n2 - 0.5)) * 0.9)
    # --- manchas de podrido y venas / ojeras
    gch = smooth(0.5, 0.68, fbm(p, 9, 33) + 0.12 * (fbm(p, 60, 50, 2) - 0.5))
    v = np.abs(fbm(p, 16, 70, 3) - 0.5); ven = smooth(0.016, 0.004, v) * smooth(0.42, 0.6, fbm(p, 6, 90, 2))
    oj = np.zeros((N, N))
    for c in eyes:
        oj = np.maximum(oj, smooth(0.034, 0.012, d(c + np.array([0, -0.004, 0]), (0.8, 1.15, 0.7))))
    pom = 0
    for sx in (-1, 1):                                 # mejillas hundidas
        pom = np.maximum(pom, smooth(0.03, 0.008, d(mouth + np.array([sx * 0.045, 0.012, -0.02]), (1.2, 0.8, 0.5))) * 0.45)
    b = np.clip(np.maximum(np.maximum(oj, pom), ven * 0.65 * (1 - 0.6 * head)), 0, 1)
    # --- heridas: tajos cortos en pecho, espalda, brazos y muslos
    al = np.zeros((N, N))
    big = P[(P[:, 1] < H['neck_01'][1] - 0.05) & (P[:, 1] > 0.55)]
    for k in range(26):
        c = big[rng.integers(len(big))]; ang = rng.uniform(-0.9, 0.9); L = rng.uniform(0.03, 0.075)
        dd = p - c; u = dd[..., 0] * np.sin(ang) + dd[..., 1] * np.cos(ang); w = np.sqrt(np.maximum((dd ** 2).sum(-1) - u * u, 0))
        al = np.maximum(al, smooth(1.0, 0.45, w / (0.009 * np.sqrt(np.clip(1 - (u / L) ** 2, 1e-4, 1))) + (n2 - 0.5) * 0.6) * (np.abs(u) < L))
    im = np.dstack([r, gch, b, al]) * ok[..., None]
    # margen alrededor de cada isla (los mipmaps mezclan): se rellena con los vecinos
    out = im.copy(); known = ok.copy()
    for _ in range(8):
        acc_ = np.zeros_like(out); cnt = np.zeros((N, N))
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            kk = np.roll(known, (dy, dx), (0, 1)); acc_ += np.roll(out, (dy, dx), (0, 1)) * kk[..., None]; cnt += kk
        new = ~known & (cnt > 0); out[new] = acc_[new] / cnt[new][:, None]; known |= new
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray((np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8), 'RGBA').save(os.path.join(OUT, 'mascara_%s.png' % sexo))
    print(sexo, 'ojos', np.round(ex, 3), 'boca', np.round(mouth, 3), 'medias', np.round(im[ok].mean(0), 3))
